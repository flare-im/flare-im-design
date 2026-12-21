// @vitest-environment happy-dom
import { expect, it, vi } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { h, nextTick, reactive } from "vue";
import { flareAppMessagesZhCN, registerFlareMessages } from "../../shared/i18n";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import FlareTaskEditor from "./FlareTaskEditor.vue";
import {
  classifyDesktopPaste,
  type DesktopTaskClipboardBridge,
  type TaskClipboardHostEvent,
} from "./task-clipboard";

it("blocks edits until the plan and uploads are ready, then supports retry and removal without retaining file contents in the draft", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const file = new File(["draft"], "draft.txt", { type: "text/plain" });
  const attachment = { name: file.name, fileId: "f", sizeBytes: 5, contentType: file.type };
  const upload = vi.fn().mockRejectedValueOnce(new Error()).mockResolvedValue(attachment);
  const submit = vi.fn(), plan = vi.fn();
  const state = reactive({ offline: true });
  const task = { taskId: "t", title: "Title", status: "open", viewerAction: "complete", canManage: true,
    version: 1, attachments: [], historyCount: 0, history: [], creatorId: "Lin", assigneeIds: ["Lin"], doneCount: 0,
    assigneeCount: 1, done: [], pending: [{ userId: "Lin" }] };
  const wrapper = mount(FlareUiProvider, { props: { locale: "zh-CN" }, slots: {
    default: () => h(FlareTaskEditor, { ...state, task, group: "Design", viewerId: "Lin",
      members: [{ userId: "Lin", name: "Lin" }], scope: { recipients: [], removesDone: false }, upload, onSubmit: submit, onPlan: plan }),
  } });
  const save = () => wrapper.get("[data-task-save]");
  expect(save().attributes("disabled")).toBeDefined();
  state.offline = false;
  await flushPromises();
  expect(plan).toHaveBeenCalledWith(["Lin"]);
  const input = wrapper.get('input[type="file"]');
  Object.defineProperty(input.element, "files", { value: [file] });
  await input.trigger("change");
  await flushPromises();
  expect(upload).toHaveBeenCalledOnce();
  expect(save().attributes("disabled")).toBeDefined();
  await wrapper.findAll("button").find(button => button.text() === "重试")!.trigger("click");
  await flushPromises();
  await save().trigger("click");
  expect(submit).toHaveBeenCalledWith(expect.objectContaining({ attachments: [attachment] }));
  await wrapper.get("[data-task-remove-file]").trigger("click");
  expect(wrapper.text()).not.toContain("draft.txt");
  wrapper.unmount();
});

function dispatchPaste(
  target: EventTarget,
  payload: {
    files?: File[];
    items?: Array<{ kind: string; getAsFile: () => File | null }>;
    types?: string[];
    text?: string;
    uriList?: string;
  },
) {
  const event = new Event("paste", { bubbles: true, cancelable: true });
  const types = payload.types ?? [
    ...(payload.uriList !== undefined ? ["text/uri-list"] : []),
    ...(payload.text !== undefined ? ["text/plain"] : []),
  ];
  Object.defineProperty(event, "clipboardData", {
    value: {
      files: payload.files ?? [],
      items: payload.items ?? [],
      types,
      getData: (type: string) => {
        if (type === "text/plain") return payload.text ?? "";
        if (type === "text/uri-list") return payload.uriList ?? "";
        return "";
      },
    },
  });
  target.dispatchEvent(event);
  return event;
}

