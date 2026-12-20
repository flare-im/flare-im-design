import { bodyImageCopyTarget, imageCopyAction } from "../shared/contracts/image-copy";
import type { Component } from "vue";
import {
  DEFAULT_MESSAGE_MENU_ACTIONS,
  isMessageMenuActionEnabled,
  mergeMessageMenuConfig,
  narrowMessageActionAvailability,
  type MessageMenuActionId,
  type MessageMenuConfig,
  type MessageMenuResolveContext,
} from "../shared/config/messageMenu";
import { resolveMessageId, type MessageLike } from "../shared/contracts/messageRow";
import { resolveMessageStatus } from "./messageStatus";
import { messageMenuGlyph } from "./messageMenuIcons";
import type { FlareActionItem } from "../shared/contracts/action-menu";
import { listMessageMediaDownloadSources } from "./messageMedia";
import { messageCurrentContentElem, messageImageBody, pickNestedPayload } from "./contentElem";
import { imageGroupPictures } from "./imageRequests";
import { messageActionAvailability, messageRetryUnavailableReason } from "./messageActionAvailability";
import { flareRichEditSource } from "./rich-edit-source";
import { translateFlare } from "../shared/i18n/messages";
import { resolveMessageActionExtensions, type FlareMessageActionExtension } from "../shared/contracts/application";
import { flareLayoutMessageMenu } from "../shared/contracts/message-menu-layout";
import { flareIcons } from "../shared/icons";

/** A host action appended to the message menu (report, translate, ...); `available` and `enabled` receive the menu context. */
export type MessageMenuExtension = FlareMessageActionExtension<MessageMenuResolveContext>;

/** Menu keys of host actions; the rest of the key is the action id. */
const EXTENSION_KEY_PREFIX = "action:";

export type MessageMenuSheetIcon =
  | "reply"
  | "forward"
  | "recall"
  | "resend"
  | "multi-select"
  | "mark"
  | "pin"
  | "pin-self"
  | "unpin"
  | "copy"
  | "edit"
  | "preview"
  | "download"
  | "folder"
  | "delete";

/** One action of the sheet or the menu. `key` is a kit action id, or "action:" and a host action id. */
export type MessageMenuSheetItem = {
  key: string;
  label: string;
  /** A built-in menu icon, or a semantic Flare icon name for a host action. */
  icon?: MessageMenuSheetIcon | (string & {});
  danger?: boolean;
  disabled?: boolean;
  /** Why the action is unavailable (retry while offline); shown and announced with it. */
  disabledReason?: string;
};

/**
 * One message's actions in the three sections of spec/message-menu-layout-vectors.json (`flareLayoutMessageMenu`):
 * the quick row (at most four), the neutral list and the red danger section, plus whether the reactions show.
 */
export type MessageContextSheetModel = {
  showReactions: boolean;
  quick: MessageMenuSheetItem[];
  list: MessageMenuSheetItem[];
  danger: MessageMenuSheetItem[];
};

export type MessageMenuTranslator = (
  key: string,
  params?: Record<string, string | number>,
) => string;

const MENU_LABEL_KEY: Record<string, string> = {
  reply: "messageMenu.reply",
  forward: "messageMenu.forward",
  recall: "messageMenu.recall",
  resend: "messageMenu.resend",
  multiSelect: "messageMenu.multiSelect",
  mark: "messageMenu.mark",
  pin: "messageMenu.pin",
  pinSelf: "messageMenu.pinSelf",
  unpin: "messageMenu.unpin",
  copy: "common.copy",
  edit: "messageMenu.edit",
  preview: "messageMenu.preview",
  save: "messageMenu.downloadMedia",
  locate: "messageMenu.locate",
  deleteSelf: "messageMenu.deleteSelf",
  noop: "messageMenu.noActions",
};

const MENU_ICON: Record<string, MessageMenuSheetIcon> = {
  reply: "reply",
  forward: "forward",
  recall: "recall",
  resend: "resend",
  multiSelect: "multi-select",
  mark: "mark",
  pin: "pin",
  pinSelf: "pin-self",
  unpin: "unpin",
  copy: "copy",
  edit: "edit",
  preview: "preview",
  save: "download",
  locate: "folder",
  deleteSelf: "delete",
};

