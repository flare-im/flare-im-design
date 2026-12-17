# flare_im_design

Native Flutter implementation of the Flare IM component contract. Widgets receive host-owned presentation state and emit callbacks. The package owns no session, transport, persistence, navigation, or business authorization.

## Install

```bash
flutter pub add flare_im_design
```

```dart
import 'package:flare_im_design/flare_im_ui.dart';
```

The public entry point also exports `ComposerInlineTextField` and the
`RichComposerMarkdownSerializer` contract for SDK adapters that preserve rich
composer drafts. Applications must not import files below `lib/src`.

During monorepo development, use a path dependency pointing to `packages/flutter-im-ui`.

### Conversation tasks

Use `FlareTaskList` with the current status, SDK-filtered items and totals.
`FlareTaskDetail` takes the selected item, resolved member names and allowed
action callbacks. Keep `offline` true until the connection is online. Tabs
and detail navigation remain available while writes are disabled. Set
`FlarePluginView.localDetail` only for a card backed by a local projection.

### Red packets

Pass the current conversation’s display name and avatar to `FlarePluginPage`
using `conversationName` and `conversationAvatar`. Supply `viewerId` and the
host’s visible member directory for the exclusive picker. The host owns
membership, payment authorization, and journal recovery. A draft confirmation
dispatches only the bound prepare action. The packet route can use a transparent
background because the kit paints the envelope scrim or the details page.

The native records fallback masks totals and individual amounts together.
Set `visible` to false when hiding a retained page so it conceals amounts again.

### Voice messages

With `enableVoice` and `onVoiceSend`, tap the mic for a hint or hold it for
280 ms to talk. Release to send, slide up to cancel, or press Escape. Enter,
Space and screen reader activation start hands-free recording. A permission
prompt ends the press. Press again after granting access.

Use a stable `conversationKey` for each chat and set `sendBlocked` while offline.
The mounted composer keeps interrupted clips in their original chat. Disposing
the composer releases unsent clips. Return `true` from `onVoiceSend(path, durationMs)`
when the host accepts the WAV and takes responsibility for its cleanup. Returning
`false` keeps it available for retry.

## Components

The package implements the General UI, IM UI, form, layout, media, contacts, call, profile, and pattern symbols declared in [`../../spec/components.json`](../../spec/components.json). The generated cross-platform symbol index is [`../../spec/public-export-map.json`](../../spec/public-export-map.json).

`FlareContactList` builds visible rows lazily. Supply a fresh list when the directory changes and keep each contact ID stable to retain the reading position. The letter index still covers the loaded directory.

`FlareServiceCenter` resolves `recentIds` against the supplied visible catalog. The host handles `onClearRecent` and `onRetryRecent` and supplies the next confirmed IDs. Recent rows share the normal open callback and are hidden during search or category filtering.

### 步骤条

`FlarePluginStepsView` 默认使用编号标记。选择 `FlarePluginStepsVariant.bar` 时，2 至 6 个步骤均分可用宽度，文字在横条下方居中，可换行。已完成和当前段使用主色，待处理段显示灰色，失败段使用错误色。读屏会播报每一步的位置、名称和状态。

```dart
const FlarePluginStepsView(
  variant: FlarePluginStepsVariant.bar,
  block: FlarePluginStepsBlock(items: [
    (label: '填写资料', state: FlarePluginStepState.done),
    (label: '核对材料', state: FlarePluginStepState.current),
    (label: '审核', state: FlarePluginStepState.pending),
    (label: '结果', state: FlarePluginStepState.pending),
  ]),
)
```

### 详情列表

`FlareDescriptionRows` 默认使用浅色卡片。选择 `FlareDescriptionRowsVariant.aligned` 时，标签靠左、值加粗靠右，行间显示分隔线。两列的长文本都可换行。

```dart
const FlareDescriptionRows(
  variant: FlareDescriptionRowsVariant.aligned,
  fields: [
    FlarePluginField(label: '类型', value: '文档'),
    FlarePluginField(label: '状态', value: '已保存'),
  ],
)
```

