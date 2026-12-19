// @vitest-environment happy-dom
// P6-8: an album's menu saves or locates the picture it was opened on; opened without one it offers neither. A
// saved file that moved or a failed download is said on the message with the way back, never as a toast.
import { flushPromises, mount } from "@vue/test-utils";
import { h, ref } from "vue";
import { afterEach, describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import type { ImageCopySource } from "../../shared/contracts/image-copy";
import type { MessageMediaDownloadUiState } from "../../shared/contracts/media";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import MessageBubble from "./MessageBubble.vue";
import MessageMenu from "./MessageMenu.vue";

const base = {
  clientMsgId: "client-a", senderId: "ivy", senderDisplayName: "Ivy", conversationSeq: 1,
  createdAt: 1_736_922_600_000, clientCreatedAt: 1_736_922_600_000, status: "read", isRecalled: false, isRead: true,
  timelineSortTs: 1, attributes: {},
};
const album: MessageLike = {
  ...base, serverId: "album-1", timelineKey: "server:album-1", messageType: 2,
  content: { contentType: "image_group", image_group: { images: [{ imageId: "p0" }, { imageId: "p1" }, { imageId: "p2" }] } },
} as MessageLike;
const picture: MessageLike = {
  ...base, serverId: "image-1", timelineKey: "server:image-1", messageType: 2,
  content: { contentType: "image", image: { imageId: "img-1" } },
} as MessageLike;

const hosts: ReturnType<typeof mount>[] = [];
afterEach(() => { hosts.splice(0).forEach((host) => host.unmount()); vi.restoreAllMocks(); });

function mountAlbumMenu(onMediaAction: (...args: unknown[]) => void, source = ref(album), imageCopy?: ImageCopySource) {
  const host = mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "zh-CN", layoutMode: "pc" },
    slots: {
      default: () => h(MessageMenu, {
        message: source.value, currentUserId: "me", presentation: "dropdown", enableContextMenu: true, onMediaAction,
        menuConfig: { imageCopy, resolveMediaAction: (ctx: { pictureIndex?: number }) => (ctx.pictureIndex === 2 ? "locate" : "save") },
      }, { default: () => h("div", [0, 1, 2].map((index) => h("button", { class: "tile", "data-album-index": index }))) }),
    },
    attachTo: document.body,
  });
  hosts.push(host);
  return host;
}
const ids = (host: ReturnType<typeof mount>) =>
  (host.findComponent(FlareActionMenu).props("items") as { id: string }[]).map((item) => item.id);