function menuLabel(key: string, t?: MessageMenuTranslator): string {
  const i18nKey = MENU_LABEL_KEY[key];
  if (!i18nKey) return key;
  if (t) {
    const resolved = t(i18nKey);
    if (resolved !== i18nKey) return resolved;
  }
  return translateFlare(i18nKey);
}

function isPinned(message: MessageLike): boolean {
  return message.pinned === true;
}

/** The menu's facts for one message. `pictureIndex`: the album picture it was opened on (P6-8). */
export function buildMessageMenuContext(
  message: MessageLike,
  currentUserId: string,
  pictureIndex?: number,
): MessageMenuResolveContext {
  const isSelf = message.senderId === currentUserId;
  const sources = listMessageMediaDownloadSources(message, { currentUserId });
  // An album saves the pressed picture only; without one (a keyboard-opened menu) it offers no save at all.
  const album = sources.some((source) => source.imageIndex !== undefined);
  const hasDownloadableMedia = album
    ? pictureIndex !== undefined && sources.some((source) => source.imageIndex === pictureIndex)
    : sources.length > 0;
  return {
    message,
    currentUserId,
    isSelf,
    isRecalled: message.isRecalled,
    // The callback receives this presentation fact; authoritative permission
    // still belongs to the host.
    canEdit: false,
    isPinned: isPinned(message),
    isFailed: resolveMessageStatus(message) === "failed",
    hasDownloadableMedia,
    ...(album && pictureIndex !== undefined ? { pictureIndex } : {}),
  };
}

/**
 * The legal actions of a message in the three sections the sheet and the pointer menu draw (P5-1). The kit offers
 * only the actions its rule, the host's config and the core's availability snapshot all allow; host actions follow
 * by their id (a kit action of the same id wins), so `deleteForMembers` joins the danger section and `report` or
 * `scan` the list. `flareLayoutMessageMenu` places every one of them; nothing fills the quick row.
 */
export function messageImageCopyTarget(message: MessageLike, config?: MessageMenuConfig, pictureIndex?: number) {
  const source = config?.imageCopy;
  const lifecycle = message.lifecycle;
  if (!source || message.isRecalled || lifecycle?.mutation === "recalled" ||
      lifecycle?.mutation === "deleted" || (lifecycle?.ephemeral ?? "none") !== "none") return;
  const body = messageImageBody(message.content);
  if (body?.contentType === "image") return bodyImageCopyTarget(source, resolveMessageId(message), 0);
  if (body?.contentType !== "image_group" || pictureIndex === undefined) return;
  const nested = pickNestedPayload(body, "image_group");
  const images = imageGroupPictures(Object.keys(nested).length ? nested : body);
  if (pictureIndex >= 0 && pictureIndex < images.length) {
    return bodyImageCopyTarget(source, resolveMessageId(message), pictureIndex);
  }
}

export function messageImageCopyAction(message: MessageLike, config?: MessageMenuConfig, pictureIndex?: number) {
  return imageCopyAction(config?.imageCopy, messageImageCopyTarget(message, config, pictureIndex));
}

