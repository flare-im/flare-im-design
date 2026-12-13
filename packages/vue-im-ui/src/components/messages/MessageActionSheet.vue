<script setup lang="ts">
import { computed, ref } from "vue";
import { EllipsisHorizontalOutline } from "../../shared/icon-glyphs";
import { NIcon } from "naive-ui";
import type { MessageContextSheetModel, MessageMenuSheetItem } from "../../utils/buildMessageMenuOptions";
import { messageMenuGlyph } from "../../utils/messageMenuIcons";
import { MESSAGE_QUICK_REACTIONS } from "../../shared/constants/messageReactions";
import MessageEmojiPickerPanel from "./MessageEmojiPickerPanel.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

const props = withDefaults(defineProps<{
  model: MessageContextSheetModel;
  /** Off when the containing sheet already draws its handle (FlareBottomSheet's message variant). */
  showGrabber?: boolean;
  /** The reaction the viewer already gave: drawn with an outline. */
  selectedReaction?: string;
}>(), { showGrabber: true, selectedReaction: undefined });

// The message long-press sheet (P5-2): six reactions (and the full picker), the quick row of at most four, the
// neutral list and the red danger section (spec/message-menu-layout-vectors.json). Spec: Message/MessageActionSheet.
// Owns no positioning: MessageMenu places it in the message variant of FlareBottomSheet, whose handle it is not.
const emit = defineEmits<{
  (event: "action", key: string): void;
  (event: "react", emoji: string): void;
  (event: "emoji-expanded", expanded: boolean): void;
}>();

const emojiPanelOpen = ref(false);
const { t } = useFlareI18n();

function setEmojiPanelOpen(open: boolean): void {
  emojiPanelOpen.value = open;
  emit("emoji-expanded", open);
}

function iconFor(item: MessageMenuSheetItem) {
  return messageMenuGlyph(item.icon) ?? null;
}

/** 1 item centred, 2 to 4 sharing the row (the grid collapses to two columns at large text, see the CSS). */
const quickColumns = computed(() => Math.max(1, props.model.quick.length));

function onReaction(emoji: string): void {
  setEmojiPanelOpen(false);
  emit("react", emoji);
}
</script>

<template>
  <div class="msg-ctx-sheet" :class="{ 'msg-ctx-sheet--emoji-only': emojiPanelOpen }">
    <div v-if="showGrabber" class="msg-ctx-sheet__grabber" aria-hidden="true" />
    <section v-if="model.showReactions" class="msg-ctx-sheet__reactions" role="group" :aria-label="t('messageMenu.reactionsAria')">
      <button
        v-for="emoji in MESSAGE_QUICK_REACTIONS"
        :key="emoji"
        type="button"
        class="msg-ctx-sheet__reaction-btn"
        :class="{ 'is-selected': emoji === selectedReaction }"
        :aria-label="t('messageEmojiPickerPanel.emojiOption', { emoji })"
        :aria-pressed="emoji === selectedReaction"
        @click="onReaction(emoji)"
      >
        {{ emoji }}
      </button>
      <button
        type="button"
        class="msg-ctx-sheet__reaction-btn msg-ctx-sheet__reaction-btn--more"
        :aria-label="t('messageMenu.moreEmojiAria')"
        :aria-expanded="emojiPanelOpen"
        @click="setEmojiPanelOpen(!emojiPanelOpen)"
      >
        <n-icon size="var(--flare-size-icon-size-lg)" aria-hidden="true" :component="EllipsisHorizontalOutline" />
      </button>
    </section>

    <MessageEmojiPickerPanel
      v-if="model.showReactions && emojiPanelOpen"
      @select="onReaction"
      @collapse="setEmojiPanelOpen(false)"
    />

    <template v-if="!emojiPanelOpen">
      <section
        v-if="model.quick.length"
        class="msg-ctx-sheet__quick"
        role="group"
        :aria-label="t('messageMenu.quickActionsAria')"
        :style="{ '--msg-ctx-quick-columns': quickColumns }"
      >
        <button
          v-for="item in model.quick"
          :key="item.key"
          type="button"
          class="msg-ctx-sheet__quick-btn"
          :disabled="item.disabled"
          :title="item.disabledReason"
          @click="emit('action', item.key)"
        >
          <span class="msg-ctx-sheet__quick-icon" aria-hidden="true">
            <n-icon v-if="iconFor(item)" size="var(--flare-size-component-message-quick-icon-size)" aria-hidden="true" :component="iconFor(item)!" />
          </span>
          <span class="msg-ctx-sheet__quick-label">{{ item.label }}</span>
          <span v-if="item.disabled && item.disabledReason" class="msg-ctx-sheet__reason">{{ item.disabledReason }}</span>
        </button>
      </section>

      <section
        v-for="section in [{ key: 'list', items: model.list, label: t('messageMenu.moreActionsAria') }, { key: 'danger', items: model.danger, label: undefined }]"
        v-show="section.items.length"
        :key="section.key"
        class="msg-ctx-sheet__list"
        :class="`msg-ctx-sheet__list--${section.key}`"
        role="group"
        :aria-label="section.label"
      >
        <button
          v-for="item in section.items"
          :key="item.key"
          type="button"
          class="msg-ctx-sheet__list-row"
          :class="{ 'msg-ctx-sheet__list-row--danger': item.danger }"
          :disabled="item.disabled"
          @click="emit('action', item.key)"
        >
          <span class="msg-ctx-sheet__list-icon" aria-hidden="true">
            <n-icon v-if="iconFor(item)" size="var(--flare-size-icon-size-md)" aria-hidden="true" :component="iconFor(item)!" />
          </span>
          <span class="msg-ctx-sheet__list-text">
            <span class="msg-ctx-sheet__list-label">{{ item.label }}</span>
            <span v-if="item.disabled && item.disabledReason" class="msg-ctx-sheet__reason">{{ item.disabledReason }}</span>
          </span>
        </button>
      </section>
    </template>
  </div>
</template>
