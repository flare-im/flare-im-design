// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive } from "vue";
import { afterEach, expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import { setFlareServerClockOffset } from "../../../shared/server-clock";
import type { FlarePluginChoicesBlock, FlarePluginViewModel } from "../../../shared/contracts/plugin-ui";
import FlarePluginView, { type FlarePluginViewProps } from "../FlarePluginView.vue";

enableAutoUnmount(afterEach);
afterEach(() => { vi.useRealTimers(); setFlareServerClockOffset(null); document.body.innerHTML = ""; });

function card(view: Partial<FlarePluginViewModel>, props: Partial<FlarePluginViewProps> = {}) {
  const onAction = vi.fn();
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlarePluginView, { view: { available: true, title: "Card", fields: [], actions: [], ...view },
      ...props, onAction });
  } }), { attachTo: document.body });
  return { wrapper, onAction };
}
const choices = (selected: number[], multiple = false, id = "vote"): FlarePluginChoicesBlock => ({
  kind: "choices", multiple, voted: true, closed: false, showResults: false, inputName: "selection",
  action: { id, label: "Submit" },
  options: [0, 1, 2, 3, 4, 5].map(index => ({ index, label: String(index), selected: selected.includes(index), count: 22 })),
});

it("X174 reserves the preview for my choices without disclosing hidden totals", async () => {
  const { wrapper } = card({ blocks: [choices([2, 3, 4, 5], true)] }, { summarizeChoices: true });
  const indices = () => wrapper.findAll("[data-option-index]").map(option => option.attributes("data-option-index"));
  expect(indices()).toEqual(["2", "3", "4"]);
  expect(wrapper.get("[data-choices-expand]").text()).toContain("4 selected");
  expect(wrapper.find("[data-choice-votes]").exists()).toBe(false);
  await wrapper.get("[data-choices-expand]").trigger("click");
  expect(indices()).toEqual(["0", "1", "2", "3", "4", "5"]);
  expect(wrapper.findAll("[aria-checked=true]")).toHaveLength(4);
});

it("X174 keeps the original single choice index after expansion and explicit confirmation", async () => {
  const { wrapper, onAction } = card({ blocks: [choices([5])] }, { summarizeChoices: true });
  expect(wrapper.findAll("[data-option-index]").map(row => row.text())).toEqual(["0", "1", "5"]);
  await wrapper.get("[data-choices-expand]").trigger("click");
  await wrapper.get('[data-option-index="4"]').trigger("click");
  expect(onAction).not.toHaveBeenCalled();
  await wrapper.get("[data-choices-submit]").trigger("click");
  expect(onAction).toHaveBeenCalledWith("vote", { selection: [4] });
});

it("X199 uses server time and permits replies from start up to the exclusive end", async () => {
  vi.useFakeTimers(); vi.setSystemTime(10000); setFlareServerClockOffset(1000);
  const range = { kind: "time" as const, atMs: 11500, endMs: 12500, countdown: true };
  const { wrapper, onAction } = card({ blocks: [range, choices([], false, "rsvp")] });
  const status = () => wrapper.get("[data-time-countdown]").text();
  expect(status()).toContain("Starts in");
  await vi.advanceTimersByTimeAsync(500);
  expect(status()).toBe("In progress");
  await wrapper.get("[data-option-index]").trigger("click");
  expect(onAction).toHaveBeenCalledWith("rsvp", { selection: [0] });
  await vi.advanceTimersByTimeAsync(1000);
  expect(status()).toBe("Ended");
  expect(wrapper.find("button[data-option-index]").exists()).toBe(false);
});

it("X199 refuses offline and stale replies after waking past the end", async () => {
  vi.useFakeTimers(); vi.setSystemTime(10000);
  const range = { kind: "time" as const, atMs: 9500, endMs: 12500, countdown: true };
  const view = { blocks: [range, choices([], false, "rsvp")] };
  const offline = card(view, { offline: true });
  await offline.wrapper.get("[data-option-index]").trigger("click");
  expect(offline.onAction).not.toHaveBeenCalled();
  const live = card(view);
  vi.setSystemTime(12500);
  await live.wrapper.get("[data-option-index]").trigger("click");
  expect(live.onAction).not.toHaveBeenCalled();
});

