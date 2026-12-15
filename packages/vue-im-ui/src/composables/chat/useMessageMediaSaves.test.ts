// @vitest-environment happy-dom
//
// 一条消息的下载键：没保存是下载，保存后是文件夹；文件夹指向的文件被删了，点它就回到下载，再下载又是文件夹。
// 同一个文件的几条消息共用状态；进会话时每个文件只问一次宿主「保存过没有」。
import { describe, expect, it, vi } from "vitest";
import { effectScope, nextTick, ref } from "vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { useMessageMediaSaves, type MessageMediaSaveHost } from "./useMessageMediaSaves";

function fileMessage(id: string, fileId: string): MessageLike {
  return {
    messageId: id,
    clientMsgId: id,
    timelineKey: id,
    conversationId: "c1",
    senderId: "peer",
    createdAt: 1,
    clientCreatedAt: 1,
    content: { contentType: "file", file: { fileId, fileName: "合同.pdf", fileSize: 8704 } },
  } as unknown as MessageLike;
}

const flush = async () => {
  for (let i = 0; i < 5; i += 1) await Promise.resolve();
  await nextTick();
};

function setup(host: Partial<MessageMediaSaveHost>, messages = [fileMessage("m1", "f1")]) {
  const list = ref(messages);
  const full: MessageMediaSaveHost = {
    save: vi.fn(async () => undefined),
    isSaved: vi.fn(async () => false),
    reveal: vi.fn(async () => true),
    ...host,
  };
  const scope = effectScope();
  const saves = scope.run(() => useMessageMediaSaves({ messages: () => list.value, host: full }))!;
  return { saves, host: full, list, scope };
}

