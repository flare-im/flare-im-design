// @vitest-environment happy-dom
//
// 视频播放器的下载键：与图片预览一致，只在宿主接了 download 时出现；下载中显示百分比。
import { afterEach, describe, expect, it, vi } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";
import { defineComponent, h, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import VideoPlayerModal from "./VideoPlayerModal.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => {
  host?.unmount();
  host = undefined;
  document.body.innerHTML = "";
});

function mountPlayer(extra: Record<string, unknown>) {
  host = mount(
    defineComponent({
      setup() {
        useFlareI18nProvider("zh-CN");
        return () =>
          h(VideoPlayerModal as Component, {
            show: true,
            videoSrc: "https://example.test/clip.mp4",
            ...extra,
          });
      },
    }),
    { attachTo: document.body },
  );
}

const downloadKey = () => document.querySelector<HTMLButtonElement>('button[aria-label="下载视频"]');

it("offers a localized retry after playback fails and reloads even an unchanged source", async () => {
  const errors: string[] = [];
  let retries = 0;
  mountPlayer({ onLoadError: (url: string) => errors.push(url), onRetry: () => { retries++; } });
  const video = document.querySelector("video")!;
  const source = video.src;
  video.dispatchEvent(new Event("error"));
  await flushPromises();
  expect(errors).toEqual(["https://example.test/clip.mp4"]);
  const retry = document.querySelector<HTMLButtonElement>('[role="alert"] button')!;
  expect(retry.textContent).toContain("重试");
  retry.click();
  await flushPromises();
  expect(retries).toBe(1);
  expect(document.querySelector('[role="alert"]')).toBeNull();
  expect(document.querySelector("video")).not.toBe(video);
  expect(video.hasAttribute("src")).toBe(false);
  expect(document.querySelector("video")?.src).toBe(source);
  expect(document.querySelector("video")?.autoplay).toBe(true);
});

it("pauses on backgrounding without automatically resuming playback", async () => {
  mountPlayer({});
  await flushPromises();
  const video = document.querySelector("video")!;
  const pause = vi.spyOn(video, "pause");
  const play = vi.spyOn(video, "play");
  const hidden = vi.spyOn(document, "hidden", "get");
  hidden.mockReturnValue(true);
  document.dispatchEvent(new Event("visibilitychange"));
  hidden.mockReturnValue(false);
  document.dispatchEvent(new Event("visibilitychange"));
  hidden.mockRestore();
  expect(pause).toHaveBeenCalledOnce();
  expect(play).not.toHaveBeenCalled();
});

it("pauses and detaches the decoder exactly once when the row goes away", () => {
  mountPlayer({ poster: "blob:still" });
  const video = document.querySelector("video")!;
  const pause = vi.spyOn(video, "pause");
  const release = vi.spyOn(video, "load");
  host!.unmount();
  host = undefined;
  expect(pause).toHaveBeenCalledOnce();
  expect(release).toHaveBeenCalledOnce();
  expect(video.hasAttribute("poster")).toBe(false);
  expect(video.hasAttribute("src")).toBe(false);
});

it("names the dialog after the displayed video and localizes missing media", () => {
  mountPlayer({ title: "  版本演示  ", videoSrc: "" });
  const dialog = document.querySelector('[role="dialog"]');
  expect(dialog?.getAttribute("aria-label")).toBe("版本演示");
  expect(dialog?.textContent).toContain("视频暂时无法加载");
});

describe("VideoPlayerModal download key", () => {
  it("is absent when nobody handles download", () => {
    mountPlayer({});
    expect(downloadKey()).toBeNull();
  });

  it("emits download when the host handles it", async () => {
    let saves = 0;
    mountPlayer({ onDownload: () => (saves += 1) });
    downloadKey()?.click();
    expect(saves).toBe(1);
  });

  it("cancels an active save when the host supports it", () => {
    let cancelled = 0;
    mountPlayer({ onDownload: () => undefined, downloading: true, cancelSave: () => { cancelled++; } });
    document.querySelector<HTMLButtonElement>('button[aria-label="取消保存"]')!.click();
    expect(cancelled).toBe(1);
    expect(downloadKey()).toBeNull();
  });

  it("shows the progress instead of the key while downloading", () => {
    mountPlayer({ onDownload: () => undefined, downloading: true, progressPct: 42 });
    expect(downloadKey()).toBeNull();
    expect(document.querySelector(".video-player-modal__progress")?.textContent).toBe("42%");
  });
});

const folderKey = () => document.querySelector<HTMLButtonElement>('button[aria-label="在文件夹中显示"]');

describe("VideoPlayerModal saved video", () => {
  it("shows the video in its folder instead of downloading it again", () => {
    let saves = 0;
    let reveals = 0;
    mountPlayer({ saved: true, onDownload: () => (saves += 1), onReveal: () => (reveals += 1) });
    expect(downloadKey()).toBeNull();
    folderKey()?.click();
    expect(reveals).toBe(1);
    expect(saves).toBe(0);
  });

  it("keeps the download key when nobody handles reveal", () => {
    mountPlayer({ saved: true, onDownload: () => undefined });
    expect(folderKey()).toBeNull();
    expect(downloadKey()).not.toBeNull();
  });
});
