# FlareIMUI

`IMAppKitView` is the public adaptive shell. Its primary pane is optional for
full-width workspaces, and `hideMobileNavigation` removes the bottom bar while
a compact conversation route is open.

Flare IM UI Kit — **iOS / SwiftUI** component package (L1).

One framework-neutral contract
([`@flareim/design-spec`](https://github.com/flare-im/flare-im-design/tree/main/spec)),
realised natively. Design tokens are generated from
[`@flareim/design-tokens`](https://github.com/flare-im/flare-im-design/tree/main/tokens)
into `Sources/FlareIMUI/Tokens/FlareTokens.swift` (do not edit by hand — re-run the
tokens generator). Components are **pure/presentational**: data in, callbacks out. The
host owns its backend, persistence, permissions, and side effects.

## 消息页快捷操作

手机用 `ActionMenuView` 的 `.quick` 呈现方式和 `FlareNewActionIcon()`，宽屏用
`NavigationRailHeaderView`。两处传同一份 `FlareActionItem` 和本地化读屏名。分组变化时自动绘制分隔线，
不可用的入口从列表移除。菜单在按钮旁展开，轻点、滑选和键盘共用 `onSelect`。
在应用根视图安装 `flareFeedbackHost`，让浮层覆盖整个窗口并避开滚动容器裁切。
手机和侧栏菜单展开时，页面保持原有对比度，松开「＋」即结束按压反馈。
透明层拦截菜单外的触控，点按只收起菜单，列表不会滚动。VoiceOver 焦点留在菜单内，可用退出手势收起。

## 消息恢复、隐私和预览

用 `FlareMessageListController.readingAnchor` 取得首个可见行及相对顶部偏移。窗口恢复时先确认账号、
会话和消息仍可见，再调用 `restoreReadingAnchor(_:)`。行尚未加载时它返回 `false`，宿主可按消息 ID
打开对应窗口后重试。在最新一条时继续跟随新消息。通讯录的 `ContactListView` 按联系人 ID 和实测行高保留位置。

单图预览用 `ComposerMediaPreviewView.readOnce`，文字入口用 `ComposerView.onBurnAfterRead`
和独立的 `EphemeralComposerView`。宿主通过 `.flareEphemeralMessages(onOpen:)` 授权一次打开，
只在 `EphemeralMessageView` 展示正文，失活或关闭时清除。群回执列表可传 `unreadOnly` 限制可见分栏。
iOS 的 `DocumentPreviewView` 只接收已核准的私有副本。展示失败回调返回 `false`，宿主回收副本并重新核权。

## 圈子

时间线用 `MomentCardView(moment: post, appearance: .feed)`。正文通过 `onOpen` 打开详情，纯图片动态点时间打开详情。
图片单独调用 `onOpenImage`，回传所点图片的下标。`onLike`、`onComment` 和 `onSelectComment` 分别处理切换赞、评论和回复。

在根视图安装 `flareFeedbackHost`。「…」在手机上打开「动态选项」底部面板，在宽屏锚定按钮弹出。
传入 `onShare` 时先显示分享。本人动态传 `canDelete` 和 `onDelete`，由宿主在删除前确认。
其他人的动态传 `canReport` 和 `onReport`。没有可用动作时收起「…」。

`MomentComposerView(layout: .page)` 自带返回键、「发表动态」标题和发表按钮。抽屉只需提供读屏名并关闭外层标题栏。
上传和发表期间传入 `busy`，提交失败时用 `submitError` 显示重试入口并保留草稿。

## Managed access

Pass the current `FlareAccessStatus` and an array of `FlareAccessPoint` to
`AccessDiagnosticsView`. The directory serial uses `UInt64` to match the access
contract. The host owns the connection subscription, pinning, refresh, import
and clipboard actions. Supply their busy states and outcomes to the view.
Use `flareShowsImportAnswer` inside a scroll reader to reveal an import result
after the line count changes.

## Install (Swift Package Manager)

本目录是自包含 Swift package。从 monorepo 开发时使用本地路径；远程发布必须将此目录作为独立 Swift package 产物发布，不依赖仓库根转发清单。

```swift
// Package.swift
dependencies: [
    .package(path: "../flare-im-design/packages/ios-im-ui"),
],
// target deps: .product(name: "FlareIMUI", package: "ios-im-ui")
```

Xcode 使用 Add Local Package 时选择 `packages/ios-im-ui`。其他引入方式见
[手动引入指南](https://github.com/flare-im/flare-im-design/blob/main/docs/MANUAL-INSTALL-ANDROID-IOS.md)。

```swift
import FlareIMUI
```

> The package declares `macOS(.v13)` alongside `iOS(.v16)` so it can be built and
> smoke-tested on a Mac host (`swift build` / `swift test`) without a simulator; the
> components use cross-platform SwiftUI only.

## 从仓库克隆后首次构建

表情/贴纸资源镜像（`Sources/FlareIMUI/Resources/emoji-sticker`）是 `assets/emoji-sticker`
的副本（SwiftPM 不跟随符号链接）。它分两层：

- **文本契约**（`manifest.json`、`emoji-locales.json`、`stickers/*/manifest.json`）
  **在版本控制里**。有它们目录就存在，SwiftPM 才生成 `Bundle.module`，干净检出
  `swift build` / `swift test` 直接能过。
- **webp 二进制**（250 个，67MB）**不在版本控制里**。两份都入库曾让仓库多扛 134MB，
  实测导致完整 `git clone` 失败，而 SPM 只能完整克隆。

所以克隆后编译不需要任何前置步骤；要在界面上看到表情/贴纸图片则要拉一次二进制：

```bash
../../assets/emoji-sticker/fetch-assets.sh   # 从 GitHub Release assets-v2 拉 webp
./sync-resources.sh                       # 镜像进本包
```

不拉的表现是 `FlareEmojiStickerCatalog` 能列出全部 key/pack，但 `emojiImageURL` /
`stickerImageURL` 返回 nil、图片位置空白；`testBundledWebpDecodesToFrames` 会以
skip 报告而不是失败。

改了 `assets/emoji-sticker` 里的契约文件后要重跑 `./sync-resources.sh` 并把镜像一起
提交，`spec/validate.mjs` 校验两边字节一致。

## Components

The current symbols and their Vue/Flutter/Compose equivalents are generated in
[`spec/public-export-map.json`](../../spec/public-export-map.json). The package
includes General, Conversation, Message, Composer, Media, Contacts, Call,
Profile, Form, Layout, and Pattern components.

The conversation header, composer and `IconView` share Lucide paths for
`back`, `search`, `more`, `phone`, `video`, `expand`, `collapse`, `emoji`,
`mention`, `mic`, `image`, `rich-text`, `add`, `send` and `close`.
The stroke scales from 1.75 on a 24-point grid and inherits the foreground colour.
The horizontal send glyph follows the reading direction.
From the repository root, the [shared generator](../../tooling/generate-icon-glyphs.mjs) writes the Swift paths
from [glyphs.json](../../tokens/icons/glyphs.json); add `--check` to verify the output.
See [third-party notices](THIRD_PARTY_NOTICES.md).

Use `reports` for the report history and `report` for a report action.
Pass the latter as the `icon` of a `FlareDetailExtraAction` to align it with
the group settings above the leave row. Members can read announcements,
and the edit action follows the supplied group capabilities.

Set `FlareMessageData.pinned` from the same message state used to populate
`PinnedMessageBarView`. The pin shares the metadata line with edit and delivery status.

### 登录与注册

`FlareAuthShell` 按可用窗口和动态字号排布。注册页传 `registering: true` 收紧间距。
`notice` 在副标题下显示待办或成功提示。子视图通过 `@Environment(\.flareAuthLayout) var layout`
读取字段间距 `fieldGap`、提交间距 `submitGap`，用
`layout.footer(prompt:actionLabel:disabled:action:)` 居中展示切换入口。

壳内的 `FormFieldView` 为输入框提供读屏标签，仅在选填项旁显示标记。
`InputView` 的 `suffix` 接收文字操作 `ButtonView`，在窄窗或大字号下将操作移到
输入框内的下一行。支持扫码时给 `InviteCodeFieldView` 传入 `onScan`。
两个控件都通过 `focusRequest`、`onBlur` 和 `onSubmit` 配合校验与键盘导航。
字段顺序、策略、请求和结果由宿主管理。

## Examples

```swift
// The inbox
ConversationListView(items: rows, activeId: openId) { row in open(row.id) }

// The thread
MessageListView(
    messages: timeline,                 // [FlareMessageData]
    currentUserId: me.id,
    conversationKind: .group,
    mediaDownloadStates: mediaStates,   // [id: FlareMediaDownloadState]
    onMessageLongPress: { showActions(for: $0) },
    onMediaAction: { _, content in open(content) },
    onResend: { resend($0.id) },
    hasNewer: hasNewer,
    // Normal opens follow the cache through the first attached page.
    // Leave this off for a search result or a detached history window.
    followInitialSync: openingLatest,
    windowId: timelineViewID,
    unreadFromId: firstUnreadID
)

// Media saves: the kit keeps each file's key (download, progress, folder); the host does the I/O
@StateObject var saves = FlareMessageMediaSaves()
MessageListView(
    messages: timeline,
    currentUserId: me.id,
    mediaDownloadStates: saves.states(timeline),
    onMediaDownload: saves.download,
    onMediaReveal: saves.reveal
)
.flareMessageMediaSaves(saves, messages: timeline, host: FlareMessageMediaSaveHost(
    save: { message, content, progress in try await media.save(message, content, progress) },
    isSaved: { key in await media.isSaved(key) },
    reveal: { key, _, _ in await media.reveal(key) }
))

// Keep the timeline and composer in one pane so the kit can position
// wide-screen panels without moving the timeline.
VStack(spacing: 0) {
    MessageListView(messages: timeline, currentUserId: me.id)
    ComposerView(text: $draft, onSend: sendOptimistic,
                 recentEmojiKeys: $recentEmojiKeys, onSendSticker: sendSticker,
                 actions: menuActions, onAction: openTool)
}
.flareComposerPanelHost()

// Tokens
let colors = FlareColors.of(colorScheme)   // .light / .dark
Rectangle().fill(colors.messageOutgoingBackground)
```

Content types (`MessageContentView` / bubble bodies): text, image, video, audio, file,
location, card, sticker, emoji, notification, placeholder — plus `FlareGenericContent`
for product types and `FlareContentRegistry.register(type) { content, ctx in AnyView(…) }`.

单图和视频的 `description` 分别传给 `FlareImageContent.alt` 和 `FlareVideoContent.description`，非空说明显示在缩略图下方。会话摘要优先显示说明，动图仍显示动图标签。

`recentEmojiKeys` is an optional `Binding<[String]>` to local resource keys scoped
to the current app and account. The kit records up to eight keys on insertion
and freezes the visible order while the picker stays open. Supply the host's
ordered menu to `actions`. Arrow keys navigate enabled tiles, Return invokes
the highlighted item and Escape returns focus to the opener.

表情选择器和桌面浮层共用 `FlareSizes.componentEmojiPanelHeight`。宿主自行安排面板时也用这个高度。
表情页先显示「最近使用」（有记录时），再显示「全部表情」。关闭按钮的读屏文案为 `emojiPanelCollapse`。
手机上的「+」面板为读屏保留「聊天工具」标题，桌面仍显示标题。

### 账号恢复

宿主将本次恢复的真实结果和已用秒数传给 `flareResolveRestoreScreen(_:elapsed:)`。
仍在等待时，到 `flareRestoreSlowAfter` 再计算一次，只更新状态文案。
只有鉴权明确失效，宿主才传入 `.expired`。

按 `screen.kind` 切换根页。`.none` 展示目标页，`.signIn` 展示正式登录表单。
其余状态用 `FlareRestoreScreenView(screen:onAction:)` 覆盖整个内容区，移出旧页面。
收到 `.retry` 后保留凭据，重新发起恢复。换账号和重新登录都发送 `.signIn`，
由宿主进入正式登录流程。恢复页会播报等待阶段并将错误页焦点放到标题。
宿主可以用 `flareAnnounce(_:)` 在恢复完成时播报一次。
离开账号时调用 `FlareFeedback.dismissAll()`，关闭可能含有旧账号内容的提示、
确认框和输入框。等待确认或输入的调用会收到取消结果。

### 会话列表首屏

`FlareConnectionNoticeModel.tone` 使用 `FlareConnectionNoticeTone`。自动恢复中的连接显示
`.neutral` 灰色提示条，只有需要用户操作的 `actionRequired` 使用 `.danger`。
`ConnectionNoticeView` 保留重连倒计时，读屏只播报状态变化。

`ConversationListContainerView` 在加载时显示静态骨架，读屏会跳过骨架。
列表已有可读行时，宿主在同步期间继续传 `.ready`，同步提示放在标题栏。
刷新失败时传 `.error` 和 `stale: true`，容器保留原列表并在上方显示提示。
没有可读行时，宿主可用 `placeholder` 提供空态或带重试操作的错误视图。

错误页首次出现时，给 `EmptyStateView` 传 `focusTitleOnAppear: true`。
用户重试后，如果仍在当前列表，给新出现的 `ConversationListView` 传
`focusFirstOnAppear: true`。后台刷新和其他页面不请求焦点。

宽屏会话行通过 `capabilities` 和 `onAction` 提供指针菜单。长按继续由
`onLongPress` 打开操作面板。未选择会话时，右栏用 `EmptyStateView` 提供重试、发起聊天或添加好友。
只有目录已加载且好友数明确时，才按好友数量选择引导动作。

给 `ConversationListView` 和 `ContactListView` 分别加 `.flareListRestoration(key)`，
让 iOS 按窗口保存垂直偏移。键应包含应用、用户、登录代次和列表标识，临时搜索结果传 `nil`。
`IMAppKitView` 按预留侧栏后的宽度判断能否并排。单栏详情用 `.flareDestinationDepth(true)`
隐藏导航，返回列表时恢复。重选侧栏资料页时，改变 `ProfilePanelView.scrollToTop` 让入口列表回顶。

### 服务目录与确认框

`ServiceCenterView` 先在完整目录内筛选，再按分类顺序每次显示 20 项。
目录版本变化时更新 `revision`，宿主在 `onDisplay` 中按服务标识去重并检查授权。
通过 `flareMePage` 的 `serviceSubtitles` 传入已获准展示的摘要。隐藏页面时保持
`flareDestinationActive` 为假，让账户页重新遮挡余额。

`ServiceCenterView` 的 `recentIDs` 只匹配当前可见目录，保留最近使用顺序。
`onClearRecent` 清除历史，`onRetryRecent` 只重新读取。账户金额由宿主核验密封支付密码和回执后传入。
插件卡片详情提交期间禁用翻页，提交后由宿主刷新已打开的页面。
`NotificationAlertSettingsView` 将前台提醒、声音和振动分开。硬件不支持振动时隐藏该行，提交仍保留其值。

`FlareFeedback.confirm` 跟随发起任务的取消。撤销权限时取消对应任务，
其他页面的确认框和输入框继续保留。对不可重复的操作，结果未明时用
`DangerConfirmView` 禁用确认，保留取消与重新读取的入口。

### 全局搜索

搜索输入框保持单行固有高度。手机搜索页和宽屏搜索面板均在本地结果后追加目录查询结果。
用 `SearchPanelView` 展示 `FlareGlobalSearchPage`。没有可用服务时传
`onServices: nil`，快捷访问列表和键盘导航都跳过服务中心。
从宽屏搜索打开会话时，宿主保留查询结果和同一个 `FlareSearchPosition`，
下次打开可恢复选中行和滚动位置。主动取消搜索或切换账号时丢弃这两项。

### Contact cards

Set `FlareCardContent.kind` when mapping a message. A `.personal` card with a
nonempty `userId` can open the profile through `onCardOpen`. A `.group` or
`.unknown` card stays read-only even when the host handles media taps. Reserve
`.generic` for other card bodies. If omitted, the kind is personal when a
user ID is supplied and generic otherwise.

Use `sourceLabel` for an approved secondary line on a contact card. The
timeline only displays the raw `subtitle` on generic cards. Standalone
`ContactMessageView` takes display-ready text. Pass status and attribution
as `contextLines` to `FlareContactDetail` and use the relation bar's
`pendingText` for an outgoing request.

For a standalone friend's profile, pass `onBack` to `FlareContactDetail` to put the back key and
the More menu in the page header. Pass `onRemarkAndTags` to show the 备注与标签 link with
`Contact.remark` as its hint. The host opens a separate page and owns edits and star changes.

### Voice and media in a conversation

Keep the default media handling in `MessageListView` for a seekable
`VoicePlayerView` with 1×, 1.5× and 2× playback. Enable voice in
`ComposerView` and provide `onVoiceSend`. The composer calls that same
handler at the recording limit. Returning `false` keeps the recording for
retry. A standalone `InlineVoiceComposerView` waits for an explicit send.

Install `.flareImagePreviewHost()` on the app shell to draw the gallery
and video player above navigation. The timeline supplies thumbnails and the selected
message's author and time. A standalone `ImagePreviewView` accepts optional
`author` and `timeLabel` values.

Pass `albumAction` to `FlareMessageMenuSource` to handle a message, its
original zero-based image index and a `FlareMediaSaveAction` (`.save` or
`.locate`). Use `flareMediaDownloadStateKey(_:imageIndex:)` with that index
in place of the former `picked:` argument. Two album entries can share a URL.
Omit the index for a single file. Use `flareMediaLocateLabel(wide:strings:)`
for the location action. Report a missing saved copy as `.moved` and a
download error as `.failed`. The kit shows `issueLabel(strings:)` at the
item and accepts a localized `failureHint` for assistive technology.

### Navigation and overlays

Install `.flareFeedbackHost(feedback)` once around the window content, outside
the navigation stacks. It sizes sheets and anchored menus to the window even
when a small button in a scrolling row opens them. The nearest kit layer hosts
nested panels. Read `@Environment(\.flareLayerDismiss)` inside a panel to
close it after a successful action. Use `.flareLayerDismissDisabled(_:)`
to protect an in-flight operation from a swipe or an Escape key. If a form
must stay open during a confirmation, apply `.flareLayerFeedback()` to the
form and use its `flareFeedback` environment value.

Apply `.flareScreenHeader(_:onBack:backDisabled:actions:)` to pushed pages.
Use `.flareNavigationDestination(item:)` with a binding to an optional route.
Clearing the route closes the visible page. The default header and system
swipe clear the same route on pop. Replacing the route updates the open page.
A custom return action handles both the back key and an edge swipe. Pages
with their own header use `.flareStackPage(interceptBack:backDisabled:)`.
Use `FlareRefreshScrollView(onRefresh:content:)` for a list that refreshes
on pull or on an accessibility refresh action.

## Develop

### Localized component copy (2.0 RC)

Install copy once at the app root. `FlareStrings()` keeps the Chinese defaults;
`FlareStrings.english` is the generated English preset. Override any typed string
or formatter with a configuration closure:

```swift
let copy = FlareStrings { strings in
    strings.send = "Send"
    strings.readTab = { "Read (\($0))" }
}
ContentView().flareStrings(copy)

var brandedEnglish = FlareStrings.english
brandedEnglish.send = "Send securely"
```

The 2.0 RC replaces the former oversized named-argument initializer with this
closure. Existing default construction, property reads/writes and key paths remain
available; copied values stay isolated through copy-on-write storage. See the
[migration note](../../docs/release/migration/2.0-rc-to-2.0.md#swiftui-localization-initialization).
`FlareStringsTable` is generated: its Chinese defaults and English text live in
`strings/kit-native.json`, and formatter presets in `strings/en-formats.json`. Run
`npm run generate` at the repository root after changing them.

### Build and test

```bash
swift build     # compiles on the Mac host
swift test      # smoke tests

# regenerate tokens after editing tokens.json
cd ../../tokens && npm run build
```
