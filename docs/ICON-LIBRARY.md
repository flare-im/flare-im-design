# Flare 图标库使用说明

**语义名是应用与组件库之间的契约。** 业务只传 `send`、`recall`、`end-call` 这样的名字，字形选择、描边和颜色由组件库负责。

同样大小的图标，如果混用实心和线性字形，笔画粗细和视觉重心就会不同。为了让 Web、Tauri、Flutter、iOS 和 Android 五个应用看起来一样，四套组件库共用一套 Lucide 几何。Vue 和 Flutter 的 128 个语义名使用同一套图形。SwiftUI 和 Compose 的共享路径覆盖会话头部和输入栏的 15 个语义名。

| 端 | 视图 | 包 | 字形来源 |
|---|---|---|---|
| Vue（Web / Tauri） | `FlareIcon`、`FlareGlyph` | `@flareim/design-vue` | 已生成的 Lucide 映射和原始 SVG 节点 |
| Flutter | `FlareIcon` | `flare_im_design` | `FlareStrokeGlyph` 绘制生成的 Dart 路径 |
| iOS（SwiftUI） | `IconView` | `FlareIMUI` | `StrokeGlyphView` 绘制生成的 Swift 路径，其余见第五节 |
| Android（Compose） | `FlareIcon` | `com.flare.im:im-ui-compose` | `FlareGlyphs` 中生成的 Kotlin 矢量图标，其余见第五节 |

---

## 一、语义名（128 个，四端一致）

```
通用      search send more back close check add remove edit delete
社交      heart comment chats moments share camera image location mic phone video
人与设置  settings person people person-add star download link emoji file folder
          notification mute copy forward reply refresh chevron-down chevron-right arrow-down
状态      warning info success error calendar clock eye eye-off lock qr
设置页    block tag announcement theme language devices logout pin poll
消息操作  recall unpin merge-forward multi-select quote reaction translate mention read mark
输入      rich-text attachment
会话      mark-unread archive unarchive clear-history
通话      mic-off camera-off speaker speaker-off end-call switch-camera screen-share
媒体      play pause expand collapse zoom-in zoom-out rotate
成员与群  group admin remove-member transfer-owner silence report reports
通用补充  chevron-up chevron-left keyboard mini-app
概念补充  pin-self diagnostics card id join-request storage
自绘      red-packet
插件      plugin
位置选点  locate
钱包      wallet
扫码      scan flashlight
图表礼物  chart gift
原型补充  images key sliders help tags compose cloud-off message-circle-plus globe flag
          user-round smile list-filter pencil-line
```

- 这份清单是跨端契约：四端的 `flareIconNames`（Vue 为 `flareIcons` 的键）**名字、数量、顺序**完全一致，每个名字在每端都有字形。`npm run check` 的 `icon registry parity` 一项（`node tooling/check-icon-registry.mjs`）检查这一点，改动必须四端同一次提交。
- 名字按含义命名，不按长相命名。容易混用的几组：

| 名字 | 含义 | 不要用于 |
|---|---|---|
| `mute` | 会话免打扰 | 成员禁言（`silence`）、关闭声音输出（`speaker-off`）、关麦（`mic-off`） |
| `silence` | 群成员禁言、全员禁言 | 会话免打扰 |
| `delete` | 删除一条消息或会话 | 清空聊天记录（`clear-history`）、移出成员（`remove-member`） |
| `recall` | 撤回消息 | 重试、刷新（`refresh`） |
| `forward` / `merge-forward` | 逐条转发 / 合并转发 | 分享到外部（`share`） |
| `read` / `mark-unread` | 标为已读 / 标为未读 | 已读回执状态以外的装饰 |
| `back` / `chevron-left` | 导航返回 / 上一页、向左展开 | 互换 |
| `chevron-up` / `chevron-down` | 展开或收起一段内容 | 调整窗口或输入框大小（`expand` / `collapse`） |
| `group` / `people` | 群聊 / 联系人、成员 | 互换 |
| `comment` / `chats` | 单条评论 / 会话列表或消息 tab | 互换 |
| `clock` | 时间范围、历史区间 | 日程卡片（`calendar`） |
| `group` | 群聊、创建群聊 | 联系人与成员（`people`） |
| `info` | 说明 | 警告（`warning`）、开发诊断页（`diagnostics`） |
| `pin` / `unpin` | 置顶 / 取消置顶 | 同一个字形表示两个动作 |
| `pin` / `pin-self` | 为所有人置顶 / 只为自己置顶 | 互换（两者在同一个消息菜单里并列） |
| `person` / `card` | 人、个人资料 / 发送名片 | 互换 |
| `plugin` | 插件入口的通用图标：插件声明的图标名不在注册表里时的回退 | 内置功能项、`mini-app`（小程序入口） |
| `location` / `locate` | 位置、发送位置（地图钉） / 选点页的「定位到当前位置」（准星） | 互换 |
| `tag` / `id` | 标签、群名 / 公开账号 ID | 互换 |
| `person-add` / `join-request` | 自己添加一个人 / 别人申请入群 | 互换 |
| `folder` / `storage` | 文件夹 / 本机存储 | 互换 |
| `chart` | 统计图表、数据概览 | 故障诊断（`diagnostics`） |
| `gift` | 礼物、通用奖励 | 红包（`red-packet`） |

