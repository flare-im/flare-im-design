// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { afterEach, expect, it, vi } from "vitest";
import { defineComponent, h } from "vue";
import { useFlareI18nProvider } from "@flareim/design-vue/i18n";
import FlareSealedPanel from "../src/FlareSealedPanel.vue";

enableAutoUnmount(afterEach);

it("keeps password text local, blocks clipboard actions, and clears before submitting", async () => {
  let submitted: { secret: string; after: string } | undefined;
  const submit = vi.fn((secret: string) => { submitted = { secret, after: input.value }; });
  mount(defineComponent({ setup() {
    useFlareI18nProvider("en-US");
    return () => h(FlareSealedPanel, { kind: "password", pluginName: "Example", prompt: "Confirm entry", submit });
  } }), { attachTo: document.body });
  await flushPromises();
  const input = document.querySelector<HTMLInputElement>(".flare-sealed input")!;
  const secret = " 例 Test$ ";
  input.value = secret;
  input.dispatchEvent(new Event("input", { bubbles: true }));
  expect(input.getAttribute("value")).toBeNull();
  for (const type of ["copy", "cut", "paste"]) {
    expect(input.dispatchEvent(new Event(type, { bubbles: true, cancelable: true }))).toBe(false);
  }
  input.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true }));
  input.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true }));
  expect(submitted).toEqual({ secret, after: "" });
  expect(submit).toHaveBeenCalledOnce();
});
