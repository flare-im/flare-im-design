// @vitest-environment happy-dom
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { afterEach, expect, it } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlarePluginForm from "./FlarePluginForm.vue";
import FlareTimePicker from "./FlareTimePicker.vue";

enableAutoUnmount(afterEach);
afterEach(() => {
  document.body.innerHTML = "";
});

it("saves a date picked without a time as 00:00 that day, shows that time, and clears both with the date", async () => {
  const submits: Record<string, unknown>[] = [];
  const wrapper = mount(
    defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () =>
          h(FlarePluginForm as never, {
            inputs: [{ id: "startsAtMs", kind: "datetime", label: "开始时间" }],
            onSubmit: (values: Record<string, unknown>) => submits.push(values),
          });
      },
    }),
  );
  const form = () => wrapper.findComponent(FlarePluginForm).vm as unknown as { submit(): void };
  wrapper.findComponent({ name: "FlareDatePicker" }).vm.$emit("update:modelValue", "2026-12-04");
  await flushPromises();
  expect(wrapper.findComponent(FlareTimePicker).props("modelValue")).toBe("00:00");
  form().submit();
  expect(submits).toEqual([{ startsAtMs: new Date(2026, 11, 4, 0, 0).getTime() }]);

  wrapper.findComponent(FlareTimePicker).vm.$emit("update:modelValue", "09:30");
  await flushPromises();
  form().submit();
  expect(submits[1]).toEqual({ startsAtMs: new Date(2026, 11, 4, 9, 30).getTime() });

  wrapper.findComponent({ name: "FlareDatePicker" }).vm.$emit("update:modelValue", "");
  await flushPromises();
  expect(wrapper.findComponent(FlareTimePicker).props("modelValue")).toBe("");
  form().submit();
  expect(submits[2]).toEqual({});
});

it("with overlay (a plugin bundle) opens its pickers as kit sheets, never as a Naive select or popover", async () => {
  const wrapper = mount(
    defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () =>
          h(FlarePluginForm as never, {
            overlay: true,
            inputs: [
              { id: "visibility", kind: "select", label: "结果可见",
                choices: ["a", "b", "c", "d", "e"].map((value) => ({ value, label: value })) },
              { id: "startsAtMs", kind: "datetime", label: "开始时间" },
            ],
          });
      },
    }),
    { attachTo: document.body },
  );
  expect(wrapper.find(".n-base-selection").exists()).toBe(false);
  expect(wrapper.find(".flare-select__trigger").exists()).toBe(true);
  await wrapper.find(".flare-dp__trigger").trigger("click");
  await flushPromises();
  const sheets = wrapper.findAllComponents({ name: "FlareBottomSheet" });
  expect(sheets.some((sheet) => sheet.props("open") === true)).toBe(true);
  expect(document.querySelector(".v-binder-follower-content")).toBeNull();
  await wrapper.find(".flare-tp__trigger").trigger("click");
  await flushPromises();
  expect(wrapper.findComponent(FlareTimePicker).findComponent({ name: "FlareBottomSheet" }).props("open")).toBe(true);
});
