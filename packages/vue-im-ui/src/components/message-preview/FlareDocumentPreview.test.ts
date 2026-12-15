// @vitest-environment happy-dom
import { afterEach, expect, it } from "vitest";
import { defineComponent, h, ref, type ComponentPublicInstance } from "vue";
import { mount } from "@vue/test-utils";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareSelect from "../form/FlareSelect.vue";
import FlareModal from "../general/FlareModal.vue";
import FlareDocumentPreview, { type FlareDocumentPage } from "./FlareDocumentPreview.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); });

function preview(content: FlareDocumentPage) {
  const loading = ref(false);
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("en-US");
      return () => h(FlareDocumentPreview, { title: "Example", content, loading: loading.value });
    },
  }), { attachTo: document.body });
  return host.getComponent(FlareDocumentPreview);
}

it("renders workbook cells as inert text, and emits sheet and page navigation", async () => {
  const view = preview({ kind: "table", page: 1, pages: 3, sheet: 0, sheets: ["First", "Second"],
    headings: ["A", "B"], offset: 0, rows: [["<img src=x>", "https://example.invalid"]] });
  const table = document.body.querySelector("table")!;
  expect(table.textContent).toContain("<img src=x>");
  expect(table.querySelector("img,a")).toBeNull();
  const buttons = [...document.body.querySelectorAll("button")];
  expect(buttons.find(button => button.textContent?.includes("Previous page"))?.disabled).toBe(true);
  buttons.find(button => button.textContent?.includes("Next page"))!.click();
  view.getComponent<ComponentPublicInstance>(FlareSelect).vm.$emit("update:modelValue", "1");
  expect(view.emitted("navigate")).toEqual([[2, 0], [1, 1]]);
});

it("shows a page bitmap and reports display failure and dismissal", () => {
  const view = preview({ kind: "image", page: 2, pages: 2, url: "blob:rendered" });
  const image = document.body.querySelector("img")!;
  expect(image.alt).toContain("Example");
  expect(image.hasAttribute("draggable")).toBe(true);
  expect(document.body.querySelector("iframe,embed,object")).toBeNull();
  image.dispatchEvent(new Event("error"));
  expect(view.emitted("failed")).toHaveLength(1);
  view.getComponent(FlareModal).vm.$emit("close");
  expect(view.emitted("close")).toHaveLength(1);
});
