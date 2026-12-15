// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { h } from "vue";
import FlareInput from "../general/FlareInput.vue";
import FlareFormField from "../form/FlareFormField.vue";
import FlareAuthShell from "./FlareAuthShell.vue";

let host: ReturnType<typeof mount> | undefined;
afterEach(() => { host?.unmount(); host = undefined; });

describe("FlareAuthShell", () => {
  it("only moves the live form on a mode change and keeps input focus on copy updates", async () => {
    host = mount(FlareAuthShell, {
      attachTo: document.body,
      props: { product: "Flare", title: "Login", registering: false },
      slots: { default: '<input name="account" />' },
    });
    const field = host.get("input").element as HTMLInputElement;
    const form = host.get(".flare-auth-shell__content").element as HTMLElement;
    const animate = vi.fn((_frames: Keyframe[]) => ({ cancel: vi.fn(), addEventListener: vi.fn() }));
    Object.defineProperty(form, "animate", { value: animate });
    form.style.setProperty("--flare-transition-normal", "200ms cubic-bezier(0.22, 1, 0.36, 1)");

    await host.setProps({ title: "Register", registering: true });
    expect(animate).toHaveBeenCalledTimes(1);
    expect(animate.mock.calls[0]?.[0][0]).toMatchObject({
      translate: "0 var(--flare-size-component-register-offset)", opacity: "var(--flare-opacity-form)",
    });
    field.focus();
    await host.get("input").setValue("sample");
    await host.setProps({ title: "注册", subtitle: "提示" });
    expect(animate).toHaveBeenCalledTimes(1);
    expect(document.activeElement).toBe(field);
    await host.setProps({ title: "登录", registering: false });
    expect(animate).toHaveBeenCalledTimes(2);
    expect(animate.mock.calls[1]?.[0][0]?.translate).toBe("0 calc(-1 * var(--flare-size-component-login-offset))");
    expect(host.get("input").element).toBe(field);
    expect(field.value).toBe("sample");
  });

  it("keeps one task heading and exposes the product story", () => {
    host = mount(FlareAuthShell, {
      props: {
        product: "Flare",
        tagline: "安全 · 可靠 · 随时同步",
        headline: "连接重要的人",
        description: "消息自然衔接。",
        title: "登录",
        subtitle: "欢迎回来",
      },
      slots: { default: "表单" },
    });
    expect(host.findAll("h1")).toHaveLength(1);
    expect(host.get("h1").text()).toBe("登录");
    expect(host.text()).toContain("连接重要的人");
    expect(host.text()).toContain("表单");
  });

  it("emits back from a labelled touch target", async () => {
    host = mount(FlareAuthShell, {
      props: { product: "Flare", title: "创建账号", subtitle: "开始使用", backLabel: "返回登录" },
    });
    const back = host.get(".flare-auth-shell__back");
    expect(back.attributes("aria-label")).toBe("返回登录");
    await back.trigger("click");
    expect(host.emitted("back")).toHaveLength(1);
  });

  it("keeps task copy, utility controls and footer in the shared form region", () => {
    host = mount(FlareAuthShell, {
      props: { product: "Flare IM", title: "欢迎回来", subtitle: "登录后继续", eyebrow: "账号入口", footer: "Flare IM · 沟通空间" },
      slots: { utility: '<button type="button">语言</button>', default: '<input aria-label="账号" value="draft" />' },
    });
    expect(host.get(".flare-auth-shell__eyebrow").text()).toBe("账号入口");
    expect(host.get(".flare-auth-shell__footer").text()).toContain("沟通空间");
    expect(host.get(".flare-auth-shell__utility button").text()).toBe("语言");
    expect(host.get(".flare-auth-shell__panel").attributes("aria-labelledby")).toBe(host.get("h1").attributes("id"));
    expect(host.findAll("h1")).toHaveLength(1);
  });

  it("omits empty supporting text and story", () => {
    host = mount(FlareAuthShell, { props: { product: "Flare", title: "登录" } });
    expect(host.find(".flare-auth-shell__story").exists()).toBe(false);
    expect(host.find(".flare-auth-shell__subtitle").exists()).toBe(false);
  });

  it("adds the decorative motif and moves focus to the new task heading when the task changes", async () => {
    host = mount(FlareAuthShell, {
      attachTo: document.body,
      props: { product: "Flare IM", title: "登录", headline: "换台设备，\n接着聊。" },
    });

    expect(host.get(".flare-auth-shell__headline span + span").text()).toBe("接着聊。");
    expect(host.get(".flare-auth-shell__motif").attributes("aria-hidden")).toBe("true");
    expect(host.get("h1").attributes("tabindex")).toBe("-1");

    await host.setProps({ title: "创建账号", registering: true });
    expect(host.find(".is-registering").exists()).toBe(true);
    const heading = host.get("h1");
    expect(heading.text()).toBe("创建账号");
    expect(document.activeElement).toBe(heading.element);
  });
  it("keeps semantic required and ignores composing Enter without a second native submit", async () => {
    const submissions: string[] = [];
    host = mount(FlareAuthShell, {
      props: { product: "Flare IM", title: "登录" },
      slots: {
        notice: '<div role="status">Success</div>',
        default: () => h(FlareFormField, { required: true, label: "Password", error: "Check password" },
          () => h(FlareInput, { secure: true, revealable: true, enterkeyhint: "go", onSubmit: () => submissions.push("submit") })),
      },
    });
    expect(host.get("label").text()).toBe("Password");
    const input = host.get("input");
    expect(input.attributes("aria-required")).toBe("true");
    expect(input.attributes("aria-describedby")).toBe(host.get(".flare-form-field__error").attributes("id"));
    expect(input.attributes("enterkeyhint")).toBe("go");
    expect(host.find(".flare-form-field__req").exists()).toBe(false);
    const enter = (isComposing: boolean) => input.element.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", isComposing, cancelable: true }));
    expect(enter(true)).toBe(true);
    expect(submissions).toHaveLength(0);
    expect(enter(false)).toBe(false);
    expect(submissions).toHaveLength(1);
  });
});
