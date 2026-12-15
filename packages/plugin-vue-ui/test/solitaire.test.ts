import { expect, it } from "vitest";
import { solitaireEditFields, solitairePresentation } from "../src/solitaire";

const card = { pluginId: "plugin.solitaire", contributionId: "plugin.solitaire.card" };
const join = { id: "join", label: "Join", form: ["text"] };
const view = { available: true, title: "Lunch", fields: [], data: { joined: true, myEntry: "Ada" },
  actions: [join], menuActions: [join, { id: "withdraw", label: "Withdraw" }] };

it("X281 uses the server-bound detail input only when card data is absent", () => {
  const detail = { ...view, data: undefined, inputs: [{ id: "text", label: "Entry", kind: "text" as const, default: "Ada" }] };
  const shown = solitairePresentation(card, detail, "Edit");
  expect(solitaireEditFields(shown.editText).formInitialValues?.("join")).toEqual({ text: "Ada" });
  expect(solitaireEditFields(shown.editText).formInitialValues?.("withdraw")).toBeUndefined();
  expect(solitairePresentation(card, { ...detail, data: { joined: false } }, "Edit").editText).toBeUndefined();
});

it("decorates only enabled resolved registrations and confirms the current entry", () => {
  const shown = solitairePresentation(card, view, "Edit");
  expect(shown.editText).toBe("Ada");
  expect(shown.view.actions[0]).toEqual({ ...join, label: "Edit" });
  expect(shown.view.menuActions).toEqual([{ ...join, label: "Edit" }, { id: "withdraw", label: "Withdraw", confirm: "Lunch\nAda" }]);
  for (const disabled of [
    { ...view, available: false }, { ...view, data: { joined: false } },
    { ...view, actions: [{ ...join, disabledReason: "denied" }], menuActions: [] },
  ]) {
    const result = solitairePresentation(card, disabled, "Edit");
    expect(result.editText).toBeUndefined();
    expect(result.view.actions[0]?.label).toBe("Join");
  }
});
