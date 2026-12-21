import type { CorePluginBundleHost, CorePluginBundleProbeRequest } from "./context";
import type { CorePluginPageEntry } from "./pluginPage";

/**
 * Design 8.8: a bundle whose frame fails three times in one app session is not opened again in that session; its
 * contribution draws the declarative variant. Counted per plugin and contribution, in memory only.
 */
export const CORE_PLUGIN_BUNDLE_MAX_FAILURES = 3;
export const CORE_PLUGIN_BUNDLE_PROBE_TIMEOUT_MS = 500;

type PluginBundleProbePort = {
  pluginBundleOpenRequest?: (request: CorePluginBundleProbeRequest) => Promise<Record<string, unknown> | null | undefined>;
};

/** Whether the host provides a local-only (0 network RTT) bundle availability probe. */
export function hasLocalPluginBundleProbe(host: CorePluginBundleHost): boolean {
  return Boolean(
    host.bundleOffered
    || host.openRequest
    || typeof (host.port as PluginBundleProbePort).pluginBundleOpenRequest === "function",
  );
}

/** Interprets `{ request: {...} }` or a direct open-request object returned by local bundle probes. */
export function isPluginBundleOpenRequestOffered(answer: unknown): boolean {
  if (!answer || typeof answer !== "object") return false;
  if ("request" in answer) {
    const inner = (answer as { request?: unknown }).request;
    return Boolean(inner && typeof inner === "object");
  }
  const direct = answer as { pluginId?: unknown; contributionId?: unknown };
  return typeof direct.pluginId === "string" && direct.pluginId.length > 0
    && typeof direct.contributionId === "string" && direct.contributionId.length > 0;
}

/** Probes locally (bounded to 500 ms, never throwing) whether a web bundle is offered for a page entry. */
export async function probeLocalPluginBundle(
  host: CorePluginBundleHost,
  entry: CorePluginPageEntry,
  locale: string,
): Promise<boolean> {
  const request: CorePluginBundleProbeRequest = {
    presentation: "page",
    pluginId: entry.pluginId,
    contributionId: entry.page,
    locale,
    ...(entry.route ? { route: entry.route } : {}),
    ...(entry.args ? { arguments: entry.args } : {}),
    ...(entry.conversationId ? { conversationId: entry.conversationId } : {}),
    ...(entry.flowId ? { flowId: entry.flowId } : {}),
  };
  let timer: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<boolean>((resolve) => {
    timer = setTimeout(() => resolve(false), CORE_PLUGIN_BUNDLE_PROBE_TIMEOUT_MS);
  });
  const check = (async (): Promise<boolean> => {
    try {
      if (host.bundleOffered) return Boolean(await host.bundleOffered(request));
      if (host.openRequest) return isPluginBundleOpenRequestOffered(await host.openRequest(request));
      const openRequest = (host.port as PluginBundleProbePort).pluginBundleOpenRequest;
      if (typeof openRequest === "function") return isPluginBundleOpenRequestOffered(await openRequest(request));
      return false;
    } catch {
      return false;
    }
  })();
  try {
    return await Promise.race([check, timeout]);
  } finally {
    if (timer !== undefined) clearTimeout(timer);
  }
}

const failures = new Map<string, number>();

/** Counts one failure of a bundle; whether it has now failed too often. */
export function corePluginBundleFailed(key: string): boolean {
  const count = (failures.get(key) ?? 0) + 1;
  failures.set(key, count);
  return count >= CORE_PLUGIN_BUNDLE_MAX_FAILURES;
}

/** Whether a bundle failed too often this session. */
export function corePluginBundleGaveUp(key: string): boolean {
  return (failures.get(key) ?? 0) >= CORE_PLUGIN_BUNDLE_MAX_FAILURES;
}

/** Forget the failures (signing out, tests). */
export function resetCorePluginBundleFailures(): void {
  failures.clear();
}

/** The posted card a bundle's "+" form closed with (`ui.close({result})`): the operation result's `data`, or the result itself. */
export function corePluginBundleResultData(result: unknown): unknown {
  const record = result as { data?: unknown; operationResult?: { data?: unknown } } | null;
  if (record && typeof record === "object") {
    if (record.operationResult && typeof record.operationResult === "object") return record.operationResult.data ?? record.operationResult;
    if ("data" in record) return record.data;
  }
  return result;
}
