/** IM app copy keys for SDK errors. The host supplies its translator. */
const PLUGIN_KEYS: Readonly<Record<string, string>> = {
  disabled: "app.errors.plugin.disabled",
  projection_lapsed: "app.errors.plugin.projectionLapsed",
  feature_disabled: "app.errors.plugin.featureDisabled",
  not_installed: "app.errors.plugin.notInstalled",
  permission_denied: "app.errors.plugin.permissionDenied",
  unsupported_platform: "app.errors.plugin.unsupportedPlatform",
  card_unbound: "app.errors.plugin.cardUnbound",
  card_platform_only: "app.errors.plugin.cardPlatformOnly",
  card_not_posted: "app.errors.plugin.cardNotPosted",
  message_recalled: "app.errors.plugin.messageRecalled",
  rejected: "app.errors.plugin.rejected",
  rate_limited: "app.errors.plugin.rateLimited",
  outcome_unknown: "app.errors.plugin.outcomeUnknown",
  catalog_unreachable: "app.errors.plugin.catalogUnreachable",
  ui_action_unavailable: "app.errors.plugin.actionUnavailable",
  invalid_ui_request: "app.errors.plugin.invalidRequest",
};
const PAYMENT_KEYS: Readonly<Record<string, string>> = {
  PAYMENT_PASSWORD_INVALID: "app.errors.paymentPasswordInvalid",
  PAYMENT_PASSWORD_LOCKED: "app.errors.paymentPasswordLocked",
  PAYMENT_PASSWORD_REQUIRED: "app.errors.paymentPasswordRequired",
};

function errorTexts(error: unknown): string[] {
  if (typeof error === "string") return [error];
  if (!error || typeof error !== "object") return [];
  const record = error as { reason?: unknown; message?: unknown; machineReason?: unknown };
  return [record.reason, record.machineReason, record.message].filter((text): text is string => typeof text === "string" && text !== "");
}

export function createFlareErrorText(translate: (key: string) => string) {
  function pluginErrorText(error: unknown): string | undefined {
    // Prefer the typed business refusal to its generic sdk.plugin.rejected envelope.
    const machineReason = error && typeof error === "object" ? (error as {machineReason?: unknown}).machineReason : undefined;
    if (typeof machineReason === "string" && PAYMENT_KEYS[machineReason]) return translate(PAYMENT_KEYS[machineReason]);
    for (const text of errorTexts(error)) {
      const key = /\bsdk\.plugin\.([a-z_]+)\b/.exec(text)?.[1];
      const copy = key ? PLUGIN_KEYS[key] : undefined;
      if (copy) return translate(copy);
    }
    return undefined;
  }
  function messageOperationErrorText(error: unknown): string | undefined {
    return errorTexts(error).some((text) => /\bMESSAGE_OPERATION_NOT_MEMBER\b/.test(text))
      ? translate("app.errors.messageOperationNotMember") : undefined;
  }
  function messageOperationError(error: unknown): unknown {
    const text = messageOperationErrorText(error);
    return text ? new Error(text, { cause: error }) : error;
  }
  return { pluginErrorText, messageOperationErrorText, messageOperationError };
}
