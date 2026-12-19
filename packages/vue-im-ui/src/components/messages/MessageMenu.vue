<script setup lang="ts">
import { computed, ref, watch, watchEffect } from "vue";
import { NPopover } from "naive-ui";
import type { MessageMenuPresentation } from "../../composables/chat/useMessageMenuInteraction";
import { sameCopyImageTarget, type CopyImageTarget } from "../../shared/contracts/image-copy";
import type { MessageMenuConfig } from "../../shared/config/messageMenu";
import type { MessageLike } from "../../shared/contracts/messageRow";
import { messageCopyBody } from "../../utils/messageActionAvailability";
import FlareTextMessage from "./standalone/FlareTextMessage.vue";
import { flareAlbumPictureIndex } from "../../utils/messageMedia";
import { messageMenuSource, useMessageMenuSource } from "./message-menu-source";
import {
  buildMessageContextSheetModel,
  buildMessageMenuItems,
  MESSAGE_MENU_REACTIONS_KEY,
  messageImageCopyAction,
  messageImageCopyTarget,
  resolveMessageMenuAction,
  type MessageMenuExtension,
} from "../../utils/buildMessageMenuOptions";
import FlareBottomSheet from "../general/FlareBottomSheet.vue";
import MessageActionSheet from "./MessageActionSheet.vue";
import MessageEmojiPickerPanel from "./MessageEmojiPickerPanel.vue";
import FlareActionMenu from "../general/FlareActionMenu.vue";
import { useFlareI18n } from "../../shared/i18n/useFlareI18n";

// A message's actions (P5-1..P5-3): on touch the long-press sheet (MessageActionSheet in the message variant of
// FlareBottomSheet), on a pointer the messageContextMenuWidth menu with the same three sections and, after the first,
// the 表情回应 › row that opens the messageReactionPickerWidth picker in place (Esc goes back to the menu).
const props = withDefaults(
  defineProps<{
    message: MessageLike;
    currentUserId: string;
    presentation: MessageMenuPresentation;
    enableContextMenu?: boolean;
    suppressMenu?: boolean;
    hasReactions?: boolean;
    menuConfig?: MessageMenuConfig;
    dropdownPlacement?: "bottom-start" | "bottom-end" | "right-start" | "left-start";
    /** Actions the surrounding surface already shows as its own controls. */
    omitActions?: readonly string[];
    /** Host actions (report, translate, ...) listed with the built-in ones; selecting one emits `action`. */
    actions?: readonly MessageMenuExtension[];
  }>(),
  {
    omitActions: () => [],
    actions: () => [],
    enableContextMenu: false,
    suppressMenu: false,
    hasReactions: false,
    dropdownPlacement: "bottom-start",
  },
);

const emit = defineEmits<{
  (event: "reply", messageId: string): void;
  (event: "forward", messageId: string): void;
  (event: "multiSelect", messageId: string): void;
  (event: "edit", messageId: string): void;
  (event: "recall", messageId: string): void;
  (event: "resend", clientMsgId: string): void;
  (event: "pin", messageId: string, pinned: boolean, scope: "conversation" | "self"): void;
  (event: "preview", messageId: string): void;
  /** `pictureIndex`: the album picture the menu was opened on; save and locate act on it alone (P6-8). */
  (event: "mediaAction", messageId: string, action: "download" | "openFolder", pictureIndex?: number): void;
  (event: "delete", messageId: string): void;
  (event: "react", emoji: string): void;
  (event: "mark", messageId: string): void;
  (event: "action", actionId: string, messageId: string): void;
  /** After a copy: `copied` is false when the clipboard refused the text. */
  (event: "copy", messageId: string, copied: boolean): void;
}>();