---

## 二、各端用法

### Vue（Web / Tauri）

```vue
<script setup lang="ts">
import { FlareIcon } from "@flareim/design-vue";
</script>
<template>
  <FlareIcon name="send" size="md" />
  <FlareIcon name="recall" size="md" />
</template>
```

- `name` 的类型是 `FlareIconName`，拼错会被 TS 拦下；Web 的 `size` 默认 `md`（20px），
  可选 `sm` / `md` / `lg` / `xl`（16 / 20 / 24 / 32px），跟随组件库 CSS tokens。
  数字尺寸保留给媒体覆盖层，颜色继承 `currentColor`。
- `flareIconNames`（`@flareim/design-vue/components`）可遍历全集，登记在 `spec/public-api-exceptions.json#companionExports`。

**组件的 `icon?: string` 属性走 `FlareGlyph`**：`FlareEmptyState`、设置行、`FlareProfilePanel` 行、应用壳导航项等接受开放 `icon` 字符串的组件内部用 `<FlareGlyph :icon="...">` 渲染。传语义名出线性图标；传 emoji 或单个字符时按文字渲染并对读屏隐藏；传不认识的英文词时什么都不画，开发模式下在控制台警告（原来会把单词当文字画出来）。

```vue
<FlareEmptyState icon="chats" title="暂无会话" />
<!-- settings item -->
{ key: "theme", label: "深色模式", icon: "theme", kind: "toggle" }
```

应用代码不导入任何字形库，也不导入 kit 的 `@flareim/design-vue/icon-glyphs`：参考应用门禁 `flare-im-examples/apps/scripts/check-kit-reference.mjs` 的 `vendorGlyphImport` 计数，web 与 Tauri 基线为 0。

### Flutter

```dart
import 'package:flare_im_design/flare_im_ui.dart';

FlareIcon('send', size: 22);
FlareIcon('recall', size: 20, color: Colors.grey);
```

空名不绘制，未知名使用 `plugin`。通过 `FlareIcon` 渲染完整词表。控件要继承图标主题时用 `FlareIcon.themed`。实心变体使用 `filled: true`，以同一前景色填充和描边。

**组件的 `icon` 参数收语义名**（Round 5 起，不再收 `IconData`）：`FlareSettingsItem`、`FlareNavigationItem`、`FlareMessageMenuEntry`、`FlareComposerAction`、`FlareComposerIconButton`、`FlareButton`、`FlareIconButton`、`FlareEmptyState`、`FlareWorkspacePaneView(emptyIcon)`、`FlareMessageActionExtension`。未知名画兜底字形，并在 debug 构建里按名字去重告警一次（release 静默）。

### iOS（SwiftUI）

```swift
import FlareIMUI

IconView("send", size: 22)
IconView("recall", size: 20, color: .secondary)
```

未知名使用 `plugin`。

**组件的 `icon` 参数收语义名**（Round 5 起，不再收 SF Symbol 名）：`FlareSettingsItem`、`FlareFilterTabOption`、`FlareComposerAction`、`FlareMessageMenuEntry`、`FlareApplicationNavigationItem`、`IconButtonView`、`ButtonView`、`EmptyStateView`、`WorkspacePaneView(emptyIcon)`。未知名画注册表兜底字形，并在 DEBUG 下按名字去重告警一次——SF Symbol 名写进语义名参数不会编译报错，只会在产品里静默变问号。选中态的实心变体由导航条自己决定，宿主只传名字。

