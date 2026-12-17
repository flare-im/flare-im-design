/**
 * The notification check page: what the engine's `diagnostics.reach` found, in the kit's words. The engine decides
 * every check, its order, status, value and action; these rules only turn them into a tone, words and a button, so every
 * app says the same thing. Rules and their table: `spec/notification-diagnostics-vectors.json`, run by the Vue and
 * Flutter kits.
 */

/** One check of `diagnostics.reach`. Every field is a string from a fixed set, so a newer engine's check stays hidden. */
export interface FlareReachCheck {
  /** notifications, push, residentLink, batteryOptimization, standbyBucket, lastExit, autoStart or link. */
  id: string;
  /** ok, advice, warn or fail. */
  status: string;
  /** What the check found (`ready`, `off`, `restricted`, ...); its words. */
  value?: string | null;
  /** What would fix it, as an action id the host maps to the platform. */
  action?: string | null;
}

/** What `diagnostics.reach` returns, as far as the page reads it. The SDK's result fits as it arrives. */
export interface FlareReachDiagnosis {
  /** The worst check: ok, advice, warn or fail. */
  status: string;
  /** Who brings new messages: push, link, periodic or foreground. */
  level: string;
  /** In the engine's order, worst first. */
  checks: readonly FlareReachCheck[];
  /** The last system notification since the process started. */
  lastAlertAtMs?: number | null;
  /** Catch-up alerts shown since the process started. */
  catchUpAlerts?: number;
}

export type FlareNotificationDiagnosticsTone = "success" | "info" | "warning" | "danger" | "neutral";
export type FlareNotificationDiagnosticsLevel = "push" | "link" | "periodic" | "foreground";

/** One drawn row: `text` names its words, `action` is null unless the kit knows it and the host handles it. */
export interface FlareNotificationDiagnosticsRow {
  id: string;
  status: string;
  tone: FlareNotificationDiagnosticsTone;
  text: string;
  action: string | null;
}

export interface FlareNotificationDiagnosticsModel {
  tone: FlareNotificationDiagnosticsTone;
  level: FlareNotificationDiagnosticsLevel;
  rows: FlareNotificationDiagnosticsRow[];
}

/** The check ids the kit has words for, in the engine's table order. */
export const FLARE_REACH_CHECK_IDS: readonly string[] = [
  "notifications", "push", "residentLink", "batteryOptimization", "standbyBucket", "lastExit", "autoStart", "link",
];

/** The action ids the kit can label. */
export const FLARE_REACH_ACTIONS: readonly string[] = [
  "requestNotificationPermission", "openNotificationSettings", "requestBatteryExemption", "openBatterySettings",
  "openAutoStartSettings", "enableResidentLink", "openConnectionDiagnostics",
];

const STATUSES: Record<string, { tone: FlareNotificationDiagnosticsTone; icon: string; text: string }> = {
  ok: { tone: "success", icon: "success", text: "statusOk" },
  advice: { tone: "info", icon: "info", text: "statusAdvice" },
  warn: { tone: "warning", icon: "warning", text: "statusWarn" },
  fail: { tone: "danger", icon: "error", text: "statusFail" },
};

const VALUE_TEXTS: Record<string, string> = {
  "push.ready": "pushReady",
  "push.notEnabled": "pushNotEnabled",
  "push.unavailable": "pushUnavailable",
  "push.pending": "pushPending",
  "residentLink.running": "residentLinkRunning",
  "residentLink.pausedForPowerSaver": "residentLinkPausedForPowerSaver",
  "residentLink.notNeeded": "residentLinkNotNeeded",
  "residentLink.forbidden": "residentLinkForbidden",
  "residentLink.off": "residentLinkOff",
  "residentLink.notRunning": "residentLinkNotRunning",
  "batteryOptimization.restricted": "batteryRestricted",
  "batteryOptimization.exempt": "batteryExempt",
  "batteryOptimization.optimized": "batteryOptimized",
  "standbyBucket.active": "standbyActive",
  "standbyBucket.workingSet": "standbyWorkingSet",
  "standbyBucket.frequent": "standbyFrequent",
  "standbyBucket.rare": "standbyRare",
  "standbyBucket.restricted": "standbyRestricted",
  "lastExit.userRequested": "lastExitUserRequested",
  "lastExit.lowMemory": "lastExitLowMemory",
  "link.online": "linkOnline",
  "link.syncing": "connectionSyncing",
  "link.connecting": "connectionConnecting",
  "link.switching": "connectionConnecting",
  "link.reconnecting": "connectionReconnecting",
  "link.waitingForNetwork": "connectionWaitingForNetwork",
  "link.serviceUnavailable": "connectionServiceUnavailable",
  "link.actionRequired": "linkActionRequired",
};

const STATUS_TEXTS: Record<string, string> = {
  "notifications.ok": "notificationsOk",
  "notifications.warn": "notificationsNotAsked",
  "notifications.fail": "notificationsDenied",
  "autoStart.advice": "autoStartAdvice",
};

const known = (table: Record<string, unknown>, key: string | null | undefined): key is string =>
  typeof key === "string" && Object.hasOwn(table, key);

/** The tone of a check status; null when the kit does not know it. */
export function flareReachStatusTone(status: string | null | undefined): FlareNotificationDiagnosticsTone | null {
  return known(STATUSES, status) ? STATUSES[status].tone : null;
}

/** The registry icon of a known check status, so a row does not say it by colour alone. */
export function flareReachStatusIcon(status: string): string {
  return known(STATUSES, status) ? STATUSES[status].icon : "error";
}

/** The banner's level; an unknown one reads foreground. */
export function flareReachLevel(level: string | null | undefined): FlareNotificationDiagnosticsLevel {
  return level === "push" || level === "link" || level === "periodic" ? level : "foreground";
}

/** A known check's words, by id and value, then id and status, then status alone. `status` must be known. */
export function flareReachCheckText(id: string, status: string, value?: string | null): string {
  const byValue = `${id}.${value}`;
  if (known(VALUE_TEXTS, byValue)) return VALUE_TEXTS[byValue];
  const byStatus = `${id}.${status}`;
  return known(STATUS_TEXTS, byStatus) ? STATUS_TEXTS[byStatus] : STATUSES[status].text;
}

/** What the page shows. `actions` are the action ids the host handles. */
export function flareNotificationDiagnostics(
  diagnosis: FlareReachDiagnosis,
  actions: readonly string[],
): FlareNotificationDiagnosticsModel {
  const rows: FlareNotificationDiagnosticsRow[] = [];
  for (const check of diagnosis.checks) {
    const tone = flareReachStatusTone(check.status);
    if (!tone || !FLARE_REACH_CHECK_IDS.includes(check.id)) continue;
    const action = check.action ?? null;
    rows.push({
      id: check.id,
      status: check.status,
      tone,
      text: flareReachCheckText(check.id, check.status, check.value),
      action: action !== null && FLARE_REACH_ACTIONS.includes(action) && actions.includes(action) ? action : null,
    });
  }
  return { tone: flareReachStatusTone(diagnosis.status) ?? "neutral", level: flareReachLevel(diagnosis.level), rows };
}

/** The i18n key of a row's words: the connection notice's for the link states it shares, the page's own otherwise. */
export function flareNotificationDiagnosticsTextKey(text: string): string {
  return text.startsWith("connection")
    ? `connection.${text[10].toLowerCase()}${text.slice(11)}`
    : `notificationDiagnostics.${text}`;
}