const menuOpen = ref(false);
// Controlled action menus emit close before select; a second click can still reach the old DOM this tick.
let picked = false;
const sheetOpen = ref(false);
const pickerOpen = ref(false);
/** Where focus goes back when the reaction picker closes: what had it when the menu opened. */
let pickerReturn: HTMLElement | null = null;
// The menu and the sheet mount the first time someone opens them. Every message of a timeline
// renders a MessageMenu, so building a popover or drawer per message up front multiplied the
// mount cost of a long conversation by thousands of instances nobody opened.
const menuMounted = ref(false);
const sheetMounted = ref(false);
const anchorRef = ref<HTMLElement | null>(null);
const placement = ref<NonNullable<typeof props.dropdownPlacement>>("bottom-start");
const menuPoint = ref<{ x: number; y: number } | null>(null);
/** The album picture this opening of the menu was pressed on, if any (P6-8). */
const pressedPicture = ref<number | undefined>(undefined);
let openedCopyTarget: CopyImageTarget | undefined;
const currentCopyTarget = computed(() =>
  messageImageCopyTarget(props.message, props.menuConfig, pressedPicture.value));
const { t } = useFlareI18n();

const sheetModel = computed(() =>
  buildMessageContextSheetModel(props.message, props.currentUserId, props.menuConfig, t, props.actions, pressedPicture.value),
);
const dropdownItems = computed(() =>
  buildMessageMenuItems(props.message, props.currentUserId, props.menuConfig, t, props.omitActions, props.actions, pressedPicture.value),
);

const useBottomSheet = computed(() => props.presentation === "bottomSheet");
// At most the messageSheetMaxHeightRatio of the visible height; the sheet grows with its content below that.
const SHEET_MAX_HEIGHT = "calc(var(--flare-size-component-message-sheet-max-height-ratio) * 100dvh)";

const selectingText = ref(false);
const selectableText = computed(() => sheetModel.value.list.some(item => item.key === "selectText")
  ? messageCopyBody(props.message) : "");

function retireMenu() {
  closeMenus();
  selectingText.value = false;
  // A stale or revoked source cannot leave behind even a closing overlay.
  menuMounted.value = false;
  sheetMounted.value = false;
}

useMessageMenuSource(props, () => menuOpen.value || sheetOpen.value || pickerOpen.value || selectingText.value,
  retireMenu, () => anchorRef.value, () => pressedPicture.value);
watch([() => props.presentation, () => props.suppressMenu], retireMenu);
watch(currentCopyTarget, (target) => {
  if ((menuOpen.value || sheetOpen.value) &&
      (target || openedCopyTarget) && !sameCopyImageTarget(target, openedCopyTarget)) retireMenu();
});
watch(() => selectingText.value ? selectableText.value : "", (_, previous) => {
  if (previous) selectingText.value = false;
});
watchEffect(() => {
  if (!menuOpen.value && !pickerOpen.value) pickerReturn = null;
  if (pickerOpen.value && !sheetModel.value.showReactions) retireMenu();
  if (menuOpen.value && !dropdownItems.value.length) retireMenu();
  if (sheetOpen.value) {
    const model = sheetModel.value;
    if (!model.showReactions && !model.quick.length && !model.list.length && !model.danger.length) retireMenu();
  }
});

