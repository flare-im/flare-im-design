import { beforeEach, describe, expect, it, vi } from "vitest";
import type { FlareUpdateInstaller, UpdateStatus } from "@flare-im/core-web-update";
import type { EventSubscription, ExtensionEvent, NativeBridge, NativeCallDescriptor } from "@flare-im/core-sdk";
import { applyFlareResourceOverlay } from "@flare-im/design-vue/i18n";
import { createUpdateState } from "../src/composables/update";

vi.mock("@flare-im/design-vue/i18n", () => ({ applyFlareResourceOverlay: vi.fn() }));

const applyOverlay = vi.mocked(applyFlareResourceOverlay);

beforeEach(() => {
  applyOverlay.mockReset();
});

const pack = { id: "app-strings", kind: "strings", packVersion: 3, contentJson: "{}" };

const status =(overrides: Partial<UpdateStatus> = {}): UpdateStatus => ({
  state: "available",
  current: { version: "1.0.0", build: 1, channel: "stable", distribution: "web" },
  release: {
    releaseId: "rel_1",
    version: "2.0.0",
    build: 2,
    notes: [],
    mandatory: false,
    recommended: false,
    kind: "webBundle",
  },
  prompt: "sheet",
  blockUi: false,
  readOnly: false,
  ...overrides,
});

function fakeSdk(initial: UpdateStatus) {
  let current = initial;
  const events: Array<(event: ExtensionEvent) => void> = [];
  const session: Array<() => void> = [];
  let nextSubscription = 0;
  const answer = async () => current;
  const update = {
    getState: vi.fn(answer),
    setLocale: vi.fn(answer),
    check: vi.fn(answer),
    download: vi.fn(answer),
    install: vi.fn(async () => ({ kind: "desktopUpdater", version: "2.0.0" })),
    reportInstall: vi.fn(answer),
    defer: vi.fn(answer),
    skip: vi.fn(answer),
    markPrompted: vi.fn(answer),
    getResources: vi.fn(async (): Promise<unknown> => ({ packs: [pack] })),
    onState: vi.fn((listener: (event: ExtensionEvent) => void): EventSubscription => {
      events.push(listener);
      return { id: ++nextSubscription, unsubscribe: () => { events.splice(events.indexOf(listener), 1); } };
    }),
  };
  const routes: Record<string, (request?: unknown) => unknown> = {
    "update.get_state": update.getState,
    "update.set_locale": update.setLocale,
    "update.check": update.check,
    "update.download": update.download,
    "update.install": update.install,
    "update.report_install": update.reportInstall,
    "update.defer": update.defer,
    "update.skip": update.skip,
    "update.mark_prompted": update.markPrompted,
    "update.get_resources": update.getResources,
  };
  const bridge: NativeBridge = {
    async invoke<T>({ operation }: NativeCallDescriptor, request?: unknown): Promise<T> {
      const handler = routes[operation];
      if (!handler) throw new Error(`unexpected update operation ${operation}`);
      return await handler(request) as T;
    },
  };
  const sdk = {
    bridge,
    events: {
      onExtensionEvent: update.onState,
      onLoginSucceeded: vi.fn((listener: () => void) => {
        session.push(listener);
        return { unsubscribe: () => { session.splice(session.indexOf(listener), 1); } };
      }),
    },
  };
  return {
    sdk: sdk as never,
    update,
    set: (next: UpdateStatus) => { current = next; },
    emit: (next: UpdateStatus) => {
      for (const listener of events) listener({ source: "update", eventType: "update.state", payload: { ...next } });
    },
    signIn: () => { for (const listener of session) listener(); },
  };
}

const installer: FlareUpdateInstaller = { execute: async () => ({ outcome: "completed" }) };

function host(fake: ReturnType<typeof fakeSdk>, openUrl = vi.fn()) {
  return {
    openUrl,
    state: createUpdateState({ sdk: async () => fake.sdk, createInstaller: () => installer, openUrl, onError: () => undefined }),
  };
}