it("X281 requires a changed, trimmed entry for button and Enter", async () => {
  const { wrapper, onAction } = card({
    inputs: [{ id: "text", kind: "text", required: true, label: "Text" }],
    actions: [{ id: "join", label: "Edit", form: ["text"] }],
  }, { formInitialValues: () => ({ text: "Ada" }), formChangeActions: ["join"] });
  await wrapper.get('[data-action-id="join"]').trigger("click");
  await flushPromises();
  const form = document.querySelector("form")!;
  const input = form.querySelector("input")!;
  const submit = form.querySelector<HTMLButtonElement>('[data-form-submit]')!;
  expect(input.value).toBe("Ada");
  input.value = " Ada "; input.dispatchEvent(new Event("input", { bubbles: true }));
  await nextTick();
  expect(submit.disabled).toBe(true);
  form.dispatchEvent(new Event("submit", { cancelable: true }));
  expect(onAction).not.toHaveBeenCalled();
  input.value = " Ada  2 "; input.dispatchEvent(new Event("input", { bubbles: true }));
  await nextTick();
  expect(submit.disabled).toBe(false);
  form.dispatchEvent(new Event("submit", { cancelable: true }));
  expect(onAction).toHaveBeenCalledWith("join", { formValues: { text: "Ada  2" } });
});

it("X287 holds an open entry form when the connection drops and sends it once it is back", async () => {
  const onAction = vi.fn();
  const live = reactive({ offline: false });
  const view: FlarePluginViewModel = { available: true, title: "Card", fields: [],
    inputs: [{ id: "text", kind: "text", required: true, label: "Text" }],
    actions: [{ id: "join", label: "Join", form: ["text"] }] };
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlarePluginView, { view, offline: live.offline, onAction });
  } }), { attachTo: document.body });
  await wrapper.get('[data-action-id="join"]').trigger("click");
  await flushPromises();
  const form = document.querySelector("form")!;
  const input = form.querySelector("input")!;
  input.value = "Ada"; input.dispatchEvent(new Event("input", { bubbles: true }));
  live.offline = true;
  await flushPromises();
  const submit = form.querySelector<HTMLButtonElement>("[data-form-submit]")!;
  expect(submit.disabled).toBe(true);
  expect(form.querySelector("[data-form-offline]")?.textContent).toBe("Available when you're online");
  form.dispatchEvent(new Event("submit", { cancelable: true }));
  expect(onAction).not.toHaveBeenCalled();
  live.offline = false;
  await flushPromises();
  expect(submit.disabled).toBe(false);
  form.dispatchEvent(new Event("submit", { cancelable: true }));
  expect(onAction).toHaveBeenCalledWith("join", { formValues: { text: "Ada" } });
});

it("X227 drops an open withdraw confirmation when the card changes, so a stale entry is never withdrawn", async () => {
  const onAction = vi.fn();
  const withdraw = { id: "withdraw", label: "Withdraw", style: "danger" as const, confirm: "Withdraw “Ada”?" };
  const live = reactive<{ view: FlarePluginViewModel }>({ view: { available: true, title: "Sign-up", fields: [], actions: [withdraw] } });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlarePluginView, { view: live.view, onAction });
  } }), { attachTo: document.body });
  const dialog = () => document.querySelector("[role=dialog], [role=alertdialog]");
  await wrapper.get('[data-action-id="withdraw"]').trigger("click");
  await flushPromises();
  expect(dialog()?.textContent).toContain("Withdraw “Ada”?");
  live.view = { ...live.view, actions: [{ ...withdraw, confirm: "Withdraw “Ada Lovelace”?" }] };
  await flushPromises();
  expect(dialog()?.textContent ?? "").not.toContain("Withdraw “Ada”?");
  expect(onAction).not.toHaveBeenCalled();
  await wrapper.get('[data-action-id="withdraw"]').trigger("click");
  await flushPromises();
  expect(dialog()?.textContent).toContain("Withdraw “Ada Lovelace”?");
});
