// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { nextTick } from "vue";
import { afterEach, describe, expect, it } from "vitest";
import type { FlareNavigationGroup } from "../../shared/contracts/application";
import FlareAdaptiveNavigation from "./FlareAdaptiveNavigation.vue";

const groups: readonly FlareNavigationGroup[] = [
  {
    id: "primary",
    items: [
      { id: "chats", label: "Chats", icon: "chats", badge: { kind: "count", count: 3, label: "3 unread conversations" } },
      { id: "search", label: "Search", icon: "search", disabled: true },
      { id: "media", label: "Media", icon: "image" },
    ],
  },
  {
    id: "utilities",
    items: [{ id: "settings", label: "Settings", icon: "settings" }],
  },
];

afterEach(() => {
  document.body.innerHTML = "";
});

describe("FlareAdaptiveNavigation", () => {
  it("renders an accessible icon-only rail with trailing utilities", async () => {
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups,
        activeId: "chats",
        responsiveMode: "desktop",
        presentation: "rail",
        label: "Flare IM navigation",
      },
    });

    expect(wrapper.get("nav").attributes("data-presentation")).toBe("rail");
    expect(wrapper.get("nav").attributes("aria-label")).toBe("Flare IM navigation");
    expect(wrapper.findAll('[role="group"]')[1].classes()).toContain("is-trailing");

    const buttons = wrapper.findAll("button");
    expect(buttons[0].attributes("aria-current")).toBe("page");
    // An entry that is still the kit's own default (same id and same default label) reads from the
    // strings table, so a Chinese-first app does not show an English rail; a host's own wording stays.
    expect(buttons[0].attributes("aria-label")).toBe("消息");
    expect(buttons[0].attributes("title")).toBe("消息");
    expect(buttons[0].get(".flare-adaptive-navigation__label").text()).toBe("消息");
    expect(buttons[2].get(".flare-adaptive-navigation__label").text()).toBe("Media");

    await buttons[0].trigger("click");
    expect(wrapper.emitted("navigate")).toEqual([["chats"]]);
    wrapper.unmount();
  });

  it("routes a plain rail action straight back, and anchors a menu on one that carries items", async () => {
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups,
        activeId: "chats",
        responsiveMode: "desktop",
        presentation: "rail",
        identity: { userId: "u1", displayName: "QA Bob" },
        actions: [
          {
            id: "newChat",
            label: "新建",
            icon: "add",
            menu: [{ id: "new:start", label: "发起聊天" }, { id: "new:addFriend", label: "加好友" }],
          },
          { id: "search", label: "搜索", icon: "search" },
        ],
      },
    });

    const actions = wrapper.findAll(".flare-navigation-rail-header__action");
    expect(actions).toHaveLength(2);

    // 没菜单的那个:点一下就把 id 交回宿主。
    await actions[1].trigger("click");
    expect(wrapper.emitted("navigate")).toEqual([["search"]]);

    // 带菜单的那个:点开的是菜单,不是一次 navigate —— 宿主收到的是菜单里选中的那一条。
    await actions[0].trigger("click");
    await nextTick();
    const entry = [...document.body.querySelectorAll("button, [role=menuitem]")]
      .find((node) => node.textContent?.includes("加好友"));
    expect(entry).toBeTruthy();
    (entry as HTMLElement).click();
    await nextTick();
    expect(wrapper.emitted("navigate")).toEqual([["search"], ["new:addFriend"]]);
    wrapper.unmount();
  });

  it("draws the rail header in the P2-7 order: avatar, brand ＋, search, a short divider, then the roots", async () => {
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups,
        activeId: "chats",
        responsiveMode: "desktop",
        presentation: "rail",
        identity: { userId: "u1", displayName: "QA Bob", accessibilityLabel: "QA Bob, my profile" },
        actions: [
          { id: "new", label: "新建", icon: "add", menu: [{ id: "new:start", label: "发起聊天" }] },
          { id: "search", label: "全局搜索 ⌘K", accessibilityLabel: "搜索", icon: "search" },
        ],
        searchAction: "search",
        newAction: "new",
      },
    });
    const header = wrapper.get(".flare-navigation-rail-header");
    expect([...header.element.children].map((node) => node.className.split(" ")[0])).toEqual([
      "flare-navigation-rail-header__identity",
      "flare-navigation-rail-header__action",
      "flare-navigation-rail-header__action",
      "flare-navigation-rail-header__divider",
    ]);
    // 头像是这一段里最大的东西(avatarSize),它是「谁在用」,不是又一个动作图标。
    const identity = header.get(".flare-navigation-rail-header__identity");
    expect(identity.get(".im-avatar").attributes("style")).toContain("44px");
    expect(identity.attributes("aria-label")).toBe("QA Bob, my profile");
    // ＋ 是品牌实色圆;搜索是普通图标,带快捷键;两者都没有标签行。
    const [create, search] = header.findAll(".flare-navigation-rail-header__action");
    expect(create.classes()).toContain("is-new");
    expect(create.find(".flare-navigation-rail-header__new").exists()).toBe(true);
    expect(search.find(".flare-navigation-rail-header__new").exists()).toBe(false);
    expect(search.attributes("aria-label")).toBe("搜索");
    expect(search.attributes("aria-keyshortcuts")).toBe("Control+K Meta+K");
    expect(header.find(".flare-adaptive-navigation__label").exists()).toBe(false);

    // 悬停或聚焦时提示名字:头像是姓名,搜索是带快捷键的那句。
    await identity.trigger("focus");
    expect(document.body.querySelector('[role="tooltip"]')?.textContent).toBe("QA Bob");
    await identity.trigger("blur");
    expect(document.body.querySelector('[role="tooltip"]')).toBeNull();
    await search.trigger("mouseenter");
    expect(document.body.querySelector('[role="tooltip"]')?.textContent).toBe("全局搜索 ⌘K");
    await search.trigger("mouseleave");
    await identity.trigger("click");
    expect(wrapper.emitted("navigate")?.[0]?.[0]).toBe("profile");
    wrapper.unmount();
  });

  it("opens the ＋ menu for the shell's new shortcut with focus on ＋, so Escape returns there", async () => {
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups,
        activeId: "chats",
        responsiveMode: "desktop",
        presentation: "rail",
        actions: [{ id: "new", label: "新建", icon: "add", menu: [{ id: "new:start", label: "发起聊天" }] }],
        newAction: "new",
      },
    });
    const vm = wrapper.vm as unknown as { openMenu(id: string): Promise<boolean> };
    expect(await vm.openMenu("missing")).toBe(false);
    const create = wrapper.get('[data-rail-action="new"]');
    expect(await vm.openMenu("new")).toBe(true);
    await nextTick();
    await nextTick();
    expect(create.classes()).toContain("is-open");
    expect(document.body.querySelector('[role="menuitem"]')?.textContent).toContain("发起聊天");
    (document.activeElement as HTMLElement).dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    await nextTick();
    await nextTick();
    expect(create.classes()).not.toContain("is-open");
    expect(document.activeElement).toBe(create.element);
    wrapper.unmount();
  });

  it("moves vertical keyboard focus across groups and skips disabled items", async () => {
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups,
        activeId: "chats",
        responsiveMode: "desktop",
        presentation: "rail",
      },
    });
    const buttons = wrapper.findAll("button");

    (buttons[0].element as HTMLButtonElement).focus();
    await buttons[0].trigger("keydown", { key: "ArrowDown" });
    await nextTick();
    expect(document.activeElement).toBe(buttons[2].element);

    await buttons[2].trigger("keydown", { key: "End" });
    expect(document.activeElement).toBe(buttons[3].element);
    wrapper.unmount();
  });

  it("draws an item with an href as a real link: a plain click routes in place, a modified click is the browser's", async () => {
    const linked: readonly FlareNavigationGroup[] = [
      {
        id: "console",
        label: "Users",
        items: [
          { id: "im-users", label: "Users", icon: "people", href: "/apps/app_1/users" },
          { id: "im-groups", label: "Groups", icon: "group", href: "/apps/app_1/groups", disabled: true },
          { id: "im-messages", label: "Messages", icon: "comment", href: "/apps/app_1/messages" },
        ],
      },
    ];
    const wrapper = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: { groups: linked, activeId: "im-users", responsiveMode: "desktop", presentation: "expandedSidebar" },
    });
    const users = wrapper.get('a[href="/apps/app_1/users"]');
    expect(users.attributes("aria-current")).toBe("page");
    expect(users.attributes("type")).toBeUndefined();
    expect(users.attributes("disabled")).toBeUndefined();
    // A disabled destination is not a link anyone can open.
    const groupsItem = wrapper.get('button[aria-label="Groups"]');
    expect(groupsItem.attributes("disabled")).toBeDefined();
    expect(groupsItem.attributes("href")).toBeUndefined();

    const plain = new MouseEvent("click", { bubbles: true, cancelable: true, button: 0 });
    users.element.dispatchEvent(plain);
    expect(plain.defaultPrevented).toBe(true);
    expect(wrapper.emitted("navigate")).toEqual([["im-users"]]);

    for (const init of [{ metaKey: true }, { ctrlKey: true }, { shiftKey: true }, { button: 1 }]) {
      const modified = new MouseEvent("click", { bubbles: true, cancelable: true, button: 0, ...init });
      users.element.dispatchEvent(modified);
      expect(modified.defaultPrevented).toBe(false);
    }
    expect(wrapper.emitted("navigate")).toHaveLength(1);

    // An href the gate refuses is never drawn: the item falls back to a button that still navigates.
    const hostile = mount(FlareAdaptiveNavigation, {
      attachTo: document.body,
      props: {
        groups: [{ id: "x", items: [{ id: "evil", label: "Evil", href: "javascript:alert(1)" }, { id: "escape", label: "Escape", href: "//evil.example/x" }] }],
        activeId: "",
        responsiveMode: "desktop",
        presentation: "expandedSidebar",
      },
    });
    expect(hostile.findAll("a")).toHaveLength(0);
    await hostile.get('button[aria-label="Evil"]').trigger("click");
    expect(hostile.emitted("navigate")).toEqual([["evil"]]);
    hostile.unmount();

    // Arrow keys walk links like buttons and skip the disabled one.
    (users.element as HTMLElement).focus();
    await users.trigger("keydown", { key: "ArrowDown" });
    await nextTick();
    expect(document.activeElement).toBe(wrapper.get('a[href="/apps/app_1/messages"]').element);
    await wrapper.get('a[href="/apps/app_1/messages"]').trigger("keydown", { key: "Home" });
    expect(document.activeElement).toBe(users.element);
    wrapper.unmount();
  });
});
