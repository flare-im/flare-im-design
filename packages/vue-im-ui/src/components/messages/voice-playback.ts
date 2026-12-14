import { inject, provide, ref, type InjectionKey } from "vue";

/** A timeline owns one active voice, including a paused or still loading message. */
function voicePlayback() {
  let stop: (() => void) | undefined;
  return {
    speed: ref(1),
    select(next: () => void) {
      if (stop === next) return;
      stop?.();
      stop = next;
    },
    owns(candidate: () => void) { return stop === candidate; },
    release(candidate: () => void) {
      if (stop === candidate) stop = undefined;
    },
  };
}

const playbackKey: InjectionKey<ReturnType<typeof voicePlayback>> = Symbol("voice-playback");

export function provideVoicePlayback() {
  provide(playbackKey, voicePlayback());
}

export function useVoicePlayback() {
  return inject(playbackKey, voicePlayback, true);
}
