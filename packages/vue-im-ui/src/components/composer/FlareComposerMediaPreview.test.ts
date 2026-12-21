// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest";
import { defineComponent, h, reactive, type Component } from "vue";
import { mount, flushPromises } from "@vue/test-utils";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import NButton from "../general/FlareButton.vue";
import FlareIconButton from "../general/FlareIconButton.vue";
import NInput from "../form/FlareTextarea.vue";
import Preview from "./FlareComposerMediaPreview.vue";
import FlareMediaUpload from "../media/FlareMediaUpload.vue";
import ImagePreviewModal from "../message-preview/ImagePreviewModal.vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";

const wrappers: ReturnType<typeof mount>[] = [];
function setup(props: Record<string, unknown> = {}) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(Preview as Component, {
        show: true, kind: "file", items: [{ id: "file-1", kind: "file", name: "review.pdf", size: 1024 }], ...props,
      });
    },
  }), { attachTo: document.body });
  wrappers.push(host);
  return host.findComponent(Preview);
}
afterEach(() => wrappers.splice(0).forEach(wrapper => wrapper.unmount()));

function switchByLabel(label: string) {
  return document.body.querySelector<HTMLButtonElement>(`button[role="switch"][aria-label="${label}"]`);
}

function captionTrigger() {
  return document.body.querySelector<HTMLButtonElement>(".media-composer-preview__caption-trigger");
}

