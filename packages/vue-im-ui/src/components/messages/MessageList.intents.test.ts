// @vitest-environment happy-dom
import { flushPromises, mount } from "@vue/test-utils";
import { h, type Component } from "vue";
import { describe, expect, it, vi } from "vitest";
import FlareUiProvider from "../../design-system/provider/FlareUiProvider.vue";
import type { MessageLike } from "../../shared/contracts/messageRow";
import MessageContentView from "./MessageContentView.vue";
import MessageList from "./MessageList.vue";

// A poll's options and a task's checkbox are controls in a timeline only when the host takes the intent (R9-B8):
// `vote` with the option's index, `taskToggle` with the done state asked for. Without a listener, and while
// selecting, they are read-only.
function message(id: string, minute: number, content: Record<string, unknown>): MessageLike {
  const createdAt = 1_736_922_600_000 + minute * 60_000;
  return {
    serverId: `server-${id}`, clientMsgId: `client-${id}`, senderId: "ivy", senderDisplayName: "Ivy",
    conversationSeq: minute, createdAt, clientCreatedAt: createdAt, messageType: 1,
    content: content as MessageLike["content"], status: "read", isRecalled: false, isRead: true,
    timelineKey: `server:server-${id}`, timelineSortTs: createdAt, attributes: {},
  };
}

const poll = message("1", 0, { contentType: "vote", vote: { title: "Friday dinner", options: ["Hotpot", "BBQ", "Sushi"] } });
const task = message("2", 1, { contentType: "task", task: { title: "Send the weekly report", done: false } });

function mountList(props: Record<string, unknown>) {
  return mount(FlareUiProvider, {
    props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
    slots: { default: () => h(MessageList as Component, { currentUserId: "me", hasOlder: false, messages: [poll, task], ...props }) },
  });
}

