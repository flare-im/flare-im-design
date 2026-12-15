import { computed, inject, provide, reactive, ref, watch, type ComputedRef, type InjectionKey, type Ref } from "vue";
import { resolveMessageId, type MessageLike } from "../../shared/contracts/messageRow";
import { flareImageGalleryItems, flareImageGalleryRequest, flareImageGalleryStart, type FlareImageGalleryItem } from "../../utils/imageGallery";

/**
 * What a picture body drawn in the timeline knows about its picture: the address it resolved (empty while it
 * resolves), how the picture is saved (null when the host offers no download for it) and, once it is saved, how it
 * is shown in its folder (null until then — the preview's key is then a folder, not a second download).
 */
export interface TimelineImageEntry {
  fullUrl: string;
  thumbnail?: string;
  alt: string;
  download: (() => void) | null;
  reveal?: (() => void) | null;
  downloading: boolean;
}

/**
 * A timeline's image gallery: a picture tapped in a message list opens a full-screen preview that pages through
 * every picture of the conversation (`spec/image-gallery-vectors.json`), as they were when it opened. The picture
 * bodies tell the gallery what they resolved and how their picture is saved, so the preview neither asks the host's
 * resolver again for a picture already drawn nor offers a download its body would not. A body outside a list opens
 * its own single-picture preview.
 */
export interface TimelineImageGallery {
  /** The pictures the open gallery pages through; empty while it is closed. */
  readonly pictures: Readonly<Ref<readonly FlareImageGalleryItem[]>>;
  /** The position of the picture on screen, or null while the gallery is closed. */
  readonly position: Readonly<Ref<number | null>>;
  /** Opens the gallery at picture `index` of message `messageId`; false when that picture is not in it. */
  open(messageId: string, index: number): boolean;
  /** Shows the picture `step` places away, when there is one. */
  page(step: 1 | -1): void;
  /** Shows the picture at position `index` of the open gallery (a thumbnail was picked). */
  show(index: number): void;
  /** The message `item` belongs to, for who sent it and when (P6-9). */
  messageOf(item: FlareImageGalleryItem): MessageLike | undefined;
  close(): void;
  /** What a body drew for picture `index` of message `messageId`; undefined forgets it. */
  report(messageId: string, index: number, entry: TimelineImageEntry | undefined): void;
  /** What the body of `item` reported, if it is drawn. */
  entry(item: FlareImageGalleryItem): TimelineImageEntry | undefined;
}

const timelineImageGalleryKey: InjectionKey<TimelineImageGallery> = Symbol("flare-timeline-image-gallery");

/** The gallery of the list whose messages `messages` returns, given to the picture bodies below it. */
export function provideTimelineImageGallery(messages: () => readonly MessageLike[]): TimelineImageGallery {
  // Built from the messages only when a picture opens, and again only after they change.
  const items: ComputedRef<FlareImageGalleryItem[]> = computed(() => flareImageGalleryItems(messages()));
  const pictures = ref<readonly FlareImageGalleryItem[]>([]);
  const position = ref<number | null>(null);
  const entries = reactive(new Map<string, TimelineImageEntry>());
  // The strip exposes every thumbnail. Record stable source identities, not live reactive payloads.
  const key = (item: FlareImageGalleryItem) => JSON.stringify([item.messageId, item.index, item.kind, flareImageGalleryRequest(item)]);
  let sources: string[] = [];
  const gallery: TimelineImageGallery = {
    pictures,
    position,
    open(messageId, index) {
      const start = flareImageGalleryStart(items.value, messageId, index);
      if (start == null) return false;
      sources = items.value.map(key);
      pictures.value = items.value;
      position.value = start;
      return true;
    },
    page(step) {
      const at = position.value;
      if (at == null) return;
      const next = at + step;
      if (next >= 0 && next < pictures.value.length) position.value = next;
    },
    show(index) {
      if (position.value != null && index >= 0 && index < pictures.value.length) position.value = index;
    },
    messageOf(item) {
      return messages().find((message) => resolveMessageId(message) === item.messageId);
    },
    close() {
      sources = [];
      position.value = null;
      pictures.value = [];
    },
    report(messageId, index, entry) {
      const id = `${messageId}#${index}`;
      if (entry) entries.set(id, entry);
      else entries.delete(id);
    },
    entry(item) {
      return entries.get(`${item.messageId}#${item.index}`);
    },
  };
  watch(() => position.value == null ? null : items.value, current => {
    if (!current) return;
    const visible = new Set(current.map(key));
    if (sources.some(source => !visible.has(source))) gallery.close();
  });
  provide(timelineImageGalleryKey, gallery);
  return gallery;
}

/** The gallery of the message list a body is drawn in; null outside one. */
export function injectTimelineImageGallery(): TimelineImageGallery | null {
  return inject(timelineImageGalleryKey, null);
}