describe("useMessageMediaSaves", () => {
  it("waits for cancellation and save settlement, then permits saving again", async () => {
    let reject!: (error: Error) => void;
    let resolve!: (accepted: boolean) => void;
    const save = vi.fn(async () => ({ fileName: "saved.pdf" })).mockImplementationOnce(() => new Promise((_, fail) => { reject = fail; }));
    const cancel = vi.fn(() => new Promise<boolean>(done => { resolve = done; }));
    const { saves, list } = setup({ save, cancel });
    const transfer = () => saves.menuConfig.mediaSave?.(list.value[0])!;
    const pending = saves.onMediaAction("m1", "download");
    transfer().cancel?.();
    expect(transfer().cancel).toBeUndefined();
    reject(new Error("aborted"));
    await flush();
    expect(transfer().downloading).toBe(true);
    resolve(true);
    await pending;
    expect(saves.states.value.m1).toBeUndefined();
    await saves.onMediaAction("m1", "download");
    expect(transfer().fileName).toBe("saved.pdf");
  });

  it("restores the cancel action after a rejection and expires it after settlement", async () => {
    let finish!: () => void;
    let active!: () => boolean;
    const { saves, list } = setup({
      save: () => new Promise<void>(done => { finish = done; }),
      cancel: async (_source, _message, current) => { active = current; return false; },
    });
    const transfer = () => saves.menuConfig.mediaSave?.(list.value[0])!;
    const pending = saves.onMediaAction("m1", "download");
    transfer().cancel?.();
    expect(active()).toBe(true);
    await flush();
    expect(transfer().cancel).toBeTypeOf("function");
    finish();
    await pending;
    expect(active()).toBe(false);
  });

  it("restores each audio message from its own receipt even for a shared clip", async () => {
    const voice = (id: string) => ({
      ...fileMessage(id, "clip"), content: { contentType: "audio", audio: { audioId: "clip" } },
    } as MessageLike);
    const { saves } = setup({ isSaved: async (_key, _source, row) => row.clientMsgId === "permitted" },
      [voice("permitted"), voice("denied")]);
    await flush();
    expect(saves.states.value.permitted).toBe("openFolder");
    expect(saves.states.value.denied).toBeUndefined();
  });

  it("a receipt wins if the download completes during cancellation", async () => {
    const { saves, list } = setup({ cancel: async () => true });
    const pending = saves.onMediaAction("m1", "download");
    saves.menuConfig.mediaSave?.(list.value[0])?.cancel?.();
    await pending;
    expect(saves.states.value.m1).toBe("openFolder");
  });

  it("sends a received audio file through the shared save lifecycle and preserves its metadata", async () => {
    const voice = {
      ...fileMessage("voice-message", "voice-1"),
      content: { contentType: "audio", audio: { audioId: "voice-1", fileName: "recording.wav", mimeType: "audio/wav" } },
    } as MessageLike;
    const { saves, host, scope } = setup({}, [voice]);
    await saves.onMediaAction("voice-message", "download");
    expect(host.save).toHaveBeenCalledWith(expect.objectContaining({
      kind: "audio", fileId: "voice-1", remoteFileId: "voice-1", displayFileName: "recording.wav", mimeType: "audio/wav",
    }), expect.objectContaining({ clientMsgId: "voice-message" }));
    expect(saves.states.value["voice-message"]).toBe("openFolder");
    await saves.onMediaAction("voice-message", "openFolder");
    expect(host.reveal).toHaveBeenCalledWith("voice-1", expect.objectContaining({ kind: "audio" }), expect.anything());
    scope.stop();
  });

  it("turns the key into a folder once the save lands", async () => {
    let finish: () => void = () => undefined;
    const { saves } = setup({ save: vi.fn(() => new Promise<void>((resolve) => (finish = resolve))) });
    expect(saves.states.value.m1).toBeUndefined();

    const pending = saves.onMediaAction("m1", "download");
    await flush();
    expect(saves.states.value.m1).toBe("downloading");
    finish();
    await pending;
    expect(saves.states.value.m1).toBe("openFolder");
  });

  it("says a failed save in place and keeps it a download to retry", async () => {
    const save = vi.fn(async (): Promise<void | false> => Promise.reject(new Error("offline")));
    const { saves } = setup({ save });
    await saves.onMediaAction("m1", "download");
    expect(saves.states.value.m1).toBe("failed");
    expect(saves.menuConfig.resolveMediaAction?.({ message: fileMessage("m1", "f1") } as never)).toBe("save");
    save.mockResolvedValueOnce(undefined);
    await saves.onMediaAction("m1", "download");
    expect(saves.states.value.m1).toBe("openFolder");
  });

  it("keeps downloads retryable until the host confirms a file was saved", async () => {
    const save = vi.fn(async (): Promise<void | false> => false);
    const { saves, scope } = setup({ save });
    await saves.onMediaAction("m1", "download");
    expect(saves.states.value.m1).toBeUndefined();
    save.mockResolvedValueOnce(undefined);
    await saves.onMediaAction("m1", "download");
    expect(save).toHaveBeenCalledTimes(2);
    expect(saves.states.value.m1).toBe("openFolder");
    scope.stop();
  });

  it("shows an already saved file as a folder when its message shows up", async () => {
    const { saves, host } = setup({ isSaved: vi.fn(async (key: string) => key === "f1") });
    await flush();
    expect(host.isSaved).toHaveBeenCalledWith("f1", expect.objectContaining({ fileId: "f1" }), expect.anything());
    expect(saves.states.value.m1).toBe("openFolder");
  });

  it("reveals a saved file, and says so in place when it is gone", async () => {
    const reveal = vi.fn(async () => true);
    const { saves } = setup({ isSaved: vi.fn(async () => true), reveal });
    await flush();

    await saves.onMediaAction("m1", "openFolder");
    expect(reveal).toHaveBeenCalledTimes(1);
    expect(saves.states.value.m1).toBe("openFolder");

    // Gone from its folder: the message says the file was moved and offers to save it again.
    reveal.mockResolvedValueOnce(false);
    await saves.onMediaAction("m1", "openFolder");
    expect(saves.states.value.m1).toBe("moved");
    expect(saves.menuConfig.resolveMediaAction?.({ message: fileMessage("m1", "f1") } as never)).toBe("save");

    // Downloaded again: a folder once more.
    await saves.onMediaAction("m1", "download");
    expect(saves.states.value.m1).toBe("openFolder");
  });

  it("shares the state between messages that carry the same file and asks once per file", async () => {
    const { saves, host, list } = setup({}, [fileMessage("m1", "f1"), fileMessage("m2", "f1")]);
    await flush();
    await saves.onMediaAction("m1", "download");
    expect(saves.states.value).toEqual({ m1: "openFolder", m2: "openFolder" });

    list.value = [...list.value, fileMessage("m3", "f1")];
    await flush();
    expect(host.isSaved).toHaveBeenCalledTimes(1);
    expect(saves.states.value.m3).toBe("openFolder");
  });

  it("offers the folder in the message menu for a saved file", async () => {
    const { saves } = setup({ isSaved: vi.fn(async (key: string) => key === "f1") }, [
      fileMessage("m1", "f1"),
      fileMessage("m2", "f2"),
    ]);
    await flush();
    const ctx = (message: MessageLike) => ({ message }) as never;
    expect(saves.menuConfig.resolveMediaAction?.(ctx(fileMessage("m1", "f1")))).toBe("locate");
    expect(saves.menuConfig.resolveMediaAction?.(ctx(fileMessage("m2", "f2")))).toBe("save");
    // A folder key pressed for a file that is not saved downloads it.
    await saves.onMediaAction("m2", "openFolder");
    expect(saves.menuConfig.resolveMediaAction?.(ctx(fileMessage("m2", "f2")))).toBe("locate");
  });

  // P6-8: an album saves the picture its menu was opened on, and its in-place retry saves that picture again.
  it("saves only the pressed album picture and keeps each picture's own state", async () => {
    const album = {
      ...fileMessage("a1", "unused"),
      content: { contentType: "image_group", image_group: { images: [{ imageId: "p0" }, { imageId: "p1" }, { imageId: "p2" }] } },
    } as MessageLike;
    const save = vi.fn(async (): Promise<void | false> => undefined);
    const { saves, host } = setup({ save, isSaved: vi.fn(async (key: string) => key === "p2" ? { fileName: "third.gif" } : false as const) }, [album]);
    // Three pictures, three questions in turn.
    await flush(); await flush(); await flush();
    const ctx = (pictureIndex?: number) => ({ message: album, pictureIndex }) as never;
    expect(saves.menuConfig.mediaSave?.(album, 2)?.fileName).toBe("third.gif");
    expect(saves.menuConfig.mediaSave?.(album, 1)?.fileName).toBeUndefined();
    expect(saves.menuConfig.resolveMediaAction?.(ctx(2))).toBe("locate");
    expect(saves.menuConfig.resolveMediaAction?.(ctx(1))).toBe("save");
    // The album as a whole has no key of its own until one picture is acted on.
    expect(saves.states.value.a1).toBeUndefined();

    await saves.onMediaAction("a1", "download", 1);
    expect(save).toHaveBeenCalledOnce();
    expect(save).toHaveBeenCalledWith(expect.objectContaining({ fileId: "p1", imageIndex: 1 }), album);
    expect(saves.menuConfig.resolveMediaAction?.(ctx(1))).toBe("locate");
    expect(saves.menuConfig.resolveMediaAction?.(ctx(0))).toBe("save");

    save.mockRejectedValueOnce(new Error("offline"));
    await saves.onMediaAction("a1", "download", 0);
    expect(saves.states.value.a1).toBe("failed");
    // The in-place retry names no picture: it is the one that failed.
    await saves.onMediaAction("a1", "download");
    expect(save).toHaveBeenLastCalledWith(expect.objectContaining({ fileId: "p0", imageIndex: 0 }), album);
    expect(saves.states.value.a1).toBe("openFolder");
    expect(host.isSaved).toHaveBeenCalledTimes(3);
  });
});
