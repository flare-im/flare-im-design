# flare-im-ui-compose

Native Jetpack Compose implementation of the Flare IM component contract. Composables receive host-owned presentation state and emit callbacks. The package owns no session, transport, persistence, navigation, or business authorization.

`IMAppKit` is the public adaptive application shell. Its primary pane is
optional for full-width workspaces, and `hideMobileNavigation` removes the
bottom bar while a phone-sized conversation route is open.

- Maven coordinates: `com.flare.im:im-ui-compose:1.0.0`
- Namespace: `com.flare.im.ui`
- Minimum Android SDK: 26
- Compile SDK: 35
- JDK: 17

## Install

For repository development, include the self-contained package:

```kotlin
include(":im-ui-compose")
project(":im-ui-compose").projectDir = file("vendor/flare-im-design/packages/android-im-ui")
```

Published Maven metadata carries Compose dependencies. For a raw AAR workflow, follow [`../../docs/MANUAL-INSTALL-ANDROID-IOS.md`](../../docs/MANUAL-INSTALL-ANDROID-IOS.md).

```kotlin
import com.flare.im.ui.*
```

## Components

The package implements the General UI, IM UI, form, layout, media, contacts, call, profile, and pattern symbols declared in [`../../spec/components.json`](../../spec/components.json). The generated cross-platform symbol index is [`../../spec/public-export-map.json`](../../spec/public-export-map.json).

## Usage

```kotlin
FlareThemeProvider(brand = FlareBrandTheme.Ocean) {
    Column {
        MessageList(
            modifier = Modifier.weight(1f),
            messages = timeline,
            currentUserId = currentUserId,
            onMessageLongPress = ::openMessageActions,
        )
        Composer(onSend = ::sendText)
    }
}
```

On tablets and wider windows, `Composer` measures the native editor's single-line text and the
visible buttons. When they no longer fit, the same editor uses the whole first row. The emoji
and action panels open above their buttons. Escape and outside taps return focus to the opener.
Arrow keys move among enabled actions and Enter chooses the focused action.

Feed controlled edits back into `value` immediately, including whitespace. Persist drafts separately.
With `editing = true`, pass the original summary as `editPreview` and restore the draft on cancel
or successful save. The editor keeps the changed text on failure. Hardware Enter submits,
Shift+Enter inserts a newline and an active IME composition owns Enter.

Use `ComposerMediaPreview` after a picker returns. Keep its items and caption until submission
succeeds. A thumbnail can open `ImageGallery` with the selected index. Local files need to stay
available through upload and retry. Set the outgoing row's `uploadProgress` from the timeline
and keep its client ID when retrying. `VideoPlayer` exposes the current time and a seek slider.
Pass the message description as `FlareImageContent.alt` or `FlareVideoContent.description`
to show the caption under the media and in text previews.

Bind the current application's and user's history with `emojiRecents = FlareEmojiRecents(keys, onUse)`.
In `onUse`, store `flareRecordEmojiUse(previousKeys, key)`. The panel snapshots those keys when opened and
uses `flareVisibleRecentEmoji` to hide unavailable resources. A standalone `FlareEmojiStickerPicker`
expects its host to supply this opening snapshot. A null `onSendSticker` disables sticker sends.

Pass the same `FlareMessageListState` to `MessageList(state = …)` and `Composer(messageListState = …)`.
This coordinates the timeline's `VoicePlayer` with recording and preview playback. A listener can
seek within the waveform and cycle through 1×, 1.5× and 2×. The composer confirms discard inline,
prompts for a longer recording when needed and submits once at the capture limit through `onVoiceSend`.
A blocked or failed submission leaves the clip paused. Standalone `InlineVoiceComposer` callers opt
into automatic submission with `autoSendAtLimit`.

`MessageList` opens a photo at its original album index. The gallery shows the sender and
time from each message and lets people choose a thumbnail below the picture. Left and Right
page through the gallery. While zoomed, dragging pans the picture. Escape closes the viewer.
Hosts composing `ImagePreview`
directly can place controls outside the zoom surface in its optional `footer` slot.

`FlareMessageMediaSaves` shares save state between the message, its menu and the open viewer.
The host does I/O through `FlareMessageMediaSaveHost`. Return false from `reveal` when the file
has moved. Throw from `save` if the download fails. Each state offers its own inline retry.

```kotlin
val saves = rememberFlareMessageMediaSaves(timeline, mediaHost)
MessageList(
    messages = timeline,
    currentUserId = currentUserId,
    mediaDownloadStates = saves.states(timeline),
    onMediaDownload = saves::download,
    onMediaReveal = saves::reveal,
)
```

Both `onMessageLongPress` and `messageMenu` expose `imageIndex` through `FlareMessageMenuScope`.
Pass the index and `compact = flareCompactOverlays()` to `messageMenuActions`. Use the selected
picture for `isSaved`, `download` and `reveal`. An album without a specific tile has no Save action.

Pass a custom `FlareColors` value to `FlareThemeProvider(colors = ...)` for semantic overrides. Components do not consume raw palette constants.

