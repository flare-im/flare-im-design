// @vitest-environment happy-dom
import { expect, it, vi } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { h, reactive } from "vue";
import { flareAppMessagesZhCN, registerFlareMessages } from "../../shared/i18n";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import FlareTaskEditor from "./FlareTaskEditor.vue";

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

function dispatchPaste(target: EventTarget, payload: { files?: File[]; items?: Array<{ kind: string; getAsFile: () => File | null }>; text?: string }) {
  const event = new Event("paste", { bubbles: true, cancelable: true });
  Object.defineProperty(event, "clipboardData", {
    value: {
      files: payload.files ?? [],
      items: payload.items ?? [],
      getData: (type: string) => (type === "text/plain" ? (payload.text ?? "") : ""),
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
