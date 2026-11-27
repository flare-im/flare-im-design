// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import FlareTag from "./FlareTag.vue";

describe("FlareTag closable", () => {
  it("adds one named remove key that asks the host to drop the tag", async () => {
    const tag = mount(FlareTag, { props: { label: "beta", closable: true } });
    const key = tag.get("button.flare-tag__close");
    expect(key.attributes("aria-label")).toBe("移除beta");
    await key.trigger("click");
    expect(tag.emitted("close")).toHaveLength(1);
  });

  it("disables the remove key with the tag", async () => {
    const tag = mount(FlareTag, { props: { label: "beta", closable: true, disabled: true } });
    expect(tag.get("button.flare-tag__close").attributes("disabled")).toBeDefined();
  });
});
