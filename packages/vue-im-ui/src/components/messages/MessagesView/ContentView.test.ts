// @vitest-environment happy-dom
import { mount, enableAutoUnmount, flushPromises } from "@vue/test-utils";
import { defineComponent, h } from "vue";
import { afterEach, describe, expect, it } from "vitest";
import { useFlareI18nProvider, type FlareLocale } from "../../../shared/i18n/useFlareI18n";
import FlareIcon from "../../general/FlareIcon.vue";
import ContentView from "./ContentView.vue";

enableAutoUnmount(afterEach);
function mountContent(content: Record<string, unknown>, extra: Record<string, unknown> = {}, locale: FlareLocale = "zh-CN") {
  const host = mount(defineComponent({ setup() {
    useFlareI18nProvider(locale);
    return () => h(ContentView, { content, isSelf: false, ...extra });
  } }), { attachTo: document.body });
  return host;
}
// Media views resolve their URLs through the async media resolver; settle it first.
async function mountMedia(content: Record<string, unknown>, extra: Record<string, unknown> = {}) {
  const host = mountContent(content, extra);
  await flushPromises();
  await flushPromises();
  return host;
}

// One body per content type: the timeline views are adapters over the contract bodies
// (Flare*Message), so the rendered root must be the body's own class.
describe("timeline content bodies are the contract bodies", () => {
  it.each([
    ["unknown", "This version does not recognize this message."],
    ["fallback", "This version does not support this message."],
  ])("placeholder %s uses the active language", (reason, label) => {
    const w = mountContent({ contentType: "placeholder", data: { reason } }, {}, "en-US");
    expect(w.get(".im-placeholder strong").text()).toBe(label);
  });

  it.each(["hidden", "invisible"])("placeholder %s uses the hidden icon for both input shapes", (reason) => {
    const flat = mountContent({ contentType: "placeholder", reason });
    const nested = mountContent({ contentType: "placeholder", data: { reason } });
    expect(flat.getComponent(FlareIcon).props("name")).toBe("eye-off");
    expect(nested.getComponent(FlareIcon).props("name")).toBe("eye-off");
  });

  it("system → FlareSystemMessage pill", () => {
    const w = mountContent({ contentType: "system", data: { body: "张三 加入了群聊" } });
    expect(w.find(".fm-sys").text()).toBe("张三 加入了群聊");
  });
  it("location → FlareLocationMessage, coordinates link out to the web map with a safe rel", () => {
    const w = mountContent({ contentType: "location", data: { title: "望京 SOHO", address: "北京市朝阳区", latitude: 39.9968, longitude: 116.4809 } });
    const a = w.get("a.fm-loc");
    expect(a.attributes("href")).toBe("https://www.openstreetmap.org/?mlat=39.9968&mlon=116.4809#map=17/39.9968/116.4809");
    expect(a.attributes("rel")).toBe("noopener noreferrer");
    expect(w.text()).toContain("望京 SOHO");
    expect(w.find("[data-placeholder]").exists()).toBe(true);
  });
  it("location → the host takes the tap when it listens, and a 0,0 wire coordinate opens nothing", async () => {
    const opened: unknown[] = [];
    const w = mountContent(
      { contentType: "location", data: { title: "望京 SOHO", address: "北京市朝阳区", latitude: 39.9968, longitude: 116.4809, snapshot_url: "https://geo.example/s.png" } },
      { onLocationOpen: (location: unknown) => opened.push(location) },
    );
    await w.get("button.fm-loc").trigger("click");
    expect(opened).toEqual([{ latitude: 39.9968, longitude: 116.4809, title: "望京 SOHO", address: "北京市朝阳区", snapshotUrl: "https://geo.example/s.png", provider: "osm" }]);
    expect(w.get(".fm-loc img").attributes("src")).toBe("https://geo.example/s.png");
    const unset = mountContent({ contentType: "location", data: { title: "某处", latitude: 0, longitude: 0 } });
    expect(unset.find("a.fm-loc").exists()).toBe(false);
    expect(unset.find("div.fm-loc").exists()).toBe(true);
  });
  it("card → a person's card reports its user id to a host that listens", async () => {
    const opened: string[] = [];
    const w = mountContent({ contentType: "card", data: { title: "Ivy Chen", cardType: "user", id: "u2" } }, { onCardOpen: (id: string) => opened.push(id) });
    await w.get("button.fm-contact").trigger("click");
    expect(opened).toEqual(["u2"]);
    const group = mountContent({ contentType: "card", data: { title: "设计组", cardType: "group", id: "g1" } }, { onCardOpen: (id: string) => opened.push(id) });
    expect(group.find("button.fm-contact").exists()).toBe(false);
    const plain = mountContent({ contentType: "card", data: { title: "Ivy Chen", cardType: "user", id: "u2" } });
    expect(plain.find("button.fm-contact").exists()).toBe(false);
  });
  it("card → a missing discriminator never infers a person's identity", async () => {
    const opened: string[] = [];
    const w = mountContent({ contentType: "card", data: {
      title: "internal", id: "internal", userId: "u2", attributes: { cardType: "user" },
    } }, { onCardOpen: (id: string) => opened.push(id) });
    await w.get(".fm-contact.is-generic").trigger("click");
    expect(w.find("button.fm-contact").exists()).toBe(false);
    expect(w.text()).not.toContain("internal");
    expect(opened).toEqual([]);
  });
  it("card → FlareContactMessage with the payload subtitle", () => {
    const w = mountContent({ contentType: "card", data: { title: "Ivy Chen", subtitle: "设计", cardType: "user", id: "u2" } });
    expect(w.find(".fm-contact").exists()).toBe(true);
    expect(w.text()).toContain("Ivy Chen");
    expect(w.text()).toContain("设计");
  });
  it("card → a group's card is read-only and never shows its raw type", () => {
    const w = mountContent({ contentType: "card", data: { title: "设计组", cardType: "group", id: "g1", userId: "u9" } }, { onCardOpen: () => {} });
    expect(w.get(".fm-contact__kind").text()).toBe("群名片 · 仅供查看");
    expect(w.find("button.fm-contact").exists()).toBe(false);
    expect(w.text()).not.toContain("group");
    const person = mountContent({ contentType: "card", data: { title: "Ivy Chen", cardType: "user", id: "u2" } });
    expect(person.get(".fm-contact__kind").text()).toBe("个人名片");
    const unknown = mountContent({ contentType: "card", data: { title: "某张卡", cardType: "app_card_x", id: "x1" } }, { onCardOpen: () => {} });
    expect(unknown.find(".fm-contact__kind").exists()).toBe(false);
    expect(unknown.text()).not.toContain("app_card_x");
  });
  it("app_card shows the envelope title and summary without a profile action", () => {
    const w = mountContent({
      contentType: "app_card", title: "项目更新", summary: "周五交付", cardType: "user", payload: [255],
    });
    expect(w.get(".im-info-card strong").text()).toBe("项目更新");
    expect(w.get(".im-info-card p").text()).toBe("周五交付");
    expect(w.find("button").exists()).toBe(false);
  });
  it("link_card → FlareLinkCardMessage; only http(s) becomes an anchor", () => {
    const ok = mountContent({ contentType: "link_card", data: { url: "https://www.example.com/docs?x=1", title: "Docs", description: "Guide" } });
    expect(ok.find(".fm-link").exists()).toBe(true);
    expect(ok.get("a.im-link-card").attributes("rel")).toBe("noopener noreferrer");
    expect(ok.text()).toContain("example.com/docs?x=1");
    const bad = mountContent({ contentType: "link_card", data: { url: "javascript:alert(1)", title: "x" } });
    expect(bad.find("a").exists()).toBe(false);
    expect(bad.find(".fm-link").exists()).toBe(true);
  });
  it("presents the source and reading time supplied by the link preview", () => {
    const card = mountContent({ contentType: "link_card", data: {
      title: "Trail guide", url: "https://example.com/guide",
      siteName: "Field notes", readingTimeLabel: "约 1 分钟",
    } });
    expect(card.text()).toContain("Field notes");
    expect(card.text()).toContain("约 1 分钟");
    expect(card.text()).not.toContain("example.com/guide");
    expect(card.get("a.im-link-card").attributes("href")).toBe("https://example.com/guide");
  });

  it("checks address claims in the site and the title", async () => {
    const data = { title: "Node.js", description: "more.example", url: "https://nodejs.org/docs?secret=1" };
    const allowed = mountContent({ contentType: "link_card", data: { ...data, siteName: "Node.js" } });
    expect(allowed.get("a.im-link-card").attributes("href")).toBe(data.url);
    const mismatchedTitle = mountContent({ contentType: "link_card", data: { ...data, title: "other.test" } });
    expect(mismatchedTitle.find("a").exists()).toBe(false);
    expect(mismatchedTitle.text()).toContain("来源待核实");
    const blocked = mountContent({ contentType: "link_card", data: {
      url: data.url, siteName: "https://person:private@Node.js?sourceSecret=2",
    } });
    expect(blocked.find("a").exists()).toBe(false);
    expect(blocked.text()).toContain("来源待核实");
    expect(blocked.text()).not.toMatch(/person|private|sourceSecret/);
    expect(blocked.html()).not.toContain("secret=1");
    await blocked.get("button.im-link-card").trigger("click");
    const dialog = document.querySelector('[role="dialog"]')!;
    expect(dialog.textContent).toContain("显示的来源与实际目标不一致");
    expect(Array.from(dialog.querySelectorAll("dd"), d => d.textContent)).toEqual(["node.js", "nodejs.org"]);
    expect(dialog.textContent).not.toContain("secret=1");
    (dialog.querySelector("footer button") as HTMLButtonElement).click();
    await flushPromises();
    expect(document.querySelector('[role="dialog"]')).toBeNull();
  });

  it("sticker → FlareStickerMessage, plain content (no button) in the timeline", () => {
    const w = mountContent({ contentType: "sticker", data: { url: "https://cdn.example.com/s.webp" } });
    expect(w.find("div.fm-sticker").exists()).toBe(true);
    expect(w.find("button.fm-sticker").exists()).toBe(false);
  });
  it("emoji → FlareEmojiMessage bracket fallback for an unknown pack key", () => {
    const w = mountContent({ contentType: "emoji", data: { key: "no_such_pack_key_xyz" } });
    expect(w.find(".fm-emoji").exists()).toBe(true);
    expect(w.text()).toContain("[");
  });
});