it("pastes screenshots, ordinary files and videos into attachments, preserves plain text paste and manual picking, and reports limit violations", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const uploaded: Array<{ name: string; contentType: string; sizeBytes: number; fileId: string }> = [];
  const upload = vi.fn(async (file: File) => {
    const item = { fileId: `f${uploaded.length + 1}`, name: file.name, contentType: file.type, sizeBytes: file.size };
    uploaded.push(item);
    return item;
  });
  const submit = vi.fn();
  const wrapper = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { locale: "zh-CN" },
    slots: {
      default: () => h(FlareTaskEditor, {
        group: "问题反馈群",
        viewerId: "Lin",
        members: [{ userId: "Lin", name: "Lin" }],
        upload,
        onSubmit: submit,
      }),
    },
  });
  try {
    const titleInput = wrapper.get("input").element;
    const descTextarea = wrapper.get("textarea").element;
    // Regression: plain text paste in title/description is never intercepted.
    expect(dispatchPaste(titleInput, { text: "修复任务粘贴" }).defaultPrevented).toBe(false);
    expect(dispatchPaste(descTextarea, { text: "详细说明" }).defaultPrevented).toBe(false);
    expect(upload).not.toHaveBeenCalled();

    // 1. Screenshot paste via clipboardData.items (unnamed PNG) while focus is on description.
    const shot = new File([new Uint8Array([137, 80, 78, 71])], "", { type: "image/png" });
    const shotEvent = dispatchPaste(descTextarea, { items: [{ kind: "file", getAsFile: () => shot }] });
    expect(shotEvent.defaultPrevented).toBe(true);
    await flushPromises();
    expect(uploaded[0]).toMatchObject({ name: "image.png", contentType: "image/png", sizeBytes: 4 });

    // 2. Ordinary file (with MIME params) and video (with empty type inferred from .mov) pasted from drawer/body.
    const doc = new File(["notes"], "report.txt", { type: "text/plain; charset=utf-8" });
    const video = new File([new Uint8Array([0, 0, 0, 24, 102, 116, 121, 112])], "clip.mov", { type: "" });
    const mediaEvent = dispatchPaste(document.body, { files: [doc, video], text: "report.txt\nclip.mov" });
    expect(mediaEvent.defaultPrevented).toBe(true);
    await flushPromises();
    expect(uploaded[1]).toMatchObject({ name: "report.txt", contentType: "text/plain", sizeBytes: 5 });
    expect(uploaded[2]).toMatchObject({ name: "clip.mov", contentType: "video/quicktime", sizeBytes: 8 });
    expect(wrapper.text()).toContain("image.png");
    expect(wrapper.text()).toContain("report.txt");
    expect(wrapper.text()).toContain("clip.mov");

    // 3. Over-limit: single file > 5 MiB triggers red alert hint and does not upload.
    const huge = new File([new Uint8Array(5 * 1024 * 1024 + 1)], "huge.mp4", { type: "video/mp4" });
    expect(dispatchPaste(titleInput, { files: [huge] }).defaultPrevented).toBe(true);
    await flushPromises();
    expect(upload).toHaveBeenCalledTimes(3);
    expect(wrapper.get("small.problem").attributes("role")).toBe("alert");

    // 4. Over-limit: cumulative > 5 (3 existing + 3 pasted = 6) triggers red alert hint.
    const extra = [1, 2, 3].map(n => new File(["x"], `f${n}.pdf`, { type: "application/pdf" }));
    expect(dispatchPaste(titleInput, { files: extra }).defaultPrevented).toBe(true);
    await flushPromises();
    expect(upload).toHaveBeenCalledTimes(3);
    expect(wrapper.find("small.problem").exists()).toBe(true);

    // 5. Regression: manual "+ 添加附件" adds 2 more (total 5), clearing error hint.
    const manual = [
      new File(["a"], "manual1.pdf", { type: "application/pdf" }),
      new File(["b"], "manual2.mp4", { type: "video/mp4" }),
    ];
    const fileInput = wrapper.get('input[type="file"]');
    Object.defineProperty(fileInput.element, "files", { configurable: true, value: manual });
    await fileInput.trigger("change");
    await flushPromises();
    expect(upload).toHaveBeenCalledTimes(5);
    expect(wrapper.find("small.problem").exists()).toBe(false);

    // 6. Over-limit at cap: already 5 attachments + paste 1 more still shows red alert feedback.
    const sixth = new File(["z"], "sixth.png", { type: "image/png" });
    expect(dispatchPaste(titleInput, { files: [sixth] }).defaultPrevented).toBe(true);
    await flushPromises();
    expect(upload).toHaveBeenCalledTimes(5);
    expect(wrapper.get("small.problem").attributes("role")).toBe("alert");

    // 7. Fill title, pick assignee, and submit: all 5 attachments (pasted + manual) are submitted.
    await wrapper.get("input").setValue("剪贴板附件任务");
    await wrapper.get("button.row").trigger("click");
    // While assignee picker sheet is open, paste must not attach in background.
    expect(dispatchPaste(document.body, { files: [sixth] }).defaultPrevented).toBe(false);
    const linOption = Array.from(document.body.querySelectorAll<HTMLElement>('[role="option"], [role="checkbox"], button'))
      .find(el => el.textContent?.includes("Lin"));
    expect(linOption).toBeDefined();
    linOption!.click();
    await flushPromises();
    const confirmBtn = Array.from(document.body.querySelectorAll<HTMLButtonElement>("button"))
      .find(el => /确定|完成|确认|发送/.test(el.textContent ?? "") && !el.disabled);
    expect(confirmBtn).toBeDefined();
    confirmBtn!.click();
    await flushPromises();
    await wrapper.get("[data-task-save]").trigger("click");
    expect(submit).toHaveBeenCalledOnce();
    expect(submit.mock.calls[0][0].attachments.map((a: { name: string }) => a.name)).toEqual([
      "image.png",
      "report.txt",
      "clip.mov",
      "manual1.pdf",
      "manual2.mp4",
    ]);
  } finally {
    wrapper.unmount();
  }
});

