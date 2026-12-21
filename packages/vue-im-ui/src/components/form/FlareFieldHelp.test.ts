// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { nextTick } from "vue";
import FlareFieldHelp from "./FlareFieldHelp.vue";

describe("FlareFieldHelp", () => {
  it("opens on click, ignores IME composing Escape, closes on real Escape without bubbling to a parent modal, and restores focus", async () => {
    const parentEscape = vi.fn();
    const onParentKeydown = (event: KeyboardEvent) => {
      if (event.key === "Escape") parentEscape();
    };
    document.addEventListener("keydown", onParentKeydown);

    const wrapper = mount(FlareFieldHelp, {
      props: {
        label: "Help: Brand",
        text: "Detailed guidance for the brand label field.",
      },
      attachTo: document.body,
    });
    try {
      const trigger = wrapper.get("button.flare-field-help__trigger");
      expect(trigger.attributes("aria-expanded")).toBe("false");

      await trigger.trigger("click");
      await nextTick();
      expect(trigger.attributes("aria-expanded")).toBe("true");

      // IME composition Escape must not dismiss the help popover.
      const composingEsc = new KeyboardEvent("keydown", {
        key: "Escape",
        bubbles: true,
        cancelable: true,
      });
      Object.defineProperty(composingEsc, "isComposing", { value: true });
      document.body.dispatchEvent(composingEsc);
      await nextTick();
      expect(trigger.attributes("aria-expanded")).toBe("true");
      expect(composingEsc.defaultPrevented).toBe(false);

      parentEscape.mockClear();

      // Real Escape closes the popover, prevents parent modal dismissal, and restores focus.
      const focusSpy = vi.spyOn(trigger.element as HTMLElement, "focus");
      const esc = new KeyboardEvent("keydown", {
        key: "Escape",
        bubbles: true,
        cancelable: true,
      });
      document.body.dispatchEvent(esc);
      await nextTick();
      expect(trigger.attributes("aria-expanded")).toBe("false");
      expect(esc.defaultPrevented).toBe(true);
      expect(parentEscape).not.toHaveBeenCalled();
      expect(focusSpy).toHaveBeenCalled();
    } finally {
      wrapper.unmount();
      document.removeEventListener("keydown", onParentKeydown);
    }
  });

  it("detaches the window capture Escape listener when unmounted while open", async () => {
    const parentEscape = vi.fn();
    const onParentKeydown = (event: KeyboardEvent) => {
      if (event.key === "Escape") parentEscape();
    };
    document.addEventListener("keydown", onParentKeydown);

    const wrapper = mount(FlareFieldHelp, {
      props: {
        label: "Help: Quota",
        text: "Quota guidance.",
      },
      attachTo: document.body,
    });
    try {
      await wrapper.get("button.flare-field-help__trigger").trigger("click");
      await nextTick();
      expect(
        wrapper.get("button.flare-field-help__trigger").attributes("aria-expanded"),
      ).toBe("true");

      wrapper.unmount();

      // After unmount, Escape reaches the parent listener cleanly.
      const esc = new KeyboardEvent("keydown", {
        key: "Escape",
        bubbles: true,
        cancelable: true,
      });
      document.body.dispatchEvent(esc);
      expect(parentEscape).toHaveBeenCalledTimes(1);
    } finally {
      document.removeEventListener("keydown", onParentKeydown);
    }
  });
});