export function buildMessageContextSheetModel(
  message: MessageLike,
  currentUserId: string,
  config?: MessageMenuConfig,
  t?: MessageMenuTranslator,
  extensions: readonly MessageMenuExtension[] = [],
  pictureIndex?: number,
): MessageContextSheetModel {
  const merged = mergeMessageMenuConfig(config);
  const ctx = buildMessageMenuContext(message, currentUserId, pictureIndex);
  // Availability is resolved by the package-owned presentation policy and
  // pinned by spec/scenarios/message-action-availability.json.
  // menuConfig 仍可**关掉**某个动作（宿主定制），但不能打开规则不允许的动作。
  // The host's snapshot of the core's availability narrows it the same way: a
  // plugin card the core will not forward offers no "forward".
  const grant = merged.availability?.(message);
  const can = narrowMessageActionAvailability(
    messageActionAvailability(message, {
      currentUserId,
      isConnected: true,
      isPending: ["pending", "sending"].includes(resolveMessageStatus(message)),
      isPinned: ctx.isPinned,
      isFailed: ctx.isFailed,
      multiSelectMode: false,
    }),
    grant,
  );
  const mediaAction = can.canSave && ctx.hasDownloadableMedia ? merged.resolveMediaAction?.(ctx) : null;
  const transfer = mediaAction ? merged.mediaSave?.(message, pictureIndex) : undefined;
  const offered: Array<[MessageMenuActionId, boolean]> = [
    ["resend", can.canResend],
    ["reply", can.canReply],
    ["forward", can.canForward],
    ["save", mediaAction === "save" && !transfer?.downloading],
    ["locate", mediaAction === "locate"],
    ["copy", can.canCopy],
    ["multiSelect", can.canMultiSelect],
    ["pin", can.canPin],
    ["unpin", can.canUnpin],
    ["edit", can.canEdit && (message.content?.contentType !== "rich_text" || !!flareRichEditSource(message.content))],
    ["preview", can.canMultiSelect],
    ["mark", can.canDelete],
    ["pinSelf", can.canPin],
    ["recall", can.canRecall],
    ["deleteSelf", can.canDelete],
  ];
  const items = new Map<string, MessageMenuSheetItem>();
  if (transfer?.cancel && isMessageMenuActionEnabled(merged, "save", ctx)) {
    items.set("cancelSave", { key: "cancelSave", label: menuLabelText("media.cancelSave", t), icon: "close" });
  }
  for (const [id, allowed] of offered) {
    if (!allowed || !isMessageMenuActionEnabled(merged, id, ctx)) continue;
    const blocked = id === "resend" ? messageRetryUnavailableReason(message, merged.retryUnavailableReason) : undefined;
    const body = messageCurrentContentElem(message.content)?.contentType;
    const titleCopy = id === "copy" && (body === "card" || body === "link_card" || body === "announcement");
    if (id === "copy" && grant?.canCopy && (body === "text" || body === "rich_text")) {
      items.set("selectText", { key: "selectText", label: menuLabelText("message.selectText", t), icon: "copy" });
    }
    items.set(id, { key: id, label: titleCopy ? menuLabelText("messageActionCopyTitle", t) : menuLabel(id, t), icon: MENU_ICON[id], ...(blocked ? { disabled: true, disabledReason: blocked } : {}) });
  }
  const copyImage = isMessageMenuActionEnabled(merged, "copy", ctx)
    ? messageImageCopyAction(message, merged, pictureIndex) : undefined;
  if (copyImage) {
    const preparing = copyImage.state === "preparing";
    items.set("copyImage", { key: "copyImage", icon: "copy", disabled: preparing,
      label: menuLabelText(preparing ? "media.imageCopyPreparing" : "common.copy", t) });
  }
  for (const action of resolveMessageActionExtensions(extensions, ctx)) {
    if (items.has(action.id)) continue;
    items.set(action.id, { key: `${EXTENSION_KEY_PREFIX}${action.id}`, label: action.label, icon: action.icon, disabled: action.enabled === false });
  }
  const layout = flareLayoutMessageMenu([...items.keys()]);
  const pick = (ids: readonly string[]) => ids.map((id) => items.get(id)!);
  const list = pick(layout.list);
  if (items.size === 0) list.push({ key: "noop", label: menuLabel("noop", t), disabled: true });
  return {
    showReactions: !ctx.isRecalled && isMessageMenuActionEnabled(merged, "react", ctx),
    quick: pick(layout.quick),
    list,
    danger: pick(layout.danger).map((item) => ({ ...item, danger: true })),
  };
}

/** The menu key of the 表情回应 row of the pointer menu: it opens the reaction picker, it is not an action. */
export const MESSAGE_MENU_REACTIONS_KEY = "reactions";

