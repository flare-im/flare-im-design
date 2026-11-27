import { describe, expect, it, vi } from "vitest";
import { computed } from "vue";
import type { MessageActionAvailability } from "../src/composables/forwardability";
import { createMessageForwardability } from "../src/composables/forwardability";

const answer = (canForward: boolean): MessageActionAvailability => ({
  canReply: true, canForward, canCopy: false, canEdit: false, canDelete: true, canRecall: false, canPin: true,
  canUnpin: false, canReact: true, canMultiSelect: true, canSave: false, canResend: false,
});
function deferred<T>() { let resolve!: (value: T) => void; const promise = new Promise<T>((r) => { resolve = r; }); return { promise, resolve }; }

describe("message forwardability", () => {
  it("names the messages Core says cannot be forwarded, by the id the views use", async () => {
    const actionAvailability = vi.fn(async (id: string) => (id === "s-packet" ? answer(false) : id === "gone" ? null : answer(true)));
    const state = createMessageForwardability({ messages: () => ({ actionAvailability }) });
    await state.read([
      { id: "k-text", coreId: "c-text" },
      { id: "k-packet", coreId: "s-packet" },
      { id: "k-gone", coreId: "gone" },
    ]);
    expect([...state.unforwardable.value]).toEqual(["k-packet"]);
    expect(actionAvailability).toHaveBeenCalledWith("s-packet", {
      multiSelectMode: false, isPending: false, isFailed: false, isPinned: false, isConnected: true,
    });
    // Answers are kept; a message Core did not store is asked again, and so is one whose facts moved.
    actionAvailability.mockClear();
    await state.read([
      { id: "k-text", coreId: "c-text" },
      { id: "k-packet", coreId: "s-packet" },
      { id: "k-gone", coreId: "gone" },
      { id: "k-recalled", coreId: "c-text", revision: 5 },
    ]);
    expect(actionAvailability.mock.calls.map(([id]) => id)).toEqual(["gone", "c-text"]);
    const before = state.unforwardable.value;
    await state.read([{ id: "k-text", coreId: "c-text" }]);
    expect(state.unforwardable.value).toBe(before);
  });

  it("drops what it knows, and what is in flight, on reset", async () => {
    const pending = deferred<MessageActionAvailability>();
    const actionAvailability = vi.fn(() => pending.promise);
    const state = createMessageForwardability({ messages: () => ({ actionAvailability }) });
    const read = state.read([{ id: "k-packet", coreId: "s-packet" }]);
    state.reset();
    pending.resolve(answer(false));
    await read;
    expect(state.unforwardable.value.size).toBe(0);
    await state.read([{ id: "k-packet", coreId: "s-packet" }]);
    expect([...state.unforwardable.value]).toEqual(["k-packet"]);
  });

  it("reports a failed read and keeps no answer for it", async () => {
    const onError = vi.fn();
    const state = createMessageForwardability({
      messages: () => ({ actionAvailability: vi.fn(async () => { throw new Error("core"); }) }),
      onError,
    });
    await state.read([{ id: "k-packet", coreId: "s-packet" }]);
    expect(onError).toHaveBeenCalledTimes(1);
    expect(state.unforwardable.value.size).toBe(0);
  });

  it("is the menu's availability, read reactively: a menu open when the answer lands, or changes, narrows in place", async () => {
    let canForward = true;
    const actionAvailability = vi.fn(async () => answer(canForward));
    const state = createMessageForwardability({ messages: () => ({ actionAvailability }) });
    // What an open menu holds: a computed over the menu config's availability, as the kit's message menu reads it.
    const open = computed(() => state.menuAvailability("k-packet"));
    expect(open.value).toBeNull();

    await state.read([{ id: "k-packet", coreId: "s-packet" }]);
    expect(open.value).toBeNull();
    // The message moved (recalled): Core now refuses a forward, and the open menu loses 转发 without being reopened.
    canForward = false;
    await state.read([{ id: "k-packet", coreId: "s-packet", revision: "recalled" }]);
    expect(open.value).toEqual({ canForward: false });
    // And back: the answer changes again (the message as Core stores it now), the open menu offers 转发 again.
    canForward = true;
    await state.read([{ id: "k-packet", coreId: "s-packet", revision: "edited" }]);
    expect(open.value).toBeNull();
    canForward = false;
    await state.read([{ id: "k-packet", coreId: "s-packet", revision: "recalled-again" }]);
    expect(open.value).toEqual({ canForward: false });
    state.reset();
    expect(open.value).toBeNull();
  });

  it("asks with the facts a source gives and hands its menu Core's whole answer", async () => {
    const whole = { ...answer(true), canRecall: false, canUnpin: true, canPin: false, canResend: false };
    const actionAvailability = vi.fn(async () => whole);
    const state = createMessageForwardability({ messages: () => ({ actionAvailability }) });
    const open = computed(() => state.menuAvailability("k-own"));
    await state.read([
      { id: "k-own", coreId: "c-own", revision: "sent|pinned", context: { isPinned: true, isConnected: false } },
      { id: "k-plain", coreId: "c-plain" },
    ]);
    expect(actionAvailability).toHaveBeenCalledWith("c-own", {
      multiSelectMode: false, isPending: false, isFailed: false, isPinned: true, isConnected: false,
    });
    expect(open.value).toBe(whole);
    // A source without its facts still only loses 转发 where Core refuses it.
    expect(state.menuAvailability("k-plain")).toBeNull();
    state.reset();
    expect(open.value).toBeNull();
  });

  it("reads an answer again when a menu reads it past its age, and keeps it until the new one lands", async () => {
    let clock = 1_000;
    let canRecall = true;
    const actionAvailability = vi.fn(async () => ({ ...answer(true), canRecall }));
    const state = createMessageForwardability({ messages: () => ({ actionAvailability }), maxAgeMs: 30_000, now: () => clock });
    const source = { id: "k-own", coreId: "c-own", revision: "sent", context: { isConnected: true } };
    await state.read([source]);
    const open = computed(() => state.menuAvailability("k-own"));
    expect(open.value?.canRecall).toBe(true);
    // Within its age nothing is read again.
    clock += 29_999;
    expect(state.menuAvailability("k-own")?.canRecall).toBe(true);
    await Promise.resolve();
    expect(actionAvailability).toHaveBeenCalledTimes(1);
    // Past it, a window change alone asks nothing (every loaded message would be asked again)...
    clock += 1;
    await state.read([source]);
    expect(actionAvailability).toHaveBeenCalledTimes(1);
    // ...but a menu reading the answer does; the old answer stands meanwhile.
    canRecall = false;
    expect(state.menuAvailability("k-own")?.canRecall).toBe(true);
    await vi.waitFor(() => expect(actionAvailability).toHaveBeenCalledTimes(2));
    await vi.waitFor(() => expect(open.value?.canRecall).toBe(false));
    // A moved message is asked again whatever its age.
    await state.read([{ ...source, revision: "pinned" }]);
    expect(actionAvailability).toHaveBeenCalledTimes(3);
  });
});
