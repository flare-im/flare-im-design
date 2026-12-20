// Global-search result contracts (Contacts / Groups / Messages / Services, and the rows of an empty query).

/**
 * What a row stands for. `conversation` is a recent conversation of an empty query (its `target` names it);
 * `action` is a quick access row (添加好友, 服务中心) that the host acts on, drawn with its `icon`.
 */
export type FlareSearchResultKind = "contact" | "group" | "message" | "service" | "conversation" | "action";

/** Where opening a result leads. A message result names its conversation and the message. */
export interface FlareSearchResultTarget {
  conversationId: string;
  /** The message to show, as `resolveMessageId` gives it. */
  messageId?: string;
}

export interface FlareSearchResultItem {
  /** The result's own id (contact user, group, or message); unique within its kind. */
  id: string;
  kind: FlareSearchResultKind;
  /** Primary line — contact / group name, or the message sender. */
  title: string;
  /** Secondary line — signature, member count, or the matched snippet. */
  subtitle?: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  /** Draw the avatar as a group's rounded square (a `group` row always is). */
  group?: boolean;
  /** A semantic icon name drawn in place of the avatar (an `action` row); a `message` row draws `chats`. */
  icon?: string;
  /** Right-aligned meta (a message timestamp, or a hint such as 发消息). */
  meta?: string;
  target?: FlareSearchResultTarget;
}

export interface FlareSearchResultGroup {
  kind: FlareSearchResultKind;
  /** Localized section header ("联系人" / "群聊" / "聊天记录"). */
  label: string;
  items: FlareSearchResultItem[];
  /** Total matches when the list is truncated — renders a "查看全部 N" row. */
  total?: number;
  /**
   * The list is truncated and the host does not know by how much (a search API that takes a limit and
   * returns no count: ask for one more than is shown). Renders a "查看更多" row that reports `viewAll`.
   * `total` wins when both are given; a count is never made up to get the row.
   */
  hasMore?: boolean;
}
