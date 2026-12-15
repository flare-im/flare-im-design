// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { defineComponent, h, nextTick, reactive, type Component } from "vue";
import { useFlarePlatformProvider } from '../../shared/platform/useFlarePlatform';
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import FlareMomentCard from "./FlareMomentCard.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; });

const moment = {
  id: "m1",
  author: { id: "u_lin", name: "林夏" },
  text: "周末去爬山",
  time: "10 分钟前",
  likes: [{ id: "u_zhou", name: "周屿" }, { id: "u_su", name: "苏晚晴" }],
  comments: [{ id: "c1", author: { id: "u_he", name: "何川" }, text: "带上我" }],
};

function mountCard(listeners: Record<string, (...args: unknown[]) => void>, props: Record<string, unknown> = {}, phone = false) {
  host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      useFlarePlatformProvider({ capabilities: { bottomSheet: phone } });
      return () => h(FlareMomentCard as Component, { moment, ...props, ...listeners });
    },
  }), { attachTo: document.body });
  return host;
}

const actionButtons = () => [...document.body.querySelectorAll<HTMLButtonElement>('[data-action-menu-item]')];
const actionLabels = () => actionButtons().map((button) => button.textContent?.trim());

describe("FlareMomentCard", () => {
  it('folds long posts without losing text and expands through a named control', async () => {
    const card = mountCard({}, { moment: { ...moment, text: 'Long post\n'.repeat(12) }, appearance: 'feed' });
    expect(card.get('article').classes()).toContain('flare-moment--feed');
    expect(card.get('.flare-moment__text').classes()).toContain('is-clamped');
    await card.get('.flare-moment__expand').trigger('click');
    expect(card.get('.flare-moment__expand').attributes('aria-expanded')).toBe('true');
    expect(card.get('.flare-moment__text').classes()).not.toContain('is-clamped');
  });
  it("uses full-width detailed comments and keeps the complete post expanded in detail", () => {
    const card = mountCard({}, { moment: { ...moment, text: '完整正文\n'.repeat(12) }, appearance: 'detail' });
    expect(card.find('.flare-moment__text.is-clamped').exists()).toBe(false);
    expect(card.get('.flare-moment__comments-heading').text()).toContain('评论');
    expect(card.get('.flare-comment-thread').classes()).toContain('flare-comment-thread--detail');
  });
  it("renders people and comments as text when the host does nothing with them", () => {
    const card = mountCard({ onLike: () => {} });
    expect(card.findAll("button.flare-moment__name, button.flare-moment__liker, button.flare-comment__row, button.flare-moment__avatar")).toHaveLength(0);
    expect(card.text()).toContain("周屿");
    expect(card.text()).toContain("带上我");
  });

  it("updates comment and reply availability without replacing the moment data", async () => {
    const availability = reactive({ canComment: false, canLike: false });
    const events: string[] = [];
    const card = mountCard({ onComment: () => events.push("comment"), onSelectComment: () => events.push("reply") }, availability);
    expect(card.find("button.flare-comment__row").exists()).toBe(false);
    availability.canComment = true; await nextTick();
    await card.get("button.flare-comment__row").trigger("click");
    expect(events).toEqual(["reply"]);
    availability.canComment = false; await nextTick();
    expect(card.find("button.flare-comment__row").exists()).toBe(false);
  });
  it("makes the author, likers and comments keyboard controls with names when handled", async () => {
    const events: unknown[][] = [];
    const card = mountCard({
      onSelectAuthor: (id) => events.push(["author", id]),
      onSelectLiker: (id) => events.push(["liker", id]),
      onSelectComment: (comment) => events.push(["comment", (comment as { id: string }).id]),
    });
    await card.get("button.flare-moment__name").trigger("click");
    const likers = card.findAll("button.flare-moment__liker");
    expect(likers.map((liker) => liker.text())).toEqual(["周屿", "苏晚晴"]);
    await likers[1].trigger("click");
    const row = card.get("button.flare-comment__row");
    expect(row.attributes("aria-label")).toBe("回复 何川：带上我");
    await row.trigger("click");
    await row.get(".flare-comment__name--author").trigger("click");
    expect(events).toEqual([["author", "u_lin"], ["liker", "u_su"], ["comment", "c1"], ["author", "u_he"]]);
    expect(card.get("button.flare-moment__avatar").attributes("tabindex")).toBe("-1");
  });

  // A host gates a feature by not binding its listener: like and comment follow the rule selectAuthor follows.
  it("shows 赞 and 评论 under the post only when the host takes them, never behind the more key", async () => {
    const events: string[] = [];
    const both = mountCard({ onLike: () => events.push("like"), onComment: () => events.push("comment") });
    expect(both.findAll(".flare-moment__key").map((key) => key.text())).toEqual(["赞", "评论"]);
    expect(both.find("button.flare-moment__more").exists()).toBe(false);
    await both.findAll(".flare-moment__key")[1].trigger("click");
    expect(events).toEqual(["comment"]);
    both.unmount();

    const likeOnly = mountCard({ onLike: () => {} });
    expect(likeOnly.findAll(".flare-moment__key").map((key) => key.text())).toEqual(["赞"]);
    likeOnly.unmount();
    expect(mountCard({}).find(".flare-moment__keys").exists()).toBe(false);
  });

  it("draws the author row as a 35 avatar beside the name over the time", () => {
    const card = mountCard({});
    expect(card.getComponent({ name: "FlareAvatar" }).props("size")).toBe(35);
    expect(card.get(".flare-moment__who").text()).toBe("林夏10 分钟前");
  });

  it("hides the more key when nothing is left to offer", () => {
    const bare = mountCard({});
    expect(bare.find("button.flare-moment__more").exists()).toBe(false);
    expect(bare.text()).toContain("10 分钟前");
  });

  it('shows a pressed heart with the current state and names the unlike command', async () => {
    const events: string[] = [];
    const card = mountCard({ onLike: () => events.push('like') }, { moment: { ...moment, likedBySelf: true } });
    const like = card.get('.flare-moment__key');
    expect(like.text()).toBe('已赞');
    expect(like.attributes("aria-pressed")).toBe("true");
    expect(like.attributes("title")).toBe("取消赞");
    expect(like.classes()).toContain('is-liked');
    await like.trigger('click');
    expect(events).toEqual(['like']);
  });

  it.each([true, false])("opens detail separately from photos (has text=%s)", async (hasText) => {
    const events: unknown[] = [];
    const card = mountCard({ onOpen: () => events.push("open"), onOpenImage: index => events.push(index) },
      { moment: { ...moment, text: hasText ? moment.text : "", images: [{ url: "test.jpg" }] } });
    await card.get(".flare-image-grid__cell").trigger("click");
    expect(events).toEqual([0]);
    await card.get(hasText ? "button.flare-moment__text" : "button.flare-moment__time").trigger("click");
    expect(events).toEqual([0, "open"]);
  });

  it.each([true, false])("opens a titled sheet of direct actions and separates only deletion (mine=%s)", async mine => {
    const events: string[] = [];
    const card = mountCard({ onShare: () => events.push("share") }, { canDelete: mine, canReport: !mine }, true);
    const trigger = card.get("button.flare-moment__more");
    await trigger.trigger("click");
    await nextTick();
    const sheet = document.querySelector(".flare-sheet--menu")!;
    expect(sheet.querySelector(".flare-sheet__title")?.textContent).toBe("动态选项");
    expect(sheet.querySelector(".flare-sheet__close")).toBeTruthy();
    expect(sheet.querySelector(".flare-action-menu__chevron")).toBeNull();
    expect(actionLabels()).toEqual(["分享", mine ? "删除" : "举报"]);
    expect(sheet.querySelectorAll('[role="separator"]')).toHaveLength(mine ? 1 : 0);
    expect(actionButtons()[1].classList.contains("is-danger")).toBe(mine);
    actionButtons()[0].click();
    await nextTick();
    expect(events).toEqual(["share"]);
    expect(trigger.attributes("aria-expanded")).toBe("false");
  });

  it("keeps the more key for delete or report alone", async () => {
    const own = mountCard({ onDelete: () => {} }, { canDelete: true });
    await own.get("button.flare-moment__more").trigger("click");
    expect(actionLabels()).toEqual(["删除"]);
    expect(document.body.querySelectorAll('[role="separator"]')).toHaveLength(0);
    expect(own.get("button.flare-moment__more").attributes("aria-expanded")).toBe("true");
  });

  it.each([false, true])('offers accessible actions and restores focus on Escape (phone=%s)', async (phone) => {
    const card = mountCard({ onLike: () => {} }, { canReport: true }, phone);
    const trigger = card.get<HTMLButtonElement>('button.flare-moment__more');
    trigger.element.focus();
    await trigger.trigger('click');
    await nextTick();
    expect(actionLabels()).toEqual(['举报']);
    const menu = document.body.querySelector('[role="menu"]');
    expect(Boolean(menu?.closest('[data-flare-presentation="sheet"]'))).toBe(phone);
    actionButtons()[0].dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    await nextTick();
    expect(trigger.attributes('aria-expanded')).toBe('false');
    expect(document.activeElement).toBe(trigger.element);
  });
});

