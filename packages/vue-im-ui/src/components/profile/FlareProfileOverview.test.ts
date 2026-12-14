// @vitest-environment happy-dom
import { describe, expect, it } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareProfileOverview from "./FlareProfileOverview.vue";

function overview(user: Record<string, string>, events: string[]) {
  return mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(FlareProfileOverview, { user: { id: "u", name: "林夏", ...user }, onEdit: () => events.push("edit") });
  } }));
}

describe("FlareProfileOverview", () => {
  it("shows the account, the 签名 row and one editor intent for the key and the row", async () => {
    const events: string[] = [];
    const host = overview({ flareId: "linxia", signature: "今天也要去看更大的世界。" }, events);
    expect(host.get(".flare-profile-overview__id").text()).toBe("Flare ID · linxia");
    expect(host.getComponent({ name: "FlareAvatar" }).props("size")).toBe(112);
    const row = host.get(".flare-settings__row");
    expect(row.text()).toContain("签名");
    expect(row.text()).toContain("今天也要去看更大的世界。");
    await host.get(".flare-profile-overview__edit").trigger("click");
    await row.trigger("click");
    expect(events).toEqual(["edit", "edit"]);
    host.unmount();
  });

  it("says 未设置 without a signature and leaves the account line out without an id", () => {
    const host = overview({}, []);
    expect(host.find(".flare-profile-overview__id").exists()).toBe(false);
    expect(host.get(".flare-settings__detail").text()).toBe("未设置");
    host.unmount();
  });
});
