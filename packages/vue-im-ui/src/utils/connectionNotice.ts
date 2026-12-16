/**
 * The connection notice: what an app tells the user about its IM connection, decided here so that every app
 * says the same thing at the same moment. The host hands in the core SDK's connection status (the
 * `connection://status` event) as it arrives; the tracker turns it into what shows over time, in levels.
 * Rules and their table: `spec/connection-notice-vectors.json`, run by every kit.
 *
 * - L0: a drop that heals within 2 s shows nothing; online shows nothing whatever its quality;
 * - L1: an outage or a catch-up that lasts 2 s puts a label in the title slot (连接中… / 等待网络… / 收取中…,
 *   FlareConnectionLabel), kept at least 1 s; it never moves the layout;
 * - L2: a strip at the top of the conversation list (FlareConnectionNotice) once the network has been gone 5 s,
 *   once two rounds have failed on a working network (with retry), or at once when the server reports itself
 *   down (with diagnose); once up it stays, words and action changing, until the outage ends;
 * - L3: actionRequired, a danger strip at once with the way back its reason needs (sign in again, update).
 */
export type FlareConnectionPhase =
  | "idle"
  | "connecting"
  | "syncing"
  | "online"
  | "switching"
  | "reconnecting"
  | "waitingForNetwork"
  | "serviceUnavailable"
  | "actionRequired";

export type FlareConnectionQuality = "good" | "poor";

/** Why the core stopped and waits for the user (actionRequired): the reasons the notice has words for. */
export type FlareConnectionActionReason = "kicked" | "expired" | "upgradeRequired" | "appUnavailable";

const ACTION_REASONS: ReadonlySet<string> = new Set<FlareConnectionActionReason>([
  "kicked", "expired", "upgradeRequired", "appUnavailable",
]);

/**
 * The actionRequired reason the notice speaks for `reason`, the SDK's string as it arrives: one of the four it has
 * words for, and expired for anything else (none, or one a newer core added).
 */
export function flareConnectionActionReason(reason: string | null | undefined): FlareConnectionActionReason {
  return reason && ACTION_REASONS.has(reason) ? (reason as FlareConnectionActionReason) : "expired";
}

/** The core SDK's connection status, as the host receives it from `connection://status`. */
export interface FlareConnectionStatus {
  phase: FlareConnectionPhase;
  /** online: the line's quality. Neither value shows anything. */
  quality?: FlareConnectionQuality;
  /** syncing: how far the catch-up has come, 0 to 1. Not shown. */
  progress?: number;
  /** When the next round starts, epoch milliseconds on the device clock. Not shown (the diagnostics page's). */
  nextRetryAt?: number;
  /** Which round of the current recovery this is: a reconnecting status at 2 or more raises the strip. */
  attempt?: number;
  /**
   * Why, as the SDK reports it: actionRequired names kicked, expired, upgradeRequired or appUnavailable; other
   * phases name their own. Any string is taken. Only the four actionRequired reasons have words; any other
   * actionRequired reason, or none, reads as expired, and the other phases do not read it.
   */
  reason?: FlareConnectionActionReason | (string & {});
  /** The SDK runs with development endpoints: the notice wears a 开发模式 badge in every phase. */
  developmentMode?: boolean;
}

/** What the title slot says (an i18n key under `connection.`): connecting, waiting for the network, catching up. */
export type FlareConnectionLabelText = "connecting" | "waitingForNetwork" | "syncing";

/** What a visible strip says (an i18n key under `connection.`). */
export type FlareConnectionNoticeText =
  | "waitingForNetwork"
  | "reconnecting"
  | "serviceUnavailable"
  | FlareConnectionActionReason;

/** The action a visible strip offers; the host performs it. */
export type FlareConnectionNoticeAction = "retry" | "signIn" | "update" | "diagnose";

export type FlareConnectionNoticeTone = "neutral" | "danger";

/** What the notice shows at one moment: the title slot's label and the strip. */
export interface FlareConnectionNoticeModel {
  /** L1: the title slot's words; null when it is quiet. */
  label: FlareConnectionLabelText | null;
  /** The strip (L2, L3) is up. */
  visible: boolean;
  text: FlareConnectionNoticeText | null;
  tone: FlareConnectionNoticeTone | null;
  action: FlareConnectionNoticeAction | null;
  /** Draw the development mode badge. */
  badge: boolean;
}

export const FLARE_CONNECTION_LABEL_DELAY_MS = 2000;
export const FLARE_CONNECTION_LABEL_MIN_SHOWN_MS = 1000;
export const FLARE_CONNECTION_OFFLINE_STRIP_DELAY_MS = 5000;
export const FLARE_CONNECTION_UNSTABLE_STRIP_ATTEMPT = 2;

type Strip = Pick<FlareConnectionNoticeModel, "text" | "tone" | "action">;
type Span = "outage" | "catchUp" | null;

const OUTAGE: ReadonlySet<FlareConnectionPhase> = new Set([
  "connecting", "switching", "reconnecting", "waitingForNetwork", "serviceUnavailable",
]);

function spanOf(phase: FlareConnectionPhase | undefined): Span {
  if (phase === "syncing") return "catchUp";
  return phase && OUTAGE.has(phase) ? "outage" : null;
}