function dispatch(key: string): void {
  if (key === "copyImage") {
    const action = messageImageCopyAction(props.message, props.menuConfig, pressedPicture.value);
    if (action?.state === "available" && sameCopyImageTarget(action.target, openedCopyTarget)) {
      props.menuConfig?.imageCopy?.onCopyImage(action.target);
    }
    return;
  }
  if (key === "cancelSave") {
    props.menuConfig?.mediaSave?.(props.message, pressedPicture.value)?.cancel?.();
    return;
  }
  if (key === "selectText") {
    selectingText.value = !!selectableText.value;
    return;
  }
  const action = resolveMessageMenuAction(props.message, key);
  if (action.type === "noop") return;
  switch (action.event) {
    case "reply":
      emit("reply", action.payload as string);
      break;
    case "forward":
      emit("forward", action.payload as string);
      break;
    case "multiSelect":
      emit("multiSelect", action.payload as string);
      break;
    case "edit":
      emit("edit", action.payload as string);
      break;
    case "recall":
      emit("recall", action.payload as string);
      break;
    case "resend":
      emit("resend", action.payload as string);
      break;
    case "pin": {
      const p = action.payload as { id: string; pinned: boolean; scope: "conversation" | "self" };
      emit("pin", p.id, p.pinned, p.scope);
      break;
    }
    case "preview":
      emit("preview", action.payload as string);
      break;
    case "mediaAction": {
      const p = action.payload as { id: string; action: "download" | "openFolder" };
      if (pressedPicture.value === undefined) emit("mediaAction", p.id, p.action);
      else emit("mediaAction", p.id, p.action, pressedPicture.value);
      break;
    }
    case "copy": {
      const id = action.payload as string;
      const offered = [...sheetModel.value.quick, ...sheetModel.value.list].some(item => item.key === "copy");
      const text = offered ? messageCopyBody(props.message) : "";
      if (!text || typeof navigator === "undefined" || !navigator.clipboard?.writeText) {
        emit("copy", id, false);
        break;
      }
      navigator.clipboard.writeText(text).then(() => emit("copy", id, true), () => emit("copy", id, false));
      break;
    }
    case "action": {
      const p = action.payload as { id: string; actionId: string };
      emit("action", p.actionId, p.id);
      break;
    }
    case "mark":
      emit("mark", action.payload as string);
      break;
    case "delete":
      emit("delete", action.payload as string);
      break;
    default:
      break;
  }
}

function closeMenus(): void {
  menuOpen.value = false;
  sheetOpen.value = false;
  closePicker();
}

function onSelect(key: string): void {
  if (picked) return;
  if (useBottomSheet.value) {
    const model = sheetModel.value;
    if (!sheetOpen.value || ![model.quick, model.list, model.danger].some(section =>
      section.some(item => item.key === key && !item.disabled))) return;
  } else if (!menuMounted.value || !dropdownItems.value.some(item => item.id === key && item.enabled !== false)) return;
  picked = true;
  if (key === MESSAGE_MENU_REACTIONS_KEY) {
    pickerOpen.value = true;
    menuOpen.value = false;
    return;
  }
  closeMenus();
  dispatch(key);
}

function onReact(emoji: string): void {
  if ((!pickerOpen.value && !sheetOpen.value) || !sheetModel.value.showReactions) return;
  sheetOpen.value = false;
  closePicker(true);
  emit("react", emoji);
}

function closePicker(restoreFocus = false): void {
  if (!pickerOpen.value) return;
  pickerOpen.value = false;
  if (restoreFocus && pickerReturn?.isConnected) pickerReturn.focus({ preventScroll: true });
}

/** Esc or 收起 in the picker: back to the menu, which records the message as where focus returns. */
function backToMenu(): void {
  if (!pickerOpen.value) return;
  closePicker(true);
  picked = false;
  menuOpen.value = true;
}

function onPickerKeydown(event: KeyboardEvent): void {
  if (event.key !== "Escape") return;
  event.preventDefault();
  event.stopPropagation();
  backToMenu();
}

/** Where the dropdown opens: the given point (a right-click), otherwise the bubble's edge for the placement. */
function anchorPoint(): { x: number; y: number } | null {
  const rect = anchorRef.value?.getBoundingClientRect();
  if (!rect) return null;
  switch (placement.value) {
    case "right-start": return { x: rect.right, y: rect.top };
    case "left-start": return { x: rect.left, y: rect.top };
    case "bottom-end": return { x: rect.right, y: rect.bottom };
    case "bottom-start": return { x: rect.left, y: rect.bottom };
  }
}

