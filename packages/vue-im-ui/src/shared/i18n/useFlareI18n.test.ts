// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { computed, defineComponent, h } from "vue";
import { mount } from "@vue/test-utils";
import { currentFlareRuntimeLocale, FLARE_DEFAULT_LOCALE, translateFlare } from "./messages";
import { readStoredLocale, useFlareI18nProvider, type FlareI18nContext } from "./useFlareI18n";

afterEach(() => localStorage.clear());

describe("readStoredLocale", () => {
  it("is the default until the reader chooses", () => {
    expect(readStoredLocale()).toBe(FLARE_DEFAULT_LOCALE);
  });

  it("updates computed runtime translations and stores the provider's locale", () => {
    let i18n: FlareI18nContext | undefined;
    const view = mount(defineComponent({
      setup() {
        i18n = useFlareI18nProvider("zh-CN");
        return () => h("div");
      },
    }));
    const caption = computed(() => [currentFlareRuntimeLocale(), translateFlare("common.cancel")]);
    expect(caption.value).toEqual(["zh-CN", "取消"]);
    i18n?.setLocale("en-US");
    expect(caption.value).toEqual(["en-US", "Cancel"]);
    expect(readStoredLocale()).toBe("en-US");
    view.unmount();
  });

  it("applies a host locale to the plugin without overwriting the app preference", () => {
    localStorage.setItem("flare-web-locale", "en-US");
    let i18n: FlareI18nContext | undefined;
    const view = mount(defineComponent({
      setup() {
        i18n = useFlareI18nProvider("zh-CN", { persist: false });
        return () => h("div");
      },
    }));
    i18n?.setLocale("ja-JP");
    expect(i18n?.locale.value).toBe("ja-JP");
    expect(i18n?.naiveDateLocale.value.name).toBe("ja-JP");
    expect(document.documentElement.lang).toBe("ja-JP");
    expect(readStoredLocale()).toBe("en-US");
    view.unmount();
  });

  it("honours a tag only the host registered, and reads blank as the default", () => {
    localStorage.setItem("flare-web-locale", " fr-FR ");
    expect(readStoredLocale()).toBe("fr-FR");
    localStorage.setItem("flare-web-locale", "   ");
    expect(readStoredLocale()).toBe(FLARE_DEFAULT_LOCALE);
  });
});