function labelOf(phase: FlareConnectionPhase): FlareConnectionLabelText | null {
  if (phase === "syncing") return "syncing";
  if (phase === "waitingForNetwork") return "waitingForNetwork";
  return OUTAGE.has(phase) ? "connecting" : null;
}

const ACTION_BY_REASON: Record<FlareConnectionActionReason, FlareConnectionNoticeAction | null> = {
  kicked: "signIn",
  expired: "signIn",
  upgradeRequired: "update",
  appUnavailable: null,
};

/** Tracks the status over time and answers what the notice shows. One per placed component. */
export class FlareConnectionNoticeTracker {
  private status: FlareConnectionStatus | null = null;
  /** When the current outage or catch-up began. */
  private spanSince = 0;
  /** The label was up when the current span began, so it goes straight on. */
  private labelCarried = false;
  /** When the showing label first came up; null while it is down. */
  private labelSince: number | null = null;
  private heldLabel: FlareConnectionLabelText | null = null;
  private holdUntil: number | null = null;
  /** What the strip showed at the last phase change, kept while the outage has nothing of its own to say. */
  private carriedStrip: Strip | null = null;

  /** A status arrived at `nowMs`. The same phase again replaces its fields without restarting any clock. */
  observe(status: FlareConnectionStatus, nowMs: number): void {
    const previous = this.status;
    if (previous === null || previous.phase !== status.phase) {
      const outgoing = this.present(nowMs);
      if (outgoing.label === null) this.labelSince = null;
      else this.labelSince ??= this.spanSince + FLARE_CONNECTION_LABEL_DELAY_MS;
      const span = spanOf(status.phase);
      if (span !== spanOf(previous?.phase)) {
        this.spanSince = nowMs;
        this.labelCarried = span !== null && outgoing.label !== null;
      }
      // Only an outage's own strip carries on; a danger strip never outlives its actionRequired.
      const fromOutage = previous !== null && OUTAGE.has(previous.phase);
      this.carriedStrip = outgoing.visible && fromOutage
        ? { text: outgoing.text, tone: outgoing.tone, action: outgoing.action }
        : null;
      const hold = status.phase === "online" && outgoing.label !== null;
      this.heldLabel = hold ? outgoing.label : null;
      this.holdUntil = hold ? this.labelSince! + FLARE_CONNECTION_LABEL_MIN_SHOWN_MS : null;
    }
    this.status = { ...status };
  }

  /** What the notice shows at `nowMs`. */
  present(nowMs: number): FlareConnectionNoticeModel {
    const status = this.status;
    const badge = status?.developmentMode === true;
    const strip = status ? this.strip(status, nowMs) : null;
    return {
      label: status ? this.label(status, nowMs) : null,
      visible: strip !== null,
      text: strip?.text ?? null,
      tone: strip?.tone ?? null,
      action: strip?.action ?? null,
      badge,
    };
  }

  /** The next moment the presentation can change without a new status; null when it cannot. */
  nextChangeAt(nowMs: number): number | null {
    const status = this.status;
    if (!status) return null;
    const candidates: number[] = [];
    const span = spanOf(status.phase);
    const labelAt = this.spanSince + FLARE_CONNECTION_LABEL_DELAY_MS;
    if (span !== null && !this.labelCarried && nowMs < labelAt) candidates.push(labelAt);
    const offlineAt = this.spanSince + FLARE_CONNECTION_OFFLINE_STRIP_DELAY_MS;
    if (status.phase === "waitingForNetwork" && nowMs < offlineAt) candidates.push(offlineAt);
    if (this.holdUntil !== null && nowMs < this.holdUntil) candidates.push(this.holdUntil);
    return candidates.length ? Math.min(...candidates) : null;
  }

  private label(status: FlareConnectionStatus, nowMs: number): FlareConnectionLabelText | null {
    if (spanOf(status.phase) !== null) {
      return this.labelCarried || nowMs - this.spanSince >= FLARE_CONNECTION_LABEL_DELAY_MS ? labelOf(status.phase) : null;
    }
    return this.holdUntil !== null && nowMs < this.holdUntil ? this.heldLabel : null;
  }

  private strip(status: FlareConnectionStatus, nowMs: number): Strip | null {
    switch (status.phase) {
      case "waitingForNetwork":
        if (nowMs - this.spanSince >= FLARE_CONNECTION_OFFLINE_STRIP_DELAY_MS) {
          return { text: "waitingForNetwork", tone: "neutral", action: null };
        }
        break;
      case "reconnecting":
        if ((status.attempt ?? 0) >= FLARE_CONNECTION_UNSTABLE_STRIP_ATTEMPT) {
          return { text: "reconnecting", tone: "neutral", action: "retry" };
        }
        break;
      case "serviceUnavailable":
        return { text: "serviceUnavailable", tone: "neutral", action: "diagnose" };
      case "actionRequired": {
        const reason = flareConnectionActionReason(status.reason);
        return { text: reason, tone: "danger", action: ACTION_BY_REASON[reason] };
      }
      default:
        break;
    }
    return OUTAGE.has(status.phase) ? this.carriedStrip : null;
  }
}