## Usage

中断重建时，宿主可在滚动结束后读取 `FlareMessageListController.readingAnchor`，
仅保存该行的消息 ID 和距视口顶部的偏移。返回空值表示跟随最新消息。恢复时先核验账号与会话，
再调用 `restoreReadingAnchor(id, offset)`。目标未加载时可用 `flareLocateMessageAround`
打开历史窗口。列表仍经 `canLocateMessage` 核验可见性。

```dart
FlareTheme(
  brand: FlareBrandTheme.ocean,
  child: Column(
    children: [
      Expanded(
        child: FlareMessageList(
          messages: timeline,
          currentUserId: currentUserId,
          onMessageLongPress: openMessageActions,
          onLoadOlder: loadOlder,
        ),
      ),
      FlareComposer(onSend: sendText),
    ],
  ),
)
```

Use `FlareTheme(colors: customColors, child: ...)` for a custom semantic theme. Build overrides from a built-in `FlareColors` value with `copyWith`; components never require raw palette values. `colors` alone holds in either brightness; add `darkColors` and each brightness takes its own, so a subtree that sets its own `Theme` follows it.

Group and contact details use small buttons with the shared minimum touch target. Settings rows render a compact switch and handle activation across the entire row. In `FlareComposer`, tapping outside the editor or opening a tool dismisses the keyboard. Emoji insertion preserves the draft and keeps the picker open until the user taps the editor or switches tools.

把消息的 `description` 传给单图的 `FlareImageContent.alt` 或视频的 `FlareVideoContent.description`。非空说明显示在媒体下方和会话摘要里，动图摘要保留动图标签。

`FlareImagePreview.imageBuilder` and `FlareImagePreview.present(..., imageBuilder:)`
let a host resolve local files, authenticated media, or cached images while the
package continues to own the full-screen viewer, zoom gestures, and controls.

## 临时消息

宿主用 `FlareMessageLifecycle.ephemeral` 标记仅看一次、阅后销毁和已过期，行内容只传占位。
仅接收方可以通过 `FlareContentScope.onOpenEphemeral` 打开有效消息，离线时传空。
`FlareEphemeralViewer.show` 在用户点击后请求一次授权，文字按宿主提供的剩余时长倒计时，最长 10 秒。
宿主用 `FlareRouteScope` 管理查看器和输入框，会话或访问权限变化时调用 `revoke()`。
照片交给 `FlarePrivateMemoryImage`，关闭、退后台或会话失效时释放内容。宿主须同步服务端过期状态。
临时消息不进入菜单、多选或媒体预览。发送端通过 `FlareComposer.onBurnAfterRead` 打开独立输入框，
单张无说明的图片用 `FlareComposerMediaPreview.onReadOnceChanged` 选择仅看一次。

## Desktop message actions

`FlareMessageBubble` keeps its react, reply, and more controls beside the
message surface on pointer devices: incoming actions on the right, outgoing
on the left, with the shared small spacing between them. Pointer and keyboard
focus reveal the same controls; Tab traverses them and Enter or Space activates
the focused control with a visible focus ring. Card and media menus centre on
the content frame, with the timestamp and retry state remaining below it.
Hidden controls reserve their width so long
messages do not reflow on hover; narrow panes constrain the message rather
than clipping the controls. Touch devices continue to use the long-press sheet.
Secondary-click menus retain their click-position anchor and host-owned action
availability.

## Ownership

The package owns native rendering, focus, semantics, adaptive composition, and deterministic UI state projection. The host maps authoritative conversation/message data into package models and owns commands, media loading, permissions, and side effects.

## Develop

```bash
flutter pub get
flutter analyze
flutter test
dart pub publish --dry-run
```

Generated tokens live in `lib/src/tokens/flare_tokens.dart`. Edit `../../tokens/tokens.json` or `../../tokens/themes.json` and run the repository generator instead of editing that file.
