// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import { useFlareComposerAttachments } from "./useFlareComposerAttachments";

it("releases removed previews and ignores a send failure from a previous selection", async () => {
  const create = vi.spyOn(URL, "createObjectURL").mockReturnValueOnce("blob:first")
    .mockReturnValueOnce("blob:second").mockReturnValueOnce("blob:video");
  const revoke = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  let resolveSend!: (accepted: boolean) => void;
  const send = vi.fn(() => new Promise<boolean>(resolve => { resolveSend = resolve; }));
  let attachments!: ReturnType<typeof useFlareComposerAttachments>;
  const Probe = defineComponent({ setup() {
    attachments = useFlareComposerAttachments({ maxImages: 2, send });
    return () => null;
  } });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(Probe);
  } }));

  try {
    const pictures = ["a", "b", "c"].map(name => new File([], `${name}.png`, { type: "image/png" }));
    attachments.select(pictures);
    expect(attachments.previewProps.value).toMatchObject({ kind: "imageGroup", notice: expect.any(String) });
    expect(attachments.previewProps.value.items.map(item => item.name)).toEqual(["a.png", "b.png"]);
    attachments.previewEvents.remove(attachments.previewProps.value.items[0].id);
    expect(revoke).toHaveBeenCalledWith("blob:first");

    const inFlight = attachments.previewEvents.submit("old caption");
    expect(send).toHaveBeenCalledWith({ files: [pictures[1]], kind: "image", description: "old caption" });
    attachments.select([new File([], "clip.mp4", { type: "video/mp4" })]);
    resolveSend(false);
    await inFlight;

    expect(revoke).toHaveBeenCalledWith("blob:second");
    expect(attachments.previewProps.value).toMatchObject({ show: true, kind: "video", error: "", initialDescription: "" });

    attachments.select([new File([], "notes.txt"), new File([], "more.txt")]);
    expect(attachments.previewProps.value.items.map(item => item.name)).toEqual(["notes.txt"]);
    expect(attachments.previewProps.value.notice).toContain("第一个附件");
  } finally {
    wrapper.unmount();
    create.mockRestore();
    revoke.mockRestore();
  }
});

it("sends 原图 for a picture or an album, never for video or read-once", async () => {
  const create = vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:x");
  const revoke = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  const send = vi.fn(async () => true);
  let attachments!: ReturnType<typeof useFlareComposerAttachments>;
  const Probe = defineComponent({ setup() {
    attachments = useFlareComposerAttachments({ maxImages: 9, allowReadOnce: true, allowOriginal: true, send });
    return () => null;
  } });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(Probe);
  } }));
  const picture = (name: string) => new File([], `${name}.png`, { type: "image/png" });
  try {
    attachments.select([picture("a"), picture("b")]);
    expect(attachments.previewProps.value.allowOriginal).toBe(true);
    await attachments.previewEvents.submit("album", false, true);
    expect(send).toHaveBeenLastCalledWith({ files: [expect.any(File), expect.any(File)], kind: "imageGroup", description: "album", original: true });

    attachments.select([picture("a"), picture("b")]);
    await attachments.previewEvents.submit("");
    expect(send).toHaveBeenLastCalledWith({ files: [expect.any(File), expect.any(File)], kind: "imageGroup", description: "" });

    attachments.select([new File([], "clip.mp4", { type: "video/mp4" })]);
    expect(attachments.previewProps.value.allowOriginal).toBe(false);
    await attachments.previewEvents.submit("", false, true);
    expect(send).toHaveBeenLastCalledWith(expect.not.objectContaining({ original: true }));

    attachments.select([picture("c")]);
    expect(attachments.previewProps.value.allowOriginal).toBe(true);
    await attachments.previewEvents.submit("", false, true);
    expect(send).toHaveBeenLastCalledWith(expect.objectContaining({ kind: "image", original: true }));

    attachments.select([picture("d")]);
    await attachments.previewEvents.submit("", true, true);
    expect(send).toHaveBeenLastCalledWith({ files: [expect.any(File)], kind: "image", description: "", readOnce: true });
  } finally {
    wrapper.unmount();
    create.mockRestore();
    revoke.mockRestore();
  }
});

it("preserves original, caption and readOnce on failed retry with the same selectionKey and ignores cancel/remove while sending", async () => {
  const create = vi.spyOn(URL, "createObjectURL").mockReturnValue("blob:retry");
  const revoke = vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});
  let resolveSend!: (accepted: boolean) => void;
  const send = vi.fn(() => new Promise<boolean>(resolve => { resolveSend = resolve; }));
  let allowReadOnce = true;
  let attachments!: ReturnType<typeof useFlareComposerAttachments>;
  const Probe = defineComponent({ setup() {
    attachments = useFlareComposerAttachments({
      maxImages: 9,
      get allowReadOnce() { return allowReadOnce; },
      allowOriginal: true,
      send,
    });
    return () => null;
  } });
  const wrapper = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(Probe);
  } }));
  const picture = new File([], "orig.png", { type: "image/png" });
  try {
    attachments.select([picture]);
    const keyBefore = attachments.previewProps.value.key;
    const id = attachments.previewProps.value.items[0].id;
    const first = attachments.previewEvents.submit("keep me", false, true);
    // Racing cancel / remove / duplicate submit during an in-flight send must be ignored.
    attachments.previewEvents.cancel();
    attachments.previewEvents.remove(id);
    await attachments.previewEvents.submit("duplicate", false, false);
    expect(send).toHaveBeenCalledTimes(1);
    expect(revoke).not.toHaveBeenCalled();

    resolveSend(false);
    await first;
    expect(attachments.previewProps.value).toMatchObject({
      key: keyBefore,
      show: true,
      initialDescription: "keep me",
      initialOriginal: true,
      initialReadOnce: false,
      error: expect.stringContaining("重试"),
    });

    // Retry succeeds with original and caption intact, then next selection starts clean.
    const retry = attachments.previewEvents.submit("keep me", false, true);
    resolveSend(true);
    await retry;
    expect(send).toHaveBeenCalledTimes(2);
    expect(send).toHaveBeenLastCalledWith({ files: [picture], kind: "image", description: "keep me", original: true });

    attachments.select([picture]);
    expect(attachments.previewProps.value).toMatchObject({
      initialDescription: "",
      initialOriginal: false,
      initialReadOnce: false,
    });

    // Read-once rejection while permission drops never downgrades to normal send.
    allowReadOnce = false;
    await attachments.previewEvents.submit("", true, false);
    expect(send).toHaveBeenCalledTimes(2);
    expect(attachments.previewProps.value.initialReadOnce).toBe(true);
  } finally {
    wrapper.unmount();
    create.mockRestore();
    revoke.mockRestore();
  }
});
