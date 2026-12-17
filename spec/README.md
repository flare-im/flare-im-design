# @flareim/design-spec — L2 Component Contracts

English · [中文](README.zh-CN.md)

Framework-neutral IM component contracts: **one component = one contract (props / states / events + host-owned `dataSource`), each platform implemented natively**.
This is the neutralized part of the "Ant Design-like component API" — each platform's L1 package implements against it, and consistency is locked down by this spec.

## Install

```bash
npm install @flareim/design-spec
```

The contract itself is a JSON file and can be read directly:

```js
import components from "@flareim/design-spec/components.json" with { type: "json" };

console.log(components.length); // number of components
```

When implementing a component library for a given platform yourself, use it as the single source of truth to verify that props/events are complete —
the inconsistency problem across the four platform implementations is exactly what this contract locks down.

## Contract format (per component)
| Field | Meaning |
|---|---|
| `name` | Component name (per-platform symbols in `platforms`) |
| `summary` | One-line responsibility |
| `dataSource` | Which host-owned presentation data the component consumes across platforms |
| `props[]` | `{ name, type, required?, default?, desc? }` |
| `states[]` | Possible states (e.g. pending/sent/read/failed) |
| `events[]` | Callback/event names — camelCase in the contract; Vue derives kebab-case (`@toggle-select`), native platforms derive `on` + PascalCase (`onToggleSelect`) |
| `model` | `{ prop, event }` — the v-model pair for form controls (`modelValue` / `update:modelValue`); native platforms express it as a controlled value / binding |
| `props[].platforms` | Optional; restricts a prop to some platforms (e.g. Vue-only slot-detection flags) |
| `eventPlatforms` | Optional `{ event: [platforms] }`; restricts an event to some platforms (e.g. per-action message events are Vue-only, native platforms expose `messageLongPress` and let the host build the menu) |
| `platformAliases` | Optional `{ platform: { props: {…}, events: {…} } }` — component-level idiomatic names that satisfy the contract (e.g. `edit` → `onEditRemark`) |
| `platforms` | `vue / flutter / ios / compose` → `{ package, symbol }` (per-platform dependency and symbol). The Vue symbol is the export name from `components/index.ts` |

Top-level tables shared by every component:

| Field | Meaning |
|---|---|
| `lexicon` | Contract term → per-platform accepted names (`conversationType` → `conversationKind`, `ariaLabel` → `semanticLabel` / `accessibilityLabel` / `contentDescription`, …) |
| `eventAliases` | Contract event → per-platform idiomatic callbacks beyond the default derivation (`click` → `onPressed` / `action` / `onClick`, `change` → `onChanged`, `submit` → `onSubmitted`) |
| `composerActions` | The single attachment-action id table (`image`, `camera`, `file`, `location`, `card`, `vote`, `task`, `schedule`, …) every platform's MessageActionSheet uses |

<!-- CATALOG:START -->
## Component catalog

**233 components / 23 categories** (source in [`components.json`](./components.json);
props/events extracted and calibrated from the `@flareim/design-vue` source).

> This section is generated from the contract by `gen-readme-catalog.mjs`; do not edit by hand — a hand-written catalog rots as the contract grows.

- **Form** — 21
  `Checkbox` · `DatePicker` · `DynamicTags` · `FilterBar` · `FormField` · `Input` · `InputGroup` · `InviteCodeField` · `NumberInput` · `PinInput` · `RadioGroup` · `ReauthSheet` · `SchemaForm` · `SearchDateRangeFilter` · `Select` · `Slider` · `Stepper` · `Switch` · `Textarea` · `TimePicker` · `TreeSelect`
- **Message** — 20
  `AnnouncementBanner` · `ConversationHeader` · `DatePill` · `EphemeralViewer` · `MessageActionSheet` · `MessageBatchToolbar` · `MessageBubble` · `MessageContentView` · `MessageList` · `MessageMeta` · `MessageSelectionSheet` · `MessageStatus` · `PinnedMessageBar` · `ReactionSummary` · `ReadReceiptSheet` · `ScrollToLatest` · `TranslationView` · `TypingIndicator` · `UnreadDivider` · `VoicePlayer`
- **Message content** — 20
  `ContactMessage` · `EmojiMessage` · `EphemeralMessageCard` · `FileMessage` · `ImageGrid` · `ImageGroupMessage` · `ImageMessage` · `LinkCardMessage` · `LinkCardMessageView` · `LocationMessage` · `RichTextMessage` · `StickerMessage` · `SystemMessage` · `TaskMessage` · `TextMessage` · `TextMessageView` · `UnknownMessage` · `VideoMessage` · `VoiceMessage` · `VoteMessage`
- **Composer** — 18
  `Composer` · `ComposerActionPanel` · `ComposerMediaPreview` · `ComposerReplyStrip` · `ComposerSendButton` · `ContactPicker` · `EmojiPicker` · `EmojiStickerPicker` · `EphemeralComposer` · `LocationPicker` · `MentionPicker` · `PollComposer` · `QuickPhrases` · `RichMarkdownInput` · `SlashCommandMenu` · `StickerPanel` · `VoiceHoldButton` · `VoiceRecordingBar`
- **Profile** — 17
  `DeviceSessions` · `MyInvitePanel` · `NotificationAlertSettings` · `NotificationDeliverySettings` · `NotificationPreferences` · `ProfileCard` · `ProfileEditor` · `ProfileOverview` · `ProfilePanel` · `QRCard` · `QuickTiles` · `ServiceCenter` · `SettingsList` · `SettingsNotice` · `SettingsRow` · `StorageUsage` · `VersionPanel`
