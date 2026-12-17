// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, reactive } from "vue";
import { expect, it, vi } from "vitest";
import { useFlareI18nProvider } from "../../shared/i18n";
import TaskFiles from "./TaskFiles.vue";

const documentFile = { fileId: "doc", name: "notes.txt", contentType: "text/plain", sizeBytes: 24 };
const photo = { fileId: "pic", name: "lake.jpg", contentType: "image/jpeg", sizeBytes: 36 };

it("groups the attachment count with the label and uses a tinted file tile", () => {
  const view = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(TaskFiles, { files: [documentFile, photo] });
  } }));
  expect(view.get("header").element.firstElementChild?.textContent).toBe("附件 · 2");
  expect(view.get(".preview .flare-icon-tile").attributes("data-tile-tone")).toBe("violet");
  expect(view.get(".preview strong").text()).toBe(documentFile.name);
  expect(view.get(".preview small").text()).toContain("24");
  view.unmount();
});

it("only resolves task images online and releases the thumbnail on removal", async () => {
  const read = vi.fn(async () => new Blob(["photo"], { type: "image/jpeg" }));
  const state = reactive({ disabled: true, files: [documentFile, photo] });
  const release = vi.spyOn(URL, "revokeObjectURL");
  const view = mount(defineComponent({ setup() {
    useFlareI18nProvider("zh-CN");
    return () => h(TaskFiles, { ...state, read });
  } }));
  try {
    expect(read).not.toHaveBeenCalled();
    state.disabled = false;
    await flushPromises();
    expect(read).toHaveBeenCalledExactlyOnceWith(photo);
    const url = view.get(".flare-plugin-image img").attributes("src");
    expect(url).toMatch(/^blob:/);
    state.files = [...state.files];
    await flushPromises();
    expect(read).toHaveBeenCalledOnce();
    state.files = [documentFile];
    await flushPromises();
    expect(release).toHaveBeenCalledWith(url);
  } finally {
    view.unmount();
    release.mockRestore();
  }
});