`FlareThemeProvider` also supplies the corresponding Material color scheme and
token-based typography. Page composition can read `MaterialTheme.typography`
without maintaining another app type scale. Pass the matching `dark` value for
custom color sets; the provider remains the theme owner.

## 登录与注册

`FlareAuthShell` 从可用窗口计算布局。宽度达到 900 且字体有足够空间时，
左侧展示品牌插画，右侧表单最大宽度为 420。标题 `headline` 的换行后部分采用主题色。
`registering` 启用紧凑间距。`notice` 位于任务说明下，`content` 按视觉顺序放置
`FormField` 与 `InviteCodeField`，`feedback`、`submit`、`switchAction` 分别放置
`StatusBanner`、全宽 `Button` 和 `AuthFooter`。没有内容的插槽传 `null`。

壳内 `Input` 使用描边样式。通过 `autofill` 指定用户名、当前密码、新密码或一次性验证码，
通过 `focusRequester`、`onNext`、`onSubmit` 和 `onBlur` 连接宿主的焦点顺序及校验。
验证码的文字按钮放在 `trailing`，窄窗与大字号下自动在描边内换行。
宿主决定是否显示邀请码，按当前输入丢弃过时的预检结果，负责所有网络操作和表单值的清除。

## Locale

Times, date pills and file sizes the kit formats follow the kit's locale, never the device's. Provide the locale of
the app's language next to its strings:

```kotlin
CompositionLocalProvider(
    LocalFlareStrings provides flareStringsEnglish(),
    LocalFlareLocale provides Locale.forLanguageTag("en-US"),
) { App() }
```

Without `LocalFlareLocale` the kit reads the app configuration's locale (the per-app language when one is set).

## Startup and the first conversation list

Use `@color/flare_bg_primary` for the launch window. The library builds its day and night values from
`colors.bg.primary` and `dark.colors.bg.primary`. Android owns the splash icon and exit transition.

Pass the host's `FlareRestoreState` and elapsed milliseconds to `flareResolveRestoreScreen`.
Only `Restoring` uses `FLARE_RESTORE_SLOW_AFTER_MS`. Draw `RestoreProgress(product, status)` while waiting.
For a terminal error, compose `FlareScreen` and `EmptyState(focusTitle = true, actions = …)`.
The host owns retry and sign-in. Return to the destination as soon as the account is ready.

`ConversationListContainer` accepts an `empty` slot for filtered results and confirmed empty accounts.
Set `focusErrorTitle` only for the active list. A failed refresh with trusted rows uses `stale = true`.
Use `ConversationLoadingHeader` during the first read. Static placeholders are excluded from accessibility.
Place `ConversationScopeMenu` in the trailing slot of `FilterTabs` to narrow the current tab by chat type
or mute state. Pass the menu choices through `menuLabel` and the applied filter through `activeLabel`.
Use a null `activeLabel` for all chats. The host supplies recent conversations and shortcuts to global search. On wide screens,
`GlobalSearchOverlay` anchors the results panel next to the rail.

`SettingsList` draws full-width groups separated by a background band. Use `FlareIconTile` for
tinted leading icons, quick links and composer actions.

`ContactList(indexed = false)` hides the side index and keeps the letter groups, including `#`.
The headings and checkboxes share an 18 dp inset. In the create-group sheet, wrap the entire
list and its fields in `FlareSizes.spacingLg` (16 dp) for a total inset of 34 dp.
Keep the same `listState` when a profile covers the results.

In `FlareGroupDetail`, the announcement row opens the full text. Only viewers with
`EditAnnouncement` get the edit key. The host supplies a `report` action for the group and
confirms the centered leave or dissolve action. Use `reports` for the personal report history.
Pass the short invitation code and the encoded scan URL separately in `FlareGroupInvite`.
The dialog displays and copies `code`. Set `qrPayload` to null when the URL is unavailable
to keep the copy action available without a QR image.

## Sheets, choices and refresh

Use `QuickMenu(items, label, onSelect)` for the phone header’s ＋ button. Supply the same actions
and spoken label to `FlareNavigationRailHeader` on wide layouts. Give the optional final action its
own `group` so the divider disappears along with the action. Tapping, sliding and keyboard selection
all dismiss the menu before reporting an enabled item’s id.

Use `ActionMenuSheet` for a list of actions with a visible title and close key. The `Message`
presentation of `BottomSheet` reserves a compact handle above the reaction and action rows.
`Auto` remains a centered `Modal` on wide layouts. Use `Sheet` to keep a picker at the bottom on a
tablet. Give long content a bounded scrolling child and keep the actions outside that child.
`Select`, `DatePicker` and `TimePicker` handle dismissal and return focus to the field. Choosing a
date or option applies it immediately. Time changes stay in the sheet until confirmation.

Place `ActionMenu` alongside its trigger. Inside the `CallControls` devices slot, pass the groups to
`CallDevicePicker` and call the slot's close callback when the user selects a device. Back and Escape
dismiss the current layer. Use `LocalFlareDialog.current.confirm` inside a `FlareToastHost` for
destructive actions. Cancellation comes first, and pending work disables both actions and dismissal.