/** Opens the menu; `pressed` is what the press landed on, so an album's menu knows which picture it is about. */
function openMenu(point?: { x: number; y: number }, pressed?: EventTarget | null): void {
  if (props.suppressMenu || document.hidden || !messageMenuSource(props)) return;
  picked = false;
  pressedPicture.value = flareAlbumPictureIndex(pressed);
  openedCopyTarget = currentCopyTarget.value;
  if (useBottomSheet.value) {
    sheetMounted.value = true;
    sheetOpen.value = true;
    return;
  }
  const rtl = anchorRef.value && getComputedStyle(anchorRef.value).direction === "rtl";
  const mirrored = { "bottom-start": "bottom-end", "bottom-end": "bottom-start", "right-start": "left-start", "left-start": "right-start" } as const;
  placement.value = rtl ? mirrored[props.dropdownPlacement] : props.dropdownPlacement;
  menuPoint.value = point ?? anchorPoint();
  pickerReturn = document.activeElement instanceof HTMLElement && document.activeElement !== document.body ? document.activeElement : null;
  closePicker();
  menuMounted.value = true;
  menuOpen.value = true;
}

function onContextMenu(event: MouseEvent): void {
  if (!props.enableContextMenu || props.suppressMenu) return;
  event.preventDefault();
  openMenu({ x: event.clientX, y: event.clientY }, event.target);
}

function onAlbumMenuKey(event: KeyboardEvent): void {
  if (!props.menuConfig?.imageCopy || event.defaultPrevented || event.isComposing ||
      flareAlbumPictureIndex(event.target) === undefined) return;
  if (event.key !== "ContextMenu" && !(event.shiftKey && event.key === "F10")) return;
  event.preventDefault();
  event.stopPropagation();
  openMenu(undefined, event.target);
}

defineExpose({ openMenu });
</script>

<template>
  <template v-if="suppressMenu">
    <slot />
  </template>
  <template v-else>
    <div ref="anchorRef" class="message-menu-anchor" :class="{ 'has-reactions': hasReactions, 'is-menu-open': menuOpen || pickerOpen }" @contextmenu="onContextMenu" @keydown="onAlbumMenuKey">
      <slot />
    </div>
    <FlareBottomSheet v-if="selectingText" open :title="t('message.selectText')" @close="selectingText = false">
      <FlareTextMessage v-if="selectableText" :text="selectableText" selectable plain />
      <span v-else role="status">{{ t("message.textUnavailable") }}</span>
    </FlareBottomSheet>
    <FlareBottomSheet
      v-if="useBottomSheet && sheetMounted"
      :open="sheetOpen"
      presentation="sheet"
      variant="message"
      :max-height="SHEET_MAX_HEIGHT"
      :title="t('message.menuAria')"
      title-hidden
      @close="sheetOpen = false"
    >
      <MessageActionSheet :model="sheetModel" :show-grabber="false" @action="onSelect" @react="onReact" />
    </FlareBottomSheet>
    <template v-else-if="!useBottomSheet && menuMounted">
      <FlareActionMenu
        v-if="!pickerOpen"
        :open="menuOpen"
        trigger="manual"
        presentation="anchored"
        :x="menuPoint?.x"
        :y="menuPoint?.y"
        :placement="placement"
        :items="dropdownItems"
        :label="t('message.menuAria')"
        width="var(--flare-size-component-message-context-menu-width)"
        @select="onSelect"
        @update:open="menuOpen = $event"
      />
      <NPopover
        v-else
        show
        :animated="false"
        trigger="manual"
        raw
        :show-arrow="false"
        :x="menuPoint?.x"
        :y="menuPoint?.y"
        :placement="placement"
        @clickoutside="closePicker()"
      >
        <div class="message-menu-reactions" data-message-reaction-picker @keydown="onPickerKeydown">
          <MessageEmojiPickerPanel @select="onReact" @collapse="backToMenu" />
        </div>
      </NPopover>
    </template>
  </template>
</template>

<style scoped>
/* The pointer menu's reaction picker: the messageReactionPickerWidth panel at the menu's point. */
.message-menu-reactions {
  background: var(--flare-color-bg-primary);
  width: var(--flare-size-component-message-reaction-picker-width);
  border-radius: var(--flare-size-radius-lg);
  box-shadow: var(--flare-shadow-lg);
}
.message-menu-reactions :deep(.msg-ctx-emoji-panel__grid) { grid-template-columns: repeat(6, minmax(0, 1fr)); }
</style>