### Android（Compose）

```kotlin
import com.flare.im.ui.FlareIcon

FlareIcon(name = "send", size = 22.dp)
FlareIcon(name = "recall", tint = MaterialTheme.colorScheme.onSurfaceVariant)
```

未知名使用 `plugin`，并按名字去重告警一次。

**组件的 `icon` 参数收语义名**（Round 5 起，不再收 `ImageVector`）：`FlareApplicationNavigationItem`、`FlareComposerAction`、`SettingsItem`、`FlareMessageMenuEntry`、`EmptyState`、`WorkspacePane(emptyIcon)`、`Button`、`IconButton`。唯一的字形出口是 `UnknownUserPlaceholder.unknownUserIcon`（没有对应语义名的占位图）。

### 纯图标控件

每个只有图标的控件都要有说明动作的无障碍名称（“关闭预览”“挂断”“删除选项”），用产品语言，图标本身对读屏隐藏；触控目标 iOS 至少 44pt、Android 至少 48dp。四端 kit 自带的纯图标控件都已命名，测试分别在 Flutter `test/icon_only_controls_semantics_test.dart`、iOS `IconOnlyControlAccessibilityTests`、Compose `IconControlAccessibilityTest` 与 Vue 各组件测试里。

---

## 三、会话头部动作的别名

会话头部（`ConversationHeader`）的动作 id 与图标名不同名时，Flutter、iOS 与 Compose 按下表解析：

| 动作 id | 图标名 |
|---|---|
| `audioCall` | `phone` |
| `videoCall` | `video` |
| `addMember` | `person-add` |
| `details` | `info` |

Vue 的头部动作直接带图标名。

---

## 四、同一套 Lucide 路径

第一阶段的 `back`、`search`、`more`、`phone`、`video`、`expand`、`collapse`、`emoji`、`mention`、`mic`、`image`、`rich-text`、`add`、`send`、`close` 均使用 `@lucide/vue@1.44.0`。具体字形见第五节。Flutter 还绘制其余 113 个名字。除自绘的 `red-packet` 外，均取自相同版本的 Lucide。`pin` 按 Vue 的 `PinSlantedOutline` 绕中心顺时针旋转 45°。

- 24 单位画布，线宽为 `1.75 × 图标尺寸 / 24`，使用圆头、圆角和图标前景色。默认只描边，保留原图中的实心圆点。手机主操作键的图标为 24，桌面为 20。命中区由外层控件决定。
- 在仓库根目录运行 `node tooling/generate-icon-glyphs.mjs`，一次生成 [glyphs.json](../tokens/icons/glyphs.json) 和 Dart、Swift、Kotlin 源码。`npm run generate` 也会调用该脚本。脚本按 Vue 语义映射读取已安装的 Lucide 节点，将路径统一转换为绝对指令 `M`、`L`、`C`、`Z`。原生端运行时不解析 JSON。SwiftUI 仅使用 `StrokeGlyphs.paths`，其余 Lucide 路径生成在 `additionalPaths`。Compose 由注册表选择已启用的矢量图标。
- `node --test tooling/icon-path.test.mjs` 检验转换结果。`node tooling/generate-icon-glyphs.mjs --check` 比对四份产物，`npm run check:generated` 也包含这项检查。`node tooling/check-icon-registry.mjs` 检查四端语义名和字形映射。分发时保留 [Lucide 和 Feather 许可声明](THIRD_PARTY_NOTICES.md)。

### Vue 的 Lucide 映射

kit 组件从中央 shim 取字形：

```
packages/vue-im-ui/src/shared/icon-glyphs.ts   （由 scripts/gen-icon-shim.mjs 生成）
```

- 导出名沿用 ionicons 风格（`SendOutline`），每个导出渲染一个 Lucide 字形：`size: "1em"`（让 naive `<n-icon>` 用 `font-size` 控制大小）、`stroke-width: 1.75`；heart、star、success、error、info 的填充变体，以及语音条的实心播放键 `Play` / `Pause`（语义名 `play` / `pause` 仍是细线），加 `fill: "currentColor"`。
- 改映射或加字形：编辑 `scripts/gen-icon-shim.mjs` 的 MAP，再运行 `npm run gen:icons`（在 `packages/vue-im-ui`）。
- 语义层 `shared/icons.ts` 的 `flareIcons` 从 shim 取字形；组件优先用语义名（`flareIcons.recall`），只有没有跨端含义的字形（如富文本格式按钮）才直接用 shim 导出。
- shim 是 kit 的实现接缝，不是应用 API（见第二节门禁）。

