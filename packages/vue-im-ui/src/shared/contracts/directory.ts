import type { RelationState } from "./relation";
import type { GroupMemberRole, FlareGroupCapabilities, FlareGroupJoinPolicy, FlareMemberActions } from "./group-permissions";
// Contacts / Profile / Layout data contracts (Phase C additions).

export interface FlareContact {
  id: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  signature?: string;
  presence?: "online" | "offline" | "busy" | "away";
  /** Explicit A-Z index letter; derived from name when absent. */
  indexKey?: string;
  /**
   * The person's public Flare ID (the handle they chose), shown by ContactDetail and ProfileCard only
   * when set. Never pass the internal account id here.
   */
  flareId?: string;
  /** Optional profile detail — surfaced by ContactDetail's info card. */
  remark?: string;
  region?: string;
  phone?: string;
  tags?: string[];
  /**
   * The viewer's relationship with this person (FR-098). A row shows it as a small tag, so a search
   * result says "已申请" or "好友" instead of an app rewriting the signature line to say it.
   */
  relation?: RelationState;
}

export interface FlareFriendRequest {
  /** Only a confirmed pending outgoing request may be withdrawn. */
  outgoingPending?: boolean;
  /** 这条**申请**的 id(用来回应它),不是人的 id。 */
  id: string;
  /**
   * 发起人(incoming)或收件人(outgoing)的 user id。
   * 头像配色按人取色,不按申请取色 —— 只有 `id` 时同一个人在这份列表里的颜色和别处不一样;
   * 而且没有它,宿主就没法从这一行打开这个人的资料。
   */
  userId?: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  message?: string;
  /**
   * Where the request came from, worded by the host ("通过名片添加，由 X 推荐"): its own secondary line under
   * the message, never sharing the message's line.
   */
  source?: string;
  /** "incoming" (default): someone asked the viewer; "outgoing": the viewer asked and waits. */
  direction?: "incoming" | "outgoing";
}

export interface FlareGroupSummary {
  id: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  memberCount?: number;
}

/** UI draft owned by the caller for one profile identity; saving remains a host action. */
export interface FlareProfileDraft { name: string; signature: string }

export interface FlareUserProfile {
  id: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  signature?: string;
  flareId?: string;
}

/**
 * - `navigation`: opens a page or a picker (a button with a chevron; `detail` shows the current value).
 * - `toggle`: a switch.
 * - `select`: one choice in a set, with `value` marking the checked row.
 * - `action`: runs in place, such as clearing history or signing out (a button without a chevron).
 * - `value`: read-only information (not a control; ignores taps).
 */
export type FlareSettingKind = "navigation" | "toggle" | "select" | "value" | "action";

export interface FlareSettingsItem {
  disabled?: boolean;
  danger?: boolean;
  key: string;
  label: string;
  icon?: string;
  /** Draw `icon` on its tinted tile (`flareTileTone`) instead of as a bare glyph: directory entries, services, remembered permissions. */
  tile?: boolean;
  /** A second line under the label in the secondary text colour (what a remembered permission allows). */
  sub?: string;
  /** One action standing alone after a band (sign out): the label centred, no icon, detail or chevron. */
  centered?: boolean;
  kind?: FlareSettingKind;
  value?: boolean;
  detail?: string;
  /** Draw `detail` under the label however short (a disabled action's reason, R2.5). */
  detailBelow?: boolean;
  /**
   * `true` is a red dot before the chevron, with no number: something here is new (an update waiting in About). A number
   * is the red count badge (pending friend requests) on a navigation row; 99+ above 99. A toggle row draws neither.
   */
  badge?: boolean | number;
  /** There are more than `badge` (the server had more than it counted): the badge reads 99+ (spec/count-badge-vectors.json). */
  badgeMore?: boolean;
  /**
   * A short warning tag before the chevron (「需更新」 on a plugin entry this build cannot open yet). It is words, so it
   * reads with the row; a toggle row draws none.
   */
  tag?: string;
  /**
   * 这一行就是另一栏正在显示的那一项。设置列表被当成导航列用时（左边四个入口、
   * 右边加载对应列表）必须标出来，否则读的人看不出左右的对应关系。
   * 与 `value`(只读信息) 和 `disabled` 都无关。
   */
  current?: boolean;
}

