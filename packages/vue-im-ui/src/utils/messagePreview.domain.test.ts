import { expect, it, vi } from "vitest";
import { displayTextFromStoredPreview } from "./messagePreview";

it("localizes a recalled conversation preview without exposing its previous text", () => {
  const token = JSON.stringify({ k: "im.preview.system", a: { ek: "message.recalled" } });
  expect(displayTextFromStoredPreview(token, "zh-CN")).toBe("消息已撤回");
  expect(displayTextFromStoredPreview(token, "en-US")).toBe("Message recalled");
});
it("delegates only system catalog keys and preserves parameters and the fallback", () => {
  const resolveSystemText = vi.fn(() => "Translated event");
  const inner = { k: "im.preview.notification", a: { ik: "im.event", p: { name: "Alice" }, fb: "fallback" } };
  expect(displayTextFromStoredPreview(JSON.stringify({ k: "im.preview.quote", a: { inner } }), "en-US", { resolveSystemText })).toBe("Translated event");
  expect(resolveSystemText).toHaveBeenCalledWith("im.event", { name: "Alice" }, "fallback");
  expect(displayTextFromStoredPreview(JSON.stringify({ k: "im.preview.user_text", a: { t: "hello" } }), "en-US", { resolveSystemText })).toBe("hello");
  expect(resolveSystemText).toHaveBeenCalledTimes(1);
  expect(displayTextFromStoredPreview(JSON.stringify(inner), "en-US")).toBe("fallback");
});
it("reads a plugin card line in the reader's language and falls back to the stored one", () => {
  const pv = { "": "[通话] 语音通话 · 已拒绝", "zh-CN": "[通话] 语音通话 · 已拒绝", "en-US": "[Call] Voice call · Declined" };
  const token = JSON.stringify({ k: "im.preview.custom", a: { d: "[Flare Calls] 语音通话", pv } });
  expect(displayTextFromStoredPreview(token, "en-US")).toBe("[Call] Voice call · Declined");
  expect(displayTextFromStoredPreview(token, "en-GB")).toBe("[Call] Voice call · Declined");
  expect(displayTextFromStoredPreview(token, "zh-CN")).toBe("[通话] 语音通话 · 已拒绝");
  expect(displayTextFromStoredPreview(token, "ja-JP")).toBe("[通话] 语音通话 · 已拒绝");
  const old = JSON.stringify({ k: "im.preview.custom", a: { d: "[Flare Calls] 语音通话" } });
  expect(displayTextFromStoredPreview(old, "en-US")).toBe("[Flare Calls] 语音通话");
});