describe("album menu (P6-8)", () => {
  it("refreshes the opened target's state and retires a remapped target", async () => {
    const onCopyImage = vi.fn();
    const canonical = ref("original");
    const state = ref<"available" | "preparing" | "unavailable">("unavailable");
    const host = mountAlbumMenu(vi.fn(), ref(album), {
      targetForBody: (_, imageIndex) => ({ messageId: canonical.value, part: "body", imageIndex }),
      state: () => state.value, onCopyImage,
    });
    await host.findAll(".tile")[1].trigger("contextmenu");
    const menu = host.findComponent(FlareActionMenu);
    expect(ids(host)).not.toContain("copyImage");
    state.value = "preparing";
    await flushPromises();
    expect(menu.props("items").find(item => item.id === "copyImage")).toMatchObject({ enabled: false });
    state.value = "available";
    await flushPromises();
    menu.vm.$emit("select", "copyImage");
    expect(onCopyImage).toHaveBeenCalledExactlyOnceWith({ messageId: "original", part: "body", imageIndex: 1 });

    await host.findAll(".tile")[1].trigger("contextmenu");
    canonical.value = "replacement";
    await flushPromises();
    expect(host.findComponent(FlareActionMenu).exists()).toBe(false);
    menu.vm.$emit("select", "copyImage");
    expect(onCopyImage).toHaveBeenCalledTimes(1);
  });

  it("dispatches only the focused or hit image and never a default album index", async () => {
    const onCopyImage = vi.fn();
    const state = ref<"available" | "preparing" | "unavailable">("available");
    const host = mountAlbumMenu(vi.fn(), ref(album), {
      targetForBody: (id, imageIndex) => ({ messageId: `canonical:${id}`, part: "body", imageIndex }),
      state: () => state.value, onCopyImage,
    });
    await host.get(".message-menu-anchor").trigger("contextmenu");
    await flushPromises();
    expect(ids(host)).not.toContain("copyImage");

    await host.findAll(".tile")[1].trigger("keydown", { key: "F10", shiftKey: true });
    await flushPromises();
    expect(ids(host)).toContain("copyImage");
    host.findComponent(FlareActionMenu).vm.$emit("select", "copyImage");
    expect(onCopyImage).toHaveBeenCalledWith({ messageId: "canonical:album-1", part: "body", imageIndex: 1 });

    state.value = "preparing";
    await host.findAll(".tile")[2].trigger("contextmenu");
    await flushPromises();
    const menu = host.findComponent(FlareActionMenu);
    expect(menu.props("items").find(item => item.id === "copyImage")).toMatchObject({ enabled: false });
    menu.vm.$emit("select", "copyImage");
    expect(onCopyImage).toHaveBeenCalledTimes(1);
    state.value = "unavailable";
    await host.findAll(".tile")[2].trigger("contextmenu");
    await flushPromises();
    expect(ids(host)).not.toContain("copyImage");
  });

  it("closes if the targeted image is replaced in the same album tile", async () => {
    const source = ref(album);
    const host = mountAlbumMenu(vi.fn(), source);
    await host.findAll(".tile")[1]!.trigger("contextmenu");
    await flushPromises();
    expect(ids(host)).toContain("save");
    source.value = { ...album, content: { contentType: "image_group", image_group: { images: [{ imageId: "p0" }, { imageId: "p2" }] } } } as MessageLike;
    await flushPromises();
    const menu = host.findComponent(FlareActionMenu);
    expect(menu.exists() && menu.props("open")).toBe(false);
  });

  it("saves only the picture a secondary click landed on", async () => {
    const onMediaAction = vi.fn();
    const host = mountAlbumMenu(onMediaAction);
    await host.findAll(".tile")[1]!.trigger("contextmenu", { clientX: 10, clientY: 10 });
    await flushPromises();
    expect(ids(host)).toContain("save");
    host.findComponent(FlareActionMenu).vm.$emit("select", "save");
    expect(onMediaAction).toHaveBeenCalledWith("album-1", "download", 1);
  });

  it("locates a saved picture, and offers neither save nor locate when opened without a picture", async () => {
    const onMediaAction = vi.fn();
    const host = mountAlbumMenu(onMediaAction);
    await host.findAll(".tile")[2]!.trigger("contextmenu", { clientX: 10, clientY: 10 });
    await flushPromises();
    expect(ids(host)).toContain("locate");
    host.findComponent(FlareActionMenu).vm.$emit("select", "locate");
    expect(onMediaAction).toHaveBeenCalledWith("album-1", "openFolder", 2);

    (host.findComponent(MessageMenu).vm as unknown as { openMenu(): void }).openMenu();
    await flushPromises();
    expect(ids(host)).not.toContain("save");
    expect(ids(host)).not.toContain("locate");
  });
});

describe("media issue on the message (P6-8)", () => {
  function bubble(state: MessageMediaDownloadUiState, message = picture) {
    const onMediaAction = vi.fn();
    const host = mount(FlareUiProvider, {
      props: { themeMode: "light", locale: "zh-CN", layoutMode: "pc" },
      slots: { default: () => h(MessageBubble, { message, self: false, currentUserId: "me", mediaDownloadState: state, onMediaAction }) },
    });
    hosts.push(host);
    return { host, onMediaAction };
  }

  it.each([
    ["moved", "文件已移走 · 重新保存"],
    ["failed", "下载失败 · 重试"],
  ] as const)("says %s in place and runs the download again", async (state, text) => {
    const { host, onMediaAction } = bubble(state);
    const issue = host.get(`button.message-media-issue--${state}`);
    expect(issue.text()).toBe(text);
    await issue.trigger("click");
    expect(onMediaAction).toHaveBeenCalledWith("image-1", "download");
  });

  it("shows nothing for a saved or untouched file", () => {
    expect(bubble("openFolder").host.find(".message-media-issue").exists()).toBe(false);
    expect(bubble("idle").host.find(".message-media-issue").exists()).toBe(false);
  });

  it("marks every album tile with its picture so a press can name it", () => {
    const { host } = bubble("idle", album);
    expect(host.findAll("[data-album-index]").map((tile) => tile.attributes("data-album-index"))).toEqual(["0", "1", "2"]);
  });
});