describe("MessageList host intents", () => {
  it("stops and rewinds the previous voice before playing another, keeping the timeline speed", async () => {
    const host = mountList({ messages: [1, 2].map(i => message(String(i), i, {
      contentType: "audio", audio: { durationMs: 7000, url: `https://cdn.example/${i}.webm` },
    })) });
    try {
      await flushPromises();
      const [first, second] = host.findAll("audio").map(wrapper => wrapper.element as HTMLAudioElement);
      const buttons = host.findAll(".flare-voice-player__play");
      const events: string[] = [];
      vi.spyOn(first, "play").mockImplementation(async () => { first.dispatchEvent(new Event("play")); });
      vi.spyOn(first, "pause").mockImplementation(() => { events.push("pause first"); });
      vi.spyOn(second, "play").mockImplementation(async () => {
        events.push("play second");
        second.dispatchEvent(new Event("play"));
      });
      await buttons[0].trigger("click");
      first.currentTime = 3;
      first.dispatchEvent(new Event("timeupdate"));
      await host.findAll(".flare-voice-player__speed")[0].trigger("click");
      await buttons[1].trigger("click");
      first.dispatchEvent(new Event("play"));
      await flushPromises();
      expect(events).toEqual(["pause first", "play second"]);
      expect(first.currentTime).toBe(0);
      expect(second.playbackRate).toBe(1.5);
      expect(host.findAll(".flare-voice-player__wave")[0].classes()).not.toContain("has-progress");
    } finally { host.unmount(); }
  });

  it("reports file drops when enabled and suppresses navigation on blocked drops", async () => {
    const file = new File(["hello"], "notes.txt", { type: "text/plain" });
    const dataTransfer = { types: ["Files"], files: [file] };
    const onFilesDrop = vi.fn();
    const host = mountList({ fileDropEnabled: true, onFilesDrop });
    const timeline = host.get(".message-list-root");
    await timeline.trigger("dragenter", { dataTransfer });
    expect(host.get(".message-list__drop-hint").text()).toBe("Drop to add attachments");
    await timeline.trigger("drop", { dataTransfer });
    expect(host.find(".message-list__drop-hint").exists()).toBe(false);
    expect(onFilesDrop).toHaveBeenCalledExactlyOnceWith([file]);
    host.unmount();

    const blocked = mountList({ fileDropEnabled: true, fileDropBlocked: true, onFilesDrop });
    const blockedTimeline = blocked.get(".message-list-root");
    await blockedTimeline.trigger("dragenter", { dataTransfer });
    const drop = Object.assign(new Event("drop", { bubbles: true, cancelable: true }), { dataTransfer });
    blockedTimeline.element.dispatchEvent(drop);
    expect(drop.defaultPrevented).toBe(true);
    expect(blocked.find(".message-list__drop-hint").exists()).toBe(false);
    expect(onFilesDrop).toHaveBeenCalledTimes(1);
    blocked.unmount();
  });

  it("draws polls and tasks read-only when nobody takes the intent", async () => {
    const host = mountList({});
    await flushPromises();
    expect(host.findAll(".fm-vote button.opt")).toHaveLength(0);
    expect(host.findAll(".fm-vote .opt")).toHaveLength(3);
    expect(host.find(".fm-task button.box").exists()).toBe(false);
    expect(host.get(".fm-task .box").attributes("aria-disabled")).toBe("true");
    host.unmount();
  });

  it("hands the host the message and the option, and the done state asked for", async () => {
    const calls: unknown[] = [];
    const host = mountList({
      availableIntents: ["vote", "taskToggle"],
      onIntent: (intent: unknown) => calls.push(intent),
    });
    await flushPromises();
    const options = host.findAll(".fm-vote button.opt");
    expect(options).toHaveLength(3);
    await options[2].trigger("click");
    await host.get(".fm-task button.box").trigger("click");
    expect(calls).toEqual([
      { action: "vote", messageId: "server-1", optionIndex: 2 },
      { action: "taskToggle", messageId: "server-2", done: true },
    ]);
    host.unmount();
  });

  it("toggles the selected row instead of activating a card while selecting", async () => {
    const cardAction = vi.fn();
    const onToggleSelect = vi.fn();
    const host = mountList({ multiSelectMode: true, availableIntents: ["toggleSelect", "vote", "taskToggle"],
      onIntent: (intent: { action: string; messageId: string }) => intent.action === "toggleSelect" ? onToggleSelect(intent.messageId) : cardAction(intent) });
    await flushPromises();
    expect(host.findAll(".fm-vote button.opt")).toHaveLength(0);
    expect(host.find(".fm-task button.box").exists()).toBe(false);
    await host.get(".fm-vote").trigger("click");
    await host.get(".fm-task").trigger("click");
    expect(onToggleSelect.mock.calls).toEqual([["server-1"], ["server-2"]]);
    expect(cardAction).not.toHaveBeenCalled();
    host.unmount();
  });

  it("opens a file card's body through openFile only when the host listens, and keeps the download key", async () => {
    const file = message("3", 2, { contentType: "file", file: { fileName: "spec.pdf", fileSize: 2048, url: "https://cdn.example.com/spec.pdf" } });
    const quiet = mountList({ messages: [file] });
    await flushPromises();
    expect(quiet.find(".fm-file button.main").exists()).toBe(false);
    quiet.unmount();

    const opened: string[] = [];
    const host = mountList({ messages: [file], availableIntents: ["openFile"], onIntent: (intent: { messageId: string }) => opened.push(intent.messageId) });
    await flushPromises();
    await host.get(".fm-file button.main").trigger("click");
    expect(opened).toEqual(["server-3"]);
    host.unmount();

    const selecting = mountList({ messages: [file], multiSelectMode: true, availableIntents: ["openFile"], onIntent: () => opened.push("selecting") });
    await flushPromises();
    expect(selecting.find(".fm-file button.main").exists()).toBe(false);
    selecting.unmount();
  });

  it("gives a body outside a list the same intents", async () => {
    const votes: number[] = [];
    const done: boolean[] = [];
    const wrap = (content: MessageLike["content"], listeners: Record<string, unknown>) =>
      mount(FlareUiProvider, {
        props: { themeMode: "light", locale: "en-US", layoutMode: "pc" },
        slots: { default: () => h(MessageContentView as Component, { content, ...listeners }) },
      });
    const pollBody = wrap(poll.content, { onVote: (index: number) => votes.push(index) });
    await pollBody.findAll("button.opt")[0].trigger("click");
    const doneTask = wrap({ contentType: "task", task: { title: "Book the room", done: true } } as MessageLike["content"], {
      onTaskToggle: (value: boolean) => done.push(value),
    });
    await doneTask.get("button.box").trigger("click");
    expect(votes).toEqual([0]);
    expect(done).toEqual([false]);
    expect(wrap(poll.content, {}).findAll("button.opt")).toHaveLength(0);
  });

  it("shows a projected schedule date with no available booking action", async () => {
    const schedule = {
      ...message("schedule", 3, { contentType: "schedule", schedule: { title: "Night shift" } }),
      cardPresentation: {
        label: "Schedule", title: "Night shift", body: "03:00 – 04:00",
        date: { month: "DEC", day: "14" }, note: "Starts in 14 hours",
        actions: [{ action: "acceptSchedule", label: "Accept" }] as const,
      },
    };
    const host = mountList({ messages: [schedule], onIntent: vi.fn() });
    await flushPromises();
    expect(host.text()).toContain("DEC");
    expect(host.text()).toContain("Starts in 14 hours");
    expect(host.findAll("button").some(button => button.text() === "Accept")).toBe(false);
    host.unmount();
  });

  it("keeps a projected announcement readable and offers only an available confirmation", async () => {
    const announcement = {
      ...message("notice", 3, { contentType: "announcement", announcement: { title: "Meeting moved" } }),
      cardPresentation: {
        label: "Announcement", title: "Meeting moved", status: "Awaiting confirmation",
        actions: [{ action: "confirmAnnouncement", label: "Confirm" }],
      },
    };
    const onIntent = vi.fn();
    const host = mountList({ messages: [announcement], onIntent });
    await flushPromises();
    expect(host.text()).toContain("Awaiting confirmation");
    expect(host.findAll("button").some(button => button.text() === "Confirm")).toBe(false);
    host.unmount();

    const available = mountList({ messages: [announcement], availableIntents: ["confirmAnnouncement"], onIntent });
    await flushPromises();
    const confirm = available.findAll("button").find(button => button.text() === "Confirm");
    expect(confirm).toBeDefined();
    await confirm!.trigger("click");
    expect(onIntent).toHaveBeenCalledExactlyOnceWith({ action: "confirmAnnouncement", messageId: "server-notice" });
    available.unmount();
  });
});
