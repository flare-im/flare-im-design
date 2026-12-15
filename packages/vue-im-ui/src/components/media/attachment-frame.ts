import type { ObjectDirective } from "vue";
import { playMotion, stopMotion } from "../../composables/motion";

function reveal(this: HTMLImageElement) { playMotion(this, "peer"); }
function wait(image: HTMLImageElement) {
  if (!image.complete) image.addEventListener("load", reveal, { once: true });
}
function clear(image: HTMLImageElement) {
  image.removeEventListener("load", reveal);
  stopMotion(image);
}

/** Reuse the browser's decode. A cached thumbnail appears in its final state. */
export const vAttachmentFrame: ObjectDirective<HTMLImageElement, string> = {
  mounted: wait,
  updated(image, { value, oldValue }) {
    if (oldValue === value) return;
    clear(image);
    wait(image);
  },
  beforeUnmount: clear,
};
