/** The host's restore outcome (spec/restore-screen-vectors.json). */
export type FlareRestoreState = "restoring" | "ready" | "signedOut" | "retryable" | "expired";

export interface FlareRestoreScreen {
  screen: "none" | "signIn" | "restore" | "restoreFailed" | "sessionExpired";
  status: "restoreInProgress" | "restoreSlow" | "restoreFailedTitle" | "sessionExpiredTitle" | null;
  action: "retry" | "signIn" | null;
}

/**
 * The host's words for the restore pages (strings/app/common.json `restore.*`, the app name aside): one per status, the
 * expired page's sign-in and the failure page's way to sign in with another account. Retry is the kit's own word.
 */
export type FlareRestoreCopy = Record<NonNullable<FlareRestoreScreen["status"]>, string> & { signIn: string; switchAccount: string };

/** How long restoring runs before the status line says it is slow. */
export const FLARE_RESTORE_SLOW_AFTER_MS = 10_000;

/** Maps the real restore outcome to the screen. Restoring never offers retry while the attempt runs. */
export function flareResolveRestoreScreen(state: FlareRestoreState, elapsedMs: number): FlareRestoreScreen {
  switch (state) {
    case "ready":
      return { screen: "none", status: null, action: null };
    case "signedOut":
      return { screen: "signIn", status: null, action: null };
    case "restoring":
      return {
        screen: "restore",
        status: elapsedMs >= FLARE_RESTORE_SLOW_AFTER_MS ? "restoreSlow" : "restoreInProgress",
        action: null,
      };
    case "retryable":
      return { screen: "restoreFailed", status: "restoreFailedTitle", action: "retry" };
    case "expired":
      return { screen: "sessionExpired", status: "sessionExpiredTitle", action: "signIn" };
  }
}
