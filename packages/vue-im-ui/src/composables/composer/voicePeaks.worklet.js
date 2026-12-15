// Read the microphone on the audio thread. Only absolute peaks leave this processor.
class VoicePeaks extends AudioWorkletProcessor {
  active = false;
  count = 0;
  peak = 0;
  constructor() {
    super();
    this.port.onmessage = event => { this.active = event.data; };
  }
  process([input]) {
    if (!this.active || !input?.[0]) return true;
    for (const sample of input[0]) {
      this.peak = Math.max(this.peak, Math.min(1, Math.abs(sample)));
      if (++this.count === Math.round(sampleRate / 10)) {
        this.port.postMessage(this.peak);
        this.count = this.peak = 0;
      }
    }
    return true;
  }
}
registerProcessor("flare-voice-peaks", VoicePeaks);
