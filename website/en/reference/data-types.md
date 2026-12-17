---
title: Data Types
---

# Data Types

> Shared data structures used by component props. Feed these objects to the components from your own data source — the components carry no SDK coupling.

## Interfaces

### ConversationIdentity {#conversation-identity}

`FlareConversationIdentity`

> Host-owned identity for an active direct, group, channel, bot, or system conversation.

**Used by: **[ConversationHeader](/en/components/conversation-header)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable conversation identity and avatar seed. |
| `title` | `string` | ✓ | Primary conversation title. |
| `kind` | `'direct' \| 'group' \| 'channel' \| 'bot' \| 'system'` |  | Conversation semantics used to choose the default preset. |
| `subtitle` | `string` |  | Host-formatted stable secondary line. |
| `avatarUrl` | `string` |  | Direct or group avatar URL. |
| `presence` | `'online' \| 'offline' \| 'busy' \| 'away'` |  | Presence supplied by the host. |
| `memberCount` | `number` |  | Group member summary when no subtitle is supplied. |
| `typingText` | `string` |  | Transient typing text with priority over subtitle. |
| `accessibilityLabel` | `string` |  | Localized header label for assistive technology. |
| `action` | [`ConversationHeaderAction`](/en/reference/data-types#conversation-header-action) |  | Optional capability-filtered host intent activated from the whole identity block (avatar, title and subtitle), e.g. open the conversation details. |

### ConversationHeaderAction {#conversation-header-action}

`FlareConversationHeaderAction`

> One SDK-agnostic host intent in the conversation header.

**Used by: **[ConversationHeader](/en/components/conversation-header)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable action id. |
| `label` | `string` | ✓ | Visible and accessible label. |
| `icon` | `string` |  | Cross-platform semantic icon name. |
| `placement` | `'primary' \| 'add' \| 'overflow'` |  | Primary toolbar, dedicated Plus menu, or overflow menu. |
| `group` | `string` |  | Optional menu grouping key. |
| `order` | `number` |  | Stable host priority. |
| `visible` | `boolean` |  | Temporary policy visibility. |
| `enabled` | `boolean` |  | Availability while retaining context. |
| `badge` | `string` |  | Optional compact badge. |
| `intent` | `string` |  | Host-defined intent payload key. |
| `capability` | `string` |  | Capability id required for display. |
| `accessibilityLabel` | `string` |  | Localized accessible label override. |
| `disabledReason` | `string` |  | Reason announced when disabled. |
| `pressed` | `boolean` |  | Makes the action a toggle; true renders it pressed (search open, details shown). |

### ActionItem {#action-item}

`FlareActionItem`

> The shared action descriptor: composer and header actions extend it, and ActionMenu draws it.

**Used by: **[ActionMenu](/en/components/action-menu)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable id, reported when selected. |
| `label` | `string` | ✓ | Visible label. |
| `icon` | `string` |  | Semantic kit icon name (Vue also accepts a glyph component). |
| `group` | `string` |  | Menus draw a separator where the group changes. |
| `order` | `number` |  | Priority used by producers that sort; menus keep host order. |
| `visible` | `boolean` |  | False hides the action. |
| `enabled` | `boolean` |  | False keeps the action visible but unavailable. |
| `badge` | `string` |  | Compact trailing text. |
| `dot` | `boolean` |  | Red dot: something new behind the action, nothing to count. When the action folds into the overflow menu, the dot shows on the menu button and on the item. |
| `intent` | `string` |  | Host-defined intent payload key. |
| `accessibilityLabel` | `string` |  | Localized accessible name override. |
| `disabledReason` | `string` |  | Why the action is unavailable; shown and announced with it. |
| `pressed` | `boolean` |  | Set to make the action a toggle; true draws it on (a pressed button, a checked menu item). |
| `danger` | `boolean` |  | Destructive: drawn in the error text colour. |

### ConversationHeaderCapabilities {#conversation-header-capabilities}

`FlareConversationHeaderCapabilities`

> The action capabilities declared by the host for one conversation context.

**Used by: **[ConversationHeader](/en/components/conversation-header)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `availableActionIds` | `string[]` |  | Allowed semantic action or capability ids; omitted means preset actions remain available. |

### ConversationHeaderConfiguration {#conversation-header-configuration}

`FlareConversationHeaderConfiguration`

> Host policy layered over the direct or group header preset without boolean feature flags.

**Used by: **[ConversationHeader](/en/components/conversation-header)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `replaceDefaults` | `boolean` |  | Start from no preset actions. |
| `removeActionIds` | `string[]` |  | Permanently remove preset or host actions by id. |
| `actionOverrides` | [`ConversationHeaderAction[]`](/en/reference/data-types#conversation-header-action) |  | Override labels, icons, placement, state, or order by stable id. |
| `maxPrimaryActions` | `number` |  | Desktop primary toolbar limit before More. |
| `compactMaxPrimaryActions` | `number` |  | Compact primary toolbar limit before More. |

### MessageIdentity {#message-identity}

`MessageIdentity`

> The two ids a message row answers to. Locating a message (a quote tap, a pinned bar, a search hit) matches either.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | The id the list draws the row with and every message intent carries. Vue derives it (`clientMsgId \|\| serverId`); the native kits take it as `FlareMessageData.id`. |
| `serverId` | `string?` |  | The core's id for the same message, when it has one. A quote names the message it quotes by this id, because it is the one every other client knows; a message still on its way has none. |

### MessageRowPresentation {#message-row-presentation}

`FlareMessageRowPresentation`

> Timeline-derived presentation context consumed by a message bubble.

**Used by: **[MessageBubble](/en/components/message-bubble)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `showAvatar` | `boolean` | ✓ | Render the sender avatar for this row. |
| `reserveAvatarSpace` | `boolean` | ✓ | Keep the group gutter stable when the avatar is hidden. |
| `showSenderName` | `boolean` | ✓ | Render the group sender name for this row. |
| `avatarPlacement` | `'leading' \| 'trailing'` | ✓ | Logical avatar side for incoming or optional self avatars. |
| `tail` | `boolean` | ✓ | Draw the bubble tail: a bubble surface ending its run (spec/message-grouping-vectors.json). |

### Contact {#contact}

`FlareContact`

> A directory contact.

**Used by: **[ContactList](/en/components/contact-list) · [ContactItem](/en/components/contact-item) · [ContactDetail](/en/components/contact-detail) · [GroupDetail](/en/components/group-detail) · [ProfileCard](/en/components/profile-card) · [GroupMemberGrid](/en/components/group-member-grid) · [ReadReceiptSheet](/en/components/read-receipt-sheet)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable unique id. |
| `name` | `string` | ✓ | Display name. |
| `avatarUrl` | `string` |  | Avatar image URL; falls back to initials when absent. |
| `signature` | `string` |  | Personal bio / signature line. |
| `presence` | `"online" \| "offline" \| "busy" \| "away"` |  | Presence state shown as a status dot. |
| `indexKey` | `string` |  | Explicit A–Z index letter; derived from name when absent. |

### FriendRequest {#friend-request}

`FlareFriendRequest`

> An incoming friend/contact request.

**Used by: **[NewFriendRequests](/en/components/new-friend-requests)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Request id. |
| `name` | `string` | ✓ | Requester display name. |
| `avatarUrl` | `string` |  | Requester avatar URL. |
| `message` | `string` |  | Optional greeting attached to the request. |
| `source` | `string` |  | Where the request came from, already worded by the host ("Added from a contact card, shared by X"); drawn as its own secondary line under the message. |
| `direction` | `'incoming' \| 'outgoing'` |  | Whether the viewer received or sent the request; defaults to incoming. |

### GroupSummary {#group-summary}

`FlareGroupSummary`

> A group shown in a group list.

**Used by: **[GroupList](/en/components/group-list)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Group id. |
| `name` | `string` | ✓ | Group name. |
| `avatarUrl` | `string` |  | Group avatar URL. |
| `memberCount` | `number` |  | Member count shown as a subtitle. |

### UserProfile {#user-profile}

`FlareUserProfile`

> The signed-in user's profile.

**Used by: **[ProfilePanel](/en/components/profile-panel) · [ProfileOverview](/en/components/profile-overview) · [ProfileEditor](/en/components/profile-editor)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | User id. |
| `name` | `string` | ✓ | Display name. |
| `avatarUrl` | `string` |  | Avatar URL. |
| `signature` | `string` |  | Bio / signature line. |
| `flareId` | `string` |  | Optional external/business id shown on the profile. |

### SettingsItem {#settings-item}

`FlareSettingsItem`

> One row in a settings section.

**Used by: **[ProfilePanel](/en/components/profile-panel) · [QuickTiles](/en/components/quick-tiles) · [SettingsRow](/en/components/settings-row)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `key` | `string` | ✓ | Stable row key emitted on interaction. |
| `label` | `string` | ✓ | Row label. |
| `icon` | `string` |  | Leading icon: a semantic name from the shared registry (an unknown name draws the registry's fallback glyph). |
| `kind` | [`FlareSettingKind`](/en/reference/data-types#setting-kind) |  | Row kind: navigation opens a page or picker (chevron), toggle is a switch, action runs in place (no chevron), value is read-only information and not a control. |
| `value` | `boolean` |  | Toggle state (for `kind: "toggle"`). |
| `detail` | `string` |  | Trailing detail text: the current value of a navigation row, or the information of a value row. Long text stacks under the label. |
| `badge` | `boolean \| number` |  | `true` draws a red dot before the chevron, read out with the row: something here is new (an update waiting in About). Vue also takes a number, the existing red count badge; Flutter writes the count as `badgeCount` and `badgeMore`; iOS and Compose take a boolean. A toggle row draws neither. |
| `description` | `string` |  | Compose only: a line under the label that says what the row does (a switch's consequence), in the secondary text colour on up to three lines; read with the row. |
| `tag` | `string` |  | A short warning tag before the chevron ("Update needed" on a plugin entry this build cannot open yet). It is words, read with the row; a toggle row draws none. |
| `badgeCount` | `number` |  | The red count badge, drawn in the dot's place by the shared count-badge rule (spec/count-badge-vectors.json). |
| `badgeMore` | `boolean` |  | There are more than `badgeCount`: the badge reads 99+. |
| `current` | `boolean` |  | The row is the one shown in the neighbouring pane: selected background, read as selected. |

### SettingsSection {#settings-section}

`FlareSettingsSection`

> A titled group of settings rows.

**Used by: **[ProfilePanel](/en/components/profile-panel) · [SettingsList](/en/components/settings-list)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `title` | `string` |  | Optional section header. |
| `items` | [`FlareSettingsItem[]`](/en/reference/data-types#settings-item) | ✓ | Rows in this section. |
| `footer` | `string` |  | A note under the section's card: what the rows do, or where else to change them. |

### ConversationRowModel {#conversation-row-model}

`FlareConversationRowModel`

> Package-owned conversation row view state (no runtime coupling).

**Used by: **[ConversationList](/en/components/conversation-list) · [ConversationRow](/en/components/conversation-row) · [GlobalSearchPanel](/en/components/global-search-panel)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Conversation id. |
| `displayName` | `string` |  | Conversation title. |
| `avatarUrl` | `string` |  | Conversation avatar URL. |
| `avatarLocalPath` | `string` |  | This device's cached copy of avatarUrl from the core; drawn ahead of the URL. |
| `kind` | `'single' \| 'group' \| 'channel' \| 'ai' \| 'system'` |  | What the conversation is; 'group' puts the group mark on the row's avatar. |
| `updatedAt` | `number \| string` |  | Last-activity timestamp for ordering/time display. |
| `unreadCount` | `number` |  | Unread badge count. |
| `lastMessagePreview` | `string` |  | Rendered last-message preview text. |
| `previewPending` | `boolean` |  | Preview is still syncing. |
| `draft` | `string` |  | Unsent draft, rendered as a preview prefix. |
| `lastMessage` | `{ text?; time?; content? } \| null` |  | Structured last message (alternative to preview). |
| `pinned` | `boolean` |  | Pinned to the top. |
| `muted` | `boolean` |  | Notifications muted. |
| `archived` | `boolean` |  | Archived out of the main list. |
| `timestampLabel` | `string` |  | Host-formatted locale/timezone-aware timestamp. |
| `mentioned` | `boolean` |  | Unread mention. |
| `typing` | `boolean` |  | Typing, below draft and failure priority. |
| `failed` | `boolean` |  | Last send failed, highest preview priority. |

### PinnedMessageItem {#pinned-message-item}

`PinnedMessageItem`

> A pinned message shown in the pinned bar.

**Used by: **[PinnedMessageBar](/en/components/pinned-message-bar)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `serverId` | `string` | ✓ | Server message id. |
| `clientMsgId` | `string` | ✓ | Client message id. |
| `senderDisplayName` | `string` | ✓ | Sender name shown on the pin. |
| `content` | `{ contentType?; data? }` |  | Message content used to render the preview. |

### VoteOption {#vote-option}

`FlareVoteOption`

> One option in a vote/poll message.

**Used by: **[VoteMessage](/en/components/vote-message)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `text` | `string` | ✓ | Option label. |
| `pct` | `number \| null` |  | Known result percentage (0–100). Omit or pass null when results are unavailable; never fabricate zero. |

### MediaResolveRequest {#media-resolve-request}

`FlareMediaResolveRequest`

> What a `MediaResolver` receives to produce a displayable URL.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `kind` | [`FlareMediaKind`](/en/reference/data-types#media-kind) | ✓ | Media kind being resolved. |
| `messageId` | `string` |  | Owning message id. |
| `fileId` | `string` |  | Backend file id. |
| `url` | `string` |  | Pre-known URL, if any. |
| `localPath` | `string` |  | Local cached path, if any. |
| `mimeType` | `string` |  | MIME type hint. |
| `fileName` | `string` |  | Original file name. |

### NotificationGuideAction {#notification-guide-action}

`FlareNotificationGuideAction`

> One extra way to keep background delivery working, offered by the host (a phone maker's auto-start page).

**Used by: **[NotificationDeliverySettings](/en/components/notification-delivery-settings)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `label` | `string` |  | Row label; defaults to the kit's "自启动管理" / "Auto-start settings" (strings `backgroundDeliveryAutoStart`, Vue `notificationDeliverySettings.autoStart`). |
| `onSelect` | `() => void` | ✓ | Opens the page. |

### InAppNotification {#in-app-notification}

`FlareInAppNotification`

> A message that arrived while the app is open on another screen, as the host maps it from the engine's `notification.present` (surface `inApp`).

**Used by: **[InAppNotificationBanner](/en/components/in-app-notification-banner)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `collapseId` | `string` | ✓ | One banner per collapse id: a newer item with the same id replaces the shown or waiting one in place. |
| `conversationId` | `string` | ✓ | The conversation the banner opens; also seeds the avatar colour. |
| `messageId` | `string` |  | The newest message the banner stands for, handed back on open. |
| `title` | `string` | ✓ | Conversation or sender name; its initials stand in for a missing avatar. |
| `body` | `string` | ✓ | The preview, drawn on one line and ellipsised. |
| `count` | `number` |  | Unread messages the banner stands for (default 1); above 1 the kit's "[3条]" / "[3 messages]" goes before the body. |
| `channel` | [`InAppNotificationChannel`](/en/reference/data-types#in-app-notification-channel) |  | messages (default) and quiet look the same; mentions and urgent carry a tag before the body and an accent. |
| `avatarUrl` | `string` |  | Conversation avatar the host resolved; the initials of `title` without it. |

### InAppNotifications {#in-app-notifications}

`FlareInAppNotifications`

> The presenter the app feeds and InAppNotificationHost draws: the visible banner and the ones waiting (spec/in-app-notification-vectors.json).

**Used by: **[InAppNotificationHost](/en/components/in-app-notification-host)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `current` | `InAppNotification \| null` | ✓ | The visible banner. |
| `pending` | [`InAppNotification[]`](/en/reference/data-types#in-app-notification) | ✓ | Banners waiting, oldest first, at most three. |
| `present` | `(notification: InAppNotification) => void` | ✓ | Shows, replaces or queues an item. |
| `dismiss` | `() => void` | ✓ | The visible banner goes; the next waiting one shows. |
| `clear` | `(collapseIds: string[]) => void` | ✓ | Takes away the banners of these collapse ids (the engine's notification.clear). |
| `clearAll` | `() => void` | ✓ | Takes every banner away (notification.clear with all). |

### QuietHours {#quiet-hours}

`FlareQuietHours`

> When new messages arrive silently, in device local time.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `enabled` | `boolean` | ✓ | Whether quiet hours apply; the times are kept while they are off. |
| `startMinute` | `number` | ✓ | Minutes after midnight, 0 to 1439. |
| `endMinute` | `number` | ✓ | Minutes after midnight; not after the start means the next day (equal is the whole day). |
| `weekdays` | `number` | ✓ | Bits, bit 0 Monday … bit 6 Sunday; 0 is every day. |
| `allowMentions` | `boolean` | ✓ | Messages that mention the person still alert. |

### NotificationAlertPreferences {#notification-alert-preferences}

`FlareNotificationAlertPreferences`

> A person's notification preferences as NotificationAlertSettings edits them; the shape of the protocol's user notification settings.

**Used by: **[NotificationAlertSettings](/en/components/notification-alert-settings)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `quietHours` | [`QuietHours`](/en/reference/data-types#quiet-hours) | ✓ | Quiet hours. |
| `preview` | [`NotificationPreview`](/en/reference/data-types#notification-preview) | ✓ | What notifications show. |
| `multiDevice` | [`MultiDeviceAlert`](/en/reference/data-types#multi-device-alert) | ✓ | How the phone alerts while another device is in use. |

### ComposerCapabilities {#composer-capabilities}

`FlareComposerCapabilities`

> Host-owned availability of the composer's "+" actions and toolbar tools; presentation only, the server still decides what may be sent.

**Used by: **[Composer](/en/components/composer) · [ComposerActionPanel](/en/components/composer-action-panel)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `availableActionIds` | `string[]` |  | "+" panel ids to keep; omitted keeps every action. |
| `availableToolIds` | [`ComposerToolId[]`](/en/reference/data-types#composer-tool-id) |  | Toolbar tools to show (emoji, mention, voice, image, richText, attachments — the "+" button); omitted shows every tool, a list shows only the tools it names. SwiftUI spells it availableToolIDs. |
| `mentions` | `boolean` |  | Whether the conversation supports @ at all (false for a direct chat); Flutter, SwiftUI and Compose take the composer's own mention switch. |

### InviteCodeCheckResult {#invite-code-check-result}

`FlareInviteCodeCheckResult`

> Result of the host's invite-code pre-check.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `valid` | `boolean` | ✓ | The code can be used to register. |
| `inviterDisplayName` | `string` |  | Masked display name of the inviter the code resolves to. |

### ReferralStats {#referral-stats}

`FlareReferralStats`

> Referral counts per depth for the current person.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `direct` | `number` | ✓ | People who registered with this person's code. |
| `l2` | `number` | ✓ | Second-level referrals. |
| `l3` | `number` | ✓ | Third-level referrals. |
| `total` | `number` | ✓ | Whole team size as the server counts it. |

### Invitee {#invitee}

`FlareInvitee`

> One person invited directly by the current person.

**Used by: **[MyInvitePanel](/en/components/my-invite-panel)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `userId` | `string` | ✓ | Stable identity; echoed by `select` and used as avatar seed. |
| `displayName` | `string` | ✓ | Display name. |
| `avatarUrl` | `string` |  | Avatar URL when the host has one. |
| `joinedAt` | `number` | ✓ | Registration time, epoch milliseconds. |

### ChartPoint {#chart-point}

`FlareChartPoint`

> One reading of a ChartCard series.

**Used by: **[ChartCard](/en/components/chart-card)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `label` | `string` | ✓ | What the reading is for — a date, a period, a name — already formatted by the host. |
| `value` | `number \| null` | ✓ | The reading. `null` when there is none for this label (a gap); never substitute zero. |

### DataTableColumn {#data-table-column}

`FlareDataTableColumn`

> One column of a DataTable.

**Used by: **[DataTable](/en/components/data-table)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `key` | `string` | ✓ | Field of the row this column reads; also names the `cell-<key>` slot. |
| `title` | `string` | ✓ | Header text; on a narrow container it labels every stacked cell. |
| `width` | `number \| string` |  | Fixed width (a number is px). |
| `minWidth` | `number \| string` |  | Lower bound when the table shares the space out. |
| `sortable` | `boolean` |  | Draw a sort control in the header; the host sorts and passes `sort` back. |
| `align` | `'start' \| 'center' \| 'end'` |  | Horizontal alignment of the header and the cells. Default `start`. |
| `ellipsis` | `boolean` |  | Keep the cell on one line and cut it with an ellipsis; the full text stays in `title`. |
| `slot` | `string` |  | Slot that renders this column's cells. Default `cell-<key>`. |
| `hideable` | `boolean` |  | False keeps the column out of the column chooser: it is always visible. Default true. |

### DataTableSort {#data-table-sort}

`FlareDataTableSort`

> The sort a DataTable shows and reports.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `key` | `string` | ✓ | Column key. |
| `order` | `'asc' \| 'desc'` | ✓ | Direction. |

### DataTablePagination {#data-table-pagination}

`FlareDataTablePagination`

> Server-side paging of a DataTable: what page is shown, and how many rows exist or, for a cursor source, whether another page follows.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `page` | `number` | ✓ | 1-based current page. |
| `pageSize` | `number` | ✓ | Rows per page. |
| `total` | `number` |  | Rows on the server, not on this page. Omit it for a cursor-paged source that cannot count. |
| `hasNext` | `boolean` |  | Cursor sources: whether the server has a page after this one (its `has_more`). Ignored when `total` is given. |
| `pageSizes` | `number[]` |  | Page sizes the person may pick; omitted draws no page-size control. |

### PermissionNode {#permission-node}

`FlarePermissionNode`

> One node of a PermissionTree: a permission code, or a group of them.

**Used by: **[PermissionTree](/en/components/permission-tree)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `code` | `string` | ✓ | The permission code a leaf stands for; a parent's code only groups. |
| `name` | `string` | ✓ | Display name. |
| `description` | `string` |  | One line under the name. |
| `children` | [`FlarePermissionNode[]`](/en/reference/data-types#permission-node) |  | Child nodes; a node with children is a group. |

### DescriptionItem {#description-item}

`FlareDescriptionItem`

> One label / value line of a DescriptionList.

**Used by: **[DescriptionList](/en/components/description-list)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `key` | `string` | ✓ | Stable id of the line; also names the `item-<key>` slot. |
| `label` | `string` | ✓ | What the value is. |
| `value` | `string \| number \| null` |  | The value as text, formatted by the host. `null`, `undefined` and an empty string are "not set". |
| `span` | `number` |  | Columns this line spans; clamped to the list's columns. Default 1. |
| `monospace` | `boolean` |  | Draw the value in the monospaced face — ids, codes, keys. |
| `copyable` | `boolean` |  | Draw a copy key after the value. |

### ConfirmReason {#confirm-reason}

`FlareConfirmReason`

> The reason a DangerConfirm asks for before a recorded change (an audit reason).

**Used by: **[DangerConfirm](/en/components/danger-confirm)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `label` | `string` | ✓ | Field label, e.g. "Audit reason". |
| `placeholder` | `string` |  | Placeholder of the field. |
| `hint` | `string` |  | A line under the field: who reads the reason, where it is kept. |
| `maxLength` | `number` |  | Characters the field takes. |
| `maxBytes` | `number` |  | UTF-8 bytes the trimmed reason may take; more marks the field and holds the confirm key. |
| `optional` | `boolean` |  | The reason may be left empty. Default false. |

### RedPacketClaim {#red-packet-claim}

`FlareRedPacketClaim`

> One row of the red packet claim list: the host resolves name and avatar, the kit formats amount and time.

**Used by: **[RedPacketDetail](/en/components/red-packet-detail)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Claimant user id; seeds the avatar. |
| `name` | `string` | ✓ | Display name. |
| `avatar` | `string` |  | Avatar URL or media id. |
| `amountMinor` | `string` | ✓ | Claimed amount, minor units. |
| `claimedAtMs` | `number` | ✓ | Claim time. |
| `best` | `boolean` | ✓ | The server's best-luck mark. |

### LocationCoordinate {#location-coordinate}

`FlareLocationCoordinate`

> A WGS-84 coordinate (what requestCurrentLocation answers).

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `latitude` | `number` | ✓ | Latitude, -90..90. |
| `longitude` | `number` | ✓ | Longitude, -180..180. |

### LocationAddress {#location-address}

`FlareLocationAddress`

> What a reverse geocode answers for a coordinate.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `title` | `string` | ✓ | Place name. |
| `address` | `string` | ✓ | Address line. |

### LocationPlace {#location-place}

`FlareLocationPlace`

> A place the location picker lists and sends: a nearby POI, a search result or the current location (id "current").

**Used by: **[LocationPicker](/en/components/location-picker)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable place id; "current" is the device position. |
| `title` | `string` | ✓ | Place name. |
| `address` | `string` | ✓ | Address line. |
| `latitude` | `number` | ✓ | WGS-84 latitude. |
| `longitude` | `number` | ✓ | WGS-84 longitude. |
| `distanceM` | `number` |  | Distance from the search centre in metres, when the host knows it; drawn as "120m" / "1.2km". |

### LocationValue {#location-value}

`FlareLocationValue`

> A location message as the Vue timeline reports it in locationOpen; Flutter, SwiftUI and Compose pass their location content.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `latitude` | `number` | ✓ | WGS-84 latitude (NaN without one). |
| `longitude` | `number` | ✓ | WGS-84 longitude. |
| `title` | `string` | ✓ | Place name. |
| `address` | `string` | ✓ | Address line. |
| `snapshotUrl` | `string` |  | Static map URL. |
| `provider` | [`LocationProvider`](/en/reference/data-types#location-provider) |  | Map service named by the payload, osm when it names none. |

### ContactPickerEntry {#contact-picker-entry}

`FlareContactPickerEntry`

> One person the contact picker can return.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `userId` | `string` | ✓ | The person's user id; a contact card carries it. |
| `name` | `string` | ✓ | Display name; searched. |
| `avatarUrl` | `string` |  | Avatar URL. |
| `subtitle` | `string` |  | Secondary line (department, handle); searched. |
| `isSelf` | `boolean` |  | The signed-in user: drawn with "(me)" and still selectable. |

### ContactPickerGroup {#contact-picker-group}

`FlareContactPickerGroup`

> One tab of the contact picker.

**Used by: **[ContactPicker](/en/components/contact-picker)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | friends, groupMembers or the host's own id. |
| `label` | `string` |  | Tab label; the kit labels friends and groupMembers itself. |
| `entries` | [`ContactPickerEntry[]`](/en/reference/data-types#contact-picker-entry) | ✓ | The people in the tab, in display order. |

### PluginViewModel {#plugin-view-model}

`FlarePluginViewModel`

> A resolved plugin view (core SDK ResolvedPluginView).

**Used by: **[PluginView](/en/components/plugin-view) · [PluginDetailSheet](/en/components/plugin-detail-sheet) · [AccountView](/en/components/account-view)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `presentation` | `{renderer: string, props: Record<string, unknown>, actions: Record<string, string>}` |  | Optional compiled-in Kit composition with bounded resolved display values and references to visible declared actions. Unknown renderers use the document. No network or authorization semantics. |
| `available` | `boolean` | ✓ | False: only the title shows (disabled plugin, history). |
| `title` | `string` | ✓ | Card title. |
| `fields` | `{label, value}[]` | ✓ | Label/value rows (v1). |
| `actions` | [`PluginAction[]`](/en/reference/data-types#plugin-action) | ✓ | Footer actions, labels translated; block-owned actions are not here. |
| `blocks` | [`PluginBlock[]`](/en/reference/data-types#plugin-block) |  | Display blocks, in order; unknown kinds are skipped. |
| `inputs` | [`PluginInput[]`](/en/reference/data-types#plugin-input) |  | Every input of the document; an action's form names the ones it collects. |
| `detail` | `boolean` |  | The contribution has a detail view ("see all"). |
| `nextCursor` | `string` |  | Detail and page views: the cursor of the next page (core SDK paging, a non-blank scalar of at most 256 bytes). While it is set PluginDetailSheet and PluginPage offer load more; the host fetches that page and passes back the merged view. |
| `menuActions` | [`PluginAction[]`](/en/reference/data-types#plugin-action) |  | Actions in the card's ⋯ menu (placement menu), in order; absent when empty. |
| `unavailableReason` | `'disabled' \| 'not_installed' \| 'no_permission' \| 'unsupported_platform' \| 'incompatible_version' \| 'catalog_unreachable' \| 'unbound_copy'` |  | Why the view is unavailable or read-only. |

### PluginAction {#plugin-action}

`FlarePluginAction`

> A resolved action; target and input are opaque to the kit.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Opaque id handed back in action(id, payload). |
| `label` | `string` | ✓ | Key label. |
| `style` | [`PluginActionStyle`](/en/reference/data-types#plugin-action-style) |  | primary or danger; secondary when absent. |
| `confirm` | `string` |  | Asked first in the kit DangerConfirm. |
| `form` | `string[]` |  | Input ids collected first in PluginForm. |
| `values` | `Record<string, unknown>` |  | An admin page action's input bound over the page data; the view sends it back as the payload's input (Vue). |

### PluginBlock {#plugin-block}

`FlarePluginBlock`

> One display block, tagged by kind (see spec/plugin-view-vectors.json for each shape).

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `kind` | `'text' \| 'fields' \| 'choices' \| 'entries' \| 'people' \| 'status' \| 'progress' \| 'time' \| 'divider' \| 'note' \| 'rows'` | ✓ | Block kind; rows on plugin pages (a list on every kit) and in the Vue console (a table). |
| `text` | `{text, maxLines?, style: 'body' \| 'title' \| 'secondary'}` |  | Collapsible text with expand. |
| `fields` | `{fields: {label, value}[]}` |  | Label/value rows. |
| `choices` | `{options: PluginChoice[], multiple, voted, closed, showResults, total?, inputName, maxSelections?, action?: PluginAction}` |  | Options; action is the block's submit action. maxSelections (multiple only, 1..=options) caps the draft: options outside it are disabled once it is full. |
| `entries` | `{items: {index, text, name?, userId?, group?: {key, label, count?, total?, percent?}, badge?: PluginBadge}[], numbered, grouped?, total, more, emptyText?}` |  | A list (sign-ups, voters, a ledger); grouped lists put a header before each item with group; an item's badge draws before its text. |
| `people` | `{groups: {label, userIds, count, tone?}[]}` |  | Avatar stacks with a count per group. |
| `status` | `{label?, text, tone}` |  | A badge. |
| `progress` | `{label?, value, total, percent}` |  | A bar with value/total. |
| `time` | `{label?, atMs, endMs?, countdown}` |  | An instant or range, optionally counting down. |
| `note` | `{text, tone?}` |  | A tinted note. |
| `rows` | `{source, columns: {label, format}[], rows: {key, cells: {text, timeMs?}[], actions: {id, input, values?}[], detailInput?, badge?: PluginBadge}[], nextCursor?, actions: PluginAction[], emptyText?, filters?: string[]}` |  | Rows of a plugin page (a list on every kit: badge and first cell, the other cells, action keys; once per key; they page with the page) or of a Vue console table. filters lists the ids of the view's inputs shown as the page's filters (absent: every input); the other inputs belong to action forms (flarePluginFilterInputs). |

### PluginChoice {#plugin-choice}

`FlarePluginChoice`

> One option of a choices block.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `index` | `number` | ✓ | Position, submitted in selection. |
| `label` | `string` | ✓ | Option text. |
| `selected` | `boolean` | ✓ | The viewer chose it. |
| `count` | `number` |  | Votes, when results show. |
| `percent` | `number` |  | 0..100, when results show. |

### PluginInput {#plugin-input}

`FlarePluginInput`

> A resolved form input (UiInput).

**Used by: **[PluginForm](/en/components/plugin-form)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Key of the value in formValues. |
| `kind` | [`PluginInputKind`](/en/reference/data-types#plugin-input-kind) | ✓ | Control kind. |
| `label` | `string` | ✓ | Field label. |
| `required` | `boolean` |  | A value is required. |
| `placeholder` | `string` |  | Placeholder. |
| `maxLength` | `number` |  | Characters (text 256, textarea 2000, options item 100 by default). |
| `min` | `number` |  | number: smallest value; options, members: fewest items. |
| `max` | `number` |  | number: largest value; options, members: most items (members max 1 = single pick). |
| `default` | `unknown` |  | Initial value. |
| `choices` | `{value, label}[]` |  | select only. |

### PluginFormError {#plugin-form-error}

`FlarePluginFormError`

> One problem with a submitted value (UiFormError).

**Used by: **[RedPacketPage](/en/components/red-packet-page) · [PluginView](/en/components/plugin-view) · [PluginForm](/en/components/plugin-form) · [PluginDetailSheet](/en/components/plugin-detail-sheet) · [PluginPage](/en/components/plugin-page) · [AccountView](/en/components/account-view)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `input` | `string` | ✓ | Input id. |
| `issue` | [`PluginFormIssue`](/en/reference/data-types#plugin-form-issue) | ✓ | What is wrong. |

### PluginUser {#plugin-user}

`FlarePluginUser`

> What resolveUser answers for a user id.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `name` | `string` | ✓ | Display name. |
| `avatarUrl` | `string` |  | Avatar; initials when absent or failing. |

### PluginMember {#plugin-member}

`FlarePluginMember`

> A candidate for a members input.

**Used by: **[RedPacketPage](/en/components/red-packet-page) · [PluginView](/en/components/plugin-view) · [PluginForm](/en/components/plugin-form) · [PluginDetailSheet](/en/components/plugin-detail-sheet) · [PluginPage](/en/components/plugin-page) · [AccountView](/en/components/account-view)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `userId` | `string` | ✓ | Submitted id. |
| `name` | `string` | ✓ | Display name. |
| `avatarUrl` | `string` |  | Avatar. |

### PluginActionPayload {#plugin-action-payload}

`FlarePluginActionPayload`

> What action(id, payload) carries.

**Native symbols: **

- Flutter: `FlarePluginActionPayload` — row: FlarePluginRowInput, a record typedef ({String key, Object? input}).
- SwiftUI: `PluginActionPayload` — row: PluginRowRef {key, input: [String: PluginJSONValue]}.
- Compose: `PluginActionPayload` — row: PluginActionRow(key, input).

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `selection` | `number[]` |  | Chosen option indices (choices), ascending. |
| `formValues` | `Record<string, unknown>` |  | Submitted form values by input id. |
| `row` | `{key, input}` |  | The row of a rows action. |
| `input` | `Record<string, unknown>` |  | A page action's values (Vue admin pages). |

### PluginBadge {#plugin-badge}

`FlarePluginBadge`

> An entry's or a row's enumerated value as words and a tone (the plugin's valueLabels), such as a ledger line's kind.

**Native symbols: **

- Flutter: `FlarePluginBadge`
- SwiftUI: `PluginBadge`
- Compose: `PluginBadge`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `text` | `string` | ✓ | The words, translated; an unmapped value as sent. |
| `tone` | [`PluginTone`](/en/reference/data-types#plugin-tone) | ✓ | Semantic colour of the kit tag; an unknown tone draws neutral. |

### PluginPageRef {#plugin-page-ref}

`FlarePluginPageRef`

> The page a PluginPage shows, as invokePageAction names it.

**Used by: **[PluginPage](/en/components/plugin-page)

**Native symbols: **

- Flutter: `FlarePluginPageRef`
- SwiftUI: `PluginPageRef`
- Compose: `PluginPageRef`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `pluginId` | `string` | ✓ | The plugin's id. |
| `page` | `string` | ✓ | The page contribution's id. |

### PluginPageViewModel {#plugin-page-view-model}

`FlarePluginPageViewModel`

> A resolved plugin page (the core SDK's pluginPage result): every PluginViewModel field (nextCursor is the page's next page; rows and entries page with it) plus data. An unavailable page is {available: false, title: "", unavailableReason}.

**Used by: **[PluginPage](/en/components/plugin-page)

**Native symbols: **

- Flutter: `FlarePluginPageViewModel` — Extends FlarePluginViewModel with data.
- SwiftUI: `PluginPageViewModel` — A wrapper {view: PluginViewModel, data: PluginJSONValue?}; @dynamicMemberLookup reads the view's fields.
- Compose: `PluginPageViewModel` — A wrapper data class {view: PluginViewModel, data: Map<String, Any?>?} with fromJson / fromMap (a Kotlin data class cannot extend one).

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `data` | `Record<string, unknown>` |  | What the page was resolved against (the first page's source result, or the arguments of a page without a source); only while available. Page actions carry it back. |

### PluginPageActionPayload {#plugin-page-action-payload}

`FlarePluginPageActionPayload`

> What PluginPage's action(id, payload) carries: the request invokePageAction takes, without the platform and the gesture.

**Native symbols: **

- Flutter: `FlarePluginPageActionPayload` — Extends FlarePluginActionPayload; toJson() is the request.
- SwiftUI: `PluginPageActionPayload` — Encodes to the request; init(page:view:payload:).
- Compose: `PluginPageActionPayload` — toJson() is the request; of(page, view, payload).

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `page` | [`PluginPageRef`](/en/reference/data-types#plugin-page-ref) | ✓ | The page, from the page prop. |
| `data` | `Record<string, unknown>` |  | view.data, when the view has it. |
| `row` | `{key, input}` |  | A row action's row: its key and the input the view bound for that action (rows[].actions[].input). |
| `selection` | `number[]` |  | A choices submit's option indices, ascending. |
| `formValues` | `Record<string, unknown>` |  | The values of the action's form, when it collected one. |

### MessageReadSummary {#message-read-summary}

`FlareMessageReadSummary`

> The SDK's group read summary of the viewer's own message (MessageReceiptView.readSummary).

**Used by: **[MessageMeta](/en/components/message-meta)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `readCount` | `number` | ✓ | Members who read it. |
| `unreadCount` | `number` | ✓ | Members who have not. |
| `total` | `number` | ✓ | Members it was sent to. |

### RedPacketDetailsView {#red-packet-details-view}

`FlareRedPacketDetailsView`

> The plugin's details result for one viewer; amounts the viewer may not see are absent.

**Used by: **[RedPacketDetail](/en/components/red-packet-detail)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `viewerRole` | [`RedPacketViewerRole`](/en/reference/data-types#red-packet-viewer-role) | ✓ | Who is looking. |
| `status` | [`RedPacketStatus`](/en/reference/data-types#red-packet-status) | ✓ | Packet status. |
| `kind` | [`RedPacketKind`](/en/reference/data-types#red-packet-kind) | ✓ | Packet kind. |
| `greeting` | `string` | ✓ | The greeting. |
| `currency` | `string` | ✓ | ISO 4217 code. |
| `currencyExponent` | `number` | ✓ | Fraction digits of the currency. |
| `totalMinor` | `string` |  | Total in minor units for the sender and paid claimants. |
| `claimedMinor` | `string` |  | Claimed so far, minor units (sender only). |
| `remainingMinor` | `string` |  | Remaining balance in minor units for the sender. This can change before settlement. |
| `refundedMinor` | `string` |  | Returned to the sender, minor units (sender only). |
| `myAmountMinor` | `string` |  | What the viewer received, minor units. |
| `claimedCount` | `number` | ✓ | Shares claimed. |
| `shareCount` | `number` | ✓ | Shares in total. |
| `createdAtMs` | `number` | ✓ | Created at. |
| `completedAtMs` | `number` |  | All shares taken at. |
| `expiresAtMs` | `number` | ✓ | Expires at. |
| `refundedAtMs` | `number` |  | Returned at. |
| `claimsListed` | `boolean` | ✓ | The viewer may see the claim list. |

### MessageRenderContext {#message-render-context}

`FlareContentContext`

> What a registered content renderer is told about the message it draws (Vue: the renderer's props).

**Native symbols: **

- Flutter: `FlareContentContext`
- SwiftUI: `FlareContentContext`
- Compose: `FlareContentContext`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `messageId` | `string` |  | The message's id in the core: the server id, else the client id. Absent outside a message row. |
| `conversationId` | `string` |  | The conversation the message is in. |
| `senderId` | `string` |  | The sender's id. |
| `senderName` | `string` |  | The display name the host gave the message's sender, trimmed; absent when empty. Never the id or a placeholder word: the renderer chooses its own fallback. |
| `self` | `boolean` | ✓ | The viewer sent the message (Vue isSelf). |
| `selectionMode` | `boolean` |  | The row is in multi-select: the content's controls do not respond. |
| `surface` | [`FlareMessageSurface`](/en/reference/data-types#message-surface) |  | The surface the row draws the content on. |

### MeMenuItem {#me-menu-item}

`FlareMeMenuItem`

> One item of the IM SDK's features.meMenu, as the kit reads it.

**Native symbols: **

- Flutter: `FlareMeMenuItem`
- SwiftUI: `FlareMeMenuItem`
- Compose: `FlareMeMenuItem`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `kind` | `"builtin" \| "plugin"` | ✓ | A built-in destination or a plugin page entry; other kinds are dropped. |
| `id` | `string` | ✓ | moments / reports / invite / settings for a built-in item; `plugin:<contributionId>` for a plugin item. |
| `icon` | `string` |  | A kit icon name; another name falls back to plugin. |
| `title` | `string` |  | A plugin item's title. |
| `order` | `number` |  | The SDK's sort key; the kit keeps the given order and does not re-sort. |
| `upgrade` | `{ minBuild?: number } \| null` |  | The SDK's upgrade placeholder: this build cannot open the plugin's page yet (`minBuild`, when known, is the first build that can). flareMePage keeps the row and gives it the pluginUpgradeBadge tag; the host opens its upgrade notice. |

### MeMenu {#me-menu}

`FlareMeMenu`

> The IM SDK's features.meMenu result; flareMePage(menu, labels, summaries, locale) turns it into the Me page's services, records and settings (spec/me-page-vectors.json).

**Native symbols: **

- Flutter: `FlareMeMenu`
- SwiftUI: `FlareMeMenu`
- Compose: `FlareMeMenu` — FlareMeMenu.parse(json) reads the SDK's JSON.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `items` | [`MeMenuItem[]`](/en/reference/data-types#me-menu-item) | ✓ | The items in the SDK's order. |
| `complete` | `boolean` | ✓ | False when the switches or the plugin catalog were not read: the host reads again later. |

### ForwardItem {#forward-item}

`FlareForwardItem`

> One message of a merged-forward record.

**Native symbols: **

- Flutter: `FlareForwardItem`
- SwiftUI: `FlareForwardItem`
- Compose: `FlareForwardItem`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `senderName` | `string` |  | The original sender's name (core sourceSenderName); blank reads as forwardRecordUnknownSender. |
| `sentAtMs` | `number` |  | When the original was sent (core sourceMessageTimeMs). |
| `plainText` | `string` |  | The original's plain text, the preview line when present. |
| `content` | `MessageContent` |  | The original content, mapped by the host like any message content. |

### ForwardContent {#forward-content}

`FlareForwardContent`

> A merged-forward record (content type forward, card surface), drawn as Vue ForwardView draws it (spec/message-forward-vectors.json). Vue reads the core payload directly.

**Native symbols: **

- Flutter: `FlareForwardContent`
- SwiftUI: `FlareForwardContent`
- Compose: `FlareForwardContent`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `title` | `string` |  | The record's own title; blank reads as forwardRecordTitle. |
| `mode` | `"unspecified" \| "single" \| "merged"` |  | The core's ForwardMode (0, 1, 2). One item that is not merged draws inline. |
| `items` | [`ForwardItem[]`](/en/reference/data-types#forward-item) | ✓ | The forwarded messages in order. |

### MessageMenuSource {#message-menu-source}

`FlareMessageMenuSource`

> What MessageList builds the long-press sheet and the pointer menu from (native kits).

**Used by: **[MessageList](/en/components/message-list)

**Native symbols: **

- Flutter: `FlareMessageMenuSource`
- SwiftUI: `FlareMessageMenuSource`

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `availability` | `(message) => MessageActionAvailability \| null` | ✓ | The host's current snapshot for the message (synchronous); null while it has none, and once it no longer holds (the host drops it and redraws the list). |
| `prefetch` | `(messageIds: string[]) => void` |  | Rows coming on screen, a menu asked for without a snapshot, and the message an open pointer menu shows once the host drops its snapshot (the kit asks again itself, once until a snapshot is back): read their availability ahead of a menu. |
| `hiddenActions` | `Set<string>` |  | As MessageActionSheet. |
| `extraActions` | `(message) => MessageMenuEntry[]` |  | The host's entries for this message, in both menus (a report action only on someone else's message; Vue's MessageMenuExtension.available). |
| `perform` | `(message, actionId: string) => void` | ✓ | The chosen entry, from either menu. |

### UserIdentityValue {#user-identity-value}

`FlareUserIdentityValue`

> Presentation-only summary of one person for console surfaces: no internal ID, contact data or runtime lookup.

**Used by: **[UserIdentity](/en/components/user-identity)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `name` | `string` |  | Nickname, shown in full. |
| `account` | `string` |  | One account name (a username or one configured sign-in account), never the internal user id. |
| `avatarUrl` | `string` |  | Avatar image; a failed load keeps the initial avatar. |
| `state` | `"ready" \| "loading" \| "unavailable"` |  | Lookup state; absent means ready. |

### ConnectionStatus {#connection-status}

`FlareConnectionStatus`

> The core SDK's connection status (`connection://status`), as ConnectionNotice reads it.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `phase` | [`FlareConnectionPhase`](/en/reference/data-types#connection-phase) | ✓ | Where the connection stands. |
| `quality` | `"good" \| "poor"` |  | online: the line's quality. Neither value shows a banner. |
| `progress` | `number` |  | syncing: how far the catch-up has come, 0 to 1. |
| `nextRetryAt` | `number` |  | reconnecting: when the next attempt starts, epoch milliseconds on the device clock. |
| `attempt` | `number` |  | reconnecting: which attempt this is. Not shown. |
| `reason` | `FlareConnectionActionReason \| string` |  | Why, as the SDK reports it (any string is taken; switching carries its own). Only actionRequired reads it: kicked, expired, upgradeRequired and appUnavailable have words, and any other reason or none reads as expired. |
| `developmentMode` | `boolean` |  | The SDK runs on development endpoints: the notice draws the development mode badge. |

### AccessStatus {#access-status}

`FlareAccessStatus`

> What `access.getStatus` returns, as far as AccessDiagnostics reads it.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `loaded` | `boolean` | ✓ | The directory holds a usable manifest. |
| `serial` | `number \| null` |  | The manifest's serial. |
| `source` | `string \| null` |  | `seed`, `https:<mirror base>`, `wellKnown:<apId>`, `recovery`, `development` or `none`. |
| `stale` | `boolean` |  | Past its expiry: still connectable. |
| `developmentMode` | `boolean` |  | The SDK runs on development endpoints. |
| `regionId` | `string \| null` |  | The manifest's region. |
| `accessPointId` | `string \| null` |  | The access point of the current connection. |
| `protocol` | `string \| null` |  | The current connection's protocol: quic or ws. |
| `connectAck` | `FlareAccessConnectAck \| null` |  | The current connection's diagnostics. |
| `recovering` | `FlareAccessRecovering \| null` |  | There only while every line has failed. |

### AccessConnectAck {#access-connect-ack}

`FlareAccessConnectAck`

> The part of `access.getStatus.connectAck` AccessDiagnostics reads.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `accessPointId` | `string \| null` |  | The access point the server reports for the connection. |
| `accessPointMismatch` | `boolean` |  | The server reports a different access point than the client chose. |

### AccessRecovering {#access-recovering}

`FlareAccessRecovering`

> `access.getStatus.recovering`, as AccessDiagnostics reads it.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `rounds` | `number` | ✓ | Bootstrap rounds so far. |
| `nextRoundAtMs` | `number \| null` |  | When the next round starts; missing while the device has no network. |

### AccessPoint {#access-point}

`FlareAccessPoint`

> One line of `access.listAccessPoints`, as AccessDiagnostics reads it.

**Used by: **[AccessDiagnostics](/en/components/access-diagnostics)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `accessPointId` | `string` | ✓ | The access point. |
| `regionId` | `string \| null` |  | Its region; lines are grouped by it. |
| `host` | `string \| null` |  | Its host name. |
| `status` | `string` | ✓ | active, draining, disabled or unknown; any other string reads unknown. |
| `rttMs` | `number \| null` |  | Measured latency in milliseconds. |
| `breaker` | `string` | ✓ | closed, open or halfOpen. |
| `pinned` | `boolean` | ✓ | Pinned by hand. |
| `current` | `boolean` | ✓ | The line in use. |

### UpdateProgress {#update-progress}

`FlareUpdateProgress`

> `UpdateStatus.progress`, as UpdatePrompt reads it.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `received` | `number` | ✓ | Bytes received so far. |
| `total` | `number \| null` |  | Bytes in all; missing while the size is not known, which reads as indeterminate. |

### ResourcePack {#resource-pack}

`FlareResourcePack`

> One entry of `update.get_resources`. The host hands the list over as it is: Vue `applyFlareResourceOverlay(packs)` folds it into the kit, and the native kits build a `FlareResourceOverlay` whose copy and colours go through the existing scope, environment or CompositionLocal. What a pack may change is the kit's (spec/resource-overlay-vectors.json): copy and colours that exist, and emoji it adds. A pack is data; it adds no behaviour.

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | The pack's id. Packs apply in the order given, which the engine sorts by id. |
| `kind` | `'strings' \| 'tokens' \| 'emoji' \| 'help'` | ✓ | What the pack holds. The kit has no help page, so a help pack stays with the host. |
| `packVersion` | `number` | ✓ | The pack's version. |
| `contentJson` | `string` | ✓ | The pack as JSON text, with `schema` `flare.resource.v1`. The kit parses it; a pack it cannot read is ignored. |

### ReauthDestination {#reauth-destination}

`FlareReauthDestination`

> Opaque verification destination for controlled OTP UI.

**Used by: **[ReauthSheet](/en/components/reauth-sheet)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Opaque SDK identifier. |
| `label` | `string` | ✓ | Already masked display label. |
| `detail` | `string` |  | Optional display hint. |

### ActivityItem {#activity-item}

`FlareActivityItem`

> One row of an ActivityList: a notification about the viewer, all host-owned.

**Used by: **[ActivityList](/en/components/activity-list)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable row id, handed back on select; also seeds the avatar colour. |
| `title` | `string` | ✓ | What happened, already worded ("林夏赞了你的动态"); its initials stand in for a missing avatar. |
| `description` | `string` |  | A second line: the comment, the moment's text. |
| `time` | `string` |  | The time, formatted by the host. |
| `avatarUrl` | `string` |  | The actor's avatar. |
| `unread` | `boolean` |  | Draws the unread dot and a semibold title. |

### MediaUploadItem {#media-upload-item}

`FlareMediaUploadItem`

> Host-owned upload item with stable identity for recovery.

**Used by: **[MediaUpload](/en/components/media-upload)

| Name | Type | Req. | Description |
|---|---|:---:|---|
| `id` | `string` | ✓ | Stable item identity, never the array index. |
| `name` | `string` | ✓ | File name or accessible display name. |
| `state` | `FlareUploadState` | ✓ | Host-provided upload state. |
| `statusText` | `string` | ✓ | Item status or recoverable error. |
| `previewUrl` | `string` |  | Image URL whose lifetime the host owns. |
| `progress` | `number` |  | Progress from 0–100; omitted for indeterminate progress. |
| `disabled` | `boolean` |  | Locks only this item while other selections and recovery remain available. |

## Enums / unions

### ActionMenuStyle {#action-menu-style}

`FlareActionMenuStyle`

> Anchored ActionMenu rows use standard for trigger menus, context for secondary clicks (33 high), or launcher for the ＋ quick menu (minimum 48 on phones and 42 beside the rail, with a 14 corner radius).

`standard` · `context` · `launcher`

### SettingKind {#setting-kind}

`FlareSettingKind`

> How a settings row renders and behaves.

`navigation` · `toggle` · `value` · `action`

### NotificationStatus {#notification-status}

`FlareNotificationStatus`

> The system notification permission, as a settings row says it.

`on` · `off` · `notTurnedOn`

### BackgroundDelivery {#background-delivery}

`FlareBackgroundDelivery`

> What the system lets the app do in the background, in the words of the platform's battery settings.

`unrestricted` · `optimized` · `restricted`

### InAppNotificationChannel {#in-app-notification-channel}

`FlareInAppNotificationChannel`

> How strongly a new message asks for attention: the engine's notification channel.

`messages` · `quiet` · `mentions` · `urgent`

### NotificationPreview {#notification-preview}

`FlareNotificationPreview`

> What a notification shows: the sender and the message, the sender only, or neither.

`full` · `senderOnly` · `hidden`

### MultiDeviceAlert {#multi-device-alert}

`FlareMultiDeviceAlert`

> How the phone alerts while the person is using another device: after a delay, at once, or only on the badge.

`delay` · `immediate` · `badgeOnly`

### ConversationAction {#conversation-action}

`FlareConversationAction`

> Conversation action ids shared by the row menu, ConversationActionSheet and the action payload on every platform.

`pin` · `unpin` · `mute` · `unmute` · `markRead` · `markUnread` · `archive` · `unarchive` · `hide` · `clearHistory` · `delete`

### GroupJoinPolicy {#group-join-policy}

`FlareGroupJoinPolicy`

> How people join a group. Hosts map their SDK codes to these values; null or nil means the host does not know.

`open` · `approval` · `invite`

### ConversationFilter {#conversation-filter}

`FlareConversationFilter`

> Conversation-list filter tabs.

`all` · `unread` · `mention` · `pinned` · `muted` · `archived` · `draft`

### ConversationScope {#conversation-scope}

`FlareConversationScope`

> Which conversations the list shows, under the filter tabs (筛选会话); the tabs and their counts work inside it.

**Used by: **[ConversationScopeMenu](/en/components/conversation-scope-menu)

**Native symbols: **

- SwiftUI: `FlareConversationScope` — The groups case is `group`.
- Compose: `ConversationScope`

`all` · `direct` · `groups` · `muted`

### ComposerState {#composer-state}

`FlareComposerState`

> Composer status driving hints and disabled state.

`idle` · `typing` · `sending` · `failed` · `disabled` · `offline` · `permissionDenied` · `capabilityUnavailable` · `runtimeUnavailable`

### ComposerActionKind {#composer-action-kind}

`FlareComposerActionKind`

> Where a "+" tile comes from: a built-in feature or an authorised plugin's composer-action; hosts may leave it out for a tile of their own.

`feature` · `plugin`

### ComposerToolId {#composer-tool-id}

`FlareComposerToolId`

> Composer toolbar tool ids, the same on all four platforms; attachments is the "+" button.

`emoji` · `mention` · `voice` · `image` · `richText` · `attachments`

### MediaKind {#media-kind}

`FlareMediaKind`

> Media variant a resolver is asked for.

`image` · `imageThumbnail` · `imageGroupItem` · `video` · `videoCover` · `audio` · `file` · `string (custom)`

### ViewportKind {#viewport-kind}

`FlareViewportKind`

> Resolved viewport class.

`pc` · `ipad` · `h5`

### LayoutMode {#layout-mode}

`FlareLayoutMode`

> Layout override mode.

**Used by: **[ConfigProvider](/en/components/config-provider)

`auto` · `pc` · `ipad` · `h5`

### RedPacketOpenState {#red-packet-open-state}

`FlareRedPacketOpenState`

> Phase of the open-a-packet sheet.

**Used by: **[RedPacketOpenSheet](/en/components/red-packet-open-sheet)

`ready` · `opening` · `finished` · `expired` · `refunded` · `notEligible` · `error`

### RedPacketKind {#red-packet-kind}

`FlareRedPacketKind`

> Packet kinds a composer can offer.

**Used by: **[RedPacketCard](/en/components/red-packet-card) · [RedPacketComposer](/en/components/red-packet-composer)

`lucky` · `normal` · `exclusive`

### LocationProvider {#location-provider}

`FlareLocationProvider`

> The app's map service; it decides which web map a location card opens.

**Used by: **[LocationMessage](/en/components/location-message) · [LocationPicker](/en/components/location-picker)

`osm` · `amap`

### PluginActionStyle {#plugin-action-style}

`FlarePluginActionStyle`

> How an action key is drawn.

`primary` · `danger`

### PluginTone {#plugin-tone}

`FlarePluginTone`

> Semantic colour of a status, note or people group; drawn with the *Text tokens.

**Used by: **[ResultView](/en/components/result-view)

`neutral` · `info` · `success` · `warning` · `danger`

### PluginInputKind {#plugin-input-kind}

`FlarePluginInputKind`

> Form input kinds.

`text` · `textarea` · `number` · `toggle` · `select` · `datetime` · `options` · `members`

### PluginFormIssue {#plugin-form-issue}

`FlarePluginFormIssue`

> Form error kinds (UiFormIssue).

`required` · `unknown` · `invalidType` · `tooLong` · `outOfRange` · `notAChoice` · `tooFewItems` · `tooManyItems` · `invalidItem` · `duplicateItem`

### PluginViewInset {#plugin-view-inset}

`FlarePluginViewInset`

> Where a PluginView sits: none; sheet — straight in a kit sheet (md / lg / xl); sheetTop — at the top of a sheet with more under it, e.g. a preface above PluginForm (md / lg / 0).

**Used by: **[PluginView](/en/components/plugin-view)

`none` · `sheet` · `sheetTop`

### PluginRowsLayout {#plugin-rows-layout}

`FlarePluginRowsLayout`

> How a Vue PluginView draws a rows block: table (the kit DataTable, console admin lists) or list (one item per row, plugin pages).

**Used by: **[PluginView](/en/components/plugin-view)

**Native symbols: **

- Flutter: none — Not needed: rows always draw as the list.
- SwiftUI: none — Not needed: rows always draw as the list.
- Compose: none — Not needed: rows always draw as the list.

`table` · `list`

### MessageSurface {#message-surface}

`FlareMessageSurface`

> The surface a message row draws its content on (spec/message-surface-vectors.json).

**Used by: **[MessageBubble](/en/components/message-bubble)

`bubble` · `bareMedia` · `card` · `centered`

### MessageMetaPlacement {#message-meta-placement}

`FlareMessageMetaPlacement`

> Where a message's time and receipt sit (spec/message-meta-placement-vectors.json).

**Used by: **[MessageMeta](/en/components/message-meta)

`inline` · `bubbleFooter` · `below` · `none`

### RedPacketCardState {#red-packet-card-state}

`FlareRedPacketCardState`

> What a red packet card shows (spec/red-packet-vectors.json cardState).

**Used by: **[RedPacketCard](/en/components/red-packet-card)

`unopened` · `viewable` · `claimed` · `finished` · `expired` · `refunded`

### RedPacketStatus {#red-packet-status}

`FlareRedPacketStatus`

> The plugin's packet status (public layer).

`open` · `closing` · `completed` · `expired` · `refunded`

### RedPacketViewerRole {#red-packet-viewer-role}

`FlareRedPacketViewerRole`

> Who is looking at the details, as the server decided.

`sender` · `claimer` · `eligible` · `ineligible`

### ReadReceiptState {#read-receipt-state}

`FlareReadReceiptState`

> State of the read list (spec/read-receipt-vectors.json).

**Used by: **[ReadReceiptSheet](/en/components/read-receipt-sheet)

`ready` · `loading` · `error` · `unavailable`

### ReadReceiptColumn {#read-receipt-column}

`FlareReadReceiptColumn`

> A column of the read list.

**Used by: **[ReadReceiptSheet](/en/components/read-receipt-sheet)

`read` · `unread`

### TileTone {#tile-tone}

`FlareTileTone`

> The colour pair of an IconTile (`tile.<tone>.*` tokens); `flareTileTone(icon)` picks it from the icon.

**Used by: **[IconTile](/en/components/icon-tile)

`green` · `blue` · `amber` · `orange` · `red` · `violet`

### CallRecordScope {#call-record-scope}

`FlareCallRecordScope`

> A call record's conversation kind.

**Used by: **[CallRecordCard](/en/components/call-record-card)

`single` · `group`

### CallRecordState {#call-record-state}

`FlareCallRecordState`

> Where a recorded call is.

**Used by: **[CallRecordCard](/en/components/call-record-card)

`ringing` · `ongoing` · `ended`

### CallEndReason {#call-end-reason}

`FlareCallEndReason`

> Why an ended call ended (spec/call-record-vectors.json rules.status).

**Used by: **[CallRecordCard](/en/components/call-record-card)

`completed` · `cancelled` · `declined` · `missed` · `busy` · `unavailable` · `failed`

### ConnectionPhase {#connection-phase}

`FlareConnectionPhase`

> The connection phases the core SDK reports.

`idle` · `connecting` · `syncing` · `online` · `switching` · `reconnecting` · `waitingForNetwork` · `serviceUnavailable` · `actionRequired`

### ConnectionActionReason {#connection-action-reason}

`FlareConnectionActionReason`

> Why the core stopped and waits for the user (actionRequired).

`kicked` · `expired` · `upgradeRequired` · `appUnavailable`

### ConnectionNoticeTone {#connection-notice-tone}

`FlareConnectionNoticeTone`

> How a visible connection notice reads: every state that recovers on its own is the calm grey strip; only actionRequired is danger.

`neutral` · `danger`