it("fades only the confirmed heart and text and interrupts feedback on a remote change", async () => {
  const state = reactive({ moment: { ...moment, likedBySelf: false }, likeRevision: 0 });
  const like = vi.fn();
  const view = mountCard({ onLike: like }, state);
  const button = view.get(".flare-moment__key");
  const label = button.get(".flare-moment__like-label").element as HTMLElement;
  const cancel = vi.fn(), animate = vi.fn(() => Object.assign(new EventTarget(), { cancel }));
  Object.defineProperty(label, "animate", { value: animate });
  label.style.setProperty("--flare-transition-fast", "150ms ease");
  await button.trigger("click");
  expect(like).toHaveBeenCalledOnce();
  state.moment.likedBySelf = true; await nextTick();
  expect(animate).not.toHaveBeenCalled();
  state.likeRevision++; await nextTick();
  expect(animate).toHaveBeenCalledWith([{ opacity: "var(--flare-opacity-peer)" }, {}], { duration: 150, easing: "ease" });
  state.moment.likedBySelf = false; await nextTick();
  expect(cancel).toHaveBeenCalledOnce();
  expect(animate).toHaveBeenCalledOnce();
  expect(view.get(".flare-moment__key").element).toBe(button.element);
  expect(button.attributes("aria-pressed")).toBe("false");
});