describe("media bodies: File / Image / Video", () => {
  it("file → the FlareFileMessage card; the host download lifecycle drives the action", async () => {
    const w = await mountMedia(
      { contentType: "file", data: { fileName: "设计规范 v2.pdf", fileSize: 2_517_000, url: "https://cdn.example.com/a.pdf" } },
      { mediaAction: "download", mediaState: "downloading" },
    );
    const root = w.get(".fm-file");
    expect(root.get(".ic").text()).toBe("PDF");
    expect(root.classes()).toContain("fm-file--downloading");
    expect(w.text()).toContain("设计规范 v2.pdf");
    const action = w.get("button.dl");
    expect((action.element as HTMLButtonElement).disabled).toBe(true);
    expect(action.attributes("aria-label")).toBe("下载中");
    expect(action.get(".spin").attributes("aria-hidden")).toBe("true");
    expect(root.get(".bar").attributes("aria-hidden")).toBe("true");
  });
  it("file → idle with a host action emits media-action; the size is the meta line and the badge names the type", async () => {
    const w = await mountMedia(
      { contentType: "file", data: { fileName: "report.PDF", fileSize: 2_517_000, url: "https://cdn.example.com/a.pdf" } },
      { mediaAction: "download" },
    );
    expect(w.get(".fm-file .sub").text()).toBe("2.4 MB");
    expect(w.get(".fm-file .ic").text()).toBe("PDF");
    await w.get("button.dl").trigger("click");
    const content = w.findComponent(ContentView);
    expect(content.emitted("media-action")?.[0]).toEqual(["download"]);
  });
  it.each([
    ["downloaded", "已保存到本机", "openFolder"],
    ["moved", "文件已移走", "download"],
  ] as const)("file %s displays the storage state under the filename", async (state, text, action) => {
    const w = await mountMedia(
      { contentType: "file", data: { fileName: "map.pdf", fileSize: 512, url: "https://cdn.example.com/map.pdf" } },
      { mediaAction: action, mediaState: state },
    );
    expect(w.get(".fm-file .meta b + small").text()).toBe(text);
    await w.get("button.dl").trigger("click");
    expect(w.findComponent(ContentView).emitted("media-action")?.[0]).toEqual([action]);
  });
  it("file → without a host media action there is no download affordance", async () => {
    const w = await mountMedia({ contentType: "file", data: { fileName: "a.pdf", fileSize: 10, url: "https://cdn.example.com/a.pdf" } });
    expect(w.find(".fm-file").exists()).toBe(true);
    expect(w.find("button.dl").exists()).toBe(false);
  });
  it.each([1, 5])("file → shows %s GiB in GB", async (gibibytes) => {
    const w = await mountMedia(
      { contentType: "file", data: { fileName: "archive.bin", fileSize: gibibytes * 1024 ** 3, url: "https://cdn.example.com/archive.bin" } },
      { isSelf: true, mediaAction: "download" },
    );
    expect(w.get(".fm-file .sub").text()).toBe(`${gibibytes}.0 GB`);
    expect(w.get(".fm-file .ic").text()).toBe("BIN");
  });
  it("image → FlareImageMessage in flexible mode, GIF badge and caption", async () => {
    const w = await mountMedia({ contentType: "image", data: { url: "https://cdn.example.com/a.gif", mimeType: "image/gif", description: "动图" } });
    const img = w.get(".fm-img");
    expect(img.classes()).toContain("fm-img--flex");
    expect(w.get(".fm-img img").attributes("src")).toBe("https://cdn.example.com/a.gif");
    expect(w.get(".fm-img .badge").text()).toBe("GIF");
    expect(w.get(".im-media-caption").text()).toBe("动图");
  });
  it("image → a failed load becomes a retry placeholder; the next tap retries instead of opening", async () => {
    const w = await mountMedia({ contentType: "image", data: { url: "https://cdn.example.com/broken.png" } });
    await w.get(".fm-img img").trigger("error");
    expect(w.find(".fm-img img").exists()).toBe(false);
    expect(w.get(".fm-img").text()).toContain("重新加载");
    await w.get(".fm-img").trigger("click");
    expect(w.find(".fm-img img").exists()).toBe(true);
    expect(w.find(".preview-modal__body").exists()).toBe(false);
  });
  it("task → FlareTaskMessage embedded inside the business card; the box is a read-only checkbox", () => {
    const w = mountContent({ contentType: "task", data: { title: "整理评审结论并同步", status: "done", assignee: "Ivy" } });
    const root = w.get(".business-message-view--task .fm-task");
    expect(root.classes()).toContain("fm-task--embedded");
    const box = w.get(".fm-task .box");
    expect(box.element.tagName).toBe("SPAN");
    expect(box.attributes("role")).toBe("checkbox");
    expect(box.attributes("aria-checked")).toBe("true");
    expect(w.text()).toContain("整理评审结论并同步");
    expect(w.text()).toContain("done");
  });
  it("video → FlareVideoMessage with the poster and an mm:ss duration from the payload", async () => {
    const w = await mountMedia({ contentType: "video", data: { url: "https://cdn.example.com/a.mp4", coverUrl: "https://cdn.example.com/c.jpg", durationMs: 42_000 } });
    const video = w.get(".fm-video");
    expect(video.classes()).toContain("fm-video--flex");
    expect((video.element as HTMLButtonElement).disabled).toBe(false);
    expect(w.get(".fm-video img").attributes("src")).toBe("https://cdn.example.com/c.jpg");
    expect(w.get(".fm-video .dur").text()).toBe("00:42");
    expect(w.find(".im-media-caption").exists()).toBe(false);
  });
  it.each(["image", "video"])("%s → the caption follows the media frame", async (contentType) => {
    const w = await mountMedia({
      contentType,
      source: { url: "https://cdn.example.com/media" },
      cover: { url: "https://cdn.example.com/cover.jpg" },
      description: " 周末出游 ",
    });
    const frame = w.get(contentType === "image" ? ".fm-img" : ".fm-video");
    expect(frame.element.nextElementSibling).toBe(w.get(".im-media-caption").element);
    expect(w.get(".im-media-caption").text()).toBe("周末出游");
  });
});