For pull refresh, supply `onRefresh` and the current `refreshing` value to `ConversationListContainer`
or `FlarePluginPage`. Keep the scrollable content mounted during the read. The kit requests a refresh
only when the user releases a sufficient pull at the top of the list.

## Message surfaces

Each timeline message has its own avatar and every bubble has a narrow top corner next to it.
The timeline uses the message canvas color, plain dates and count-free unread separators.
`FlareMessageSurface` selects a bubble, bare media, a card or a centered notice. Files, plugin cards,
red packets, locations, contacts and links draw their own card. Custom and plugin bodies default
to cards. Register a surface in `FlareContentScope(surfaces = ...)` only for a new content type.

For contact cards, set `FlareCardContent.kind` or `ContactMessage(kind = …)` to `FlareCardKind.Personal` or
`Group`. A personal card needs a resolved `userId` and a handler to show its disclosure arrow. Groups only display
their read-only footer. Leave unrelated cards `Generic`. The optional localized `sourceLabel` takes the secondary
line on a message. Use `ContactDetail(contextLines = …)` for profile context without overwriting a signature.
For friends, pass `ContactDetail(onRemarkAndTags = …)` to show a link with `Contact.remark` as its hint.
Omit the callback to hide the link and the private remark. The host opens the page and handles the two
edit prompts and the star switch.

## Ownership

The package owns native rendering, focus, semantics, adaptive composition, and deterministic UI state projection. The host maps authoritative conversation/message data into package models and owns commands, media loading, permissions, and side effects.

## Develop

```bash
./gradlew test lint assembleRelease
```

Generated tokens live in `src/main/kotlin/com/flare/im/ui/FlareTokens.kt`. Edit `../../tokens/tokens.json` or `../../tokens/themes.json` and run the repository generator instead of editing that file.

The chat header and composer use shared Lucide paths from `../../tokens/icons/glyphs.json`.
From the repository root, `node tooling/generate-icon-glyphs.mjs` refreshes `generated/FlareGlyphs.kt`;
add `--check` to verify it.
Each icon uses the control's tint and a round stroke of 1.75 units on a 24-unit grid.
The AAR includes the [Lucide and Feather notices](src/main/resources/META-INF/flare-im-ui/THIRD-PARTY-NOTICES.txt).


## 资料和线路诊断

`ProfilePanel.identity` 只替换资料区域。加载时传入 `Skeleton(SkeletonVariant.Profile)`，失败时传入带重试的 `EmptyState`，其余入口保留。

`AccessDiagnostics` 接受状态、线路和操作回调。切换与取消固定时传入 `switching`，更新、恢复、复制分别使用 `refreshing`、`importing`、`exporting`。任一操作执行期间锁定动作。被拒的恢复链接显示对应原因及拒绝码，链接文本仅留在当前页面。宿主负责页面生命周期、重试和写入剪贴板。

线路页可在 `AccessDiagnostics.preferences` 中用 `AccessSection(collapsible = true)` 组合高级选项。宿主负责判断可用协议和保存偏好。需要绝对时间的历史记录用 `FlareTimeFormat.fullDateTime`，缺失或无效时省略时间行。

## 会话、目录与服务

- `IMAppKit` 按包含导航栏的可用宽度决定分栏。单栏下钻时侧栏让位，宿主保留选择、查找状态和列表位置。
- `ContactList` 和 `GroupList` 将群行主操作与资料操作分开。`ForwardPicker.confirmEnabled` 控制确认按钮，宿主在提交时复核目标资格。
- `Composer` 把粘贴图片与拖放的读取交给宿主。宿主核验临时授权、大小、类型与发送权限后再显示预览。录音试听支持定位，暂停时拖动不会自动播放。
- 消息正文和合并记录的文本选择遵循复制权限。图片预览按图片独立管理缩放、旋转和原图加载，保存与取消由宿主执行。
- `ServiceCenter` 保留隐藏服务的管理入口。账户余额默认遮挡，宿主负责授权。投票编辑保留空选项，提交时在表单内显示必填和重复错误。
- `FlareMessageListState.readingAnchor()` 返回可恢复的消息 ID 和相对列表顶部的像素偏移。已在最新一条时返回空。宿主补齐历史后调用 `restoreReadingAnchor` 并复核消息可见性。
- `BurnAfterReadPrompt` 收集一次性文本，`EphemeralViewer` 只显示本次授权的内存内容。宿主用 `FlareDocumentRules.imageOrientation` 读取图片方向后移除元数据，在关闭、进入后台或失权时结束查看，禁止保存正文、图片和临时地址。
- `ReadReceiptSheet` 按权限开放已读、未读页。宿主负责翻页和失权清理。圈子封面用 `ImageUploadSlot` 预览，宿主确认后上传并提供可访问的图片。
- `ServiceCenter.recentIds` 按当前可见目录解析最近使用的服务。清空与同步重试由宿主分别处理。插件投票先暂存选择，确认后才提交。钱包通过 `onRevealBalance` 请求授权，离开当前页即丢弃显示结果。
- `NotificationAlertSettings` 使用完整偏好。宿主传入 `vibrationSupported`，没有振动能力时只隐藏开关，保存时仍保留该字段。