describe("shared media composer preview", () => {
  it("C126 limits view once to a single uncaptioned photo, shows hint only when active, and never downgrades on temporary unavailability", async () => {
    const item = { id: "one", kind: "image", name: "one.png", previewUrl: "blob:one", size: 180_000 };
    const props = reactive({ allowReadOnce: true, allowOriginal: true, kind: "image", items: [item], show: true });
    const view = setup(props);
    await flushPromises();

    // Primary view denoises temp filename & persistent size for single image, and collapses empty caption.
    expect(document.body.textContent).not.toContain("one.png");
    expect(document.body.textContent).not.toContain("KB");
    expect(document.body.textContent).not.toContain("关闭后无法再次查看。");
    expect(view.findComponent(NInput).exists()).toBe(false);
    expect(captionTrigger()).not.toBeNull();

    // Expanding caption and entering text disables view once.
    captionTrigger()!.click();
    await flushPromises();
    view.getComponent(NInput).vm.$emit("update:modelValue", "caption");
    await flushPromises();
    expect(switchByLabel("仅看一次")?.disabled).toBe(true);
    expect(switchByLabel("仅看一次")?.getAttribute("aria-checked")).toBe("false");

    // Clearing caption re-enables view once; turning it on hides caption & original and shows the explanation hint.
    view.getComponent(NInput).vm.$emit("update:modelValue", "");
    await flushPromises();
    switchByLabel("仅看一次")!.click();
    await flushPromises();
    expect(view.findComponent(NInput).exists()).toBe(false);
    expect(captionTrigger()).toBeNull();
    expect(switchByLabel("原图")).toBeNull();
    expect(document.body.textContent).toContain("关闭后无法再次查看。");

    await view.findAllComponents(NButton).at(-1)!.trigger("click");
    expect(view.emitted("submit")).toEqual([["", true, false]]);

    // Reopening after failure preserves readOnce; if permission/connection drops temporarily, send is blocked (never downgraded).
    props.show = false;
    await flushPromises();
    props.allowReadOnce = false;
    props.show = true;
    await flushPromises();
    expect(switchByLabel("仅看一次")?.getAttribute("aria-checked")).toBe("true");
    expect(document.body.textContent).toContain("能力不可用");
    const sendBtn = view.findAllComponents(NButton).at(-1)!;
    expect(sendBtn.props("disabled")).toBe(true);
    sendBtn.vm.$emit("click");
    expect(view.emitted("submit")).toHaveLength(1);

    // Once permission returns, retry sends as readOnce without downgrading.
    props.allowReadOnce = true;
    await flushPromises();
    expect(sendBtn.props("disabled")).toBe(false);
    await sendBtn.trigger("click");
    expect(view.emitted("submit")).toEqual([["", true, false], ["", true, false]]);

    // Albums do not offer readOnce.
    setup({ allowReadOnce: true, kind: "imageGroup", items: [item, { ...item, id: "two" }], show: true });
    await flushPromises();
    const switches = document.body.querySelectorAll('button[role="switch"][aria-label="仅看一次"]');
    expect(switches).toHaveLength(1); // only from the first mounted single-image instance
  });

  it("offers compact 原图 for pictures, resets on fresh open, and preserves it on retry", async () => {
    const item = { id: "one", kind: "image", name: "one.png", previewUrl: "blob:one" };
    const props = reactive({
      allowOriginal: true,
      kind: "imageGroup",
      items: [item, { ...item, id: "two" }],
      show: true,
      error: "",
      initialOriginal: undefined as boolean | undefined,
    });
    const view = setup(props);
    await flushPromises();
    const toggle = () => switchByLabel("原图");
    expect(toggle()?.getAttribute("aria-checked")).toBe("false");
    toggle()!.click();
    await flushPromises();
    expect(toggle()?.getAttribute("aria-checked")).toBe("true");
    await view.findAllComponents(NButton).at(-1)!.trigger("click");
    expect(view.emitted("submit")).toEqual([["", false, true]]);

    // Retry reopen with error preserves 原图.
    props.show = false;
    await flushPromises();
    props.error = "发送失败";
    props.show = true;
    await flushPromises();
    expect(toggle()?.getAttribute("aria-checked")).toBe("true");

    // Fresh reopen without error resets 原图 to off.
    props.show = false;
    await flushPromises();
    props.error = "";
    props.show = true;
    await flushPromises();
    expect(toggle()?.getAttribute("aria-checked")).toBe("false");

    // Not offered when allowOriginal is false or for regular files.
    wrappers.splice(0).forEach(w => w.unmount());
    setup({ show: true, kind: "imageGroup", items: [item, { ...item, id: "two" }], allowOriginal: false });
    await flushPromises();
    expect(switchByLabel("原图")).toBeNull();
    setup({ show: true, kind: "file", allowOriginal: true });
    await flushPromises();
    expect(switchByLabel("原图")).toBeNull();
  });

  it("retains an editable caption and blocks Enter and send across a disconnect", async () => {
    const props = reactive({ sendBlocked: false });
    const wrapper = setup(props);
    await flushPromises();
    captionTrigger()!.click();
    await flushPromises();
    const input = wrapper.getComponent(NInput);
    input.vm.$emit("update:modelValue", "caption");
    props.sendBlocked = true;
    await flushPromises();
    expect(document.body.textContent).toContain("联网后可用");
    const send = wrapper.findAllComponents(NButton).at(-1)!;
    expect(send.props("disabled")).toBe(true);
    send.vm.$emit("click");
    input.vm.$emit("enter");
    expect(wrapper.emitted("submit")).toBeUndefined();
    props.sendBlocked = false;
    await flushPromises();
    await send.trigger("click");
    expect(wrapper.emitted("submit")).toEqual([["caption", false, false]]);
  });

  it("submits a trimmed caption without taking ownership of uploads and keeps regular file metadata visible", async () => {
    const wrapper = setup();
    await flushPromises();
    expect(document.body.textContent).toContain("review.pdf");
    expect(document.body.textContent).toContain("1.0 KB");
    captionTrigger()!.click();
    await flushPromises();
    wrapper.findComponent(NInput).vm.$emit("update:modelValue", "  review caption  ");
    await wrapper.findAllComponents(NButton).at(-1)!.trigger("click");
    expect(wrapper.emitted("submit")).toEqual([["review caption", false, false]]);
    expect(wrapper.emitted("update:show")).toBeUndefined();
    expect(document.body.textContent).toContain("发送附件");
    expect(document.body.textContent).not.toContain("composer.");
  });

  it("shows recognizable fallback when image or video preview fails", async () => {
    const imgView = setup({
      kind: "image",
      onRemove: () => {},
      items: [{ id: "bad-img", kind: "image", name: "corrupt.png", previewUrl: "blob:bad", mimeType: "image/png", size: 2048 }],
    });
    await flushPromises();
    expect(document.body.textContent).not.toContain("corrupt.png");
    const img = document.querySelector<HTMLImageElement>(".media-composer-preview img")!;
    img.dispatchEvent(new Event("error"));
    await flushPromises();
    expect(document.body.textContent).toContain("corrupt.png");
    expect(document.body.textContent).toContain("图片加载失败");
    expect(imgView.findComponent(FlareIconButton).exists()).toBe(true);

    wrappers.splice(0).forEach(w => w.unmount());
    setup({
      kind: "video",
      onRemove: () => {},
      items: [{ id: "bad-vid", kind: "video", name: "broken.mov", previewUrl: "blob:bad-video", mimeType: "video/quicktime", size: 4096 }],
    });
    await flushPromises();
    expect(document.body.textContent).not.toContain("broken.mov");
    const video = document.querySelector<HTMLVideoElement>(".media-composer-preview video")!;
    video.dispatchEvent(new Event("error"));
    await flushPromises();
    expect(document.body.textContent).toContain("broken.mov");
    expect(document.body.textContent).toContain("视频暂时无法加载");
  });

  it("closes through the same cancel callback for the surface's dismiss action", async () => {
    const wrapper = setup();
    await flushPromises();
    wrapper.findComponent(FlareBottomSheet).vm.$emit("close");
    expect(wrapper.emitted("cancel")).toEqual([[]]);
    expect(wrapper.emitted("update:show")).toEqual([[false]]);
  });

  it("blocks dismissal and duplicate submits while sending", async () => {
    const wrapper = setup({ loading: true });
    await flushPromises();
    expect(wrapper.findComponent(FlareBottomSheet).props("dismissible")).toBe(false);
    wrapper.findComponent(FlareBottomSheet).vm.$emit("close");
    wrapper.findAllComponents(NButton).at(-1)!.vm.$emit("click");
    expect(wrapper.emitted("cancel")).toBeUndefined();
    expect(wrapper.emitted("submit")).toBeUndefined();
  });

  it("disables submission for an empty selection", async () => {
    const wrapper = setup({ items: [] });
    await flushPromises();
    expect(wrapper.findAllComponents(NButton).at(-1)!.props("disabled")).toBe(true);
    wrapper.findAllComponents(NButton).at(-1)!.vm.$emit("click");
    expect(wrapper.emitted("submit")).toBeUndefined();
  });

  it("shows a single image with on-demand caption entry and optional remove action", async () => {
    const wrapper = setup({ kind: "image", onRemove: () => {}, items: [
      { id: "photo", kind: "image", name: "photo.png", previewUrl: "blob:photo" },
    ] });
    await flushPromises();
    expect(wrapper.getComponent(FlareBottomSheet).props("title")).toBe("发送图片");
    expect(wrapper.findComponent(NInput).exists()).toBe(false);
    captionTrigger()!.click();
    await flushPromises();
    const input = wrapper.getComponent(NInput).get("textarea");
    expect(input.attributes("placeholder")).toBe("添加图片说明");
    expect(input.attributes("aria-label")).toBe("说明");
    expect(input.element.labels).toHaveLength(0);
    expect(document.body.textContent).not.toContain("可选");
    await wrapper.getComponent(FlareIconButton).trigger("click");
    expect(wrapper.emitted("remove")).toEqual([["photo"]]);
  });

  it("auto-expands and restores a video caption when a failed send reopens the confirmation", async () => {
    const props = reactive({ kind: "video", show: false, initialDescription: "", error: "", onRemove: () => {}, items: [
      { id: "clip", kind: "video", name: "clip.mp4", previewUrl: "blob:clip", size: 8192 },
    ] });
    const wrapper = setup(props);
    props.initialDescription = "已填写的说明";
    props.error = "发送失败";
    props.show = true;
    await flushPromises();
    expect(wrapper.getComponent(FlareBottomSheet).props("title")).toBe("发送视频");
    expect(document.querySelector("video")?.getAttribute("src")).toBe("blob:clip");
    expect(document.body.textContent).not.toContain("clip.mp4");
    expect(document.body.textContent).toContain(props.error);
    expect(wrapper.getComponent(NInput).get("textarea").element.value).toBe(props.initialDescription);
    await wrapper.getComponent(FlareIconButton).trigger("click");
    expect(wrapper.emitted("remove")).toEqual([["clip"]]);
  });

  it("omits the caption trigger, field and value when the host disables descriptions", async () => {
    const wrapper = setup({ showDescription: false, initialDescription: "previous caption", onRemove: () => {} });
    await flushPromises();
    expect(wrapper.findComponent(NInput).exists()).toBe(false);
    expect(captionTrigger()).toBeNull();
    await wrapper.findAllComponents(NButton).at(-1)!.trigger("click");
    expect(wrapper.emitted("submit")).toEqual([["", false, false]]);
    await wrapper.getComponent(FlareIconButton).trigger("click");
    expect(wrapper.emitted("remove")).toEqual([["file-1"]]);
  });

  it("uses the shared grid and forwards optional removal without changing the host's files", async () => {
    const remove = () => {};
    const wrapper = setup({ kind: "imageGroup", onRemove: remove, items: [
      { id: "photo", kind: "image", name: "photo.png", previewUrl: "blob:host-owned" },
    ] });
    const grid = wrapper.getComponent(FlareMediaUpload);
    expect(grid.props("showPicker")).toBe(false);
    grid.vm.$emit("remove", "photo");
    expect(wrapper.emitted("remove")).toEqual([["photo"]]);
    expect(wrapper.props("items")).toHaveLength(1);
    const sending = setup({ kind: "imageGroup", loading: true, onRemove: remove, items: [
      { id: "photo", kind: "image", name: "photo.png", previewUrl: "blob:host-owned" },
    ] });
    expect(sending.getComponent(FlareMediaUpload).props("disabled")).toBe(true);
  });

  it("previews a selected image and returns to the unchanged attachment confirmation", async () => {
    const wrapper = setup({ kind: "imageGroup", items: [
      { id: "one", kind: "image", name: "one.png", previewUrl: "blob:one" },
      { id: "two", kind: "image", name: "two.png", previewUrl: "blob:two" },
    ] });
    await flushPromises();
    wrapper.getComponent(FlareMediaUpload).vm.$emit("preview", "one");
    await flushPromises();
    const viewer = wrapper.getComponent(ImagePreviewModal);
    expect(viewer.props()).toMatchObject({ imageSrc: "blob:one", galleryCount: 2 });
    viewer.vm.$emit("next"); await flushPromises();
    expect(viewer.props("imageSrc")).toBe("blob:two");
    viewer.vm.$emit("update:show", false); await flushPromises();
    expect(wrapper.findComponent(ImagePreviewModal).exists()).toBe(false);
    expect(wrapper.getComponent(FlareBottomSheet).props("open")).toBe(true);
    expect(wrapper.props("items")).toHaveLength(2);
    expect(wrapper.emitted("submit")).toBeUndefined();
  });
});