---

## 五、四端映射表

由 `node tooling/check-icon-registry.mjs --table` 生成，改注册表后重新生成本节。

| Name | Web (Lucide) | Flutter | iOS | Compose |
|---|---|---|---|---|
| `search` | `Search` | `Search` | `Search` | `Search` |
| `send` | `SendHorizontal` | `SendHorizontal` | `SendHorizontal` | `SendHorizontal` |
| `more` | `Ellipsis` | `Ellipsis` | `Ellipsis` | `Ellipsis` |
| `back` | `ArrowLeft` | `ArrowLeft` | `ArrowLeft` | `ArrowLeft` |
| `close` | `X` | `X` | `X` | `X` |
| `check` | `Check` | `Check` | `checkmark` | `Outlined.Check` |
| `add` | `Plus` | `Plus` | `Plus` | `Plus` |
| `remove` | `Minus` | `Minus` | `minus` | `Outlined.Remove` |
| `edit` | `Pencil` | `Pencil` | `pencil` | `Outlined.Edit` |
| `delete` | `Trash` | `Trash` | `trash` | `Outlined.Delete` |
| `heart` | `Heart` | `Heart` | `heart` | `Outlined.FavoriteBorder` |
| `comment` | `MessageCircle` | `MessageCircle` | `bubble.left` | `Outlined.ChatBubbleOutline` |
| `chats` | `MessagesSquare` | `MessagesSquare` | `bubble.left.and.bubble.right` | `Outlined.Forum` |
| `moments` | `Compass` | `Compass` | `safari` | `Outlined.Explore` |
| `share` | `Share2` | `Share2` | `square.and.arrow.up` | `Outlined.Share` |
| `camera` | `Camera` | `Camera` | `camera` | `Outlined.PhotoCamera` |
| `image` | `Image` | `Image` | `Image` | `Image` |
| `location` | `MapPin` | `MapPin` | `mappin.and.ellipse` | `Outlined.LocationOn` |
| `mic` | `Mic` | `Mic` | `Mic` | `Mic` |
| `phone` | `Phone` | `Phone` | `Phone` | `Phone` |
| `video` | `Video` | `Video` | `Video` | `Video` |
| `settings` | `Settings` | `Settings` | `gearshape` | `Outlined.Settings` |
| `person` | `UserRound` | `UserRound` | `person` | `Outlined.Person` |
| `people` | `Users` | `Users` | `person.2` | `Filled.PeopleOutline` |
| `person-add` | `UserPlus` | `UserPlus` | `person.badge.plus` | `Outlined.PersonAddAlt1` |
| `star` | `Star` | `Star` | `star` | `Outlined.StarBorder` |
| `download` | `Download` | `Download` | `arrow.down.circle` | `Outlined.Download` |
| `link` | `Link` | `Link` | `link` | `Outlined.Link` |
| `emoji` | `FaceSlightlySmiling` | `FaceSlightlySmiling` | `FaceSlightlySmiling` | `FaceSlightlySmiling` |
| `file` | `File` | `File` | `doc` | `Outlined.Description` |
| `folder` | `Folder` | `Folder` | `folder` | `Outlined.Folder` |
| `notification` | `Bell` | `Bell` | `bell` | `Outlined.Notifications` |
| `mute` | `BellOff` | `BellOff` | `bell.slash` | `Outlined.NotificationsOff` |
| `copy` | `Copy` | `Copy` | `doc.on.doc` | `Outlined.ContentCopy` |
| `forward` | `Forward` | `Forward` | `arrowshape.turn.up.right` | `AutoMirrored.Outlined.Forward` |
| `reply` | `Reply` | `Reply` | `arrowshape.turn.up.left` | `AutoMirrored.Outlined.Reply` |
| `refresh` | `RefreshCw` | `RefreshCw` | `arrow.clockwise` | `Outlined.Refresh` |
| `chevron-down` | `ChevronDown` | `ChevronDown` | `chevron.down` | `Outlined.ExpandMore` |
| `chevron-right` | `ChevronRight` | `ChevronRight` | `chevron.right` | `Outlined.ChevronRight` |
| `arrow-down` | `ArrowDown` | `ArrowDown` | `arrow.down` | `Outlined.ArrowDownward` |
| `warning` | `TriangleAlert` | `TriangleAlert` | `exclamationmark.triangle` | `Outlined.WarningAmber` |
| `info` | `Info` | `Info` | `info.circle` | `Outlined.Info` |
| `success` | `CircleCheck` | `CircleCheck` | `checkmark.circle` | `Outlined.CheckCircle` |
| `error` | `CircleAlert` | `CircleAlert` | `exclamationmark.circle` | `Outlined.ErrorOutline` |
| `calendar` | `Calendar` | `Calendar` | `calendar` | `Outlined.CalendarToday` |
| `clock` | `Clock` | `Clock` | `clock` | `Outlined.Schedule` |
| `eye` | `Eye` | `Eye` | `eye` | `Outlined.Visibility` |
| `eye-off` | `EyeOff` | `EyeOff` | `eye.slash` | `Outlined.VisibilityOff` |
| `lock` | `LockKeyhole` | `LockKeyhole` | `lock` | `Outlined.Lock` |
| `qr` | `QrCode` | `QrCode` | `qrcode` | `Outlined.QrCode` |
| `block` | `Ban` | `Ban` | `nosign` | `Outlined.Block` |
| `tag` | `Tag` | `Tag` | `tag` | `AutoMirrored.Outlined.Label` |
| `announcement` | `Megaphone` | `Megaphone` | `megaphone` | `Outlined.Campaign` |
| `theme` | `Moon` | `Moon` | `moon` | `Outlined.DarkMode` |
| `language` | `Globe` | `Globe` | `globe` | `Outlined.Language` |
| `devices` | `MonitorSmartphone` | `MonitorSmartphone` | `laptopcomputer.and.iphone` | `Outlined.Devices` |
| `logout` | `LogOut` | `LogOut` | `rectangle.portrait.and.arrow.right` | `AutoMirrored.Outlined.Logout` |
| `pin` | `PinSlantedOutline` | `PinSlantedOutline` | `pin` | `FlarePinGlyph` |
| `poll` | `ChartColumn` | `ChartColumn` | `chart.bar` | `Outlined.Poll` |
| `recall` | `Undo2` | `Undo2` | `arrow.uturn.backward` | `AutoMirrored.Outlined.Undo` |
| `unpin` | `PinOff` | `PinOff` | `pin.slash` | `Filled.PushPin` |
| `merge-forward` | `Merge` | `Merge` | `arrow.triangle.merge` | `Outlined.Merge` |
| `multi-select` | `ListChecks` | `ListChecks` | `checklist` | `Outlined.Checklist` |
| `quote` | `Quote` | `Quote` | `quote.opening` | `Outlined.FormatQuote` |
| `reaction` | `FaceSlightlySmiling` | `FaceSlightlySmiling` | `face.smiling` | `Outlined.SentimentSatisfiedAlt` |
| `translate` | `Languages` | `Languages` | `character.bubble` | `Outlined.Translate` |
| `mention` | `AtSign` | `AtSign` | `AtSign` | `AtSign` |
| `read` | `CheckCheck` | `CheckCheck` | `envelope.open` | `Outlined.DoneAll` |
| `mark` | `BookmarkPlus` | `BookmarkPlus` | `bookmark.fill` | `Outlined.BookmarkAdd` |
| `rich-text` | `Type` | `Type` | `Type` | `Type` |
| `attachment` | `Paperclip` | `Paperclip` | `paperclip` | `Outlined.AttachFile` |
| `mark-unread` | `MessageSquareDot` | `MessageSquareDot` | `message.badge` | `Outlined.MarkChatUnread` |
| `archive` | `Archive` | `Archive` | `archivebox` | `Outlined.Archive` |
| `unarchive` | `ArchiveRestore` | `ArchiveRestore` | `tray.and.arrow.up` | `Outlined.Unarchive` |
| `clear-history` | `Eraser` | `Eraser` | `eraser` | `Outlined.DeleteSweep` |
| `mic-off` | `MicOff` | `MicOff` | `mic.slash` | `Outlined.MicOff` |
| `camera-off` | `VideoOff` | `VideoOff` | `video.slash` | `Outlined.VideocamOff` |
| `speaker` | `Volume2` | `Volume2` | `speaker.wave.2` | `AutoMirrored.Outlined.VolumeUp` |
| `speaker-off` | `VolumeX` | `VolumeX` | `speaker.slash` | `AutoMirrored.Outlined.VolumeOff` |
| `end-call` | `PhoneOff` | `PhoneOff` | `phone.down` | `Outlined.CallEnd` |
| `switch-camera` | `SwitchCamera` | `SwitchCamera` | `arrow.triangle.2.circlepath.camera` | `Outlined.Cameraswitch` |
| `screen-share` | `ScreenShare` | `ScreenShare` | `rectangle.on.rectangle` | `AutoMirrored.Outlined.ScreenShare` |
| `play` | `Play` | `Play` | `play` | `Outlined.PlayArrow` |
| `pause` | `Pause` | `Pause` | `pause` | `Outlined.Pause` |
| `expand` | `Expand` | `Expand` | `Expand` | `Expand` |
| `collapse` | `Shrink` | `Shrink` | `Shrink` | `Shrink` |
| `zoom-in` | `ZoomIn` | `ZoomIn` | `plus.magnifyingglass` | `Outlined.ZoomIn` |
| `zoom-out` | `ZoomOut` | `ZoomOut` | `minus.magnifyingglass` | `Outlined.ZoomOut` |
| `rotate` | `RotateCw` | `RotateCw` | `rotate.right` | `AutoMirrored.Outlined.RotateRight` |
| `group` | `UsersRound` | `UsersRound` | `person.3` | `Outlined.Groups` |
| `admin` | `ShieldCheck` | `ShieldCheck` | `checkmark.shield` | `Outlined.AdminPanelSettings` |
| `remove-member` | `UserMinus` | `UserMinus` | `person.badge.minus` | `Outlined.PersonRemove` |
| `transfer-owner` | `KeyRound` | `KeyRound` | `key` | `Outlined.Key` |
| `silence` | `MessageSquareOff` | `MessageSquareOff` | `waveform.slash` | `Outlined.CommentsDisabled` |
| `report` | `Flag` | `Flag` | `flag` | `Outlined.Flag` |
| `reports` | `OctagonAlert` | `OctagonAlert` | `exclamationmark.octagon` | `Outlined.Report` |
| `chevron-up` | `ChevronUp` | `ChevronUp` | `chevron.up` | `Outlined.ExpandLess` |
| `chevron-left` | `ChevronLeft` | `ChevronLeft` | `chevron.left` | `Outlined.ChevronLeft` |
| `keyboard` | `Keyboard` | `Keyboard` | `keyboard` | `Outlined.Keyboard` |
| `mini-app` | `LayoutGrid` | `LayoutGrid` | `square.grid.2x2` | `Outlined.Apps` |
| `pin-self` | `Bookmark` | `Bookmark` | `bookmark` | `Outlined.BookmarkBorder` |
| `diagnostics` | `Bug` | `Bug` | `ladybug` | `Outlined.BugReport` |
| `card` | `Contact` | `Contact` | `person.crop.rectangle` | `Outlined.ContactPage` |
| `id` | `Hash` | `Hash` | `number` | `Outlined.Tag` |
| `join-request` | `Inbox` | `Inbox` | `tray.and.arrow.down` | `Outlined.MoveToInbox` |
| `storage` | `HardDrive` | `HardDrive` | `internaldrive` | `Outlined.Storage` |
| `red-packet` | `RedPacketOutline` | `RedPacketOutline` | `envelope` | `FlareRedPacketGlyph` |
| `plugin` | `Puzzle` | `Puzzle` | `puzzlepiece.extension` | `Outlined.Extension` |
| `locate` | `LocateFixed` | `LocateFixed` | `scope` | `Outlined.MyLocation` |
| `wallet` | `Wallet` | `Wallet` | `wallet.bifold` | `Outlined.AccountBalanceWallet` |
| `scan` | `ScanLine` | `ScanLine` | `qrcode.viewfinder` | `Filled.QrCodeScanner` |
| `flashlight` | `Flashlight` | `Flashlight` | `flashlight.on.fill` | `Outlined.FlashlightOn` |
| `chart` | `ChartColumn` | `ChartColumn` | `chart.bar` | `Outlined.BarChart` |
| `gift` | `Gift` | `Gift` | `gift` | `Outlined.CardGiftcard` |
| `images` | `Images` | `Images` | `photo.on.rectangle` | `Outlined.Collections` |
| `key` | `KeyRound` | `KeyRound` | `key` | `Outlined.Key` |
| `sliders` | `SlidersHorizontal` | `SlidersHorizontal` | `slider.horizontal.3` | `Outlined.Tune` |
| `help` | `CircleQuestionMark` | `CircleQuestionMark` | `questionmark.circle` | `AutoMirrored.Outlined.HelpOutline` |
| `tags` | `Tags` | `Tags` | `tag` | `Outlined.Sell` |
| `compose` | `SquarePen` | `SquarePen` | `square.and.pencil` | `FlareEditSquareGlyph` |
| `cloud-off` | `CloudOff` | `CloudOff` | `icloud.slash` | `Outlined.CloudOff` |
| `message-circle-plus` | `MessageCirclePlus` | `MessageCirclePlus` | `plus.bubble` | `Outlined.AddComment` |
| `globe` | `Globe` | `Globe` | `globe` | `Outlined.Language` |
| `flag` | `Flag` | `Flag` | `flag` | `Outlined.Flag` |
| `user-round` | `UserRound` | `UserRound` | `person` | `Outlined.Person` |
| `smile` | `FaceSlightlySmiling` | `FaceSlightlySmiling` | `face.smiling` | `Outlined.SentimentSatisfiedAlt` |
| `list-filter` | `ListFilter` | `ListFilter` | `line.3.horizontal.decrease` | `Outlined.FilterList` |
| `pencil-line` | `PencilLine` | `PencilLine` | `pencil.line` | `Outlined.BorderColor` |