export interface FlareSettingsSection {
  title?: string;
  items: FlareSettingsItem[];
  /** A note under the section's rows: what the rows do, or where else to change them. */
  footer?: string;
  /**
   * An 8 high `bg.secondary` band before this section when another precedes it (default true). Titled groups of one
   * page (settings: 账户, 偏好, 支持) set false and are set off by their titles alone.
   */
  separated?: boolean;
}

/** A candidate person (or "@all") in the mention picker. */
export interface FlareMentionCandidate {
  role?: GroupMemberRole;
  id: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  /** Secondary line — role, department, or handle. */
  detail?: string;
  /** Marks the synthetic "@everyone" row so it can be styled / pinned. */
  isEveryone?: boolean;
}

/** The full data model for FlareGroupDetail — a group's settings/management page. */
export interface FlareGroupDetailModel {
  groupId: string;
  name: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  memberCount: number;
  announcement?: string;
  members: FlareContact[];
  ownerId: string;
  adminIds: string[];
  /** Muted member ids — drives the per-member mute action label. */
  mutedIds: string[];
  /**
   * What the viewer may manage, as the host's permission source answers it: each field shows the
   * entries it names (`groupManagementEntries`). The kit derives nothing from roles or `ownerId`.
   */
  capabilities: FlareGroupCapabilities;
  /**
   * What the viewer may do to each member, keyed by member id. A member without an entry gets no
   * member sheet; the host fills it for every member it shows, search results included.
   */
  memberActions: Record<string, FlareMemberActions>;
  /** Viewer's own nickname in this group. */
  myNickname?: string;
  /** Private remark, omitted when the host could not read it. */
  myRemarkName?: string;
  /** Viewer's per-group notification/pin preference. */
  /** The viewer's own notification and pin settings; `null` when they could not be read, so no state is claimed. */
  notifyMode: "all" | "mentions" | "muted" | null;
  savingNotifyMode?: boolean;
  myPinned: boolean | null;
  /** How people join; null when the host does not know. */
  joinPolicy: FlareGroupJoinPolicy | null;
  /** Whether non-members can find this group through directory search. */
  discoverable: boolean;
  muteAll: boolean;
  onlyAdminCanAtAll: boolean;
  onlyAdminCanPin: boolean;
  shareCardPermission: boolean;
  forbidGroupFriendRequests?: boolean;
}

/** A pending group join request, resolved for display. */
export interface FlareGroupJoinRequestView {
  requestId: string;
  applicantId: string;
  applicantName: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
  message?: string;
}

/** 联系人的最小画像 —— 名单类组件只需要这些字段。 */
export interface FlareContactBrief {
  userId: string;
  displayName: string;
  avatarUrl?: string;
  avatarLocalPath?: string;
}

/** 通讯录匹配命中的一条。 */
export interface FlareMatchedContact extends FlareContactBrief {
  /** 命中的手机号或邮箱，条目上回显便于用户确认是谁。 */
  matchedBy: string;
  /** 已是好友时显示「发消息」，否则显示「添加」。 */
  alreadyFriend: boolean;
}

/**
 * A host action the kit cannot know about (report, share a profile, an admin tool), shown in the
 * detail surfaces beside the ones the kit owns (FR-046). `danger` draws it as destructive; `icon` (a registry name)
 * leads it where it is drawn as a settings row (group detail), so its label lines up with the rows above. The kit
 * reports the id back and nothing else.
 */
export interface FlareDetailExtraAction {
  id: string;
  label: string;
  danger?: boolean;
  icon?: string;
}
