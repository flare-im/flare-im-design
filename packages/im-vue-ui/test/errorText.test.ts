import { describe, expect, it } from "vitest";
import { createFlareErrorText } from "../src/composables/errorText";
const text = createFlareErrorText(key => `translated:${key}`);
describe("shared SDK error copy", () => {
  it("prefers typed payment PIN reasons without exposing server details", () => {
    for (const [reason, key] of [["INVALID", "Invalid"], ["LOCKED", "Locked"], ["REQUIRED", "Required"]]) {
      expect(text.pluginErrorText({reason:"sdk.plugin.rejected", machineReason:`PAYMENT_PASSWORD_${reason}`, message:"sensitive server details"}))
        .toBe(`translated:app.errors.paymentPassword${key}`);
    }
    expect(text.pluginErrorText({reason:"sdk.plugin.rejected", machineReason:"SOME_OTHER_REFUSAL"})).toBe("translated:app.errors.plugin.rejected");
  });
  it("reads structured reasons even when Error.message has no SDK key", () => {
    const error = Object.assign(new Error("operation failed"), { reason: "sdk.plugin.permission_denied" });
    expect(text.pluginErrorText(error)).toBe("translated:app.errors.plugin.permissionDenied");
    expect(text.pluginErrorText("sdk.plugin.rate_limited")).toBe("translated:app.errors.plugin.rateLimited");
    expect(text.pluginErrorText("sdk.plugin.feature_disabled")).toBe("translated:app.errors.plugin.featureDisabled");
    expect(text.pluginErrorText(new Error("network"))).toBeUndefined();
  });
  it("keeps the cause of a refused member operation", () => {
    const cause = { message: "operation failed", machineReason: "MESSAGE_OPERATION_NOT_MEMBER" };
    expect(text.messageOperationError(cause)).toMatchObject({ message: "translated:app.errors.messageOperationNotMember", cause });
    const unknown = Error("offline"); expect(text.messageOperationError(unknown)).toBe(unknown);
  });
});