describe("the business update state", () => {
  it("reads the state at start and follows update://state", async () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);

    await state.start();
    expect(state.status.value?.state).toBe("available");
    expect(state.promptView.value?.form).toBe("sheet");

    fake.emit(status({ prompt: "badge" }));
    expect(state.promptView.value).toBeNull();
    expect(state.badge.value).toBe(true);
  });

  it("reads again at sign-in, and when asked after a refused sign-in", async () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);
    await state.start();

    fake.signIn();
    await vi.waitFor(() => expect(fake.update.getState).toHaveBeenCalledTimes(2));

    fake.set(status({ state: "required", readOnly: true, prompt: "modal", release: undefined }));
    state.refresh();
    await vi.waitFor(() => expect(state.readOnly.value).toBe(true));
  });

  it("starts once however often it is asked, and again after a failure", async () => {
    const fake = fakeSdk(status());
    fake.update.getState.mockRejectedValueOnce(new Error("no client"));
    const { state } = host(fake);

    await state.start();
    expect(state.status.value).toBeNull();

    await Promise.all([state.start(), state.start()]);
    expect(fake.update.onState).toHaveBeenCalledTimes(2);
    expect(state.status.value?.state).toBe("available");
  });

  it("does nothing before it started", () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);

    state.later();
    state.markPrompted("sheet");

    expect(fake.update.defer).not.toHaveBeenCalled();
    expect(fake.update.markPrompted).not.toHaveBeenCalled();
  });

  it("hands the app's language over, also one it heard before it started", async () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);

    state.setLocale("zh-CN");
    expect(fake.update.setLocale).not.toHaveBeenCalled();

    await state.start();
    await vi.waitFor(() => expect(fake.update.setLocale).toHaveBeenCalledWith({ locale: "zh-CN" }));

    state.setLocale("en-US");
    await vi.waitFor(() => expect(fake.update.setLocale).toHaveBeenLastCalledWith({ locale: "en-US" }));
  });

  it("carries the prompt's answers to the controller", async () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);
    await state.start();

    state.markPrompted("sheet");
    state.skip();
    state.later();
    await vi.waitFor(() => expect(fake.update.defer).toHaveBeenCalled());

    expect(fake.update.markPrompted).toHaveBeenCalledWith({ build: 2, form: "sheet" });
    expect(fake.update.skip).toHaveBeenCalledWith({ build: 2 });
  });

  it("says why the check the person asked for failed, in the kit's key", async () => {
    const fake = fakeSdk(status({ error: { code: "update.manifestRejected", retryable: true } }));
    const { state } = host(fake);
    await state.start();
    expect(state.checkFailure.value).toBe("updatePrompt.failManifestRejected");

    fake.emit(status({ error: { code: "update.downloadFailed", retryable: true } }));
    expect(state.checkFailure.value).toBeNull();
  });

  it("opens the fallback address only when there is one", async () => {
    const fake = fakeSdk(status({ error: { code: "update.installFailed", retryable: true, fallbackUrl: "https://example.com/get" } }));
    const { state, openUrl } = host(fake);
    await state.start();

    state.openFallback();
    expect(openUrl).toHaveBeenCalledWith("https://example.com/get");

    fake.emit(status());
    state.openFallback();
    expect(openUrl).toHaveBeenCalledTimes(1);
  });

  it("hands this run's packs to the kit and keeps them for the host", async () => {
    const fake = fakeSdk(status());
    const { state } = host(fake);

    await state.start();
    await vi.waitFor(() => expect(applyOverlay).toHaveBeenCalledWith([pack]));

    expect(state.resourcePacks.value).toEqual([pack]);
  });

  it("does not hold the start up for the packs", async () => {
    const fake = fakeSdk(status());
    fake.update.getResources.mockImplementationOnce(() => new Promise(() => undefined));
    const { state } = host(fake);

    await state.start();

    expect(state.status.value?.state).toBe("available");
    expect(applyOverlay).not.toHaveBeenCalled();
  });

  it("reads the packs once, after a start that went through", async () => {
    const fake = fakeSdk(status());
    fake.update.getState.mockRejectedValueOnce(new Error("no client"));
    const { state } = host(fake);

    await state.start();
    expect(fake.update.getResources).not.toHaveBeenCalled();

    await Promise.all([state.start(), state.start()]);
    await vi.waitFor(() => expect(applyOverlay).toHaveBeenCalledTimes(1));
    expect(fake.update.getResources).toHaveBeenCalledTimes(1);
  });

  it("goes on with the built-in look when the packs cannot be read", async () => {
    const fake = fakeSdk(status());
    const failure = new Error("not initialized");
    fake.update.getResources.mockRejectedValueOnce(failure);
    const onError = vi.fn();
    const state = createUpdateState({ sdk: async () => fake.sdk, createInstaller: () => installer, openUrl: vi.fn(), onError });

    await state.start();

    await vi.waitFor(() => expect(onError).toHaveBeenCalledWith(failure));
    expect(state.status.value?.state).toBe("available");
    expect(state.resourcePacks.value).toEqual([]);
    expect(applyOverlay).not.toHaveBeenCalled();
  });

  it("leaves the kit alone when this run has no packs", async () => {
    const fake = fakeSdk(status());
    fake.update.getResources.mockResolvedValueOnce({ packs: [] });
    const { state } = host(fake);

    await state.start();
    await vi.waitFor(() => expect(fake.update.getResources).toHaveBeenCalledTimes(1));

    expect(applyOverlay).not.toHaveBeenCalled();
  });
});
