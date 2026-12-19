// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { afterEach, describe, expect, it } from "vitest";
import { defineComponent } from "vue";
import { setFlareRuntimeLocale } from "../../shared/i18n/messages";
import ImagePreviewModal from "./ImagePreviewModal.vue";

afterEach(() => setFlareRuntimeLocale('zh-CN'));

describe("image preview opened from a thumbnail", () => {
  it("locks the first axis while following a drag and cannot dismiss after a pinch", async () => {
    const wrapper = mount(ImagePreviewModal, { props: {
      show: true, imageSrc: "blob:one", galleryIndex: 0, galleryCount: 2,
    } });
    try {
      await flushPromises();
      const viewport = document.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
      const transform = viewport.querySelector<HTMLElement>(".image-preview-modal__transform")!;
      const finger = (type: string, x: number, y: number, pointerId = 3) =>
        viewport.dispatchEvent(new PointerEvent(type, { clientX: x, clientY: y, pointerId }));
      finger("pointerdown", 200, 60);
      finger("pointermove", 100, 66);
      await flushPromises();
      expect.soft(transform.style.translate).toBe("-100px 0px");
      finger("pointerup", 100, 320);
      expect.soft(wrapper.emitted("next")).toHaveLength(1);
      finger("pointerdown", 100, 30);
      finger("pointermove", 110, 150);
      finger("pointerdown", 150, 200, 4);
      finger("pointerdown", 130, 220, 5);
      finger("pointerup", 130, 410, 5);
      finger("pointerup", 110, 250);
      finger("pointerup", 100, 340, 4);
      await flushPromises();
      expect(transform.style.translate).toBe("");
      expect(wrapper.emitted("update:show")).toBeUndefined();
    } finally { wrapper.unmount(); }
  });

  it("does not reuse an image node or a pending retry from a replaced source", async () => {
    const wrapper = mount(ImagePreviewModal, { props: { show: true, imageSrc: "blob:one" } });
    try {
      await flushPromises();
      const previous = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      previous.dispatchEvent(new Event("error"));
      await flushPromises();
      document.querySelector<HTMLButtonElement>(".image-preview-modal__retry")!.click();
      await wrapper.setProps({ imageSrc: "blob:two" });
      await new Promise<void>(resolve => requestAnimationFrame(() => resolve()));
      const next = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(next).not.toBe(previous);
      expect(next.getAttribute("src")).toBe("blob:two");
    } finally { wrapper.unmount(); }
  });

  it("re-centers double-click zoom and pinch, refits quarter turns and resets on the next picture", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: "blob:one", galleryIndex: 0, galleryCount: 2, fileName: "local.png", zoomMax: 1.75,
    } });
    try {
      await flushPromises();
      expect(document.body.textContent).toContain("local.png");
      const viewport = document.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
      const transform = viewport.querySelector<HTMLElement>(".image-preview-modal__transform")!;
      const image = viewport.querySelector("img")!;
      Object.defineProperty(image, "naturalWidth", { value: 100 });
      image.dispatchEvent(new Event("load"));
      await flushPromises();
      viewport.dispatchEvent(new MouseEvent("dblclick"));
      await flushPromises();
      expect(transform.style.transform).toContain("scale(1.75)");
      viewport.dispatchEvent(new MouseEvent("dblclick"));
      viewport.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 1, clientX: 0 }));
      viewport.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 2, clientX: 80 }));
      viewport.dispatchEvent(new PointerEvent("pointermove", { pointerId: 2, clientX: 120 }));
      await flushPromises();
      expect(transform.style.transform).toContain("scale(1.5)");
      const buttons = document.querySelectorAll<HTMLButtonElement>(".image-preview-modal__toolbar-left button");
      buttons[buttons.length - 1].click();
      await flushPromises();
      expect(transform.style.transform).toBe("rotate(90deg) scale(1)");
      expect(transform.classList.contains("is-rotated")).toBe(true);
      await wrapper.setProps({ galleryIndex: 1, fileName: "second.png" });
      expect(transform.style.transform).toBe("rotate(0deg) scale(1)");
      expect(document.body.textContent).toContain("second.png");
    } finally { wrapper.unmount(); }
  });
  it("dismisses a gallery on a downward swipe only at normal zoom, and ignores multi-touch", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: "blob:one", galleryIndex: 0, galleryCount: 2,
    } });
    try {
      await flushPromises();
      const viewport = document.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
      const image = viewport.querySelector("img")!;
      Object.defineProperty(image, "naturalWidth", { value: 300 });
      image.dispatchEvent(new Event("load"));
      const drag = (multi = false) => {
        viewport.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 1, clientY: 100 }));
        if (multi) viewport.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 2, clientY: 80 }));
        viewport.dispatchEvent(new PointerEvent("pointerup", { pointerId: 1, clientX: -90, clientY: 100 + window.innerHeight * 0.2 }));
      };
      drag(true);
      expect(wrapper.emitted("update:show")).toBeUndefined();
      document.dispatchEvent(new KeyboardEvent("keydown", { key: "+", bubbles: true }));
      await flushPromises();
      drag();
      expect(wrapper.emitted("update:show")).toBeUndefined();
      document.dispatchEvent(new KeyboardEvent("keydown", { key: "0", ctrlKey: true, bubbles: true }));
      await flushPromises();
      drag();
      expect(wrapper.emitted("update:show")).toEqual([[false]]);
      expect(wrapper.emitted("next")).toBeUndefined();
    } finally { wrapper.unmount(); }
  });
  it("suppresses the host's export action and browser context menu for protected images", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: 'blob:protected-test', protectedContent: true,
      primaryActionTitle: 'Export', primaryActionIcon: defineComponent({ render: () => null }),
    } });
    try {
      await flushPromises();
      const surface = document.querySelector('.image-preview-modal')!;
      expect(surface.querySelector('button[aria-label=Export]')).toBeNull();
      expect(surface.querySelector('.image-preview-modal__toolbar-left')).toBeNull();
      const menu = new Event('contextmenu', { bubbles: true, cancelable: true });
      expect(surface.querySelector('img')!.dispatchEvent(menu)).toBe(false);
    } finally { wrapper.unmount(); }
  });
  it("names the viewer and localizes loading, failure and retry without overriding host copy", async () => {
    setFlareRuntimeLocale('zh-CN');
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: { show: true, imageSrc: '', loading: true } });
    try {
      await flushPromises();
      const surface = () => document.querySelector<HTMLElement>('.image-preview-modal')!;
      expect(surface().getAttribute('aria-label')).toBe('图片');
      expect(surface().querySelector('[role=status]')?.textContent).toContain('加载中');
      await wrapper.setProps({ loading: false, imageSrc: 'https://invalid.example/image.png', alt: '产品草图' });
      surface().querySelector('img')!.dispatchEvent(new Event('error'));
      await flushPromises();
      expect(surface().getAttribute('aria-label')).toBe('产品草图');
      expect(surface().querySelector('[role=alert]')?.textContent).toContain('图片加载失败');
      expect(surface().querySelector('button.image-preview-modal__retry')?.textContent).toBe('重试');
      (surface().querySelector('button.image-preview-modal__retry') as HTMLButtonElement).click();
      expect(wrapper.emitted('retry')).toEqual([[]]);
      await wrapper.setProps({ imageSrc: '', loading: true, loadingText: 'Host loading' });
      expect(surface().querySelector('[role=status]')?.textContent).toContain('Host loading');
    } finally { wrapper.unmount(); }
  });

  it("uses English defaults when the runtime locale is English", async () => {
    setFlareRuntimeLocale('en-US');
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: { show: true, imageSrc: '', loading: false } });
    try {
      await flushPromises();
      expect(document.querySelector('.image-preview-modal')?.getAttribute('aria-label')).toBe('Image');
      expect(document.querySelector('.image-preview-modal [role=alert]')?.textContent).toContain('Image failed to load');
    } finally { wrapper.unmount(); }
  });

  it("focuses an initially open viewer and owns gallery keys and Escape", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: "blob:host-owned", galleryIndex: 0, galleryCount: 2,
    } });
    try {
      await flushPromises();
      expect(document.activeElement?.classList.contains("image-preview-modal__viewport")).toBe(true);
      document.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true }));
      expect(wrapper.emitted("next")).toEqual([[]]);
      document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
      expect(wrapper.emitted("update:show")).toEqual([[false]]);
    } finally { wrapper.unmount(); }
  });

  it("scales to natural 1:1 from the top edge and scrolls tall images vertically on wheel", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: "blob:tall-screenshot",
    } });
    try {
      await flushPromises();
      const viewport = document.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
      const transform = viewport.querySelector<HTMLElement>(".image-preview-modal__transform")!;
      const image = viewport.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      Object.defineProperty(viewport, "clientWidth", { value: 900, configurable: true });
      Object.defineProperty(viewport, "clientHeight", { value: 700, configurable: true });
      Object.defineProperty(image, "offsetWidth", { value: 324, configurable: true });
      Object.defineProperty(image, "offsetHeight", { value: 700, configurable: true });
      Object.defineProperty(image, "naturalWidth", { value: 1170, configurable: true });
      Object.defineProperty(image, "naturalHeight", { value: 2532, configurable: true });
      image.dispatchEvent(new Event("load"));
      await flushPromises();

      const actualBtn = document.querySelector<HTMLButtonElement>(".image-preview-modal__icon-btn--text")!;
      actualBtn.click();
      await flushPromises();
      const scaleMatch = /scale\(([\d.]+)\)/.exec(transform.style.transform);
      expect(Number(scaleMatch?.[1])).toBeCloseTo(2532 / 700, 2);
      // Tall image starts top-aligned: translateY > 0 pushes the top edge to the top of the viewport.
      const initialY = parseFloat(transform.style.translate.split(" ")[1] ?? "0");
      expect(initialY).toBeGreaterThan(800);

      // Plain wheel scrolls vertically down through the tall image without shrinking scale.
      viewport.dispatchEvent(new WheelEvent("wheel", { deltaY: 200, bubbles: true, cancelable: true }));
      await flushPromises();
      const scrolledY = parseFloat(transform.style.translate.split(" ")[1] ?? "0");
      expect(scrolledY).toBeCloseTo(initialY - 200, 1);
      expect(Number(/scale\(([\d.]+)\)/.exec(transform.style.transform)?.[1])).toBeCloseTo(2532 / 700, 2);
    } finally { wrapper.unmount(); }
  });
});