### 第二阶段仍使用的平台字形

- iOS `read` 用 `envelope.open`：SF Symbols 没有双对勾。
- iOS `translate` 用 `character.bubble`：`translate` 符号要 iOS 17.4，kit 下限是 iOS 16。
- iOS `silence` 用 `waveform.slash`，`screen-share` 用 `rectangle.on.rectangle`：iOS 16 没有带斜线的对话气泡与屏幕共享符号。
- `report` 与 `flag` 四端同一个旗子：举报按 Flutter 画旗子。`reports`（我页的「我的举报」）是另一个字形：八角形里一个感叹号（Material `report`），不和举报动作的旗子混用。
- Flutter 的 `unpin` 与 Vue 同用 `PinOff`，Compose 仍用实心图钉。
- Compose 的方向性字形（`recall`、`speaker`、`rotate` 等）用 AutoMirrored 版本，RTL 下自动镜像；material-icons 1.7.6 已弃用对应的非镜像版本。

---

## 五b、两道棘轮（Round 5 新增）

- **kit 内部**：`node tooling/check-icon-registry.mjs` 除了校验四端名字与字形，还统计每个 kit 里**绕过注册表直接引用底层字形**的处数（基线 `tooling/icon-bypass-baseline.json`）。数字只能往下走，涨了就红。迁移完一批后用 `--baseline` 重新锁定。Round 5 收口值：vue 149、flutter **176**（原 221）、ios **76**（原 116）、compose **170**（原 182）。剩下的都是 kit 自己画的内部字形（规则 7 允许保留），公开入参里已经没有平台字形。
- **应用内部**：`examples/apps/scripts/check-kit-reference.mjs` 统计三个原生应用里直接写平台字形的处数（`platformGlyph`）。Round 5 收口值：flutter **0**（原 60）、ios **0**（原 48）、android **0**（原 32）；Vue 两个应用的 `vendorGlyphImport` 一直是 0。**五个参考应用现在没有一处直接写平台字形**，全部经由 kit 的语义名。

