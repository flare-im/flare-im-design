// @vitest-environment happy-dom
import { mount } from "@vue/test-utils";
import { describe, expect, it } from "vitest";
import { defineComponent, h, type Component } from "vue";
import { useFlareI18nProvider } from "../../shared/i18n/useFlareI18n";
import MessageMeta from "./MessageMeta.vue";
import MessageStatus from "./MessageStatus.vue";

function mountWithI18n(component: Component, props: Record<string, unknown>) {
  const host = mount(defineComponent({
    setup() {
      useFlareI18nProvider("zh-CN");
      return () => h(component, props);
    },
  }));
  return host.findComponent(component);
}

describe("MessageStatus", () => {
  it("draws sent as one check and read as the double check: no delivered glyph", () => {
    const sent = mountWithI18n(MessageStatus, { status: "sent" });
    const read = mountWithI18n(MessageStatus, { status: "read" });
    expect(sent.find("svg.message-double-check").exists()).toBe(false);
    expect(sent.find("svg.status-one-check").exists()).toBe(true);
    expect(sent.get(".status-sent").attributes("title")).toBe("已发送");
    expect(read.find("svg.message-double-check").exists()).toBe(true);
    expect(read.attributes("aria-label")).toBe("对方已读");
    expect(read.get(".status-read").attributes("title")).toBe("对方已读");
  });

  it("draws pending as three dots and sending as a static clock (P5-5)", () => {
    const pending = mountWithI18n(MessageStatus, { status: "pending" });
    const sending = mountWithI18n(MessageStatus, { status: "sending" });
    expect(pending.findAll(".status-pending circle")).toHaveLength(3);
    expect(pending.attributes("aria-label")).toBe("等待发送");
    expect(sending.find(".status-progress svg").exists()).toBe(true);
    expect(sending.find(".rotating").exists()).toBe(false);
    expect(sending.attributes("aria-label")).toBe("发送中");
  });

  it("emits resend only from the failed control", async () => {
    const wrapper = mountWithI18n(MessageStatus, {
      status: "failed",
      onResend: () => {},
    });
    await wrapper.find("button").trigger("click");
    expect(wrapper.emitted("resend")).toHaveLength(1);
  });

  it("keeps failed passive without a resend listener", () => {
    const wrapper = mountWithI18n(MessageStatus, { status: "failed" });
    expect(wrapper.find("button").exists()).toBe(false);
    expect(wrapper.attributes("aria-label")).toBe("发送失败，重试");
  });

  it("maps the outgoing tone contract to the tokenized CSS class", () => {
    const sent = mountWithI18n(MessageStatus, { status: "sent", tone: "onOutgoing" });
    const read = mountWithI18n(MessageStatus, { status: "read", tone: "onOutgoing" });
    const failed = mountWithI18n(MessageStatus, { status: "failed", tone: "onOutgoing" });

    expect(sent.classes()).toContain("message-status--on-outgoing");
    expect(read.classes()).toContain("message-status--on-outgoing");
    expect(failed.classes()).toContain("message-status--failed");
    expect(sent.classes()).not.toContain("message-status--onOutgoing");
  });
});

describe("MessageMeta", () => {
  it("composes timestamp, edited, ephemeral, and receipt regions", () => {
    const wrapper = mountWithI18n(MessageMeta, {
      timestamp: "14:32",
      edited: true,
      ephemeral: "burnAfterRead",
      status: "read",
    });
    expect(wrapper.text()).toContain("14:32");
    expect(wrapper.text()).toContain("已编辑");
    expect(wrapper.text()).toContain("阅后即焚");
    expect(wrapper.findComponent(MessageStatus).exists()).toBe(true);
  });

  it("does not expose an outgoing receipt when status is absent", () => {
    const wrapper = mountWithI18n(MessageMeta, { timestamp: "14:32" });
    expect(wrapper.findComponent(MessageStatus).exists()).toBe(false);
  });

  it("uses the outgoing metadata color class for time and receipts", () => {
    const wrapper = mountWithI18n(MessageMeta, {
      timestamp: "14:32",
      status: "read",
      tone: "onOutgoing",
    });

    expect(wrapper.classes()).toContain("message-meta-row--on-outgoing");
    expect(wrapper.classes()).not.toContain("message-meta-row--onOutgoing");
    expect(wrapper.findComponent(MessageStatus).classes()).toContain("message-status--on-outgoing");
  });
});
