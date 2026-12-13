import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { createMeMenuState } from "../src/composables/meMenu";
import type { MeMenu, MeMenuItem } from "@flareim/im-typescript-sdk";
const item: MeMenuItem = { kind: "plugin", id: "wallet", contributionId: "wallet-entry", title: "Wallet", icon: "wallet", order: 10, target: { pluginId: "p", page: "wallet" }, summary: { operation: "balance", path: "text" } };
const menu = (items: MeMenu["items"]): MeMenu => ({ items, complete: true });
function deferred<T>() { let resolve!: (value: T) => void; const promise = new Promise<T>(r => { resolve = r; }); return { promise, resolve }; }
describe("shared me menu", () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => { vi.clearAllTimers(); vi.useRealTimers(); });
  it("recovers an incomplete catalog after IM was already ready without another lifecycle event", async () => {
    vi.useFakeTimers();
    const port = { meMenu: vi.fn().mockResolvedValueOnce({ items: [], complete: false }).mockResolvedValue(menu([item])), meMenuSummary: vi.fn().mockResolvedValue({ text: "10" }) };
    const state = createMeMenuState({ platform: "web", features: () => port });
    await state.loadMeMenu("zh-CN");
    expect(state.meMenu.value.complete).toBe(false);
    await vi.advanceTimersByTimeAsync(1000);
    expect(state.meMenu.value).toEqual(menu([item]));
    expect(port.meMenu).toHaveBeenCalledTimes(2);
    state.resetMeMenu();
  });
  it("retries a thrown read, including SDK readiness failures", async () => {
    const port = { meMenu: vi.fn().mockResolvedValue(menu([item])), meMenuSummary: vi.fn().mockResolvedValue({ text: "10" }) };
    const features = vi.fn().mockRejectedValueOnce(Error("not ready")).mockResolvedValue(port);
    const state = createMeMenuState({ platform: "web", features });
    await state.loadMeMenu("en-US");
    expect(state.meMenuIncomplete.value).toBe(true);
    expect(state.meMenuLoading.value).toBe(false);
    await vi.advanceTimersByTimeAsync(1000);
    expect(state.meMenu.value).toEqual(menu([item]));
    expect(state.meMenuIncomplete.value).toBe(false);
    // The subtitle is asked in the menu's language.
    expect(port.meMenuSummary).toHaveBeenCalledWith({ summary: item.summary, locale: "en-US" });
    expect(features).toHaveBeenCalledTimes(2);
  });
  it("bounds retries and permits a manual retry after exhaustion", async () => {
    const port = { meMenu: vi.fn().mockResolvedValue({ items: [], complete: false }), meMenuSummary: vi.fn() };
    const state = createMeMenuState({ platform: "tauri", features: () => port });
    await state.loadMeMenu("en-US");
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu).toHaveBeenCalledTimes(3);
    expect(state.meMenuIncomplete.value).toBe(true);
    port.meMenu.mockResolvedValue(menu([item]));
    await state.loadMeMenu("en-US");
    expect(state.meMenuIncomplete.value).toBe(false);
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu).toHaveBeenCalledTimes(4);
  });
  it("does not retry a complete menu without a wallet (disabled or unauthorized plugin)", async () => {
    const port = { meMenu: vi.fn().mockResolvedValue(menu([])), meMenuSummary: vi.fn() };
    const state = createMeMenuState({ platform: "web", features: () => port });
    await state.loadMeMenu("en-US");
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu).toHaveBeenCalledTimes(1);
    expect(state.meMenuIncomplete.value).toBe(false);
  });
  it("cancels a scheduled retry on close or logout", async () => {
    const port = { meMenu: vi.fn().mockResolvedValue({ items: [], complete: false }), meMenuSummary: vi.fn() };
    const state = createMeMenuState({ platform: "web", features: () => port });
    await state.loadMeMenu("en-US");
    state.resetMeMenu();
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu).toHaveBeenCalledTimes(1);
    expect(state.meMenuIncomplete.value).toBe(false);
    expect(state.meMenuLoading.value).toBe(false);
  });
  it("ignores an in-flight retry after reset and a new user's successful menu", async () => {
    const old = deferred<MeMenu>();
    const port = { meMenu: vi.fn().mockResolvedValueOnce({ items: [], complete: false }).mockReturnValueOnce(old.promise).mockResolvedValue(menu([])), meMenuSummary: vi.fn() };
    const state = createMeMenuState({ platform: "web", features: () => port });
    await state.loadMeMenu("zh-CN");
    await vi.advanceTimersByTimeAsync(1000);
    expect(state.meMenuLoading.value).toBe(true);
    state.resetMeMenu();
    await state.loadMeMenu("en-US");
    old.resolve(menu([item]));
    await vi.advanceTimersByTimeAsync(30_000);
    expect(state.meMenu.value).toEqual(menu([]));
    expect(state.meMenuSummaries.size).toBe(0);
    expect(port.meMenu).toHaveBeenCalledTimes(3);
  });
  it("a new locale or readiness event supersedes the old retry chain", async () => {
    const old = deferred<MeMenu>();
    const port = { meMenu: vi.fn().mockReturnValueOnce(old.promise).mockResolvedValueOnce({ items: [], complete: false }).mockResolvedValue(menu([item])), meMenuSummary: vi.fn().mockResolvedValue({ text: "10" }) };
    const state = createMeMenuState({ platform: "web", features: () => port });
    const pending = state.loadMeMenu("zh-CN"); await Promise.resolve();
    await state.loadMeMenu("en-US");
    old.resolve({ items: [], complete: false }); await pending;
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu.mock.calls.map(([request]) => request.locale)).toEqual(["zh-CN", "en-US", "en-US"]);
    expect(state.meMenu.value).toEqual(menu([item]));
  });
  it("a failed refresh marks the previous snapshot incomplete and cancels its pending retry when superseded", async () => {
    const port = { meMenu: vi.fn().mockResolvedValueOnce(menu([item])).mockRejectedValueOnce(Error("offline")).mockResolvedValue(menu([])), meMenuSummary: vi.fn().mockResolvedValue({ text: "10" }) };
    const state = createMeMenuState({ platform: "web", features: () => port });
    await state.loadMeMenu("en-US");
    await state.loadMeMenu("en-US");
    expect(state.meMenu.value.complete).toBe(false);
    expect(state.meMenuIncomplete.value).toBe(true);
    await state.loadMeMenu("zh-CN");
    await vi.advanceTimersByTimeAsync(30_000);
    expect(port.meMenu).toHaveBeenCalledTimes(3);
    expect(state.meMenu.value).toEqual(menu([]));
    expect(state.meMenuSummaries.size).toBe(0);
  });
  it("keeps settings reachable when reads fail", async () => {
    const state = createMeMenuState({ platform: "web", features: () => ({ meMenu: vi.fn().mockRejectedValue(Error("offline")), meMenuSummary: vi.fn() }) });
    await state.loadMeMenu("en-US");
    expect(state.meMenu.value.items.map(i => i.id)).toEqual(["settings"]);
    expect(state.meMenu.value.complete).toBe(false);
  });
  it("drops stale subtitles and keeps entries when a summary fails", async () => {
    const port = { meMenu: vi.fn().mockResolvedValue(menu([item])), meMenuSummary: vi.fn().mockResolvedValue({ text: "10" }) };
    const state = createMeMenuState({ platform: "tauri", features: () => port });
    await state.loadMeMenu("en-US");
    expect(port.meMenu).toHaveBeenCalledWith({ platform: "tauri", locale: "en-US" });
    expect(state.meMenuSummaries.get("wallet")).toBe("10");
    port.meMenu.mockResolvedValue(menu([{ ...item, summary: undefined }]));
    await state.loadMeMenu("en-US");
    expect(state.meMenuSummaries.size).toBe(0);
    port.meMenu.mockResolvedValue(menu([item])); port.meMenuSummary.mockRejectedValue(Error("denied"));
    await state.loadMeMenu("en-US");
    expect(state.meMenu.value.items).toEqual([item]);
    expect(state.meMenuSummaries.size).toBe(0);
  });
  it("does not restore a signed-out user's pending menu", async () => {
    const read = deferred<MeMenu>();
    const port = { meMenu: vi.fn(() => read.promise), meMenuSummary: vi.fn() };
    const state = createMeMenuState({ platform: "web", features: () => port });
    const pending = state.loadMeMenu("en-US"); await Promise.resolve();
    state.resetMeMenu(); read.resolve(menu([item])); await pending;
    expect(state.meMenu.value.items.map(i => i.id)).toEqual(["settings"]);
    expect(port.meMenuSummary).not.toHaveBeenCalled();
  });
  it("ignores a previous language's late subtitle", async () => {
    const old = deferred<{ text: string }>();
    const port = { meMenu: vi.fn().mockResolvedValue(menu([item])), meMenuSummary: vi.fn().mockReturnValueOnce(old.promise).mockResolvedValue({ text: "new" }) };
    const state = createMeMenuState({ platform: "web", features: () => port });
    const pending = state.loadMeMenu("zh-CN"); await Promise.resolve(); await Promise.resolve();
    await state.loadMeMenu("en-US"); old.resolve({ text: "old" }); await pending;
    expect(state.meMenuSummaries.get("wallet")).toBe("new");
  });
});
