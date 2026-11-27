// @vitest-environment happy-dom
import { enableAutoUnmount, mount } from "@vue/test-utils";
import { nextTick } from "vue";
import { afterEach, expect, it } from "vitest";
import FlareDatePicker from "./FlareDatePicker.vue";

enableAutoUnmount(afterEach);
afterEach(() => {
  document.body.innerHTML = "";
});

const day = (n: number) => [...document.querySelectorAll<HTMLElement>(".flare-cal__day")].find((cell) => cell.textContent?.trim() === String(n))!;

it("picks a range as two days, turning it round when the end is earlier", async () => {
  const wrapper = mount(FlareDatePicker, { props: { modelValue: ["2026-12-10", "2026-12-12"], range: true }, attachTo: document.body });
  await wrapper.get(".flare-dp__trigger").trigger("click");
  await nextTick();
  day(8).click();
  await nextTick();
  expect(wrapper.emitted("update:modelValue")).toBeUndefined();
  day(3).click();
  await nextTick();
  expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([["2026-12-03", "2026-12-08"]]);
});

it("writes timestamps and refuses a day the host disables", async () => {
  const blocked = new Date("2026-12-05T00:00:00").getTime();
  const wrapper = mount(FlareDatePicker, {
    props: { modelValue: new Date("2026-12-01T00:00:00").getTime(), valueType: "timestamp", isDateDisabled: (ms: number) => ms === blocked },
    attachTo: document.body,
  });
  await wrapper.get(".flare-dp__trigger").trigger("click");
  await nextTick();
  expect(day(5).hasAttribute("disabled")).toBe(true);
  day(6).click();
  await nextTick();
  expect(wrapper.emitted("update:modelValue")?.[0]).toEqual([new Date("2026-12-06T00:00:00").getTime()]);
});

it("asks for the time after the day in datetime mode", async () => {
  const wrapper = mount(FlareDatePicker, { props: { modelValue: "2026-12-01 08:00", mode: "datetime" }, attachTo: document.body });
  await wrapper.get(".flare-dp__trigger").trigger("click");
  await nextTick();
  day(2).click();
  await nextTick();
  expect(document.querySelector(".flare-tp__cols")).not.toBeNull();
  document.querySelector<HTMLElement>(".flare-tp__btn.is-primary")!.click();
  await nextTick();
  expect(wrapper.emitted("update:modelValue")?.[0]).toEqual(["2026-12-02 08:00"]);
});

it("clears a single value and a range to null and names the clear key", async () => {
  const single = mount(FlareDatePicker, { props: { modelValue: "2026-12-01", clearable: true } });
  const key = single.get("button.flare-dp__clear");
  expect(key.attributes("aria-label")).toBe("清除");
  await key.trigger("click");
  expect(single.emitted("update:modelValue")?.[0]).toEqual([null]);
  expect(single.emitted("clear")).toHaveLength(1);
  const span = mount(FlareDatePicker, { props: { modelValue: ["2026-12-01", "2026-12-04"], range: true, clearable: true } });
  await span.get("button.flare-dp__clear").trigger("click");
  expect(span.emitted("update:modelValue")?.[0]).toEqual([null]);
});

it("draws no clear key while empty, disabled or not clearable", () => {
  expect(mount(FlareDatePicker, { props: { modelValue: "", clearable: true } }).find(".flare-dp__clear").exists()).toBe(false);
  expect(mount(FlareDatePicker, { props: { modelValue: "2026-12-01", clearable: true, disabled: true } }).find(".flare-dp__clear").exists()).toBe(false);
  expect(mount(FlareDatePicker, { props: { modelValue: "2026-12-01" } }).find(".flare-dp__clear").exists()).toBe(false);
});
