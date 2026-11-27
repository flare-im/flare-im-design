import { reactive, ref, shallowRef } from "vue";
import type { MeMenu, MeMenuRequest, MePluginItem, FlareSdk } from "@flare-im/im-typescript-sdk";

type MenuPort = Pick<FlareSdk["features"], "meMenu" | "meMenuSummary">;
const RETRY_DELAYS_MS = [1_000, 3_000];
const settingsOnly = (): MeMenu => ({
  items: [{ kind: "builtin", id: "settings", icon: "settings", order: 2147483647, target: { route: "settings" } }],
  complete: false,
});

/** One menu per signed-in app. Reset invalidates in-flight reads before another user signs in. */
export function createMeMenuState(options: {
  features: () => MenuPort | Promise<MenuPort>;
  platform: MeMenuRequest["platform"];
  readCached?: (request: MeMenuRequest) => Promise<MeMenu>;
  onError?: (error: unknown) => void;
}) {
  const meMenu = shallowRef<MeMenu>(settingsOnly());
  const meMenuSummaries = reactive(new Map<string, string>());
  const meMenuLoading = ref(false);
  const meMenuIncomplete = ref(false);
  let generation = 0;
  let retry: ReturnType<typeof setTimeout> | undefined;

  async function loadMeMenu(locale: string): Promise<void> {
    clearTimeout(retry);
    const mine = ++generation;
    await readMenu(locale, mine, 0);
  }

  async function readMenu(locale: string, mine: number, attempt: number): Promise<void> {
    if (mine !== generation) return;
    meMenuLoading.value = true;
    try {
      const port = await options.features();
      if (mine !== generation) return;
      const request = { platform: options.platform, ...(locale ? { locale } : {}) };
      if (attempt === 0 && !meMenu.value.complete && options.readCached) {
        const cached = await options.readCached(request).catch(() => undefined);
        if (mine !== generation) return;
        if (cached?.items.length) meMenu.value = cached;
      }
      const menu = await port.meMenu(request);
      if (mine !== generation) return;
      meMenu.value = { items: Array.isArray(menu?.items) ? menu.items : [], complete: menu?.complete === true };
      meMenuIncomplete.value = !meMenu.value.complete;
      const plugins = meMenu.value.items.filter((item): item is MePluginItem => item.kind === "plugin");
      for (const id of meMenuSummaries.keys()) if (!plugins.some((item) => item.id === id)) meMenuSummaries.delete(id);
      await Promise.all(plugins.map(async (item) => {
        // An entry whose summary was removed must not keep its previous subtitle.
        if (!item.summary) { meMenuSummaries.delete(item.id); return; }
        try {
          const { text } = await port.meMenuSummary({ summary: item.summary });
          if (mine !== generation) return;
          if (text) meMenuSummaries.set(item.id, text);
          else meMenuSummaries.delete(item.id);
        } catch {
          if (mine === generation) meMenuSummaries.delete(item.id);
        }
      }));
    } catch (error) {
      if (mine !== generation) return;
      meMenu.value = meMenu.value.items.length ? { ...meMenu.value, complete: false } : settingsOnly();
      meMenuIncomplete.value = true;
      options.onError?.(error);
    } finally {
      if (mine === generation) {
        meMenuLoading.value = false;
        // IM may already be connected when a catalog read fails. Do not rely on
        // another connection/features event to recover that incomplete snapshot.
        const delay = RETRY_DELAYS_MS[attempt];
        if (meMenuIncomplete.value && delay !== undefined) {
          retry = setTimeout(() => { void readMenu(locale, mine, attempt + 1); }, delay);
        }
      }
    }
  }

  /** Also called when the owning menu closes: no background retries or late writes. */
  function resetMeMenu(): void {
    generation++;
    clearTimeout(retry);
    meMenu.value = settingsOnly();
    meMenuSummaries.clear();
    meMenuLoading.value = false;
    meMenuIncomplete.value = false;
  }
  return { meMenu, meMenuSummaries, meMenuLoading, meMenuIncomplete, loadMeMenu, resetMeMenu };
}
