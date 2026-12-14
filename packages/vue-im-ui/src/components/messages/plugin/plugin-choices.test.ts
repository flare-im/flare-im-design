// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { FlarePluginPageViewModel } from "../../../shared/contracts/plugin-ui";
import { useFlareI18nProvider } from "../../../shared/i18n/useFlareI18n";
import FlarePluginPage from "../FlarePluginPage.vue";

enableAutoUnmount(afterEach);
const page = { pluginId: "x.poll", page: "x.poll.mine" };
const poll = (fixed: boolean, id = "p1"): FlarePluginPageViewModel => ({
  available: true, title: "Lunch", fields: [], actions: [], data: { pollId: id },
  blocks: [{
    kind: "choices", multiple: false, voted: true, closed: false, showResults: false, inputName: "selection",
    action: fixed ? { id: "voteBlindOnce", label: "Vote", confirm: "This vote is final" } : { id: "voteBlind", label: "Vote" },
    options: [{ index: 0, label: "Rice", selected: true }, { index: 1, label: "Noodles", selected: false }],
  }],
});

function mountPoll(fixed = false) {
  const onAction = vi.fn();
  const state = reactive({ view: poll(fixed), viewerId: "alice", offline: false, busyActionId: undefined as string | undefined });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlarePluginPage, { ...state, page, onAction });
  } }));
  return {
    wrapper, state, onAction,
    change: () => wrapper.get('[data-option-index="1"]').trigger("click"),
    cancel: () => wrapper.get("[data-choices-cancel]"),
    submit: () => wrapper.get("[data-choices-submit]"),
    selected: () => wrapper.get("[data-option-index].is-selected").attributes("data-option-index"),
  };
}

const promptKey = (index: number) => document.querySelectorAll<HTMLButtonElement>(".flare-danger-confirm__actions button")[index]!;

describe("plugin vote confirmation", () => {
  it("keeps an offline draft cancellable, and never sends it on reconnect", async () => {
    const { wrapper, state, onAction, change, submit, cancel, selected } = mountPoll();
    await change();
    state.offline = true;
    await nextTick();
    expect(selected()).toBe("1");
    expect(submit().attributes("disabled")).toBeDefined();
    expect(cancel().attributes("disabled")).toBeUndefined();
    await submit().trigger("click");
    await cancel().trigger("click");
    expect(selected()).toBe("0");
    state.offline = false;
    await nextTick();
    expect(wrapper.find("[data-choices-submit]").exists()).toBe(false);
    expect(onAction).not.toHaveBeenCalled();
  });

  it("spins only during the submitted action and prevents duplicate or cancelled writes", async () => {
    const { state, onAction, change, submit, cancel } = mountPoll();
    await change();
    await submit().trigger("click");
    state.busyActionId = "voteBlind";
    await nextTick();
    expect(submit().attributes("aria-busy")).toBe("true");
    expect(cancel().attributes("disabled")).toBeDefined();
    await submit().trigger("click");
    expect(onAction).toHaveBeenCalledExactlyOnceWith("voteBlind", { page, data: { pollId: "p1" }, selection: [1] });
  });

  it("still requires the plugin's final reminder and supports backing out of it", async () => {
    const { change, submit, cancel, onAction } = mountPoll(true);
    await change();
    expect(submit().text()).toBe("Confirm");
    expect(cancel().text()).toBe("Cancel");
    await submit().trigger("click");
    expect(document.body.textContent).toContain("This vote is final");
    promptKey(0).click();
    await flushPromises();
    expect(onAction).not.toHaveBeenCalled();
    await submit().trigger("click");
    expect(promptKey(1).textContent).toContain("Vote");
    promptKey(1).click();
    await flushPromises();
    expect(onAction).toHaveBeenCalledExactlyOnceWith("voteBlindOnce", { page, data: { pollId: "p1" }, selection: [1] });
  });

  it.each(["poll", "viewer"] as const)("invalidates an open confirmation on %s change", async changeTo => {
    const { change, submit, state, wrapper, selected, onAction } = mountPoll(true);
    await change();
    await submit().trigger("click");
    const stale = promptKey(1);
    if (changeTo === "poll") state.view = poll(true, "p2");
    else state.viewerId = "bob";
    await nextTick();
    stale.click();
    await flushPromises();
    expect(onAction).not.toHaveBeenCalled();
    expect(wrapper.find("[data-choices-submit]").exists()).toBe(false);
    expect(selected()).toBe("0");
  });

  it("pauses the final reminder on disconnect while leaving Cancel available", async () => {
    const { change, submit, state, onAction } = mountPoll(true);
    await change();
    await submit().trigger("click");
    state.offline = true;
    await nextTick();
    expect(promptKey(1).disabled).toBe(true);
    expect(promptKey(0).disabled).toBe(false);
    expect(document.querySelector(".flare-danger-confirm [role=alert]")?.textContent).toBeTruthy();
    promptKey(1).click();
    promptKey(0).click();
    state.offline = false;
    await flushPromises();
    expect(onAction).not.toHaveBeenCalled();
    expect(submit().attributes("disabled")).toBeUndefined();
  });
});