- **Feedback** — 16
  `AccessDiagnostics` · `AnnouncementReadBar` · `CapabilityBoundary` · `ConnectionLabel` · `ConnectionNotice` · `EmptyState` · `InAppNotificationBanner` · `InAppNotificationHost` · `NotificationDiagnostics` · `PermissionPrompt` · `ProgressBar` · `SearchResults` · `Skeleton` · `StatusBanner` · `Toast` · `UpdatePrompt`
- **Conversation** — 12
  `ChatWallpaperPicker` · `ConversationActionSheet` · `ConversationBatchToolbar` · `ConversationDetails` · `ConversationList` · `ConversationLoadingHeader` · `ConversationRestingPane` · `ConversationRow` · `ConversationScopeMenu` · `ForwardPicker` · `StartConversationDialog` · `SyncIndicator`
- **Data Display** — 12
  `Avatar` · `ChartCard` · `CodeBlock` · `DataTable` · `DescriptionList` · `Icon` · `IconTile` · `MetricTile` · `PermissionTree` · `Rating` · `Tag` · `Tree`
- **Layout** — 10
  `AppLayout` · `AuthShell` · `ChatWorkspace` · `ConversationWorkspace` · `DesktopAppShell` · `MobileAppShell` · `ResponsiveLayout` · `Screen` · `ScreenHeader` · `SectionTitle`
- **Media & uploads** — 10
  `DocumentPreview` · `FileUpload` · `ImagePreviewModal` · `ImageUploadSlot` · `MarkdownPreview` · `MediaCenter` · `MediaUpload` · `TransferProgress` · `TransferQueue` · `VideoPlayerModal`
- **Call** — 9
  `CallControls` · `CallDevicePicker` · `CallDock` · `CallRecordCard` · `CallSurface` · `CallView` · `GroupCallView` · `IncomingCall` · `ScreenShare`
- **Moments** — 9
  `CommentComposer` · `CommentThread` · `MomentActionPopover` · `MomentAudienceSheet` · `MomentCard` · `MomentComposer` · `MomentsCoverHeader` · `MomentsVisibilityRuleList` · `TopicChip`
- **Overlays** — 9
  `ActionMenu` · `BottomSheet` · `DangerConfirm` · `Drawer` · `FormSheet` · `GlobalSearchOverlay` · `GlobalSearchPanel` · `Modal` · `SearchPanel`
- **General** — 8
  `ActivityList` · `BrandLogo` · `Button` · `ConfigProvider` · `IconButton` · `QRMatrix` · `UnreadBadge` · `UserIdentity`
- **Plugin interfaces** — 8
  `CapabilityConsent` · `PluginBundleHost` · `PluginDetailSheet` · `PluginForm` · `PluginPage` · `PluginUpgradeNotice` · `PluginView` · `ResultView`
- **Contacts** — 7
  `ContactDetail` · `ContactItem` · `ContactList` · `ContactMatchList` · `NewFriendRequests` · `RelationActionBar` · `UnknownUserPlaceholder`
- **Red packets** — 7
  `RedPacketArch` · `RedPacketCard` · `RedPacketComposer` · `RedPacketDetail` · `RedPacketOpenSheet` · `RedPacketPage` · `RedPacketReview`
- **Groups** — 6
  `GroupDetail` · `GroupList` · `GroupMemberGrid` · `GroupPermissionMatrix` · `MemberPanel` · `MemberRoleSheet`
- **Navigation** — 6
  `AdaptiveNavigation` · `CommandPalette` · `FilterTabs` · `SearchBar` · `SegmentedControl` · `Steps`
- **Accounts & verification** — 4
  `AccountView` · `DocumentCapture` · `DocumentSlot` · `RestoreScreen`
- **Patterns** — 2
  `ConversationListContainer` · `FriendListContainer`
- **AppKit** — 1
  `IMAppKit`
- **Workspaces** — 1
  `WorkspaceFrame`

<!-- CATALOG:END -->

**Content-type registry** (`contentTypes.registered`): `MessageBubble`/`MessageContentView` dispatch to individual renderers by content-type
(text/image/video/audio/file/location/card/linkCard/sticker/emoji/vote/task/schedule/announcement/miniProgram/notification/placeholder), and products can register new types.

## Validation and drift prevention
```bash
node validate.mjs
```
Checks: (1) every component contract has complete, bilingual fields and camelCase prop/event names; (2) every declared platform has package+symbol and the symbol exists (Vue: exported from `components/index.ts`; Flutter class; SwiftUI struct; Compose function); (3) **signatures**: every declared prop and event must be found in each platform's public signature (honouring `lexicon`, `eventAliases`, `platformAliases`, `props[].platforms`, `eventPlatforms`), and every native `onXxx` callback must be declared — for that platform: a callback whose event `eventPlatforms` scopes to other platforms fails too, because the catalog and the docs tell readers the platform lacks it. Remaining historical differences live in `signature-baseline.json`, must also be explicitly recorded on the component as `signatureDifferences`, and can only shrink — a new difference fails, an unregistered baseline entry fails, and a resolved difference fails until the baseline is regenerated:

```bash
node signature-report.mjs              # per-platform totals
node signature-report.mjs --component MessageList   # one component, verbose
node signature-report.mjs --baseline   # rewrite signature-baseline.json (only after the diff got smaller)
```

## Relationships
- **L4** host data/behavior: data mapping, state, networking, and persistence remain outside this package.
- **L3** tokens: [`../tokens`](../tokens) — component visuals go through `--flare-*`.
- **L1** per-platform packages: Vue is already in `@flareim/design-vue`; Flutter/iOS/Compose to be extracted from each platform's app (Phase 4).