/**
 * The pointer menu (right-click, …): the sheet's three sections with a separator between them, and after the first
 * the 表情回应 › row when the message takes reactions (P5-3). `omit` names the actions the hosting surface already
 * shows as its own controls (the hover toolbar's reply); nothing else is left out.
 */
export function buildMessageMenuItems(
  message: MessageLike,
  currentUserId: string,
  config?: MessageMenuConfig,
  t?: MessageMenuTranslator,
  omit: readonly string[] = [],
  extensions: readonly MessageMenuExtension[] = [],
  pictureIndex?: number,
): FlareActionItem<Component>[] {
  const model = buildMessageContextSheetModel(message, currentUserId, config, t, extensions, pictureIndex);
  const item = (entry: MessageMenuSheetItem, group: string): FlareActionItem<Component> => ({
    id: entry.key,
    // A pointer's menu shows a saved file in its folder; the phone sheet says where it was saved.
    label: entry.key === "locate" ? menuLabelText("common.showInFolder", t) : entry.label,
    icon: messageMenuGlyph(entry.icon),
    danger: entry.danger,
    enabled: entry.disabled ? false : undefined,
    disabledReason: entry.disabledReason,
    group,
  });
  const kept = (entries: MessageMenuSheetItem[]) => entries.filter((entry) => !omit.includes(entry.key));
  const reactions: FlareActionItem<Component>[] = model.showReactions && !omit.includes(MESSAGE_MENU_REACTIONS_KEY)
    ? [{ id: MESSAGE_MENU_REACTIONS_KEY, label: menuLabelText("messageMenu.reactionsAria", t), icon: flareIcons.reaction, submenu: true, group: "quick" }]
    : [];
  return [
    ...kept(model.quick).map((entry) => item(entry, "quick")),
    ...reactions,
    ...kept(model.list).map((entry) => item(entry, "list")),
    ...kept(model.danger).map((entry) => item(entry, "danger")),
  ];
}

function menuLabelText(key: string, t?: MessageMenuTranslator): string {
  const resolved = t?.(key);
  return resolved && resolved !== key ? resolved : translateFlare(key);
}

export function resolveMessageMenuAction(
  message: MessageLike,
  key: string,
): { type: "noop" } | { type: "emit"; event: string; payload?: unknown } {
  const id = resolveMessageId(message);
  if (key.startsWith(EXTENSION_KEY_PREFIX)) {
    return { type: "emit", event: "action", payload: { id, actionId: key.slice(EXTENSION_KEY_PREFIX.length) } };
  }
  switch (key) {
    case "noop":
      return { type: "noop" };
    case "reply":
      return { type: "emit", event: "reply", payload: id };
    case "forward":
      return { type: "emit", event: "forward", payload: id };
    case "multiSelect":
      return { type: "emit", event: "multiSelect", payload: id };
    case "edit":
      return { type: "emit", event: "edit", payload: id };
    case "recall":
      return { type: "emit", event: "recall", payload: id };
    case "resend":
      return {
        type: "emit",
        event: "resend",
        payload: id,
      };
    case "pin":
      return { type: "emit", event: "pin", payload: { id, pinned: true, scope: "conversation" } };
    case "pinSelf":
      return { type: "emit", event: "pin", payload: { id, pinned: true, scope: "self" } };
    case "unpin":
      return { type: "emit", event: "pin", payload: { id, pinned: false, scope: "conversation" } };
    case "preview":
      return { type: "emit", event: "preview", payload: id };
    case "save":
      return {
        type: "emit",
        event: "mediaAction",
        payload: { id, action: "download" },
      };
    case "locate":
      return {
        type: "emit",
        event: "mediaAction",
        payload: { id, action: "openFolder" },
      };
    case "copy":
      return { type: "emit", event: "copy", payload: id };
    case "mark":
      return { type: "emit", event: "mark", payload: id };
    case "deleteSelf":
      return { type: "emit", event: "delete", payload: id };
    default:
      return { type: "noop" };
  }
}

export { DEFAULT_MESSAGE_MENU_ACTIONS };
