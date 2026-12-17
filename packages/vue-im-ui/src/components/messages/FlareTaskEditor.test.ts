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
