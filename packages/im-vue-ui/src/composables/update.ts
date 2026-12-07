import { computed, shallowRef } from "vue";
import {
  coreUpdateStates,
  FlareUpdateController,
  UpdateUpdateApi,
  type FlareUpdateInstaller,
  type UpdatePromptForm,
  type UpdatePromptView,
  type UpdateResourcePack,
  type UpdateStatus,
} from "@flare-im/core-web-update";
import { applyFlareResourceOverlay } from "@flare-im/design-vue/i18n";
import type { EventsApi, NativeBridge } from "@flare-im/core-sdk";
import { FlareSdkException } from "@flare-im/core-sdk/bridge/flareSdkException";

/** The Core client the update runtime rides on: its bridge for `update.*` and its event stream. */
type UpdatePort = { readonly bridge: NativeBridge; readonly events: EventsApi };

/**
 * Whether `error` says this build has no update extension (`OPERATION_NOT_SUPPORTED`, `sdk.extension.unavailable`): the
 * capability is unavailable, so its entry is hidden and nothing is retried.
 */
export function isExtensionUnavailable(error: unknown): boolean {
  const sdkError = FlareSdkException.fromBindingError(error);
  return sdkError?.code === "OPERATION_NOT_SUPPORTED" && sdkError.reason === "sdk.extension.unavailable";
}

export interface UpdateStateOptions<Sdk extends UpdatePort> {
  sdk: () => Sdk | Promise<Sdk>;
  /** The platform's installer, created at start: a web one also follows the builds other tabs activate. */
  createInstaller: (sdk: Sdk) => FlareUpdateInstaller;
  /** Opens the failure prompt's other way out. */
  openUrl: (url: string) => void | Promise<void>;
  onError?: (error: unknown) => void;
}

/** A manual check that failed is said on the page that asked; these are the kit's words for it. */
const CHECK_FAILURES: Readonly<Record<string, string>> = {
  "update.manifestUnavailable": "updatePrompt.failManifestUnavailable",
  "update.manifestRejected": "updatePrompt.failManifestRejected",
};

/**
 * The update center as a business app's Vue state: `FlareUpdateController` on `im.update`. What to show, when and in
 * which form is the core's and the controller's; here it only becomes refs and callbacks that cannot reject.
 *
 * Call `start()` once the SDK can be reached, not at sign-in: a forced update has to reach the sign-in page. It also
 * hands this run's resource packs to the kit, so the app has nothing more to wire for them.
 */
export function createUpdateState<Sdk extends UpdatePort>(options: UpdateStateOptions<Sdk>) {
  const onError = options.onError ?? ((error: unknown) => console.warn("[update]", error));
  const status = shallowRef<UpdateStatus | null>(null);
  /** This build has no update extension: hide the update entries. */
  const unavailable = shallowRef(false);
  const promptView = shallowRef<UpdatePromptView | null>(null);
  const resourcePacks = shallowRef<readonly UpdateResourcePack[]>([]);
  const readOnly = computed(() => status.value?.readOnly === true);
  const badge = computed(() => status.value?.prompt === "badge");
  const fallbackUrl = computed(() => status.value?.error?.fallbackUrl);
  const checkFailure = computed(() => CHECK_FAILURES[status.value?.error?.code ?? ""] ?? null);

  let controller: FlareUpdateController | null = null;
  let starting: Promise<void> | null = null;
  /** The app's language, kept for a controller that is not running yet. */
  let locale: string | null = null;
  let resourcesRead = false;

  function show(from: FlareUpdateController): void {
    status.value = from.status;
    promptView.value = from.promptView;
  }

  function applyLocale(): void {
    const current = locale;
    if (current !== null) run((running) => running.setLocale(current));
  }

  /** The built-in look renders first and the kit swaps the overlay in when it arrives. What it took is for the log. */
  async function applyResources(from: FlareUpdateController): Promise<void> {
    if (resourcesRead) return;
    resourcesRead = true;
    const packs = await from.loadResources();
    if (packs.length === 0) return;
    resourcePacks.value = packs;
    console.info("[update] resource overlay", applyFlareResourceOverlay(packs));
  }

  async function begin(): Promise<void> {
    const sdk = await options.sdk();
    const next = new FlareUpdateController({
      api: new UpdateUpdateApi(sdk.bridge),
      subscribe: coreUpdateStates(sdk.events),
      loginSucceeded: (listener) => sdk.events.onLoginSucceeded(() => listener(undefined)),
      installer: options.createInstaller(sdk),
      onError,
    });
    next.subscribe(() => show(next));
    try {
      await next.start();
    } catch (error) {
      next.dispose();
      throw error;
    }
    controller = next;
    show(next);
    applyLocale();
    void applyResources(next);
  }

  /** Repeat calls share the first; one that failed can be made again. */
  function start(): Promise<void> {
    starting ??= begin().catch((error: unknown) => {
      // An unavailable capability stays so for this build: keep the settled start so nothing asks again.
      if (isExtensionUnavailable(error)) {
        unavailable.value = true;
        return;
      }
      starting = null;
      onError(error);
    });
    return starting;
  }

  function run(action: (running: FlareUpdateController) => Promise<unknown>): void {
    if (controller) action(controller).catch(onError);
  }

  return {
    status,
    unavailable,
    /** The open prompt under the kit's prop names; null while none is open. */
    promptView,
    /** Local conversations stay readable, the composer does not send. */
    readOnly,
    /** A version is on offer without a prompt: a dot on the way to the About page. */
    badge,
    /** The failure prompt's other way out; absent on the web, where the kit then draws no such button. */
    fallbackUrl,
    /** The kit's key for why the check the person asked for failed. */
    checkFailure,
    /** This run's packs. The kit has taken its kinds; it draws no help page, so a `help` pack's `contentJson` is the host's. */
    resourcePacks,
    start,
    /** Reads the state again: a refused sign-in leaves no session for `update://state` to arrive on. */
    refresh: () => {
      void start().then(() => run((running) => running.refresh()));
    },
    check: () => run((running) => running.check()),
    update: () => run((running) => running.update()),
    later: () => run((running) => running.later()),
    skip: () => run((running) => running.skip()),
    continueReadOnly: () => run((running) => running.continueReadOnly()),
    /** Call when the prompt really opened: the frequency rules count on it. */
    markPrompted: (form: UpdatePromptForm) => run((running) => running.markPrompted(form)),
    /** The app's language, at start and whenever it changes; a call before `start()` is kept for it. */
    setLocale: (next: string) => {
      locale = next;
      applyLocale();
    },
    openFallback: () => {
      const url = fallbackUrl.value;
      if (url) Promise.resolve(options.openUrl(url)).catch(onError);
    },
  };
}

export type UpdateState = ReturnType<typeof createUpdateState>;
