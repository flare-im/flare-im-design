// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareButton from "./FlareButton.vue";

describe("FlareButton capabilities", () => {
  it("passes the native click event so a row action can stop it", async () => {
    const button = mount(FlareButton, { props: { label: "Edit" } });
    await button.trigger("click");
    const [event] = button.emitted("click")![0] as [Event];
    expect(event).toBeInstanceOf(Event);
    expect(typeof event.stopPropagation).toBe("function");
  });

  it("keeps type=button by default and takes a native submit type", async () => {
    const button = mount(FlareButton, { props: { label: "Apply" } });
    expect(button.attributes("type")).toBe("button");
    await button.setProps({ type: "submit" });
    expect(button.attributes("type")).toBe("submit");
  });

  it("draws circle and dashed as modifiers that leave the variant alone", () => {
    const button = mount(FlareButton, { props: { variant: "warning", circle: true, dashed: true, "aria-label": "Settings" } as never });
    expect(button.classes()).toEqual(expect.arrayContaining(["flare-button--warning", "is-circle", "is-dashed"]));
    expect(button.attributes("aria-label")).toBe("Settings");
  });
});
