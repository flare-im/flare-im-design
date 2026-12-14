<script setup lang="ts">
import { computed, inject } from "vue";
import { flareRichSpoilerCover, type FlareRichRun } from "../../../utils/richDoc";
import { linkMismatch, safeExternalUrl } from "../../../shared/contracts/url-safety";
import FlareBlockedLink from "./FlareBlockedLink.vue";
import {
  hasEmojiPackAssetKey,
  resolveEmojiPackAssetUrlByKey,
  splitPlainTextForEmojiDisplay,
} from "../../composer/ComposerEmojiStickerPopover/composerEmojiAssets";
import { formatEmojiPackBracket } from "../../../utils/emojiPackI18n";
import FrozenStickerThumb from "../../composer/FrozenStickerThumb/index.vue";
import { FLARE_RICH_DOC_SPOILERS } from "./richDocContext";

/** The runs of one paragraph or heading: marks, code, links, mentions, emoji and covered spoilers. */
const props = defineProps<{ runs: readonly FlareRichRun[]; self: boolean }>();
const spoilers = inject(FLARE_RICH_DOC_SPOILERS, null);

const has = (run: FlareRichRun, mark: string) => run.marks?.includes(mark as never) === true;
const covered = (run: FlareRichRun) => has(run, "spoiler") && spoilers?.revealed.value !== true;
const packEmoji = (run: FlareRichRun) => (run.emoji && hasEmojiPackAssetKey(run.emoji) ? run.emoji : null);
/**
 * A text run that carries `[key]` emoji-pack tokens draws each known one as its inline image, as a plain
 * text body does (`PlainTextEmojiRich`). The core's Markdown normaliser stores the composer's `[key]` as
 * literal text rather than an `emoji` run, so without this the same emoji a plain message draws would read
 * as `[angry_face]` once the message is rich text. Unknown keys stay the words they are.
 */
const TOKEN_RE = /\[[a-z][a-z0-9_]*\]/;
type SplitPart = ReturnType<typeof splitPlainTextForEmojiDisplay>[number];
type RunSegment = { kind: "text"; text: string } | Extract<SplitPart, { kind: "emoji" }>;
const segments = (run: FlareRichRun): RunSegment[] | null => {
  if (run.code || packEmoji(run) || !TOKEN_RE.test(run.text)) return null;
  const out: RunSegment[] = [];
  for (const part of splitPlainTextForEmojiDisplay(run.text)) {
    if (part.kind === "emoji") { out.push(part); continue; }
    const text = part.kind === "text" ? part.text : `[${part.key}]`;
    const last = out[out.length - 1];
    if (last?.kind === "text") last.text += text;
    else out.push({ kind: "text", text });
  }
  return out.some((part) => part.kind === "emoji") ? out : null;
};
/** Formatting can split a site name across runs. Compare each contiguous link once, using only visible text. */
const drawn = computed(() => {
  const runs = props.runs;
  const result = [];
  for (let start = 0; start < runs.length;) {
    const link = runs[start]!.link;
    let end = start + 1;
    while (end < runs.length && runs[end]!.link === link) end++;
    const href = link ? safeExternalUrl(link) : null;
    const label = href ? runs.slice(start, end).map(run => covered(run) ? "" : run.text).join("") : "";
    const mismatch = linkMismatch(href, label);
    for (; start < end; start++) {
      const run = runs[start]!;
      result.push({ run, parts: segments(run), href: mismatch ? null : href, mismatch });
    }
  }
  return result;
});
const markClasses = (run: FlareRichRun) => ({
  "is-bold": has(run, "bold"),
  "is-italic": has(run, "italic"),
  "is-underline": has(run, "underline"),
  "is-strike": has(run, "strike"),
});
</script>

<template>
  <template v-for="({ run, parts, href, mismatch }, index) in drawn" :key="index">
    <span
      v-if="covered(run)"
      class="fm-rich__spoiler"
      role="button"
      tabindex="0"
      data-flare-spoiler
      :aria-label="spoilers?.label.value"
    >{{ flareRichSpoilerCover(run.text) }}</span>
    <component
      :is="mismatch ? FlareBlockedLink : href ? 'a' : 'span'"
      v-else
      v-bind="mismatch ? { mismatch } : {}"
      class="fm-rich__run"
      :class="[markClasses(run), { 'is-link': href || mismatch, 'is-mention': run.mention !== undefined, 'is-self': self }]"
      :href="href ?? undefined"
      :target="href ? '_blank' : undefined"
      :rel="href ? 'noopener noreferrer' : undefined"
    >
      <code v-if="run.code" class="fm-rich__code">{{ run.text }}</code>
      <FrozenStickerThumb
        v-else-if="packEmoji(run)"
        class="fm-rich__emoji"
        :load-src="() => resolveEmojiPackAssetUrlByKey(packEmoji(run)!).then((url) => url ?? '')"
        :alt="formatEmojiPackBracket(packEmoji(run)!)"
        :em-size="1.3"
        object-fit="contain"
      />
      <template v-else-if="parts">
        <template v-for="(segment, at) in parts" :key="at">
          <FrozenStickerThumb
            v-if="segment.kind === 'emoji'"
            class="fm-rich__emoji"
            :load-src="segment.loadUrl"
            :alt="formatEmojiPackBracket(segment.key)"
            :em-size="1.3"
            object-fit="contain"
          />
          <template v-else>{{ segment.text }}</template>
        </template>
      </template>
      <template v-else>{{ run.text }}</template>
    </component>
  </template>
</template>

<style scoped>
.fm-rich__run.is-bold { font-weight: 700; }
.fm-rich__run.is-italic { font-style: italic; }
.fm-rich__run.is-underline { text-decoration: underline; }
.fm-rich__run.is-strike { text-decoration: line-through; }
.fm-rich__run.is-underline.is-strike { text-decoration: underline line-through; }
.fm-rich__run.is-link {
  color: inherit;
  text-decoration: underline;
  text-underline-offset: 2px;
}
/* A mention reads as a name, as it does in a text body: accent colour and weight when incoming. */
.fm-rich__run.is-mention { color: var(--flare-color-primary-text); font-weight: 500; }
.fm-rich__run.is-mention.is-self { color: inherit; font-weight: 600; }
.fm-rich__code {
  padding: 0 var(--flare-size-spacing-2xs);
  border-radius: var(--flare-size-radius-xs);
  background: color-mix(in srgb, currentColor 10%, transparent);
  font-family: var(--flare-component-font-family-mono);
  font-size: 0.92em;
}
.fm-rich__emoji {
  display: inline-block;
  vertical-align: middle;
}
/* Covered: a ground in the text colour over blank space as wide as the words, which are not drawn at all. */
.fm-rich__spoiler {
  border-radius: var(--flare-size-radius-xs);
  background: currentColor;
  cursor: pointer;
  user-select: none;
}
.fm-rich__spoiler:focus-visible { outline: 2px solid var(--flare-color-border-selected); outline-offset: 2px; }
</style>
