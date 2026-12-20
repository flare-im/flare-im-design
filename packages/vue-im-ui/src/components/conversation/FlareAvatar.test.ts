// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { useFlareMediaProvider } from "../../composables/useMediaResolver";
import FlareAvatar from "./FlareAvatar.vue";

let wrapper: ReturnType<typeof mount>;
afterEach(() => { wrapper?.unmount(); });

describe("FlareAvatar", () => {
  it("falls back to initials on image failure and tries the next URL", async () => {
    wrapper = mount(FlareAvatar, { props: { displayName: "林夏", avatarUrl: "blob:offline-avatar" } });
    await wrapper.get("img").trigger("error");
    expect(wrapper.find("img").exists()).toBe(false);
    expect(wrapper.get(".im-avatar__fallback").text()).toBe("林");
    await wrapper.setProps({ avatarUrl: "blob:next-avatar" });
    expect(wrapper.get("img").attributes("src")).toBe("blob:next-avatar");
  });

  it("shows the bare tint while a fileId resolves, and initials only when nothing resolves", async () => {
    let resolve!: (url: string) => void;
    const pending = new Promise<string>((done) => { resolve = done; });
    const Host = defineComponent({
      setup() {
        useFlareMediaProvider(() => pending);
        return () => h(FlareAvatar, { displayName: "林夏", avatarUrl: "file-1" });
      },
    });
    wrapper = mount(Host);
    expect(wrapper.find("img").exists()).toBe(false);
    expect(wrapper.get(".im-avatar__fallback").text()).toBe("");
    resolve("https://cdn.test/a.png");
    await flushPromises();
    expect(wrapper.find("img").exists()).toBe(true);
    wrapper.unmount();

    wrapper = mount(FlareAvatar, { props: { displayName: "林夏", avatarUrl: "file-1" } });
    await flushPromises();
    expect(wrapper.get(".im-avatar__fallback").text()).toBe("林");
  });

  it("renders the presence dot from `presence` with a text label (not colour alone)", () => {
    wrapper = mount(FlareAvatar, { props: { userId: "u1", presence: "away" } });
    const dot = wrapper.find(".im-avatar__status");
    expect(dot.exists()).toBe(true);
    expect(dot.classes()).toContain("im-avatar__status--away");
    expect(dot.attributes("data-presence")).toBe("away");
    expect(dot.attributes("aria-label")).toBe("离开");
  });

  it("draws a group as a rounded square with no badge and no presence dot", async () => {
    wrapper = mount(FlareAvatar, { props: { userId: "g1", displayName: "产品设计组", group: true, presence: "online" } });
    expect(wrapper.classes()).toContain("im-avatar--group");
    expect(wrapper.find(".im-avatar__status").exists()).toBe(false);
    expect(wrapper.find(".flare-icon").exists()).toBe(false);
    await wrapper.setProps({ group: false });
    expect(wrapper.classes()).not.toContain("im-avatar--group");
    expect(wrapper.find(".im-avatar__status").exists()).toBe(true);
  });

  it("hides the dot when no presence is given", () => {
    wrapper = mount(FlareAvatar, { props: { userId: "u1" } });
    expect(wrapper.find(".im-avatar__status").exists()).toBe(false);
  });

  it("only shows the person without a click listener", () => {
    wrapper = mount(FlareAvatar, { props: { userId: "u1", displayName: "Ann", ariaLabel: "Open Ann" } });
    expect(wrapper.element.tagName).toBe("SPAN");
    expect(wrapper.attributes("aria-label")).toBeUndefined();
    expect(wrapper.classes()).not.toContain("im-avatar--interactive");
  });

  // Flutter's onTap: with a listener the avatar is a named button, so hosts stop wrapping it in one.
  it("is a named button that reports activation when the host takes the click", async () => {
    const clicks: MouseEvent[] = [];
    wrapper = mount(FlareAvatar, { props: { userId: "u1", displayName: "Ann", presence: "online", onClick: (event: MouseEvent) => clicks.push(event) } });
    expect(wrapper.element.tagName).toBe("BUTTON");
    expect(wrapper.attributes("type")).toBe("button");
    expect(wrapper.attributes("aria-label")).toBe("Ann, 在线");
    await wrapper.trigger("click");
    expect(clicks).toHaveLength(1);
    wrapper.unmount();
    wrapper = mount(FlareAvatar, { props: { userId: "u1", displayName: "Ann", ariaLabel: "打开个人中心", onClick: () => {} } });
    expect(wrapper.attributes("aria-label")).toBe("打开个人中心");
  });

  it("accepts the FlareIdentity aliases id / name", () => {
    wrapper = mount(FlareAvatar, { props: { id: "u9", name: "Zed" } });
    expect(wrapper.find(".im-avatar__fallback").text()).toBe("Z");
    wrapper.unmount();
    wrapper = mount(FlareAvatar, { props: { id: "u9", name: "Zed", userId: "u1", displayName: "Ann" } });
    expect(wrapper.find(".im-avatar__fallback").text()).toBe("A");
  });

  it("retries a failed avatar when retryGeneration advances without remounting a loaded one", async () => {
    wrapper = mount(FlareAvatar, {
      props: { userId: "u1", displayName: "Ann", avatarUrl: "https://cdn.example/ann.png", retryGeneration: 0 },
    });
    const firstImg = wrapper.get("img").element;
    await wrapper.get("img").trigger("error");
    expect(wrapper.find("img").exists()).toBe(false);
    expect(wrapper.get(".im-avatar__fallback").text()).toBe("A");

    await wrapper.setProps({ retryGeneration: 1 });
    const retriedImg = wrapper.get("img").element;
    expect(retriedImg).not.toBe(firstImg);
    expect(wrapper.get("img").attributes("src")).toBe("https://cdn.example/ann.png");

    // Once loaded (not failed), further generation bumps keep the same element.
    await wrapper.setProps({ retryGeneration: 2 });
    expect(wrapper.get("img").element).toBe(retriedImg);
  });

  it("prefers localPath over avatarUrl, falls back seamlessly on error, and updates when localPath changes", async () => {
    wrapper = mount(FlareAvatar, {
      props: {
        userId: "u1",
        displayName: "Ann",
        avatarUrl: "https://cdn.example/ann.png",
        localPath: "asset://localhost/cache/ann-v1.png",
      },
    });
    const imgEl = wrapper.get("img").element;
    expect(wrapper.get("img").attributes("src")).toBe("asset://localhost/cache/ann-v1.png");

    // Local load fails -> falls back to avatarUrl without flashing initials or unmounting <img>.
    await wrapper.get("img").trigger("error");
    expect(wrapper.find(".im-avatar__fallback").exists()).toBe(false);
    expect(wrapper.get("img").element).toBe(imgEl);
    expect(wrapper.get("img").attributes("src")).toBe("https://cdn.example/ann.png");

    // Updating localPath to a new cached file switches immediately back to local.
    await wrapper.setProps({ localPath: "asset://localhost/cache/ann-v2.png" });
    expect(wrapper.get("img").attributes("src")).toBe("asset://localhost/cache/ann-v2.png");
  });

  it("translates bare filesystem localPath via host media provider and ignores bare paths in plain browsers", async () => {
    // Plain browser (no provider): never places raw filesystem path on <img src>.
    wrapper = mount(FlareAvatar, {
      props: {
        userId: "u1",
        displayName: "Ann",
        avatarUrl: "https://cdn.example/ann.png",
        localPath: "/home/u/.cache/ann.png",
      },
    });
    expect(wrapper.get("img").attributes("src")).toBe("https://cdn.example/ann.png");
    wrapper.unmount();

    // Tauri-like host media provider translating localPath -> asset://localhost/...
    const Host = defineComponent({
      setup() {
        useFlareMediaProvider((req) => (req.localPath ? `asset://localhost${req.localPath}` : ""));
        return () => h(FlareAvatar, {
          userId: "u1",
          displayName: "Ann",
          avatarUrl: "https://cdn.example/ann.png",
          localPath: "/home/u/.cache/ann.png",
        });
      },
    });
    wrapper = mount(Host);
    await flushPromises();
    expect(wrapper.get("img").attributes("src")).toBe("asset://localhost/home/u/.cache/ann.png");

    // Local asset fails -> falls back cleanly to remote avatarUrl.
    await wrapper.get("img").trigger("error");
    expect(wrapper.get("img").attributes("src")).toBe("https://cdn.example/ann.png");
  });
});