## 六、新增一个语义名

1. 找到消费方：某个 kit 组件或应用界面今天就在画这个概念（file:line），而且画它用的是一个意思不同的名字。没有消费方、或者已有名字就能表达的，不加（Round 9 的裁决规则与 15 个候选名的结论见 `design/icon-coverage.md`）。
2. 按含义取 kebab-case 名。在已安装的 Lucide 中选择字形，在 Vue 的 `src/shared/icons.ts` 和 `tooling/generate-icon-glyphs.mjs` 登记同一映射。Vue shim 缺少的字形先加入 `scripts/gen-icon-shim.mjs` 的 MAP。
3. 同步更新 Flutter、iOS、Compose 的语义名清单与渲染入口，运行 `npm run generate`。生成的路径由各端图标组件复用。
4. 名字追加在四端清单的同一位置，然后运行 `node tooling/check-icon-registry.mjs`，并重新生成第五节的映射表。
5. 各端注册表测试：Vue `src/shared/icons.test.ts`、Flutter `test/icon_registry_test.dart`、iOS `IconRegistryTests`、Compose `IconLibraryTest`（数量与新名字的字形）。

---

## 七、坑与注意

- **Lucide 改名频繁**：如 `PlusCircle→CirclePlus`、`AlertCircle→CircleAlert`、`MoreHorizontal→Ellipsis`、`SmilePlus` 在 1.x 叫 `FaceSlightlySmilingPlus`。加映射时对着实际导出集验名（`node_modules/@lucide/vue/dist/*.d.ts` 的 `declare const`），当前锁定 `@lucide/vue@1.44.0`。
- **1em 尺寸**：shim 组件必须以 `size: "1em"` 渲染，`<n-icon>` 才能用 `font-size` 控制大小；直接用 Lucide 组件会固定 24px。
- **SF Symbol 名在运行时解析**：iOS 端名字写错不会编译报错，只会渲染 `questionmark`。`IconRegistryTests` 检查每个符号在 CoreGlyphs 里存在。
- **图标库没有的概念由 Kit 自绘**：`red-packet`（红包卡片小信封的单色轮廓：圆角信封身、封盖弧线、实心封印）。Vue 是 `src/shared/icon-custom.ts` 里的内联 SVG 组件，沿用 Lucide 的 24 网格与描边；Flutter 用 `FlareStrokeGlyph` 绘制同一轮廓和实心封印；iOS 与 Compose 各用本端矢量绘制同一几何。
- **SF Symbols 缺的概念由 iOS 组合自绘**：`mark` 四端都是带加号的书签（Flutter 和 Vue 的 Lucide `BookmarkPlus`、Material `BookmarkAdd`）；SF Symbols 没有，iOS 用 `FlareBookmarkAddIcon`（`bookmark` 轮廓里叠一个 `plus`，走 `FlareIconImage`），原始 `Image(systemName:)` 的替身是 `bookmark.fill`。
- **格式键**（`rich-text`）使用生成的 Lucide `Type`。输入栏的展开和收起键也走图标注册表，分别使用 `Expand` 和 `Shrink`。
- **Android** 的第二阶段图标仍依赖 `material-icons-extended`。
- **SwiftUI 命中区**：按钮外层的 background、overlay、负 padding、contentShape 或外部 frame 都不会扩大可点区域，只有 label 自身的最小 frame 有效。kit 用 `flareTouchTarget` 扩到 44pt，`TouchTargetHitTests` 用真实点击锁定。

