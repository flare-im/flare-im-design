<script setup lang="ts">
import { computed, ref, watch } from "vue";
import { vFlareMotion } from "../../composables/motion";
import { moveMessageActionFocus } from "./message-action-focus";
import { useMessageMenuSource } from "./message-menu-source";
import type { DropdownOption } from "naive-ui";
import { NButton, NIcon, NPopover } from "naive-ui";
import { flareIcons } from "../../shared/icons";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { isMessageMenuActionEnabled, mergeMessageMenuConfig, type MessageMenuConfig } from "../../shared/config/messageMenu";
import { buildMessageMenuContext, buildMessageMenuItems, type MessageMenuExtension } from "../../utils/buildMessageMenuOptions";
import MessageMenu from "./MessageMenu.vue";
import MessageEmojiPickerPanel from "./MessageEmojiPickerPanel.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

const props = withDefaults(
  defineProps<{
    message: MessageLike;
    currentUserId: string;
    reactionOptions: DropdownOption[];
    menuConfig?: MessageMenuConfig;
    actions?: readonly MessageMenuExtension[];
    /** PC：工具条贴在气泡侧面，便于鼠标移入 */
    beside?: boolean;
    /** Whether the buttons are in the Tab sequence; a message list turns this on only while focus is inside the message. */
    focusable?: boolean;
    /** Below the desktop width: only 「…」, whose menu then also carries reply (P5-3). */
    compact?: boolean;
  }>(),
  { beside: false, actions: () => [], focusable: true, compact: false },
);

const emit = defineEmits<{
  (event: "quickReply"): void;
  (event: "reactionSelect", emoji: string): void;
  (event: "reply", messageId: string): void;
  (event: "forward", messageId: string): void;
  (event: "multiSelect", messageId: string): void;
  (event: "edit", messageId: string): void;
  (event: "recall", messageId: string): void;
  (event: "resend", messageId: string): void;
  (event: "pin", messageId: string, pinned: boolean, scope: "conversation" | "self"): void;
  (event: "mark", messageId: string): void;
  (event: "preview", messageId: string): void;
  (event: "mediaAction", messageId: string, action: "download" | "openFolder"): void;
  (event: "delete", messageId: string): void;
  (event: "action", actionId: string, messageId: string): void;
  (event: "copy", messageId: string, copied: boolean): void;
}>();

const menuRef = ref<InstanceType<typeof MessageMenu> | null>(null);
/** The desktop bar beside a bubble carries 16 glyphs in 34 keys (prototype); the floating pill keeps 20. */
const barIconSize = computed(() => (props.beside ? "var(--flare-size-icon-size-sm)" : "var(--flare-size-icon-size-md)"));
const { t } = useFlareI18n();

// Each control is shown only when its intent is enabled for this message — the same
// rule as the menu, so a host without a reaction or reply handler gets no dead button.
const merged = computed(() => mergeMessageMenuConfig(props.menuConfig));
const context = computed(() => buildMessageMenuContext(props.message, props.currentUserId));
const canReact = computed(() => !props.compact && isMessageMenuActionEnabled(merged.value, "react", context.value));
const canReply = computed(() => !props.compact && isMessageMenuActionEnabled(merged.value, "reply", context.value));
/** What 「…」 leaves out: the reply the toolbar already shows. */
const omitted = computed(() => (canReply.value ? ["reply"] : []));
const hasMoreActions = computed(
  () => buildMessageMenuItems(props.message, props.currentUserId, props.menuConfig, t, omitted.value, props.actions).length > 0,
);

// Quick reactions come through as naive DropdownOptions (key = emoji); the popover
// wants the raw emoji, plus a "more" affordance that opens the full picker — so PC
// hover reaches the same extended emoji set the mobile long-press sheet does.
const quickReactions = computed(() => props.reactionOptions.map((o) => String(o.key)));
const reactShow = ref(false);
const emojiExpanded = ref(false);
const quick = ref<HTMLElement>();
const reactionButton = ref<InstanceType<typeof NButton>>();

useMessageMenuSource(props, () => reactShow.value, () => { reactShow.value = false; }, () => reactionButton.value?.$el);
watch(canReact, enabled => { if (!enabled) reactShow.value = false; });
watch(reactShow, (open) => {
  if (!open) emojiExpanded.value = false;
});
let returning = false;
watch(quick, el => {
  el?.querySelector<HTMLElement>(returning ? ".im-react-quick__more" : ".im-react-quick__cell")?.focus({ preventScroll: true });
  returning = false;
});

function closeReactions() {
  reactShow.value = false;
  reactionButton.value?.$el.focus({ preventScroll: true });
}

function collapseReactions() {
  returning = true;
  emojiExpanded.value = false;
}

function pickReaction(emoji: string): void {
  if (!reactShow.value || !canReact.value) return;
  closeReactions();
  emit("reactionSelect", emoji);
}

function openMoreMenu(): void {
  menuRef.value?.openMenu();
}
</script>