it("classifies plain text and web URLs as native passthrough while intercepting local file URIs, empty screenshot payloads, and redacted uri-list probes", () => {
  const makeData = (types: string[], values: Record<string, string> = {}) =>
    ({ types, getData: (t: string) => values[t] ?? "" }) as unknown as DataTransfer;

  expect(classifyDesktopPaste(makeData([]))).toEqual({ kind: "intercept_attachment" });
  expect(classifyDesktopPaste(makeData(["text/plain"], { "text/plain": "hello" }))).toEqual({ kind: "native_passthrough" });
  expect(classifyDesktopPaste(makeData(["text/uri-list", "text/plain"], {
    "text/uri-list": "# comment\r\nhttps://example.com/a?x=1\r\n",
    "text/plain": "https://example.com/a?x=1",
  }))).toEqual({ kind: "native_passthrough" });
  expect(classifyDesktopPaste(makeData(["text/uri-list"], { "text/uri-list": "mailto:ops@example.com" }))).toEqual({
    kind: "native_passthrough",
  });
  expect(classifyDesktopPaste(makeData(["text/uri-list"], { "text/uri-list": "file:///home/u/doc.txt" }))).toEqual({
    kind: "intercept_attachment",
  });
  expect(classifyDesktopPaste(makeData(["text/uri-list", "text/plain"], {
    "text/uri-list": "",
    "text/plain": "https://example.com/link",
  }))).toEqual({ kind: "native_passthrough" });
  expect(classifyDesktopPaste(makeData(["text/uri-list", "text/plain"], {
    "text/uri-list": "",
    "text/plain": "custom://item-42",
  }))).toEqual({ kind: "intercept_probe", fallbackText: "custom://item-42" });
});

