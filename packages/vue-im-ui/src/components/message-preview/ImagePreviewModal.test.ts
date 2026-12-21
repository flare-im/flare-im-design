// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h } from "vue";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import { setFlareRuntimeLocale } from "../../shared/i18n/messages";
import ImagePreviewModal from "./ImagePreviewModal.vue";

afterEach(() => {
  vi.unstubAllGlobals();
  setFlareRuntimeLocale('zh-CN');
  document.body.innerHTML = "";
});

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

  it("remounts the preview image when reloadKey advances on the same imageSrc", async () => {
    const wrapper = mount(ImagePreviewModal, { props: { show: true, imageSrc: "https://media.local/obj?sig=same", reloadKey: 1 } });
    try {
      await flushPromises();
      const previous = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      previous.dispatchEvent(new Event("error"));
      await flushPromises();
      expect(document.querySelector(".image-preview-modal__stage")?.getAttribute("data-image-state")).toBe("error");
      await wrapper.setProps({ reloadKey: 2 });
      await flushPromises();
      const next = document.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      expect(next).not.toBe(previous);
      expect(next.getAttribute("src")).toBe("https://media.local/obj?sig=same");
      expect(document.querySelector(".image-preview-modal__stage")?.getAttribute("data-image-state")).toBe("loading");
      Object.defineProperty(next, "naturalWidth", { value: 93, configurable: true });
      Object.defineProperty(next, "naturalHeight", { value: 155, configurable: true });
      next.dispatchEvent(new Event("load"));
      await flushPromises();
      expect(document.querySelector(".image-preview-modal__stage")?.getAttribute("data-image-state")).toBe("ready");
    } finally { wrapper.unmount(); }
  });

  it("re-centers double-click zoom and pinch, refits quarter turns, hides viewer fileName and resets on the next picture", async () => {
    const wrapper = mount(ImagePreviewModal, { attachTo: document.body, props: {
      show: true, imageSrc: "blob:one", galleryIndex: 0, galleryCount: 2, author: "Ada", timeLabel: "09:41", fileName: "local.png", zoomMax: 1.75,
    } });
    try {
      await flushPromises();
      expect(document.body.textContent).toContain("Ada");
      expect(document.body.textContent).toContain("09:41");
      expect(document.body.textContent).not.toContain("local.png");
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
      expect(document.body.textContent).not.toContain("second.png");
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

  it("keeps desktop layout on a narrow fine-pointer window and only hides viewer fileName", async () => {
    const icon = defineComponent({ render: () => null });
    const wrapper = mount(FlareUiProvider, {
      attachTo: document.body,
      props: {
        themeMode: "light",
        locale: "zh-CN",
        layoutMode: "auto",
        platform: { capabilities: { pointer: "fine", hover: true, bottomSheet: true } },
      },
      slots: {
        default: () => h(ImagePreviewModal, {
          show: true,
          imageSrc: "blob:narrow-pc",
          author: "安娜",
          timeLabel: "今天 09:41",
          fileName: "secret_file.png",
          galleryIndex: 0,
          galleryCount: 2,
          thumbnails: ["blob:one", "blob:two"],
          primaryActionIcon: icon,
          primaryActionTitle: "下载图片",
        }),
      },
    });
    try {
      await flushPromises();
      const surface = document.querySelector<HTMLElement>(".image-preview-modal")!;
      expect(surface.classList.contains("image-preview-modal--phone")).toBe(false);
      expect(surface.querySelector(".image-preview-modal__toolbar-left")).not.toBeNull();
      expect(surface.querySelector(".image-preview-modal__bottom-bar")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__strip")).not.toBeNull();
      expect(surface.querySelector(".image-preview-modal__author")?.textContent).toBe("安娜");
      expect(surface.querySelector(".image-preview-modal__time")?.textContent).toBe("今天 09:41");
      expect(surface.textContent).not.toContain("secret_file.png");
    } finally { wrapper.unmount(); }
  });

  it("uses compact phone chrome, bottom action bar, no strip/time/fileName, and keeps accessible paging on touch devices", async () => {
    const icon = defineComponent({ render: () => null });
    const saved = vi.fn();
    const copied = vi.fn();
    const wrapper = mount(FlareUiProvider, {
      attachTo: document.body,
      props: {
        themeMode: "light",
        locale: "zh-CN",
        layoutMode: "auto",
        platform: { capabilities: { pointer: "coarse", hover: false } },
      },
      slots: {
        default: () => h(ImagePreviewModal, {
          show: true,
          imageSrc: "blob:phone-1",
          author: "安娜",
          timeLabel: "今天 09:41",
          fileName: "secret_phone.png",
          galleryIndex: 0,
          galleryCount: 2,
          thumbnails: ["blob:phone-1", "blob:phone-2"],
          primaryActionIcon: icon,
          primaryActionTitle: "下载图片",
          copyAction: { state: "available", target: { messageId: "m1", part: "body", imageIndex: 0 } },
          onPrimaryAction: saved,
          onCopyImage: copied,
        }),
      },
    });
    try {
      await flushPromises();
      const surface = document.querySelector<HTMLElement>(".image-preview-modal")!;
      expect(surface.classList.contains("image-preview-modal--phone")).toBe(true);
      expect(surface.querySelector(".image-preview-modal__toolbar--phone")).not.toBeNull();
      expect(surface.querySelector(".image-preview-modal__toolbar-left")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__strip")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__author")?.textContent).toBe("安娜");
      expect(surface.querySelector(".image-preview-modal__time")).toBeNull();
      expect(surface.textContent).not.toContain("今天 09:41");
      expect(surface.textContent).not.toContain("secret_phone.png");
      expect(surface.querySelector(".image-preview-modal__position [aria-hidden='true']")?.textContent).toBe("1 / 2");

      // Accessible paging buttons remain in DOM with boundary disabled state.
      const prevBtn = surface.querySelector<HTMLButtonElement>(".image-preview-modal__page--previous")!;
      const nextBtn = surface.querySelector<HTMLButtonElement>(".image-preview-modal__page--next")!;
      expect(prevBtn.disabled).toBe(true);
      expect(nextBtn.disabled).toBe(false);

      // Bottom action bar carries rotate, zoom/reset, save, copy.
      const bottom = surface.querySelector<HTMLElement>(".image-preview-modal__bottom-bar")!;
      expect(bottom).not.toBeNull();
      const rotateBtn = bottom.querySelector<HTMLButtonElement>("button[aria-label='旋转 90°']")!;
      const zoomBtn = bottom.querySelector<HTMLButtonElement>("button[aria-label='放大']")!;
      const saveBtn = bottom.querySelector<HTMLButtonElement>("button[aria-label='下载图片']")!;
      const copyBtn = bottom.querySelector<HTMLButtonElement>("button[aria-label='复制图片']")!;
      expect(rotateBtn.disabled).toBe(true);
      expect(zoomBtn.disabled).toBe(true);

      const image = surface.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      Object.defineProperty(image, "naturalWidth", { value: 400 });
      image.dispatchEvent(new Event("load"));
      await flushPromises();
      expect(rotateBtn.disabled).toBe(false);
      expect(zoomBtn.disabled).toBe(false);

      zoomBtn.click();
      await flushPromises();
      const transform = surface.querySelector<HTMLElement>(".image-preview-modal__transform")!;
      expect(transform.style.transform).toContain("scale(2)");
      const resetBtn = bottom.querySelector<HTMLButtonElement>("button[aria-label='还原缩放与旋转']")!;
      expect(resetBtn).not.toBeNull();
      resetBtn.click();
      await flushPromises();
      expect(transform.style.transform).toBe("rotate(0deg) scale(1)");

      rotateBtn.click();
      await flushPromises();
      expect(transform.style.transform).toBe("rotate(90deg) scale(1)");

      saveBtn.click();
      copyBtn.click();
      expect(saved).toHaveBeenCalledTimes(1);
      expect(copied).toHaveBeenCalledWith({ messageId: "m1", part: "body", imageIndex: 0 });
    } finally { wrapper.unmount(); }
  });

  it("hides bottom actions, top bar, metadata and backdrop image for protected images in phone mode while keeping bottom-right close", async () => {
    const icon = defineComponent({ render: () => null });
    const wrapper = mount(FlareUiProvider, {
      attachTo: document.body,
      props: {
        themeMode: "light",
        locale: "zh-CN",
        layoutMode: "h5",
      },
      slots: {
        default: () => h(ImagePreviewModal, {
          show: true,
          imageSrc: "blob:protected-phone",
          thumbnail: "blob:protected-thumb",
          protectedContent: true,
          author: "安娜",
          timeLabel: "今天 09:41",
          fileName: "secret.png",
          primaryActionIcon: icon,
          primaryActionTitle: "下载图片",
          copyAction: { state: "available", target: { messageId: "m1", part: "body", imageIndex: 0 } },
        }),
      },
    });
    try {
      await flushPromises();
      const surface = document.querySelector<HTMLElement>(".image-preview-modal")!;
      expect(surface.classList.contains("image-preview-modal--phone")).toBe(true);
      expect(surface.querySelector(".image-preview-modal__toolbar--phone")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__bottom-actions")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__bottom-bar--protected")).not.toBeNull();
      expect(surface.querySelector(".image-preview-modal__backdrop-img")).toBeNull();
      expect(surface.querySelector(".image-preview-modal__meta")).toBeNull();
      const closeBtn = surface.querySelector<HTMLButtonElement>(".image-preview-modal__bottom-bar .image-preview-modal__close--phone");
      expect(closeBtn?.getAttribute("aria-label")).toBe("关闭预览");
      const menu = new Event("contextmenu", { bubbles: true, cancelable: true });
      expect(surface.querySelector("img")!.dispatchEvent(menu)).toBe(false);
    } finally { wrapper.unmount(); }
  });

  it("adapts phone fullscreen canvas for screen-fit, scrollable long, 1:1 small, and wide images with bottom-right close", async () => {
    const mountPhoneImage = (src: string, nw: number, nh: number) => {
      const wrapper = mount(FlareUiProvider, {
        attachTo: document.body,
        props: {
          themeMode: "light",
          locale: "zh-CN",
          layoutMode: "h5",
        },
        slots: {
          default: () => h(ImagePreviewModal, {
            show: true,
            imageSrc: src,
            thumbnail: `${src}-thumb`,
            author: "安娜",
            galleryIndex: 0,
            galleryCount: 2,
          }),
        },
      });
      return { wrapper, nw, nh };
    };

    const cases = [
      { src: "blob:screenfit", nw: 1170, nh: 2532, mode: "fit", w: 390, h: 844, isLong: false },
      { src: "blob:long", nw: 900, nh: 2800, mode: "long", w: 390, h: 1213.33, isLong: true },
      { src: "blob:small", nw: 240, nh: 180, mode: "small", w: 240, h: 180, isLong: false },
      { src: "blob:wide", nw: 1600, nh: 600, mode: "wide", w: 390, h: 146.25, isLong: false },
    ];

    for (const c of cases) {
      const { wrapper } = mountPhoneImage(c.src, c.nw, c.nh);
      try {
        await flushPromises();
        const surface = document.querySelector<HTMLElement>(".image-preview-modal")!;
        const viewport = surface.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
        const img = surface.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
        Object.defineProperty(viewport, "clientWidth", { value: 390, configurable: true });
        Object.defineProperty(viewport, "clientHeight", { value: 844, configurable: true });
        Object.defineProperty(img, "naturalWidth", { value: c.nw, configurable: true });
        Object.defineProperty(img, "naturalHeight", { value: c.nh, configurable: true });
        img.dispatchEvent(new Event("load"));
        await flushPromises();

        expect(viewport.dataset.phoneFit).toBe(c.mode);
        expect(viewport.classList.contains("image-preview-modal__viewport--long")).toBe(c.isLong);
        expect(parseFloat(img.style.width)).toBeCloseTo(c.w, 1);
        expect(parseFloat(img.style.height)).toBeCloseTo(c.h, 1);
        expect(surface.querySelector(".image-preview-modal__backdrop-img")?.getAttribute("src")).toBe(`${c.src}-thumb`);
        expect(surface.querySelector(".image-preview-modal__toolbar--phone button")).toBeNull();
        expect(surface.querySelector(".image-preview-modal__bottom-bar .image-preview-modal__close--phone")).not.toBeNull();

        if (c.isLong) {
          const scrollSpy = vi.fn();
          viewport.scrollBy = scrollSpy;
          document.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }));
          expect(scrollSpy).toHaveBeenCalledWith({ top: 80 });

          // Near-top downward return scroll (scrollTop > 0 -> 0 mid-drag) must never dismiss the viewer.
          let st = 30;
          Object.defineProperty(viewport, "scrollTop", { get: () => st, set: (v) => { st = v; }, configurable: true });
          viewport.dispatchEvent(new PointerEvent("pointerdown", { pointerId: 9, clientX: 195, clientY: 200, pointerType: "touch" }));
          st = 0;
          viewport.dispatchEvent(new PointerEvent("pointermove", { pointerId: 9, clientX: 195, clientY: 460, pointerType: "touch" }));
          viewport.dispatchEvent(new PointerEvent("pointerup", { pointerId: 9, clientX: 195, clientY: 460, pointerType: "touch" }));
          await flushPromises();
          expect(document.querySelector(".image-preview-modal")).not.toBeNull();
        }
      } finally {
        wrapper.unmount();
      }
    }
  });

  it("keeps normal portrait photos in fit mode on landscape phone and keeps error retry clickable", async () => {
    const onRetry = vi.fn();
    const wrapper = mount(FlareUiProvider, {
      attachTo: document.body,
      props: {
        themeMode: "light",
        locale: "zh-CN",
        layoutMode: "h5",
      },
      slots: {
        default: () => h(ImagePreviewModal, {
          show: true,
          imageSrc: "blob:portrait-landscape",
          thumbnail: "blob:portrait-thumb",
          onRetry,
        }),
      },
    });
    try {
      await flushPromises();
      const surface = document.querySelector<HTMLElement>(".image-preview-modal")!;
      const viewport = surface.querySelector<HTMLElement>(".image-preview-modal__viewport")!;
      const img = surface.querySelector<HTMLImageElement>(".image-preview-modal__img")!;
      Object.defineProperty(viewport, "clientWidth", { value: 844, configurable: true });
      Object.defineProperty(viewport, "clientHeight", { value: 390, configurable: true });
      Object.defineProperty(img, "naturalWidth", { value: 900, configurable: true });
      Object.defineProperty(img, "naturalHeight", { value: 1400, configurable: true });
      img.dispatchEvent(new Event("load"));
      await flushPromises();

      expect(viewport.dataset.phoneFit).toBe("fit");
      expect(viewport.classList.contains("image-preview-modal__viewport--long")).toBe(false);

      img.dispatchEvent(new Event("error"));
      await flushPromises();
      const retryBtn = surface.querySelector<HTMLButtonElement>("button.image-preview-modal__retry")!;
      expect(retryBtn).not.toBeNull();
      expect(surface.querySelector<HTMLImageElement>(".image-preview-modal__fallback")?.getAttribute("src")).toBe("blob:portrait-thumb");
      retryBtn.click();
      expect(onRetry).toHaveBeenCalledTimes(1);
    } finally {
      wrapper.unmount();
    }
  });
});