---

## 八、底部导航图标（相关）

`FlareMobileAppShell` / `FlareDesktopAppShell` 的 `navigation` 由 `FlareAdaptiveNavigation` 渲染，每个 item 的 `icon` 传语义名。导航按分组传入（`FlareNavigationGroup[]`），点击发出 `navigate(id)`。例：

```ts
import type { FlareNavigationGroup } from "@flareim/design-vue/contracts";

const navigation: FlareNavigationGroup[] = [
  {
    id: "main",
    items: [
      { id: "chats",    label: "消息",   icon: "chats" },
      { id: "contacts", label: "通讯录", icon: "people" },
      { id: "moments",  label: "圈子",   icon: "moments" },
      { id: "me",       label: "我",     icon: "person" },
    ],
  },
];
```

手机端进入会话可给 `FlareMobileAppShell` 传 `:hide-navigation="true"` 隐藏底部导航，让聊天占满全高。

> 2.0 之前这里写的是 `FlareAppShell` 的 `navItems` 与 `hide-bottom-nav`；该组件已拆为上面两个 shell，迁移见 `docs/release/migration/2.0-rc-to-2.0.md`。

---

## 参考

- 在线画廊（全部 108 个图标）：文档站 `Components → Icon`。
- 注册表对齐门禁与映射表：`tooling/check-icon-registry.mjs`（`--table`）。
- 规则：`docs/design/icon-guidelines.md`；审计与决策：`docs/design/icon-inventory.md`、`docs/design/icon-coverage.md`。
