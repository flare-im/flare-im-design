import { describe, expect, it } from "vitest";
import { mergeMessageMenuConfig, unhandledMessageMenuActions } from "./messageMenu";

describe("unhandledMessageMenuActions", () => {
  it("switches off every action whose intent has no listener", () => {
    const masked = unhandledMessageMenuActions(action => action === "reply" || action === "delete");
    expect(masked.reply).toBeUndefined();
    expect(masked.deleteSelf).toBeUndefined();
    expect(masked).toMatchObject({ react: false, forward: false, pin: false, pinSelf: false, unpin: false, preview: false, save: false, resend: false });
  });

  it("keeps copy, which the kit handles itself", () => {
    expect(unhandledMessageMenuActions(() => false).copy).toBeUndefined();
  });

  it("wins over a host config that turns an unhandled action on", () => {
    const merged = mergeMessageMenuConfig({ actions: { forward: true } }, { actions: unhandledMessageMenuActions(() => false) });
    expect(merged.actions?.forward).toBe(false);
  });
});