it("supports desktop Linux clipboard bridge with URL/plain-text preservation, FlareInput v-model fallback restoration, live remaining-slot atomic discard, and timeout/blur recovery", async () => {
  registerFlareMessages("zh-CN", flareAppMessagesZhCN);
  const uploaded: Array<{ name: string; contentType: string; sizeBytes: number; fileId: string }> = [];
  const upload = vi.fn(async (file: File) => {
    const item = { fileId: `d${uploaded.length + 1}`, name: file.name, contentType: file.type, sizeBytes: file.size };
    uploaded.push(item);
    return item;
  });
  const submit = vi.fn();
  const active: { handler: ((event: TaskClipboardHostEvent) => void) | null } = { handler: null };
  const requestPaste = vi.fn(async (_slots: number) => ({ accepted: true }));
  const claimDelivery = vi.fn(async (_token: string): Promise<File[]> => []);
  const discardDelivery = vi.fn(async (_token: string) => {});
  const bridge: DesktopTaskClipboardBridge = {
    register(handler) {
      active.handler = handler;
      return () => { if (active.handler === handler) active.handler = null; };
    },
    requestPaste,
    claimDelivery,
    discardDelivery,
  };

  const wrapper = mount(FlareUiProvider, {
    attachTo: document.body,
    props: { locale: "zh-CN" },
    slots: {
      default: () => h(FlareTaskEditor, {
        group: "桌面桥接群",
        viewerId: "Lin",
        members: [{ userId: "Lin", name: "Lin" }],
        upload,
        desktopClipboardBridge: bridge,
        onSubmit: submit,
      }),
    },
  });

  try {
    const titleEl = wrapper.get("input").element as HTMLInputElement;
    const descEl = wrapper.get("textarea").element as HTMLTextAreaElement;

    // 1. Plain text & web URL (even with text/uri-list) never preventDefault and never invoke host IPC.
    expect(dispatchPaste(titleEl, { types: ["text/plain"], text: "普通标题" }).defaultPrevented).toBe(false);
    expect(dispatchPaste(descEl, {
      types: ["text/uri-list", "text/plain"],
      uriList: "https://example.com/issue/304",
      text: "https://example.com/issue/304",
    }).defaultPrevented).toBe(false);
    expect(requestPaste).not.toHaveBeenCalled();

    // 2. Ambiguous redacted text/uri-list + host `not_attachment` restores DOM text in place AND syncs FlareInput v-model + caret.
    await wrapper.get("input").setValue("任务");
    titleEl.focus();
    titleEl.setSelectionRange(2, 2);
    const probeTitleEvent = dispatchPaste(titleEl, {
      types: ["text/uri-list", "text/plain"],
      uriList: "",
      text: " custom://ref-9",
    });
    expect(probeTitleEvent.defaultPrevented).toBe(true);
    expect(requestPaste).toHaveBeenCalledWith(5);
    await flushPromises();
    active.handler?.({ status: "not_attachment" });
    await flushPromises();
    await nextTick();
    expect(titleEl.value).toBe("任务 custom://ref-9");
    expect(titleEl.selectionStart).toBe("任务 custom://ref-9".length);

    // Also verify multiline description FlareInput v-model + mid-string caret insertion.
    await wrapper.get("textarea").setValue("前后");
    descEl.focus();
    descEl.setSelectionRange(1, 1);
    const probeDescEvent = dispatchPaste(descEl, {
      types: ["text/uri-list", "text/plain"],
      uriList: "",
      text: "中段",
    });
    expect(probeDescEvent.defaultPrevented).toBe(true);
    await flushPromises();
    active.handler?.({ status: "not_attachment" });
    await flushPromises();
    await nextTick();
    expect(descEl.value).toBe("前中段后");
    expect(descEl.selectionStart).toBe(3);

    // 3. GNOME screenshot PNG (`types=[]`) happy path through TopFrame delivery + binary claim.
    const png = new File([new Uint8Array([137, 80, 78, 71])], "image.png", { type: "image/png" });
    claimDelivery.mockResolvedValueOnce([png]);
    const shotEvent = dispatchPaste(descEl, { types: [] });
    expect(shotEvent.defaultPrevented).toBe(true);
    await flushPromises();
    active.handler?.({ status: "ready", token: "tok-png", itemCount: 1 });
    await flushPromises();
    expect(claimDelivery).toHaveBeenCalledWith("tok-png");
    expect(uploaded[0]).toMatchObject({ name: "image.png", contentType: "image/png", sizeBytes: 4 });

    // 4. Timeout, stale_snapshot, blur/inactive settle cleanly without locking subsequent pastes.
    const errEvent1 = dispatchPaste(descEl, { types: ["text/uri-list"], uriList: "file:///tmp/a.txt" });
    expect(errEvent1.defaultPrevented).toBe(true);
    await flushPromises();
    active.handler?.({ status: "error", code: "timeout" });
    await flushPromises();

    // Blur mid-flight clears pending state so next paste works immediately.
    const errEvent2 = dispatchPaste(descEl, { types: ["text/uri-list"], uriList: "file:///tmp/b.txt" });
    expect(errEvent2.defaultPrevented).toBe(true);
    window.dispatchEvent(new Event("blur"));
    await flushPromises();

    // Limit error shows red alert without adding files.
    const limitEvent = dispatchPaste(descEl, { types: [] });
    expect(limitEvent.defaultPrevented).toBe(true);
    await flushPromises();
    active.handler?.({ status: "error", code: "size_limit" });
    await flushPromises();
    expect(wrapper.get("small.problem").attributes("role")).toBe("alert");

    // 5. Live remaining-slot race: start paste of 2 files while 1 attached (remaining=4);
    //    user manually picks 3 more files (total=4, live remaining=1) before host finishes;
    //    on ready(itemCount=2), frontend MUST discard (0 claim, 0 upload), show red alert, and keep all 4 files.
    const raceEvent = dispatchPaste(descEl, { types: ["text/uri-list"], uriList: "file:///tmp/1.txt\nfile:///tmp/2.webm" });
    expect(raceEvent.defaultPrevented).toBe(true);
    await flushPromises();
    const manualFiles = [1, 2, 3].map(n => new File([`m${n}`], `m${n}.txt`, { type: "text/plain" }));
    const fileInput = wrapper.get('input[type="file"]');
    Object.defineProperty(fileInput.element, "files", { configurable: true, value: manualFiles });
    await fileInput.trigger("change");
    await flushPromises();
    expect(uploaded).toHaveLength(4);

    active.handler?.({ status: "ready", token: "tok-race", itemCount: 2 });
    await flushPromises();
    expect(discardDelivery).toHaveBeenCalledWith("tok-race");
    expect(claimDelivery).toHaveBeenCalledTimes(1); // still only tok-png
    expect(uploaded).toHaveLength(4);
    expect(wrapper.get("small.problem").attributes("role")).toBe("alert");

    // 6. Pick assignee and submit: proves FlareInput restored v-model values reached draft!
    await wrapper.get("button.row").trigger("click");
    const linOption = Array.from(document.body.querySelectorAll<HTMLElement>('[role="option"], [role="checkbox"], button'))
      .find(el => el.textContent?.includes("Lin"));
    linOption!.click();
    await flushPromises();
    const confirmBtn = Array.from(document.body.querySelectorAll<HTMLButtonElement>("button"))
      .find(el => /确定|完成|确认|发送/.test(el.textContent ?? "") && !el.disabled);
    confirmBtn!.click();
    await flushPromises();
    await wrapper.get("[data-task-save]").trigger("click");
    expect(submit).toHaveBeenCalledOnce();
    expect(submit.mock.calls[0][0]).toMatchObject({
      title: "任务 custom://ref-9",
      description: "前中段后",
    });
    expect(submit.mock.calls[0][0].attachments).toHaveLength(4);
  } finally {
    wrapper.unmount();
    expect(active.handler).toBeNull();
  }
});