<template>
  <div
    v-if="canReact || canReply || hasMoreActions"
    class="im-floating-bar"
    :class="{ 'im-floating-bar--beside-bubble': beside }"
    role="toolbar"
    :aria-label="t('message.toolbarAria')"
  >
    <n-popover
      v-if="canReact"
      v-model:show="reactShow"
      :animated="false"
      trigger="click"
      placement="top-start"
      :show-arrow="false"
      raw
      class="im-react-popover"
    >
      <template #trigger>
        <n-button ref="reactionButton" text class="im-bar-btn" :focusable="focusable" :aria-label="t('message.reactAria')">
          <n-icon aria-hidden="true" :size="barIconSize" :component="flareIcons.reaction" />
        </n-button>
      </template>
      <MessageEmojiPickerPanel
        v-if="emojiExpanded"
        @select="pickReaction"
        @keydown.esc.stop.prevent="collapseReactions"
        @collapse="collapseReactions"
      />
      <div v-else ref="quick" v-flare-motion="{ kind: 'peer', key: 'quick', appear: true }"
        class="im-react-quick" role="group" :aria-label="t('message.reactAria')"
        @keydown="moveMessageActionFocus" @keydown.esc.stop.prevent="closeReactions">
        <button
          v-for="emoji in quickReactions"
          :key="emoji"
          type="button"
          class="im-react-quick__cell"
          :aria-label="t('messageEmojiPickerPanel.emojiOption', { emoji })"
          @click="pickReaction(emoji)"
        >
          {{ emoji }}
        </button>
        <button
          type="button"
          class="im-react-quick__cell im-react-quick__more"
          :aria-label="t('common.more')"
          @click="emojiExpanded = true"
        >
          <n-icon aria-hidden="true" size="var(--flare-size-icon-size-md)" :component="flareIcons.more" />
        </button>
      </div>
    </n-popover>
    <n-button v-if="canReply" text class="im-bar-btn" :focusable="focusable" :aria-label="t('message.replyAria')" @click="emit('quickReply')">
      <n-icon aria-hidden="true" :size="barIconSize" :component="flareIcons.reply" />
    </n-button>
    <MessageMenu
      v-if="hasMoreActions"
      ref="menuRef"
      presentation="dropdown"
      :omit-actions="omitted"
      :message="message"
      :current-user-id="currentUserId"
      :menu-config="menuConfig"
      :actions="actions"
      dropdown-placement="bottom-start"
      @reply="(id: string) => emit('reply', id)"
      @forward="(id: string) => emit('forward', id)"
      @multi-select="(id: string) => emit('multiSelect', id)"
      @edit="(id: string) => emit('edit', id)"
      @recall="(id: string) => emit('recall', id)"
      @resend="(id: string) => emit('resend', id)"
      @pin="(id: string, pinned: boolean, scope: 'conversation' | 'self') => emit('pin', id, pinned, scope)"
      @mark="(id: string) => emit('mark', id)"
      @preview="(id: string) => emit('preview', id)"
      @media-action="(id: string, action: 'download' | 'openFolder') => emit('mediaAction', id, action)"
      @delete="(id: string) => emit('delete', id)"
      @action="(actionId: string, id: string) => emit('action', actionId, id)"
      @copy="(id: string, copied: boolean) => emit('copy', id, copied)"
      @react="emit('reactionSelect', $event)"
    >
      <n-button text class="im-bar-btn" :focusable="focusable" :aria-label="t('common.more')" @click.stop="openMoreMenu">
        <n-icon aria-hidden="true" :size="barIconSize" :component="flareIcons.more" />
      </n-button>
    </MessageMenu>
  </div>
</template>

<style scoped>
.im-floating-bar {
  display: inline-flex;
  align-items: center;
  gap: 2px;
  padding: 4px 6px;
  border-radius: 999px;
  background: var(--flare-color-bg-primary);
  border: 1px solid var(--flare-color-border-secondary);
  box-shadow: var(--flare-component-shadow-panel);
}

/* The prototype's desktop hover bar: 34 keys edge to edge in a 9-radius white box with a hairline and a faint shadow. */
.im-floating-bar--beside-bubble {
  gap: 0;
  padding: 0;
  border: 1px solid var(--flare-color-border-primary);
  border-radius: 9px;
  box-shadow: 0 2px 7px rgba(24, 22, 45, 0.04);
}

.im-floating-bar--beside-bubble .im-bar-btn {
  width: 34px;
  height: 34px;
  border-radius: var(--flare-size-radius-md);
  color: var(--flare-color-text-secondary);
}

.im-bar-btn {
  width: 32px;
  height: 32px;
  padding: 0;
}

.im-bar-btn:hover {
  color: var(--flare-color-primary-text) !important;
  background: var(--flare-color-bg-tertiary);
}

/* Reaction popover — quick row that expands to the full picker. */
.im-react-quick {
  display: flex;
  align-items: center;
  gap: 2px;
  padding: 6px;
  border-radius: var(--flare-size-radius-card);
  background: var(--flare-color-bg-primary);
  border: 1px solid var(--flare-color-border-secondary);
  box-shadow: var(--flare-component-shadow-floating);
}

.im-react-quick__cell {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 34px;
  height: 34px;
  border: 0;
  border-radius: 9px;
  background: transparent;
  font-size: 20px;
  line-height: 1;
  cursor: pointer;
}

.im-react-quick__cell:hover, .im-react-quick__cell:focus-visible {
  background: var(--flare-color-bg-tertiary);
}

@media (prefers-reduced-motion: no-preference) {
  .im-react-quick__cell { transition: background-color var(--flare-component-motion-fast); }
}

.im-react-quick__more {
  color: var(--flare-color-text-secondary);
}
</style>
