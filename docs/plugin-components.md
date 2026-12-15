# 插件 UI 组件复用

插件只提交数据与动作 ID。SDK 持有授权目录、参数绑定、会话隔离和业务分发；应用组合页面、回调与平台 Bridge；Kit 负责呈现及无障碍交互。不要把钱包、网络、权限判断或插件脚本放进组件库。

## Web 详情与编辑流程

Vue `FlarePluginDetailSheet.presentation="page"` 使用响应式 Drawer 与 Screen：PC 为侧栏，手机占满页面。默认 `sheet` 保持兼容。已有详情在刷新和读取失败时继续显示，并给出状态与重试；下一页失败单独传 `paginationError`，每次读取结束递增 `pagingToken`，相同游标和相同错误也能继续重试。动作失败仍使用 `actionError`，不得用读侧信号结算命令。

`FlarePluginView.formPresentation="page"` 将动作表单放入完整编辑页，正文滚动、提交区固定，校验失败保留草稿。`FlarePluginPage` 自动使用此模式；只有一个符合内嵌条件的表单且没有其他内容时，直接显示表单。密码和确认流程保留原有保护。至少四个导航／表单入口使用服务列表，直接命令另行分组；窄记录列表把操作放在正文下方。无字段、块、动作或专用呈现的页面显示明确空态。

These presentation and read-recovery additions are Vue-only. Existing native presentation is unchanged. Hosts fetch and merge records; the kit preserves loaded content and draft values, emits retry intents, and never retries a financial command automatically. `formPresentation` and detail `presentation` both default to `sheet`; `PluginPage` opts action forms into `page`. Read-side `pagingToken` is independent of action `settleToken`.

## Vue 插件页面的金额、列表和操作

`FlareSectionTitle` 用于页内的内容分区。它与设置列表标题共用字体和颜色 token，页面负责标题与列表的对齐和间距。

- `FlareAmount` 接受十进制整数 `minor`、`currency` 和小数位 `scale`。金额使用等宽数字和统一的负号。容器变窄时，`hero` 先退到正文字号，再按语言缩写。缩写按钮的可及名称是完整金额，激活后可横向查看完整数值。使用 `value` 可显示遮挡符号，遮挡时建议只传该属性。
- `FlareAmountInput` 保留字符串模型，使用小数键盘、币种前缀和等宽数字。可用 `action-label` 显示独立的尾部动作，例如「全部」。由业务处理金额范围、币种和小数位，并把校验结果传给 `FlareFormField`。
- `FlareListRow` 的 `status-icon` 和 `tone` 配合可见的 `subtitle`。`status-filled` 为状态图标提供有对比度的实心底。交互行将主内容和 `trailing` 操作作为独立的键盘目标。尾部内容放不下时移到下一行，选中行保留 `aria-current`。
- `FlarePluginScreen` 在紧凑宽度用独立的操作栏。滚动区随操作栏实际高度收缩。宽屏操作可放入所属内容列，或用 `footer-max-width` 约束宽屏操作栏。`safe-area` 接受宿主提供的像素内缩，未提供的边使用系统安全区。
- `FlareButton` 的 `tonal` 用主色 12% 叠加所在表面、文字取主色文本色，不画边框，作主操作旁的次操作。`FlareActionMenu overlay` 在窄屏用底部弹层，宽屏用静态样式弹窗。`FlareBottomSheet` 的把手支持向下滑动，退出走同一个 `close` 请求，草稿确认由调用方处理。页面已提供固定操作栏时，可以用 `FlareResultView :show-actions="false"` 让结果卡仅呈现状态。
- `FlareDisclosure` 用原生展开控件承载可选明细。沙箱页面可向 `FlareDescriptionList.copy-text` 传宿主剪贴板方法。`FlareResponsiveLayout preserve-list` 让窄屏详情返回时保留原列表滚动位置。

## 四端组件

| 用途 | Vue / Web / Tauri | SwiftUI | Compose | Flutter |
|---|---|---|---|---|
| 红包卡片 | `FlareRedPacketCard` | `RedPacketCardView` | `RedPacketCard` | `FlareRedPacketCard` |
| 开红包浮层 | `FlareRedPacketOpenSheet` | `RedPacketOpenSheet` | `RedPacketOpenSheet` | `FlareRedPacketOpenSheet` |
| 红包详情 | `FlareRedPacketDetail` | `RedPacketDetailView` | `RedPacketDetail` | `FlareRedPacketDetail` |
| 发红包表单 | `FlareRedPacketComposer` | `RedPacketComposerView` | `RedPacketComposer` | `FlareRedPacketComposer` |
| 能力授权 | `FlareCapabilityConsent` | `FlareCapabilityConsent` | `FlareCapabilityConsent` | `FlareCapabilityConsent` |
| 证件拍摄（宿主能力 documentCapture） | `FlareDocumentCapture` | `FlareDocumentCapture` | `FlareDocumentCapture` | `FlareDocumentCapture` |
| 通用插件卡片（v1 字段与动作，v2 展示块） | `FlarePluginView` | `PluginView` | `PluginView` | `FlarePluginView` |
| 插件表单 | `FlarePluginForm` | `PluginFormView` | `PluginForm` | `FlarePluginForm` |
| 插件详情（查看全部） | `FlarePluginDetailSheet` | `PluginDetailSheetView` | `PluginDetailSheet` | `FlarePluginDetailSheet` |
| 插件升级提示（卡片行、入口标记、整页） | `FlarePluginUpgradeNotice` | `FlarePluginUpgradeNotice` | `FlarePluginUpgradeNotice` | `FlarePluginUpgradeNotice` |
| Web 包宿主（L3，页面、卡片详情、「+」表单） | `FlarePluginBundleHost` | `FlarePluginBundleHost`（控制器 `FlarePluginBundleHostController`） | `FlarePluginBundleHost`（视图 `FlarePluginBundleView`） | `FlarePluginBundleHost`（包 `flare_plugin_bundle_host`） |
| 加载/错误/权限说明 | `FlareStatusBanner` | `StatusBannerView` | `StatusBanner` | `FlareStatusBanner` |
| 页面与表单 | `FlareScreen`、`FlareSchemaForm` | Kit Screen/Drawer/Form 组件 | Kit Screen/Drawer/Form 组件 | Kit Screen/Drawer/Form 组件 |

红包 Vue 面板由可选业务 SDK 拥有，组合 Kit 表单、按钮、状态条、钱包字段和红包卡片。Web/Tauri 复用同一面板。原生聊天插件视图组合通用 Kit 卡片与页面，不在应用复制视觉控件。

## 红包组件合同

五个组件只画，不算钱、不请求网络、不判断资格：金额、时间、名字由宿主格式化后传入，领取结果和「手气最佳」来自插件服务端。四端 props 与回调以 `spec/components.json` 为准，签名门禁逐端比对；共享规则表在 `spec/red-packet-vectors.json`（卡片状态行与可点规则、变淡、表单行与金额标签、金额与个数的输入过滤），四端测试读同一份。颜色来自 `colors.redPacket.*`（start / middle / end / gold / goldDeep / onSurface，变淡用的 fadedMixTarget / fadedInk 另有深色值），尺寸来自 `sizes.component.redPacket*`（卡片宽 248、信封宽 300、信封最小高 440、「開」直径 96、大字金额 44、详情头图高 72、变淡比例 redPacketFadedMix 0.4）。

### 卡片 `RedPacketCard`

红包第五版（`flare-im-plugins-commercial/plugins/redpacket/docs/design.md`）：`blessing`、`kind`（`lucky` / `normal` / `exclusive`）、`recipientName?`、`state`（`unopened` / `viewable` / `claimed` / `finished` / `expired` / `refunded`）、`statusLabel?`、`busy`、`disabled`；回调 `open` / `onOpen`。**卡片永不显示金额**，包括本人领到的。

- 状态由插件公开层（`status`）与本人层（`claimedByMe`、`tapAction`）得出：`flareRedPacketCardState`（vectors → `cardState`）。本人已领 → claimed；completed → finished；expired → expired；refunded → refunded；进行中且 `tapAction` 为 open（或本人层还没到）→ unopened「领取红包」；进行中但发送人或非指定人（`tapAction` 为 details / notEligible）→ viewable「查看红包」。
- 类型角标在品牌行：拼手气「拼手气」、专属「专属」，普通不标；专属红包在角标后写「给 某某」（`recipientName`，宿主从 IM 目录取；vectors → `cardBadge`）。发送人取 IM 消息的发送者，不取载荷。
- `unopened`、`viewable` 是饱和的橙红色；claimed / finished / expired / refunded 变淡（vectors → `faded`）：卡面五个色各自在 sRGB 里向 `fadedMixTarget` 混合 `redPacketFadedMix`（0.4），文字改用 `fadedInk`，每一档对比度 ≥ 4.5。不用滤镜，不降透明度。
- 除 `busy`、`disabled` 外都可点击，点后由宿主按本人层 `tapAction` 决定去向（开红包浮层、详情或「仅 某某 可领取」）。`busy`、`disabled` 保持未领取的外观，只换状态行（「处理中…」「暂不可用」）。
- 状态行优先级（vectors → `card`）：忙碌、`statusLabel`、再按 state。`statusLabel` 是纯文本，不授予权限。
- 卡片就是消息的 card 表面（`spec/message-surface-vectors.json`），时间线不再在外面套气泡。
- 左侧是四端同一几何的小信封：宽 30、高为宽的 1.3 倍、圆角为宽的 0.18；封盖高为整高的 0.42，弧线比两侧下垂封盖高的 0.3；红色封印直径为宽的 0.36，圆心在弧线最低点。配色为 gold→goldDeep 的信封身、goldDeep 封盖、end 封印，变淡时同样混合。宽度最多 248，服从父约束；交互区至少 48。

### 开红包浮层 `RedPacketOpenSheet`

`senderName`、`senderAvatar?`、`blessing`、`kindLabel?`、`state`（`ready` / `opening` / `finished` / `expired` / `refunded` / `notEligible` / `error`）、`message?`、`canViewDetails?`（默认真）；回调 `open`、`viewDetails`、`close`。Vue 另有可见性 `open`（与 FlareModal 一致），`@open` 是点了「開」。

- 居中红色信封：弧形封盖上是发送人头像、「X的红包」、种类和大字祝福语，金色「開」压在封盖接缝上，关闭键在信封下方（仍在焦点陷阱内）。
- `opening` 时「開」绕 Y 轴翻转循环且不可重复点；系统减少动态效果时不翻转，「開」换成进度文案。
- `finished` 显示「手慢了，红包派完了」，`expired` 显示「红包已过期」，`refunded`（领取被拒 `PACKET_REFUNDED`，或公开层 status 为 refunded）显示「红包已退回」；三者在 `canViewDetails`（本人层）为真时给「查看领取详情」（vectors → `openSheetRefunded`）。`notEligible` 显示宿主的 `message`（如「仅 某某 可领取」），**永远不给**详情入口：服务端对非指定人不返回金额和记录（vectors → `openSheet`）。`error` 保留「開」供重试。
- 遮罩点击、关闭键、Escape 和平台返回键都触发 `close`。

### 红包详情 `RedPacketDetail`

`senderName`、`senderAvatar?`、`details`（插件 details 对当前查看者的结果：`viewerRole`、`status`、`kind`、`greeting`、`currency`、`currencyExponent`、服务端给出的 `totalMinor` / `claimedMinor` / `refundedMinor` / `myAmountMinor`、份数、时间、`claimsListed`）、`designatedName?`、`claims`（`{id, name, avatar?, amountMinor, claimedAtMs, best}`）、`title?`；回调 `back` / `onBack`（可选）。

- 按 `viewerRole` 画服务端给的字段（vectors → `detail`，`flareRedPacketDetailTexts`）：有 `myAmountMinor` 时大字金额加「已存入钱包」；可领未领者在已领完时显示「手慢了，红包派完了」，已过期 / 已退回时显示「红包已过期」；非指定人显示「仅 某某 可领取」。摘要行：发送人有总额时「已领取 a/b 个，共 x/y」或「b 个红包共 y，n 秒被抢光」，其他人只有「已领取 a/b 个」。`claimsListed` 为真才画领取记录。发送人的说明：进行中「未领取部分将于 HH:mm 退回」，过期 / 退回「已退回 ¥x · 时间」。**没有的金额绝不显示**。
- 金额从最小单位字符串按 `currencyExponent` 用整数运算格式化（`flareRedPacketMoney`，vectors → `amount`），符号按币种表；时间当天写 HH:mm，否则用插件视图的日期格式。
- 普通页面，不是浮层：宿主放进导航栈，外面套 Kit 的 Screen 容器。传了 `onBack` 时组件自己画红色标题栏。

### 发红包表单 `RedPacketComposer`

`kinds`、`kind`、`amount`、`count`、`greeting`（后四个双向绑定：Vue `v-model:kind` 等，原生为值 + `onKindChange` / `onAmountChange` / `onCountChange` / `onGreetingChange`）、`recipient` 插槽（原生为同名参数）、`total`、`error?`、`busy`、`locked`、`submitLabel?`；回调 `submit`。

- 种类用 Kit 分段控件切换，`kinds` 只有一项时不显示分段；`kind` 不在 `kinds` 中时取第一项。金额标签随种类变化：拼手气「总金额」、群聊普通红包「单个金额」、专属「金额」。个数只在群聊的拼手气和普通红包显示；专属显示「发给谁」和宿主的成员选择器。
- `kinds` 恰为 `[normal]` 表示单聊：不显示分段和「红包个数」，金额标签为「金额」（vectors → `composer`）。
- 只做格式限制：金额只收数字和最多 `currencyExponent`（默认 2，取插件 limits 的币种小数位）位小数，0 位时不收小数点、用数字键盘；占位按小数位写（「0」「0.00」「0.000」）；个数只收数字（最多三位），过滤后的文字回写输入框。换成小数位更少的币种时裁掉已输入的多余小数。范围、余额和 `total` 由宿主计算，金额换成最小单位用 `flareRedPacketAmountMinor(text, exponent)`（整数运算，不经浮点；vectors → `amountInputExponent`、`amountMinor`、`amountPlaceholder`）。
- 提交按钮是 Kit Button，只把 primary 改为 `redPacket.end`，文案默认「塞钱进红包」。`busy` 锁定所有字段和按钮并在按钮上显示进度。字段里按 Enter 不提交。
- `locked`：原命令结果未知、等待核对。所有输入和种类切换只读（读屏标为只读），提交按钮不可点，但不显示加载动画；宿主通常在表单上方用 StatusBanner 说明原因。
- 种类切换的选中项用 `redPacket.accent`（浅色 #C8291F，深色 #FF7B6B，在深色分段底上 6.2:1），经 Kit 分段控件新增的可选参数 `accent` 传入，其他页面的分段控件不受影响。

### SwiftUI 与 Compose

- 开红包浮层：SwiftUI 的 `RedPacketOpenSheet` 是整层视图（遮罩、信封、下方关闭键），用 `flareRedPacketOpenSheet(isPresented:onDismiss:sheet:)` 呈现（iOS 16.4+ 为透明全屏覆盖，更早的 iOS 与 macOS 为系统 sheet），`onClose` 里由宿主把 `isPresented` 置回 false；也可以自己叠在页面上。Compose 的 `RedPacketOpenSheet` 组合即显示，独立对话窗口，`onClose` 在退出动画后调用（减少动态效果时立即调用）。减少动态效果读 iOS `accessibilityReduceMotion`、Android 动画时长缩放为 0。
- 红色金额按钮：Compose 用 Kit `Button`，在局部主题里把 primary 换成 `redPacket.end`；SwiftUI 的 `ButtonView` 没有改色入口，组件族内部用同尺寸（高 48、圆角 lg、白字）的红色按钮代替，不对外公开。
- 发红包表单：原生 `count` 是整数，0 表示空；`onCountChange` 回传整数。`recipient` 在 SwiftUI 是 `@ViewBuilder` 参数（不需要时用不带它的初始化方法），在 Compose 是可空的 composable 参数。种类切换复用 Kit 分段控件，分段的命中区覆盖整条轨道高度（SwiftUI 44、Compose 48）。
- 测试：iOS `RedPacketComponentsTests`（ViewInspector 状态矩阵，macOS 上另有宿主窗口真实点击），Android JVM `RedPacketComponentsTest` 与设备上的 `RedPacketComponentsInteractionTest`，两端都读 `spec/red-packet-vectors.json`。

默认文案读取 Kit 语言环境。原生 `FlareStrings` 与英文预设由 `strings/build.mjs` 从 `strings/kit-native.json` 生成；`appendArgumentKits` 支持把动态金额追加到相应平台的函数字段，不能手改生成预设。Flutter Kit 声明 Material 图标资源；截图测试显式加载字体，避免把缺失字形当成有效视觉证据。

## 通用插件卡片 v2

支付密码复用通用表单的 `password` 输入和支付确认组件的 credential 插槽。四套 Kit 均遮蔽输入，不读取默认值，提交、取消或页面退出时清空本地密码；密码不进入恢复草稿、持久化命令或日志。钱包页负责密码设置与校验，Kit 只回传瞬时表单值。支付确认使用六位数字输入，首次设置需重复输入；普通发红包不再展示内部授权准备和批准步骤。输入密码成功后，SDK 执行合同声明的单个后续提交动作，重新读取目标页面并校验权限，将原红包命令持久化后提交；断网恢复使用原命令，不保存或重放密码。

投票、接龙、任务、日程、群公告不写客户端代码：核心 SDK 把插件的 UiDocument 和两层状态解析成 ResolvedPluginView，Kit 只渲染这个形状，不读路径、不求值。四端接口以 `spec/components.json` 的 PluginView、PluginForm、PluginDetailSheet 为准，渲染事实以 `spec/plugin-view-vectors.json` 为准（views、optimistic、time、countdown、form），四端测试读同一份。

- **卡片**：外壳与 Kit 业务卡片一致，宽度 `sizes.component.richCardWidth`（服从父约束）、圆角 lg、细边框、卡片阴影；标题行有图标位（`icon`，Kit 图标名）。外壳就是消息的 card 表面：时间线不在外面再套气泡，引用回复画在外壳的 `quote` 插槽里（Vue）。`embedded` 去掉外壳和标题行，详情面板、插件页面和控制台管理页用它。`available` 为假时只显示标题；embedded 没有标题行，就把标题显示为一行次要文字，仍说明它是什么。
- **⋯ 菜单 `menuActions`**：插件把动作标成 `placement: "menu"`（结束投票、取消投票）时，它们在 `view.menuActions` 里，卡片标题行末尾出现 Kit ⋯ 键（读屏名「更多操作」；标题行占满卡片内宽，标题取剩余宽度，⋯ 贴在行尾），用 Kit ActionMenu 列出，danger 用危险色；选中后与按钮相同：先确认、再表单、再 `action(id, {})`。`busy` 或 `busyActionId` 时禁用。embedded 没有标题行，这些动作作为按钮排在 `actions` 之后。规则见 `rules.menuActions`。
- **不可用原因 `unavailableReason`**：disabled「插件已停用」、not_installed「插件未安装」、no_permission「没有使用该插件的权限」、unsupported_platform「该插件不支持此设备」、incompatible_version「请更新应用后查看」、catalog_unreachable「暂时无法加载，请稍后再试」、unbound_copy「副本，仅供查看」。不可用时标题下加一行原因，宿主传了信封的 `displayName` 时写成「投票 · 插件已停用」。unbound_copy（转发或伪造的副本）仍可读：核心 SDK 已去掉动作、菜单、输入、详情与选项提交，卡片只读，末尾一行「副本，仅供查看」。规则见 `rules.unavailableReason` 与 `unavailableReasons`。
- **块**：
  - text：按 `maxLines` 截断，溢出时显示「展开」。
  - fields：键值对。
  - choices：单选投票先暂选，选项有变化才显示「取消」与「确认」。确认后执行原动作，改票也需确认。取消或选回原项恢复已提交的选择，日程回复（rsvp）仍点一下提交；多选勾选后点提交键，键名取块持有的动作 label。显示结果时每项有票数条、百分比和「{count} 票」（英文按复数写「1 vote」），选中项打勾；`closed` 时只读，底部显示「已结束」。块的 `total` 只是百分比的分母（可能是人数，也可能是票数之和），Kit 不画它：「N 票」只用于选项，参与人数由插件自己的行给出（投票第二版 §6）。
    - 多选上限 `maxSelections`（只在多选，1..=选项数）：草稿选满后，草稿以外的选项变灰、`aria-disabled`、点击无效；已选的仍可取消，取消后其余恢复。提交键除了「非空且与已选不同」，还要求不超过上限：插件把上限调低后，已有的选择只能减到上限以内才能提交。可选时页脚以「最多选 {n} 项」开头。单选、没有该字段时不限。卡片、详情面板、插件页面一致。规则见 `rules.maxSelections`，步骤见 `maxSelections`。
  - entries：带序号；`more` 时显示「查看全部（total）」，触发 `openDetail`。`grouped` 时是一个扁平列表：带 `group` 的条目前插一行组头「选项 · N 票 · P%」（缺的段省略），组内从 1 编号，`numbered: false` 不编号；`viewerId`（宿主传入的当前用户）那一行带「我」。规则见 `rules.entriesGrouped` 与 `entryGroupHeaders`。
    - 徽标 `badge {text, tone}`：插件 `valueLabels` 把条目里的枚举值（如账单行的类型）映射成文字与语义色，核心 SDK 已翻译，未映射的值原样、neutral。Kit 用 Tag 画，顺序为序号、头像、名字、「我」、徽标、正文；未知 tone 按 neutral。没有徽标不留空位。规则见 `rules.badge`。
  - people：每组一行，头像叠加计数，颜色用 tone 对应的 *Text 令牌。
  - status：徽标。
  - progress：进度条加「value/total」。
  - time：按设备时区，用 `pluginViewDateTimeFormat` 格式化；`countdown` 时剩余不到 1 小时每秒刷新，否则每分钟刷新，到点显示「已截止」。
  - divider、note。
  - rows：插件页面上四端都画成列表（见下文「插件页面」）；Vue 的 PluginView 另有 `rowsLayout: "table"`（默认），给控制台管理列表用 Kit DataTable，有行动作、点行打开详情、「加载更多」和空态，行的徽标画在第一格里。两种画法都按 key 去重，只保留第一次出现的行。
- **动作**：
  - `style` 为 danger 用危险键，primary 用主键，其余为次要键。
  - 有 `confirm` 先弹 Kit DangerConfirm；有 `form` 在 Kit 底部面板里打开 PluginForm。
  - 回调是 `action(actionId, {selection?, formValues?, row?})`，`row` 只出现在行动作上。
  - 状态：`busyActionId` 让对应按钮转圈、其他控件等待；`error` 显示在卡片底部。
- **查看详情**：`view.detail` 为真、但没有 entries 块在显示「查看全部」时（投票、日程、任务、公告这类没有 entries 或 entries 没超出的卡片），卡片在动作区下方画一个整宽的 quiet 文字按钮「查看详情」（`pluginViewDetail`，Vue 为 `pluginView.detail`，size sm），点击发出不带 row 的 `openDetail`，与「查看全部」相同。
  - 不显示的情况：视图不可用、`embedded`（详情面板、管理页、面板里的前言）、有 rows 块（管理页从行打开详情）、宿主没处理 `openDetail`（原生没传 `onOpenDetail`，Vue 没监听）。
  - `busy` 或 `busyActionId` 时禁用。规则与样例见向量的 `rules.detailKey` 和 `detailKey`。
- **乐观选中**：提交后 Kit 立刻标记选中，新的 view 到达即结算，`error` 变为非空就撤回。
- **结算信号 `settleToken`**：宿主每完成一次动作加 1，先设好这次结果的 `error` / `formErrors` 再加。每次变化都结算：
  - 没有错误：已提交的表单面板关闭，乐观选中保留到新视图到达。
  - 有 `error`：撤回乐观选中，打开的表单留着并显示它。错误在变化那一刻读取，文案和上次相同也会撤回。
  - 有 `formErrors`：表单留着显示错误，表单携带的选中一并撤回。
  - `busyActionId` 离开该动作仍作为兜底；宿主在同一帧里设上又清掉 `busyActionId` 时，只能靠 `settleToken`。
  - 宿主约定：调用期间设 `busyActionId`，开始新一次调用时清掉 `error`，结果出来后加 `settleToken`。规则见 `spec/plugin-view-vectors.json` 的 `rules.settle`。
- **内边距 `inset`**：说明视图放在哪里。
  - `sheet`：直接放进 Kit BottomSheet，上 md、左右 lg、下 xl，与 PluginForm 一致，不用再包一层（如 composer 面板里的插件视图）。
  - `sheetTop`：放在面板顶部、下面还有内容，上 md、左右 lg、下不留。「+」插件入口里 PluginForm 上方的前言用它，前言和表单之间只剩表单自己的 md，不再是 xl + md。
  - 作用于视图画出的一切、任何状态：embedded 的内容（可用或不可用、有没有 error），以及宿主留在面板里的卡片外壳（加在外壳外面，外壳自己的 md 内边距不变）。规则见向量的 `rules.inset` 和 `insets`。
- **用户**：people 和 entries 只有 userId，名字和头像经宿主的 `resolveUser(userId)` 取得，可同步也可异步；取不到时显示首字母头像，名字取 userId 的末 4 位。
- **表单 PluginForm**：
  - 控件：text、textarea 带计数；number；toggle；select 为单选列表；datetime（Vue 用 Kit 的 DatePicker 和 TimePicker，原生用平台选择器）；options 为可增删的行，条数受 min、max 约束；members 用 ContactPicker，候选成员由宿主经 `members` 传入，`max` 为 1 时单选。
  - 校验：客户端只查必填和长度（按 Unicode 码点）；最终以核心 SDK `validate_form` 返回的 `errors` 为准，显示在对应输入下方，直到该输入被修改。
  - 卡片动作的表单在结算（`settleToken` 变化，或兜底的 `busyActionId` 清空）且没有 `formErrors` 和 `error` 时关闭。
- **详情 PluginDetailSheet**：
  - Flutter 把宿主传入的 `editText` 交给内嵌视图。它只约束指定动作和输入框，原文未变时按钮与键盘提交均无效。宿主从当前用户的已解析输入默认值取原文，不从分页名单推断。
  - Vue 支持可选的 `footer` 插槽，用于宿主已有授权动作的审核区；仅详情成功加载后显示。组件不请求权限、不声明审核操作，也不执行资金业务。控制台在宿主中核对原行参数、当前版本与角色权限，再复用已有命令和理由确认。
  - Kit 底部面板，分 loading（转圈）、error（宿主文案加重试）和 embedded PluginView 三种状态；标题取视图标题，没有视图时取卡片标题。
  - 详情里的动作：`busyActionId`、`actionError`（作为视图的 error）、`formErrors`、`members`、`settleToken` 原样交给内嵌视图，转圈、出错、收表单和结算都在面板内。
  - 宿主要把这些和卡片自己的 busy、error 分开，详情里的失败不落到面板下面的卡片上。已有的 `error` 仍表示加载失败。
  - 分页：视图带非空的 `nextCursor` 时，内嵌视图下方显示一行整宽的「加载更多」。
    - 点击发出 `loadMore(cursor)`，宿主取下一页，把合并好的视图传回。合并由核心 SDK 做，Kit 不合并。
    - `loadingMore` 为真，或 Kit 记下的已请求游标仍等于当前 `nextCursor` 时，按钮转圈并禁用，同一页不会被请求两次。
    - 以下情况允许重试：`loadingMore` 由真变假、`settleToken` 变化、`actionError` 变为非空。
    - 规则与样例见向量的 `detailPaging`。
- **管理页筛选（Vue）**：rows 块的 `filters` 列出筛选栏要显示的输入，不带时为全部输入；其余输入归行动作的表单。控制台用 `flarePluginFilterInputs(view)` 取筛选输入，也可以从 `@flareim/design-vue/admin` 导入。

## 第 2 版词汇：新块、新输入、新格式与升级提示

设计见 `flare-im-docs/docs/standards/plugin-client-delivery.md`。协议真源是 `flare-im-plugin-sdk-protocol`（`ui/blocks.rs`、`ui/inputs.rs`、`ui/formats.rs`）；Kit 只画核心 SDK 解析好的视图，不读路径。纯规则与事实在 `spec/plugin-view-vectors.json` 的 `rules.formats2`、`rules.blocks2`、`rules.moneyInput`、`rules.upgradeNotice` 与同名四段，四端测试读同一份。

### 词汇常量 `PLUGIN_UI_VOCABULARY`

每个 Kit 导出自己能画的词汇，形状就是协议的 `UiVocabulary`（`{version, blocks, inputs, formats, actions, native, renderers, kinds}`）。宿主初始化时把它作为 `kitVocabulary` 交给引擎（`plugin.set_host_profile`），引擎与自身词汇、宿主允许名单取交集后报给 Core，Core 据此选变体。

- 真源：`spec/plugin-ui-vocabulary.json`。`vocabulary` 是四端共同能画的名字；`kits.<kit>.omit` 是某端暂时画不了、因而不能上报的名字（目前三个原生端不画 `protected-media`）。
- 生成：`node spec/build-plugin-ui-vocabulary.mjs [--kits vue,flutter,android,ios]`；`--check` 进 `check:generated`。生成物：Vue `src/shared/contracts/plugin-ui-vocabulary.ts`（`PLUGIN_UI_VOCABULARY`，从包入口导出）、Flutter `lib/src/models/plugin_ui_vocabulary.dart`（`PLUGIN_UI_VOCABULARY`，`Map<String, Object>`）、Compose `PluginUiVocabulary.kt`（JSON 字符串 `PLUGIN_UI_VOCABULARY` 与 `PluginUiVocabulary` 集合）、SwiftUI `PluginUIVocabulary.swift`（同上）。
- 只有当一个名字在所有未省略它的 Kit 里都画出来了，才能加进 `vocabulary`。报了画不了的名字，Core 就会把用到它的变体发给这台设备（Review Focus 3）。
- `native` 列出可协商的宿主能力，例如 `documentCapture` 和 `locationOnce`。渲染器词表来自同一份规格。

### 新块

| 块 | 四端画法 |
|---|---|
| `section` | 标题（label）与折叠键，其后是子块；子块与顶层块同一套渲染与动作管线。没有 label 的分组不画标题、也不折叠。折叠时子块不画。子块里不认识的 kind 和顶层一样跳过。 |
| `stats` | 2 到 6 个指标并排（Vue 复用 `FlareMetricTile` 的 plain 外观）；值经格式化（见下），趋势是插件给的文本加方向（up / down，其余按 flat），只报告不评判；tone 给数值着色。 |
| `chart` | 柱、线、环。取图表 token `colors.chart.series1` 到 `series6`（系列依次 series1–3；环的扇区依次 series1–6，超过 6 个循环），不借语义状态色；图例与读屏表格始终存在，浅色下低对比的系列靠它们辨认，不引第三方图表库：Web 端 SVG 复用 `data/chart-geometry.ts`，原生端 Canvas / Path。读屏有逐点表格。没有任何点时显示 `emptyText`，没有时「暂无数据」。环只画正值，扇区为各正值占和的比例。 |
| `image` | 按声明比例（1:1、4:3、16:9、3:4，未知按 1:1）留框。视图里没有地址：`asset`（包内资源路径）或 `fileId`（插件私有上传的文件）由宿主的 `resolveImage` 换成取到的地址，只画 blob:、https:、data:image。取不到时保留框并提示「图片无法显示」。 |
| `qr` | Kit 二维码（Vue `FlareQrMatrix`，Flutter `FlareQrCodeFrame` 的编码器），label 在上、caption 在下。`expiresAtMs` 到期（服务器时钟）后覆盖「二维码已失效」；声明了 `refreshOperation` 且宿主监听时给「刷新二维码」，发出 `qrRefresh({operation, valuePath, expiresAtPath?})`，宿主执行查询后传回新视图。取代 `flare.qr` 渲染器。 |
| `hero` | 每文档一个主数字：label、格式化后的值、subtitle，tone 为 neutral / positive / warning / brand（未知按 neutral），至多三个自有动作，与视图动作同一条确认 / 表单 / 宿主管线。 |
| `steps` | 2 到 6 步，状态 done（勾）、failed（叉）、current（品牌色环）、pending（序号）；未知状态按 pending；状态也以文字告诉读屏。 |
| `banner` | Kit `StatusBanner`，tone 为 info / success / warning / danger（未知按 info），可带一个自有动作。 |
| `timeline` | 至多 50 项：时间（同 time 块的写法）、标题、说明、状态标签，沿竖线排列；没有项时显示 `emptyText` 或「暂无数据」。 |

### 新格式与新输入

- 格式：`count` 按读者语言紧凑书写（`pluginFormatCountUnits`：中文「1.2万」「2.5亿」，英文「12.3K」「3B」；只截不进位）；`duration` 写成最大的非零单位加下一个非零单位（「2 小时 5 分钟」「45 秒」）；`percent`、`bytes` 保持核心 SDK 写好的文本。不认识的格式保持文本。
- `money`：草稿是输入的金额文本，币种来自输入（核心 SDK 已把 `currencyPath` 等读成值）。提交前规范化（去空格、去整数部分前导零、补「0.」、去尾「.」），校验与协议一致：不是不超过 `scale`（默认 2）位小数的十进制数或没有币种为 `invalidType`，越过 min / max 为 `outOfRange`。提交 `{amount, currency}`。
- `image`、`document`：与 `file` 一样是上传输入，值是 `{fileId}`，走同一套宿主上传状态（`fileStates` / `fileAction`）。按钮文案为「选择图片」「拍摄证件」；`document` 在标题后标明证件面（正面、反面、手持）。

### 升级提示 `FlarePluginUpgradeNotice`

当前构建画不了的贡献由引擎解析成 `unavailableReason: "upgrade_required"`（可带 `minBuild`）。

- **形态**：`card`（消息卡片里一行文案与「去更新」，`PluginView` 自己画，代替原因行）、`entry`（「+」菜单、「我」页入口旁的「需更新」标记，点入口由宿主弹出带 `page` 形态的弹层）、`page`（整页，`PluginPage` 自己画，代替不可用空态）。消息动作与会话菜单不列占位，由宿主过滤。
- **数据**：Kit 不发请求。要问的下限是视图模型的 `upgradeFloor`（Compose `PluginViewModel.upgradeFloor`、SwiftUI `PluginViewModel.upgradeFloor`、Flutter `FlarePluginViewModel.upgradeFloor`）：不需要更新时为空，插件没声明 `minBuild` 时为 0。宿主调用 `update.plugin_upgrade_status({minBuild})`，把 `{available, build?}` 作为 `upgradeStatus`（独立组件为 `status`）传入，并传 `onUpdate`（调用 `update.open_flow` 或各端更新界面）。
- **规则**（`flarePluginUpgradeMode`）：有可用版本且传了 `onUpdate` 时显示「去更新」；答复说没有可用版本（含仍在灰度、本设备未命中）时只显示「当前版本暂不支持，新版本发布后可用」；还没有答复或没有回调时显示「更新应用后查看」。

### 原生端接线（SwiftUI、Compose）

- `PluginView`、`FlarePluginPage` 新增参数：`upgradeStatus`（`PluginUpgradeStatus`，引擎 `update.plugin_upgrade_status` 的答复）、`upgradeBusy`、`onUpdate`、`resolveImage`、`onQrRefresh`。`resolveImage` 在 SwiftUI 是 `(PluginImageSource) async -> URL?`，在 Compose 是 `suspend (PluginImageSource) -> String?`；`onQrRefresh` 收到 `PluginQrRefresh(operation, valuePath, expiresAtPath)`。
- 视图模型：`PluginViewModel.minBuild`、`upgradeRequired`；`PluginUnavailableReason.upgradeRequired`；`PluginInputKind` 增加 `money`、`image`、`document`（`isUpload`）；`PluginInput.money`（`PluginMoneyRules`）、`side`（`PluginDocumentSide`）；字段、单元格、指标、主数字带 `format`（`PluginValueFormat`）。
- 上传输入（file、image、document）共用 `PluginFileAction`：宿主按 `input.kind` 与 `input.side` 决定打开相册、相机还是证件拍摄。
- 词汇常量：SwiftUI `PLUGIN_UI_VOCABULARY`（JSON 字符串）与 `FlarePluginUIVocabulary`；Compose `PLUGIN_UI_VOCABULARY` 与 `PluginUiVocabulary`。宿主把 JSON 原样作为 `kitVocabulary` 交给 `plugin.set_host_profile`，`platform` 填 `ios` / `android`。
- 视觉门禁：SwiftUI `VisualSnapshotTests.testPluginBlocks2Snapshot`（基线 `tests/visual/ios/baselines/swiftui-plugin-blocks2-{light,dark}.png`），Compose `RcScreenshotHarnessTest.pluginBlocksLight/Dark`（金样 `goldens/plugin-blocks2-{light,dark}.png`）。

### 删除的专用渲染器

`redPacket.pay` 与 `payment.confirm`（付款通过资金方旅程）、`redPacket.composer`（改为 `money` 输入加现有输入）、`redPacket.detail`（改为 `hero` + `entries` + `banner`）、`account`（改为 `hero` + `stats` + `section` + `rows`）、`flare.qr`（改为 `qr` 块）在 Kit 里不再识别，这些名字的视图按普通文档画。合同迁移在插件仓完成。`FlareRedPacketComposer`、`FlareRedPacketDetail` 组件本身保留给宿主直接组合。`PluginPage.appearance="account"` 仍可由宿主显式选择，但视图不再通过 renderer 选它。

## 宿主能力组件（L2，设计 7）

插件经引擎申请宿主能力时，引擎发出事件 `plugin.capability_request {requestId, method, request}`，宿主画 Kit 组件、拿到结果后用 `plugin.capability_complete {requestId, result}` 回答。Kit 只画，不发请求，不存同意记录，不申请系统权限；能力按「做什么」命名，组件里不出现任何插件 ID。四端共享事实表 `spec/capability-ui-vectors.json`，四端测试读同一份。

`PLUGIN_UI_VOCABULARY.native` 现在包含 `documentCapture`、`locationOnce`；`renderers` 只剩 `redPacket.card`；`inputs` 新增 `location`；四端都画 `protected-media`。宿主的 `nativeAllowlist` 也要列出它真正接好的能力（引擎取三者交集）。

### 能力授权 `FlareCapabilityConsent`（method `consent`）

- 输入：`pluginName`、`capability`、`params`、`purpose?`、`busy`；回调 `decide(once | always | deny)`。关闭即拒绝。
- 文案「「〈插件〉」想要使用」+ 能力一行（`capability.label.*` / `capability*` 字段）；未知能力显示「设备上的一项能力」，不显示原名。`locationOnce` 每次确认，不给「始终允许」。
- 宿主用 `flareCapabilityConsentAnswer`（原生为 `decision.answer`）回答 `{decision: "once" | "always" | "deny"}`。引擎只保存「始终允许」，「仅本次」只放行当前请求、不留记录，宿主不必撤销。

### 证件拍摄 `FlareDocumentCapture`（method `captureDocument`）

- 输入：`side`（front / back / holding）、`maxBytes`、`accept`、`preview`（宿主相机画面：Vue 插槽、Flutter Widget、SwiftUI `AnyView`、Compose composable）、`capture`（宿主取静帧）、`pickPhoto`（宿主相册）、`cameraUnavailable`；回调 `done(file)`、`cancel`。
- Kit 画取景框（正反面 ID-1 比例 1.585，手持 3:4）、提示、处理中、确认与重拍。相机权限与相机本身归宿主（CameraX、AVFoundation、Flutter `camera`、`getUserMedia`）。
- 压缩与去 EXIF 在 Kit：按 `documentCompression.plan`（最长边 2048→1024，质量 0.86→0.5）逐级编码成 `image/jpeg`，方向先烤进像素；编码器自己加的段（Apple 编码器会写 Exif 与 IPTC）用 `flareJpegStrippingMetadata` 去掉，只留 JFIF 头、ICC 色彩、Adobe 段、量化与霍夫曼表和帧头，再用与引擎一致的 `flareJpegIsStripped` 复查（引擎 `jpeg_is_stripped`：扫描段之前只许这些段，0xFF 填充可跳过；Exif、XMP、MPF、IPTC、注释、截断的头或没有扫描段都不算；证件照只收 JPEG）。Vue 用画布，Flutter 在后台 isolate 用 `image` 包，SwiftUI 用 ImageIO 不带属性的缩略图，Compose 用 `BitmapFactory` + `ExifInterface` + `Bitmap.compress`。`done` 交出 `{fileName: document-<side>.jpg, contentType, bytes}`，即 `captureDocument` 的 `{file}`（字节转成 0–255 数组）。

### 密封输入（method `collectSealed`）

- 声明式操作和 Web 包共用密封面板。标题取请求里的 `prompt`，来源取插件目录。PIN 使用数字键盘，口令使用掩码输入。
- 宿主只用 `{secret}` 答复同一个 `requestId`，提交前清空字段，关闭时答复 `{cancelled:true}`。收银台是资金提供方的旅程入口，确认动作通过密封操作完成核验。

### 位置输入 `location`

- 输入声明 `precision`（coarse / fine）。表单显示定位结果（「31.23°N, 121.47°E」、精度、约 N 米）或「尚未获取位置」，「获取位置 / 重新获取」与「清除」两个键。
- 键交给宿主：Vue 事件 `locationAction`，原生 `onLocationAction`，载荷 `{action: locate | clear, inputId, input, formValues}`。宿主对该输入执行页面的 `locationOnce` 原生动作（`pluginCapabilityInvoke`，带 `into` 和页面表单），引擎回 `{kind: "input", input, value}` 后把 `value` 放进 `locationStates[inputId].value`；清除时宿主丢掉该输入的状态。
- 值规则同 `UiLocationValue::fits`：精度一致、在地球上、粗 2 位小数且精度 ≥1000 米、细 5 位且 ≥1 米；不符的值不采用（`locationInput` 向量）。

### 页面原生动作写进表单输入（四端）

- 动作带上它的 `target`（Vue `FlarePluginActionTarget`，Flutter `FlarePluginActionTarget`，原生 `PluginActionTarget`）。页面上一个原生动作（`documentCapture`、`selectImage`、`camera`、`selectFile` 进上传输入，`locationOnce` 进定位输入）的 `into` 指向本页表单（行内表单或打开的表单面板）里的输入时，Kit 不发这个动作，改走那个输入自己的键：上传输入发选择（已有文件时为替换）的 `fileAction`，定位输入发 `locate` 的 `locationAction`。宿主照常处理这两个键，带着表单的 scope 与 generation，引擎写回的结果直接进表单，用户不用先碰一下输入。
- 规则 `flarePluginNativeIntoKey`（原生 `PluginFormRules.nativeIntoKey` / `pluginNativeIntoKey`），向量 `spec/plugin-native-into-vectors.json`。表单里找不到该输入、或宿主没接那个键时，动作照原样发出。

### 受保护媒体（四端）

- 本人页面（实名「我的证件」）的读取操作是 owner-scoped 查询，块不声明 `reasonInput`：点「查看」即读，不问原因，提示「仅你本人可查看，图片不会保存到设备」。控制台声明 `reasonInput`，仍先问原因并提示审计。
- 宿主执行读取并审计，用 `flarePluginProtectedMediaUrl`（原生 `FlarePluginProtectedMedia.url`）从结果取地址填回 `protectedMedia[itemId].url`。服务端给的是带 `?grant=` 的短时绝对 https 地址。
- 地址规则（`protectedMediaSource` 向量）：原生只画 https 与 data:image；Vue 另接受 blob: 与 Tauri 资源地址。图片只在内存：SwiftUI 用无缓存、无 Cookie 的临时会话自己取，Compose 用 Coil 并关闭磁盘缓存，Flutter 用内存图片缓存并在离开时清掉；图片不可拖拽、无长按菜单、无保存或分享入口。
- 原生新参数：`protectedMedia`、`onProtectedMediaRead`（SwiftUI、Compose、Flutter 的 `PluginView` 与 `FlarePluginPage`）；Vue `FlarePluginPage` 也转发 `protectedMedia` 与 `protectedMediaRead`。

## Web 包宿主四端对照

四端同名组件 `FlarePluginBundleHost`，同一份契约：宿主只搬运信封、画宿主请求、转发事件，权限、限速和缓存都在引擎里（`plugin_bundle_open`、`_bridge`、`_host_result`、`_host_event`、`_close`、`_prefetch`，事件 `plugin.bundle_event` 7004）。

| | Vue（Web、Tauri） | SwiftUI | Compose | Flutter |
|---|---|---|---|---|
| 承载 | `<iframe sandbox="allow-scripts allow-forms">`，不透明源 | 每页一个 WKWebView，非持久数据存储 | 每页一个 WebView | 平台视图：Android 复用 `FlarePluginBundleView`，iOS 复用 `FlarePluginBundleHostViewController` |
| 源 | Web 为部署的沙箱域；Tauri 为 `flare-plugin://{插件键}` | `flare-plugin://{插件键}` | `https://{插件键}.plugin.flare.invalid` | 同所在平台 |
| 桥 | `postMessage`，只收本 iframe 的消息 | `WKScriptMessageHandlerWithReply` `flareBridge` + `window.__flareBridgeDeliver` | `addWebMessageListener` `flareBridge`，JSON 文本 | 同所在平台 |
| 运行时下限（不到就不报 `bundleRuntime`） | Chromium 111、Firefox 115、Safari 16 | iOS 16 | Android System WebView 111 且支持 `WEB_MESSAGE_LISTENER` | Android 同原生，iOS 16，macOS 13 |

- **何时打开**：页面先读声明式页面（`plugin_page`）；回答带 `bundle: true`（宿主报了 `bundleRuntime`、目录为这一页选中 Web 包变体、包已下发、桥版本够）时才切到 Web 包宿主，打不开或被撤回时留在已读到的声明式页面。卡片详情与「+」表单直接先试 Web 包。
- **媒体**：`media.read` 由宿主经桥回 `data:` 地址（最大 4 MiB），插件 Web SDK 在包内转成 `blob:` 地址。
- **回落**：打不开（`not_offered`、`unsupported`、`unavailable`、`rejected`）、引擎关闭（`withdrawn`、`suspended`、`disabled`、`replaced`）、同一次打开第三次崩溃，一律回到声明式变体；`evicted` 等页面再显示时重新打开；`signedOut` 直接关闭。
- **宿主请求**用各端 Kit 已有组件：提示条、确认框（危险操作用危险按钮）、标题、外链确认（只收 https，D-13）、剪贴板；`ui.navigate`、`ui.close`、`ui.resize` 交给容器。每个请求只回答一次。
- **弹层尺寸**：卡片详情与「+」表单在半屏弹层里先开 480，`ui.resize` 后限制在 1 到 720 之间（Compose `FLARE_PLUGIN_BUNDLE_SHEET_HEIGHT`、`FLARE_PLUGIN_BUNDLE_SHEET_MAX` 与 `flarePluginBundleSheetHeight`；Flutter `FlarePluginBundleSheet.show`，回落时调宿主的 `onFallback`，下次是否直接走声明式由宿主决定）。
- **手势**由宿主记录（5 秒内的触摸或按键），随请求交给引擎；`host.capability` 和 `clipboard.write` 没有手势时引擎回 `gesture_required`。
- **文案**：Vue `pluginBundle.*`，原生三端 `pluginBundle*` 与 `pluginBridgeError*`，桥错误码中英各一套，四端同义。
- 包怎么写、怎么审核与下发，见 flare-im-plugin-sdk 的 Web 包说明和知识库「插件客户端免重装上线」。

## Web 包宿主 `FlarePluginBundleHost`（L3，设计 8.4 到 8.6）

Vue（Web、Tauri）的宿主组件，原生三端的同名组件由各自的 Kit 提供。

- **沙箱**：`<iframe sandbox="allow-scripts allow-forms">`（常量 `FLARE_PLUGIN_BUNDLE_SANDBOX`），不给 `allow-same-origin`、`allow-popups`、`allow-top-navigation`，文档是不透明源；`referrerpolicy="no-referrer"`，`allow=""`。
- **消息搬运**：只收 `event.source` 是本 iframe 的 `contentWindow` 的消息（`flarePluginBundleMessage`），对象或 JSON 对象文本，超过 64 KiB 丢弃；连同宿主自己记录的最近手势（宿主文档的按下、`navigator.userActivation`、焦点进入 iframe）交给 `bridge.request`。回给页面一律 `postMessage(envelope, "*")`（不透明源只能用 `*`）。
- **宿主画的请求**（引擎答 `{host}` 时）：`ui.toast`（Kit 提示条）、`ui.confirm`（Kit 模态框，`destructive` 用危险按钮）、`ui.setTitle`（页面标题，并发 `title`）、`ui.resize`（只在非页面形态有效）、`ui.close`（发 `close(result)`）、`ui.navigate`（发 `navigate`）、`ui.openExternal`（只收 https，先弹确认再经 `openExternal` 或新窗口 `noopener,noreferrer` 打开）、`clipboard.write`（经 `writeClipboard` 或系统剪贴板）。每个请求只回一次：`bridge.hostResult(id, {result} | {error})`；没有 `hostResult` 的桥（审核台的模拟桥）由 Kit 自己拼响应信封。
- **事件**：`theme`、`locale` 变化与页面可见性经 `bridge.hostEvent` 换成信封发给订阅的页面；`bridge.subscribe` 送来的事件信封原样转发，`close` 结束页面并发 `closed(reason)`，容器据此回落到声明式变体。
- **生命周期**：组件卸载或文档 `pagehide` 时调 `bridge.close()` 结束会话；挂着的确认按取消回答。15 秒内没收到 `host.hello` 显示加载失败与重试，并发 `failed`（容器计数，同一次会话连续三次改用声明式变体）。
- **形态**：`presentation="page"` 画 Kit Screen（标题、返回键）；`detail`、`composerForm` 填满所在的弹层。
- **文案**：`pluginBundle.*`（中英），桥错误码对应 `pluginBundle.error.<lowerCamel>`，用 `flarePluginBridgeErrorKey(code)` 取键。

## Web 包宿主：Compose（L3，设计 8.4 到 8.8）

Android 的宿主分两层，`PluginBundleHost.kt`：普通 Android 视图 `FlarePluginBundleView`（不依赖 Compose，Flutter 的平台视图直接复用），和包在它外面的 Compose 组件 `FlarePluginBundleHost`。

- **运行时**：`FlarePluginBundleRuntime.profile(context)` 是宿主资料的 `bundleRuntime`（`{bridge: 1, engine: "webview", engineMajor}`）。只有 Android System WebView 主版本 ≥111 且支持 `WEB_MESSAGE_LISTENER` 时才返回，低于这个下限返回 null，宿主资料不报 `bundle`（D-17）。依赖 `androidx.webkit:webkit:1.15.0`。
- **源与文件**：每个会话一个 WebView，入口 `https://{pluginKey}.plugin.flare.invalid/{entry}`。`shouldInterceptRequest` 只对本源的 `GET`、并且路径在 `plugin_bundle_open` 返回的 `files` 清单里的请求，从引擎缓存目录读文件（规范化后再查一次是否在缓存目录内）；其余一律 403。每个响应都带引擎给的 CSP、`Access-Control-Allow-Origin: *`、`X-Content-Type-Options: nosniff`、`Referrer-Policy: no-referrer`。规则 `pluginBundleServe`。
- **隔离**：不用 `addJavascriptInterface`；桥是 `WebViewCompat.addWebMessageListener(view, "flareBridge", setOf(origin))`，只收主框架、本源的消息，回信和引擎事件经同一个 `JavaScriptReplyProxy` 以 JSON 文本发回。关闭文件访问、内容访问、`allowFileAccessFromFileURLs`、`allowUniversalAccessFromFileURLs`、DOM 存储、数据库、定位、混合内容、第三方 Cookie；不开新窗口，拒绝权限请求、文件选择、JS 对话框和下载；离开本源的主框架导航全部拦下；控制台输出不上报。
- **存储**：`domStorageEnabled = false` 只关 localStorage 与 sessionStorage，IndexedDB、Cache Storage 与第一方 Cookie 仍在。所以 `FlarePluginBundleStorage`（`PluginBundleStorage.kt`）在 WebView 支持 `MULTI_PROFILE` 时把每个包 WebView 放进当前登录用户自己的配置文件，应用在登录后调 `signedIn(context, scope)`、退出或换号时调 `signedOut(context)`，配置文件随之删除；不支持时包页面开着期间不收 Cookie，删除各源在默认配置文件里写下的数据。两种情况下，一个源的最后一个页面关闭时都删掉它的存储与 Cookie，进程被杀留下的数据在下一个包打开前删掉。回信总是发给最近说话的那个文档的 `JavaScriptReplyProxy`：页面自己 `location.reload()` 后，新文档开口前的信封先排队。
- **手势**：宿主在原生层记录最近一次触摸（5 秒内），随每条桥消息作为 `userGesture` 交给引擎；不信页面自己的声明。
- **宿主请求**：引擎答 `{host}` 时交给 `FlarePluginBundleHostDelegate`。Compose 组件用 Kit 组件画：`ui.toast`（`LocalFlareToast`）、`ui.confirm`（`LocalFlareDialog`，标题 ≤64、正文 ≤512 字符）、`ui.setTitle`（页面标题）、`ui.openExternal`（只收 https，先确认再用系统浏览器，D-13）、`clipboard.write`（系统剪贴板加「已复制」提示）、`ui.navigate`（`onNavigate`）、`ui.resize`（`onHeightChange`，只在弹层里）、`ui.close`（`onClose(result)`）。每个请求只回答一次。
- **引擎事件**：宿主把 `plugin.bundle_event`（7004）的载荷交给 `FlarePluginBundleEvents.dispatch(json)`，对应会话的页面转发信封；`close` 为 `withdrawn`、`suspended`、`disabled`、`replaced` 时回落到声明式变体（`onFallback`），`signedOut` 关闭（`onClose(null)`），`evicted` 等回到前台再打开。
- **生命周期**：跟随所在界面的生命周期。暂停时 `WebView.onPause()` 并发 `visibility.changed`；后台超过 30 秒或收到内存警告就销毁并结束会话，回来时重新打开，页面用 `ui.saveState` 恢复。渲染进程退出（`onRenderProcessGone`）显示错误与「重新加载」，同一次打开第三次崩溃回落到声明式变体。主题、语言变化经 `plugin_bundle_host_event` 发给订阅的页面。
- **打不开时**：`plugin_bundle_open` 失败（`not_offered`、`unsupported`、`unavailable`、`rejected`）也回落到声明式变体，所以宿主可以先试 Web 包再退回声明式页面。
- **文案**：`pluginBundle*` 与 `pluginBridgeError*` 字段（中英，`strings/kit-native.json`，与 SwiftUI 共用）；`flarePluginBridgeErrorText(code, strings)` 接受错误码或 `plugin.bridge.*` 键。
- **测试**：`PluginBundleHostTest`（运行时下限、会话校验、拦截器规则、响应头、导航、外链、关闭与崩溃状态、桥应答、事件分发、打开请求），`PluginBundleStorageTest`（按用户的配置文件名、Cookie 过期、源的页面计数、刷新后的回信通道）。

## Web 包宿主：SwiftUI（L3，设计 8.4 到 8.8）

iOS 的宿主在 `PluginBundleHost.swift`，分三层：不依赖 SwiftUI 的控制器 `FlarePluginBundleHostController`（会话、WKWebView、桥），SwiftUI 视图 `FlarePluginBundleHost`，以及给 UIKit 和 Flutter 平台视图用的 `FlarePluginBundleHostViewController`（自带反馈宿主，提示和确认仍是 Kit 的）。

- **运行时**：`FlarePluginBundleRuntime.current` 是宿主资料的 `bundleRuntime`（`{bridge: 1, engine: "wkwebview", engineMajor}`），iOS 16 起才返回（D-17）；macOS 冒烟构建返回 nil。
- **引擎调用**：`FlarePluginBundleCalls(dispatch:)` 只要求宿主把 `plugin_bundle_open`、`_bridge`、`_host_result`、`_host_event`、`_close`、`_prefetch` 原样转给核心 SDK（`capability.<路由>`，`{payload}`）并原样返回应答；载荷由 Kit 拼，应答由 Kit 读。`FlarePluginBundleHostController.open(request, calls:, dark:)` 先试 Web 包，贡献在本端没有 Web 包（未下发、低于运行时、本次运行已崩溃三次、校验失败、下载失败）时返回 nil，宿主据此画声明式变体。
- **源与文件**：每个会话一个 WKWebView，入口 `flare-plugin://{pluginKey}/{entry}`。`WKURLSchemeHandler` 只对本源的 `GET`/`HEAD`、并且路径在 `files` 清单里的请求，从引擎缓存目录读文件（规范化后再查一次是否在缓存目录内，大小与清单不符也拒绝）；其余一律 403。每个响应都带引擎给的 CSP、`Access-Control-Allow-Origin: *`、`X-Content-Type-Options: nosniff`、`Referrer-Policy: no-referrer`。数据存储是 `WKWebsiteDataStore.nonPersistent()`。
- **隔离**：桥是 `WKScriptMessageHandlerWithReply`，名字 `flareBridge`，挂在页面的 content world：每个 WebView 只装一个包，插件 Web SDK 只能在这个 world 里拿到它；独立 content world 里的处理器页面脚本看不见。只收主框架、`flare-plugin://{pluginKey}` 源的消息。事件经 `window.__flareBridgeDeliver` 送入（宿主把信封作为 JSON 字符串字面量传进去，不拼接 JS）。只允许主框架加载入口本身（首次加载与刷新），其余导航、新窗口、下载、子框架、媒体采集一律拒绝；JS 对话框按系统缺省（不弹）。
- **手势**：WebView 上挂一个只记录触摸、从不识别的手势识别器，5 秒内的触摸作为 `userGesture` 交给引擎。
- **宿主请求**：`ui.toast`、`ui.confirm` 用环境里的 `FlareFeedback`（没有时应答 `unavailable`）；`ui.openExternal` 只收 https，先用 Kit 确认（文案 `pluginBundleExternal*`），确认后用系统浏览器打开（D-13）；`ui.setTitle` 更新 `title`；`ui.resize` 只在 `resizable` 时有效；`ui.navigate` 交给 `FlarePluginBundleHostActions.navigate`（`page` 或 `bundleRoute`，返回 false 应答 `not_found`）；`ui.close` 先应答再调 `close(result)` 并结束会话；`clipboard.write` 写系统剪贴板。
- **引擎事件**：宿主把 `plugin.bundle_event`（7004）的载荷交给 `FlarePluginBundleEvents.receive(_:)`。信封转给对应页面；`close` 为 `evicted` 时页面挂起、再次显示时重新打开，其余原因调 `fallback(.closed(reason))`。
- **生命周期**：视图出现、消失时发 `visibility.changed`；配色变化发 `theme.changed`，`setLocale` 发 `locale.changed`。切后台 30 秒后或收到内存警告（页面不可见时）销毁 WebView 并结束会话，回来时重新打开，页面用 `ui.saveState` 恢复。Web 内容进程退出显示错误与「重新加载」，同一贡献本次运行第三次崩溃调 `fallback(.crashed)`（`FlarePluginBundleCrashLedger`）。控制器被释放而没调 `close()` 时也会结束会话。
- **形态**：传 `onClose` 时自带 `FlareScreen` 标题栏与关闭键，放进 `FullScreenView`（卡片详情、「+」表单）；不传时填满所在页面，标题由宿主自己的导航栏读 `controller.title`。
- **文案**：`pluginBundle*` 与 `pluginBridgeError*` 字段（中英，`strings/kit-native.json`，与 Compose 共用）；`FlareStrings.pluginBridgeMessage(forKey:)` 按 `plugin.bridge.*` 键取文案。
- **测试**：`PluginBundleHostTests`（运行时下限、会话校验、路径与文件规则、响应头、导航、外链、信封与投递脚本、打开请求、崩溃账本、事件分发、宿主请求、文案）。

## Web 包宿主：Flutter（L3，设计 8.4 到 8.8）

Flutter 的宿主是联邦插件 `flare_plugin_bundle_host`，放在 `packages/flutter-im-ui/packages/flare_plugin_bundle_host/` 下，和 Kit 同属一个 pub workspace（`flutter-im-ui/pubspec.yaml` 的 `workspace`）。它不写自己的 WebView，也不用 `webview_flutter`（D-14）：Android、iOS 两个实现包把上面两节的原生宿主以平台视图嵌进来，源、拦截、桥、隔离、生命周期都和原生应用一样。

- `flare_plugin_bundle_host` 提供 Dart 组件、引擎端口、运行时探测、事件分发和预取。`flare_plugin_bundle_host_android` 是 Android 默认实现，嵌入 Compose 的 `FlarePluginBundleView`。`flare_plugin_bundle_host_ios` 提供 Apple 实现，通过 Swift Package Manager 依赖 `FlareIMUI`。支持 iOS 16 或 macOS 13 的应用可直接添加依赖，分别使用 UIKit 和 AppKit 平台视图。
- **引擎调用**：原生宿主的引擎调用经 `flare_plugin_bundle_host` 通道回到 Dart（`engine`，`{route, payload}`，载荷是 JSON 文本），由应用装上的引擎执行：`FlarePluginBundleBindings.install((route, payload) => …)`，应用转给核心 SDK 的 `capability.<路由>`，`{payload}`。只放行六个 `plugin_bundle_*` 路由；拒绝时把 `sdk.plugin_bundle.<原因>` 的原因作为错误码交回原生宿主，原生宿主据此回落。
- `FlarePluginBundleRuntime.profile()` 提供宿主资料中的 `bundleRuntime`。Android 需要 Android 8、System WebView 111 或更高版本，并支持 Web Message Listener。iOS 16 和 macOS 13 需要注册 Apple 实现。Web、Windows、Linux 返回 null。Android 实现在 API 26 以下不加载 Kit，应用清单用 `tools:overrideLibrary="com.flare.im.ui"` 保留更低的最低版本。
- **引擎事件**：应用把事件 7004 的载荷交给 `FlarePluginBundleEvents.dispatch(payload)`，原生宿主按会话转给页面（Android `FlarePluginBundleEvents.dispatch`，iOS `FlarePluginBundleEvents.receive`）。
- **组件**：`FlarePluginBundleHost(request:, title:, onFallback:, onClose:, onBack:, onNavigate:, onOpenExternal:, onHeightChange:, gestureRecognizers:)`。page 呈现时自带 `FlareScreen` 页框（标题先用 `title`，Web 包 `ui.setTitle` 后用它的）；detail、composerForm 不画页框，由所在弹层做框。平台视图默认认领全部手势。没有原生宿主的平台上立即 `onFallback('unsupported')`。
- **谁来画**：Android 上打开中、崩溃（重新加载）两个状态和宿主请求由 Dart 用 Flutter Kit 画：`ui.toast` 用 `FlareToast`，`ui.confirm` 和外链确认用 `FlareDangerConfirm`（标题 ≤64、说明 ≤512、按钮 ≤16），确认后的 https 外链由原生宿主交给系统浏览器（D-13），`clipboard.write` 写系统剪贴板并提示「已复制」，`ui.setTitle`、`ui.navigate`、`ui.resize`、`ui.close` 交给对应回调。iOS 上状态与这些请求由原生宿主用 SwiftUI Kit 画，跳转、关闭、回落和标题交回 Dart；iOS 宿主的配色跟随 Flutter 应用的主题，而不是系统外观。
- **回落与关闭**：未下发、不支持、打不开、崩溃三次、被撤回、暂停、停用、替换时调 `onFallback(reason)`，应用改画声明式变体；`signedOut` 和 `ui.close` 调 `onClose(result)`。平台视图创建前就回落的状态，组件建好通道后用 `attach` 补读，不会丢。
- **生命周期**：Android 按应用前后台给原生宿主 `pause`/`resume`（后台 30 秒销毁、回来重开由原生宿主做）；iOS 控制器自己跟随应用前后台。主题变化发 `setDark`，语言变化发 `setLocale`，其余字段变化会换一个平台视图、重新打开。
- **预取**：`FlarePluginBundlePrefetch` 在 `schedule()` 后空闲 10 秒，设备在 Wi-Fi（Android 不计流量的网络；iOS 为 Wi-Fi 且非低数据模式）时调 `plugin_bundle_prefetch {wifi: true, idle: true}`。
- **文案**：Flutter 的 `FlareStrings` 新增 `pluginBundle*` 与 `pluginBridgeError*` 共 27 个字段（中英文都在 `strings/kit-native.json`），`flarePluginBridgeErrorText(code, strings)` 按错误码或 `plugin.bridge.*` 键取文案。
- **测试**：Dart `flare_plugin_bundle_host_test.dart`（打开请求与身份、创建参数、导航、确认与外链规则、宿主应答、提示类型、错误文案、引擎绑定与路由放行、运行时、事件分发、无原生宿主时回落）；Android `FlarePluginBundleHostPluginTest`（状态、引擎应答、拒绝原因、宿主应答、呈现方式的映射）。平台视图本身要在真机或模拟器上验。

## 自定义内容渲染器

插件卡片通过 Kit 的内容渲染器注册进消息列表，四端同一套语义：

- **表面**：消息画在哪种表面上由 Kit 按内容类型决定（`spec/message-surface-vectors.json`）：一切 custom / 插件内容（含红包、投票、`custom:flare.plugin.message.v1`）默认是 card —— 渲染器自己的外壳就是表面，消息列表不套气泡底、边框和内边距，保留头像、昵称、时间（在卡片下方）、多选和长按菜单。宿主只在注册 Kit 不认识的内容类型时登记表面：Vue 的注册值可以是组件本身或 `{ component, surface: "card" | "bareMedia" }`。旧的 `bare` 选项已删除，四端同一套 `surface` 登记：Flutter 与 Compose 是 `FlareContentScope(surfaces: {...})`（键为 `contentType:subtype` 或内容类型），SwiftUI 是 `flareContentRenderers(_:surfaces:)`。
- **多选**：行处于多选时渲染器收到 `selectionMode: true`（Vue 另经 `useFlareContentSelection()` 注入），其控件必须不响应，点整行切换选中。
- **消息标识**：渲染器拿到 `messageId`（服务端 ID，没有时用 clientMsgId）和 `conversationId`（可空，消息列表会补上自己的会话）。Vue 是渲染组件的 props，Flutter / Compose 是 `FlareContentContext` 的字段，SwiftUI 是渲染闭包的上下文参数。宿主不必再把它们塞进 payloadJson。
- **单色图标**：「+」面板、菜单等用图标名 `red-packet`（四端注册表最后一项）。Vue 为 Kit 自绘 SVG，Flutter 为 Kit 图标字体 `FlareKitIcons`，Compose 为 Kit 自绘的 `ImageVector`，SwiftUI 由 `IconView`、按钮、「+」面板、菜单和消息操作面板画 Kit 自绘图形（SF Symbols 没有红包；直接写 `Image(systemName:)` 的地方退为 `envelope`），都跟随 tint 着色。

## 插件页面 `PluginPage`

插件的 `page` 贡献（钱包、明细等）用 Kit 的通用页面宿主渲染（`flare-im-plugins-commercial/plugins/redpacket/docs/design.md`），五个 app 不再自写钱包页。四端都是 `FlarePluginPage`，按 `spec/components.json` 的 PluginPage 契约实现；渲染事实见 `spec/plugin-view-vectors.json` 的 `rules.page`、`pageRows`、`pagePaging`、`pageFilters` 与 `pageViews`、`pageActions`、`pagePaging`、`pageFilters` 四段。

- **数据来源**：宿主用核心 SDK 读页面（TS `PluginUiSession.page(pluginId, page, {args, filters, page, refresh})`，bindings `capability.plugin_page`），把结果原样作为 `view` 传入。它是详情同形的视图加 `data`（页面解析所依据的数据）。宿主同时传 `page: {pluginId, page}`。回答带 `bundle: true` 时这一页在本端有可用的 Web 包，宿主改用 Web 包宿主（见上文），打不开时仍画这份视图；宿主把页面当 `previous` 传回时可以保留这个标记。
- **页头**：标题取 `view.title`，没有时取宿主的 `title`。不可用的页面标题为空，所以保留宿主标题。返回键与平台返回一致。
- **状态**：
  - 首次加载转圈。
  - 首次失败：宿主文案加重试键（`retry`）。
  - 刷新失败：视图上方显示危险色横幅。
  - 不可用（`view.available` 为假）：Kit 空态显示原因文案（disabled「插件已停用」等七种，没有原因时「暂无数据」）。只有 catalog_unreachable 带重试键；不画刷新、筛选、加载更多和动作。
- **动作**：页面里执行的每个动作都发出 `action(id, {page, data?, row?, selection?, formValues?})`，在确认与表单之后。这里的动作包括视图动作、作为按钮排列的菜单动作、choices 提交和行动作。这个载荷就是 `invokePageAction` 的请求，宿主原样转交即可。`data` 取 `view.data`，视图没有时省略；`row` 是行动作所在行的 `{key, input}`。结果由宿主处理：page 目标用结果的 payload 作为参数打开下一页，表单错误经 `formErrors` 回到表单。`busyActionId`、`actionError`、`formErrors`、`members`、`settleToken` 与详情面板相同。
- **行（rows）**：页面上画成列表，四端一致，不画表格，也不画列标题。
  - 每行一项：第一行是徽标加第一格；第二行是其余单元格，按列顺序排列，time 列按设备时区格式化，空格跳过，以「 · 」连接，一格不剩时省略。
  - 行动作是行尾的紧凑按钮，style、confirm、form 照常生效。动作执行中只有发起的那一行转圈，同一动作 id 的其余行禁用但不转。
  - 同一个 key 只画第一次出现的行，因为列表的 key 必须唯一。
  - 没有行时显示 `emptyText`，没有时显示「暂无数据」。
  - 页面上的 rows 随页面分页，没有自己的「加载更多」。
- **分页**：`view.nextCursor` 非空时视图下方有整宽的「加载更多」，同一游标只请求一次。刷新、首次加载或分页期间禁用重复分页。刷新结束、读取错误或宿主递增 `pagingToken` 会释放已请求游标，失败后可再次请求原游标；token 处理同一帧内完成、错误文案相同的连续读取，不承担资金动作结算。宿主以独立的查询代次与分页票据忽略旧请求的成功、错误和 finally；新查询开始时清理旧分页忙碌状态。请求下一页时把当前视图作为 `previous` 传给 SDK，然后把合并好的视图传回：新页的 rows 与 entries 接在后面，已显示的行 key 丢弃，`data` 保持第一页的。Kit 不合并。
- **筛选**：页面带 rows 块时，rows 块 `filters` 列出的输入（不列时为全部输入）里，kind 为 select 的每个画成一行 Kit FilterTabs：「全部」在前，其后是选项，读屏名取输入的 label；其他类型的输入不做页面筛选。
  - 选中项由宿主的 `filters` 决定。值不是选项之一时视为「全部」。
  - 每个维度显示输入 label。选中另一项时发出 `filter(values)`：值是宿主的 filters 改动这一项之后的结果，选「全部」时去掉这一项。宿主据此重读第一页，期间设 `refreshing`；仅读取成功后提交新的选中项，失败保留原筛选与记录。
  - 点已选中的项不发出。刷新或加载更多期间筛选禁用（FilterTabs 的 `enabled`）。
  - FilterTabs 的胶囊保持画出来的高度（约 30），命中区在周围补到 `layout.touchTarget`。
- **刷新**：触屏下拉刷新，指针设备页头有刷新键。
- **读取失败重试**：已有记录时保留记录，在横幅提供刷新重试；分页错误通过页面 `error` 显示。读取重试不清除资金动作的 `actionError`／`formErrors`，不递增 `settleToken`，不释放未知资金结果的锁。
- **取数由宿主负责**：`refresh`、`retry`、`loadMore`、`filter` 都是请求，Kit 不调用接口；视图没声明的东西不画，不放占位按钮。页面视图没有详情，所以 PluginPage 没有 `openDetail`。

### 钱包与资金流程的 account 布局

Flutter 的 `FlarePluginPage` 与 `FlareAccountView` 通过 `onRevealBalance` 请求一次余额展示。页面和行数据只含掩码。宿主调用已授权的密封支付密码操作，检查回执身份和钱包范围后返回临时视图。验证失败、取消、离线或没有回调时保持遮挡。切换用户或页面、退到后台时清除明文并丢弃迟到回执。可及标签和行详情遵循相同规则。

钱包沿用插件页面宿主，由宿主显式传 `appearance="account"`（第 2 版词汇起视图的 `presentation.renderer = "account"` 不再自动选择这一布局，合同改用 hero、stats、section、rows 块）。四端 Kit 根据解析后的 `presentation.props.layout` 组合共享组件，不在示例 App 写钱包样式或资金动作分支：

- `wallet`：顶部按实际钱包／资金账户行展示卡片，不再把 overview 和「我的钱包」重复画成两份余额。卡片使用服务端原始金额及首列标签、原名称和其他列的标签／值；声明 `rowEntryAction` 时整卡经过原守卫直接派发原行绑定，并显示动作标签作为入口提示，否则打开原本地详情。标题区仅一组充值／提现／收款方式入口及可见性按钮。全部 overview 字段（包括默认钱包可用余额）放进账户信息，位于钱包服务上方；不把账面余额改称可用余额或自行求和。手机单列，桌面多卡自适应分列；没有行时保留原概览和空态。 钱包首页不显示 description；流程与账单页的说明保持原样，真实 warning／danger 提示仍按原规则可见。
- `flow`：步骤与说明、资金明细卡、主操作及辅助服务。所有字段按明细展示，不把手续费或状态误画成大余额；没有交易列表时不制造空账单。渠道、收款账户等 rows 仍由通用列表渲染，启用 `PluginView.labelRows`，首格显示原列标签及标题值，其余非空值与列标签成对展示。
- `ledger`：保留余额（如果合同提供）、明细分组、筛选、分页和空态。非空 `contextLabel` 用于展示服务端提供的钱包范围，位于简介附近；不拿它计算余额或在客户端过滤记录。记录位于辅助服务操作之前。

记录合同可声明 `rowBadgePlacement="separate"`：首列保留完整原金额，第二列作业务标题，第三列作说明，原 `row.badge` 独立展示状态或收支方向，`rowBadgeLabel` 供本地详情标注。未声明时保持既有映射。`rowEntryAction` 是显式的原行动作 ID；只在当前行与块中都声明、页面可用且可写、有监听器、无表单／确认且非忙碌时直接派发原绑定。其他情况仍打开原本地详情并经过表单／确认执行器，Kit 不猜测插件、页面或跳转目标。

`summaryTitle`、`sectionTitle`、`description`、`stepLabel`、`servicesTitle`、`shortcutsTitle`、`informationTitle`、`emptyTitle`、`emptyDescription` 来自合同的本地化 labels。钱包操作槽为 `presentation.actions.primary/secondary/tertiary`，可选快捷组为 `shortcutPrimary/shortcutSecondary/shortcutTertiary`，流程主操作槽为 `submit`。快捷组紧随钱包卡片，账户信息仍位于服务区之前；快捷组使用原 `compact` 执行器并自然换行，只使用当前可见动作；条件流程中其余可见 `style=primary` 动作也进入主操作区。分组按主操作、快捷、服务的顺序去重，其余动作按原顺序进入服务区，同一动作仅显示一次。不根据翻译文本或插件 ID 猜测动作。

桌面使用现有 `directoryContentMaxWidth`（880），手机服从可用宽度并换行。配色、圆角、间距、字体和触控命中区复用现有 token。`PluginView.actionLayout` 的 inline／compact／list 仅决定动作外观，确认、表单、原始 row/input/page/data、不确定结果锁定及错误结算仍走同一执行器。多个视觉分区只显示一次错误，但每个执行器继续接收完整错误与结算信号（`showError=false` 只隐藏外层错误，打开的表单仍显示自己的错误）。

共享页面尺寸按**可用容器**计算，Web／Tauri、Flutter、SwiftUI、Compose 使用同一组规则；不按钱包 ID 或全局屏幕宽度分支。`Screen.contentMaxWidth` 可选，默认不限宽；`PluginPage.contentMaxWidth` 默认880，显式 null 可取消限宽，所有 appearance 和加载／错误／不可用／已加载状态均沿用同一内容栏。宽度包含页面左右各16的边距，页头、筛选、正文及分页一起居中，背景仍铺满区域。Tauri 的通用插件抽屉通过已有 width 参数采用同一目录宽度，其他设置抽屉不变。

页面正文上边距12、下边距20并叠加平台安全区。钱包网格在内部可用宽度小于572时单列，达到572时最多两列、列间距12；单卡占满整行。流程明细内部左右各16，资料表单最大420：320宽页面的表单为256，390宽为326，768及以上达到420。通用页头横向12／纵向8，内部最小高度48，返回键命中区48、间距8，标题24加粗。

钱包标题与操作组在同一行及换行后都保留至少12的间距。钱包卡片顶部对齐、各自保持自然高度；同排最大高度只决定下一排的位置，不拉伸较短卡片。

账户分区标题15半粗，账单分区18半粗；钱包名称20半粗、金额24加粗。元数据标签12、值14中粗，标签与值间距4、列间距12、行间距8，最多两列。钱包卡片内边距16、内部间距8。流程步骤／概要／说明之间8，至结果或明细12；步骤12半粗品牌色、概要15半粗、说明12次要色。账单范围13中粗主文字，说明12次要色，两者之间8，并在正文前保留间距；有概览时不重复说明。原44字号的无 layout 概览及付款组件保持原样。

钱包／账单的非空 warning、danger **note 与 status** 块均在信息折叠区外常显一次，其他 info／neutral 仍为普通说明；不把 status 推断为业务成功。流程保留原块顺序和已有结果／不可提交提示优先级。信息开关触控区至少48，分区与日期标题有 heading 语义。所有原始金额、长标签、opaque 行输入和回调保持原样，不做客户端计算或资金操作。

`spec/account-layout-vectors.json` 是独立的纯展示克隆样例，三种 layout 各含中英文，覆盖320／390／603／604／768／880／1360及警告、长金额、原始动作载荷。它不是新的 Rust 解析或数据库输出；旧的44／32等历史向量原文件保持不变。

回归数据见 `spec/wallet-flow-vectors.json`：44 个中英文视图，由钱包合同的 `contract/tests/flow_vectors.rs` 从固定数据解析生成（不手改）。钱包合同（0.6.0 起）不再声明 `account` renderer，页面层级全部是普通块——钱包页以 `section` 包住 `hero`（可用余额）与 `stats`，流程步骤页以 `section` 给出步骤标题与说明，其余页面的名字只在页面标题里，页首直接是说明 `note`、列表或金额，空列表的标题落在 `rows.emptyText`、说明是列表为空时才显示的 `note`，钱包页另有折叠的收款钱包编号 `qr`。checkout 由资金提供方的旅程打开，按声明式文档渲染。`spec/wallet-flow-account-vectors.json` 是同 44 个样例在旧 account renderer 下的形态，只供 `FlareAccountView` 的测试与信息完整性比对（`wallet-flow-vectors.test.ts` 逐例核对旧样例里的每段文字、每个字段与每个动作槽在新样例中都还在）。布局核验不提交真实资金操作。

flow 只有一个可见主动作时，可通过 `PluginView.inlineFormActionId` 将资料表单直接放进页面。仅该动作的 `form` 字段顺序生效，输入必须全部可解析、没有密码、无需 confirm、页面可用且非只读；否则保留原按钮与确认／面板链路。组件挂载不执行动作，提交仍走原校验与派发；同步锁定防止重复提交，失败结算保留输入与字段错误，成功结算只重置该表单。`PluginForm.embedded` 去掉面板边距及取消键，保留整宽的原动作提交文案；返回由页面负责。密码和行级凭证操作继续走各自的声明式动作。

可选的 `PluginView.inlineFormTitle`／`inlineFormDescription` 在原字段与记录之后、实际内嵌表单之前显示标题与说明；Account flow 从 `presentation.props.formTitle`／`formDescription` 映射。声明有效文案时桌面表单使用现有 `primaryPaneMaxWidth`（420），手机服从可用宽度；两者为空时保留原布局。标题不改变表单准入、字段顺序、草稿或执行器。无宿主 action 回调时不渲染内嵌表单，保留原按钮执行器行为。

flow 的 `resultTitle`／`resultDescription` 以已有 StatusBanner 展示合同声明的真实状态说明，`resultTone` 仅接受 success、warning、danger、info、neutral，其他值回落 neutral。Kit 不从金额、页面名或首字段推断到账成功。声明非空 `formTitle`、当前没有可见主操作且没有有效结果文案时，可用 `formUnavailableDescription` 显示中性提示；已知政策关闭、无渠道等具体原因由合同用已有 status 块的本地化 label 与 tone 声明。当前 flow 已有非空 warning／danger status 时省略通用提示；info、neutral、success status 和普通 note 不作为阻断原因，也不转成成功结果。这个提示不影响历史记录、原订单查询或恢复能力。

status 块的说明在窄屏保留全文并自然换行，不以单行省略号截掉原因或后续路径；表格行内的短状态标签继续使用原有紧凑布局。

`spec/wallet-card-vectors.json` 是单独标明的合成展示测试：两个币种钱包与重复行，overview 可用余额刻意不同于行余额，用于检查分列、去重、遮蔽与原 row input，不代表真实账户或汇总金额。

`spec/wallet-record-vectors.json` 增加 22 个中英文记录视图：收支、内部变动、充值／提现各状态及对应详情。输入为显式合成投影，通过实际 Rust 页面声明与解析器得到视图；它验证组件合同，不冒充数据库结果。记录查询、净额与隔离另由服务端数据库测试验证。冻结／释放等同钱包同资产的内部搬转净额为零，不能按单笔正负分录伪装收入／支出；不同钱包或币种不合并金额。

## 业务与生命周期

通用 `PluginView` 只渲染 SDK 返回的当前视图；不可用时不显示字段或动作。动作只回传不透明 ID，禁止在 Kit 中解释目标、请求上游或执行动态脚本。

红包面板通过 SDK journal 固定原命令。未知结果锁定输入，重试核对原命令；卡片投递失败只重发原红包。组件卸载后不继续把迟到结果投递到旧会话，SDK 仍保留结果供恢复核对。停用时包括投递重试在内的所有业务按钮均禁用；服务端权限检查仍独立执行。

## 验证入口

工作区根目录：

```sh
python3 scripts/verify-plugin-platform.py --group client --group apps --group native --group ui-kit
python3 scripts/verify-plugin-apple-ui.py
```

`ui-kit` 包含语言生成一致性、硬编码文案棘轮、Apple 实际组件消费者、Flutter 插件/消息合同和 Android Kit 编译/JVM/交互测试源码编译。部分分组的报告在重试时保持原分组，不自动扩展为所有后端构建。

Apple 消费者使用 Kit 原测试文件的符号链接，创建并清理自己的临时项目，只编译依赖库和插件测试，不把依赖包的全部测试拉入。iOS 模拟器用 Xcode 对同一组件测试执行补验。Android 交互源码编译不代表设备执行；需要设备后运行 `connectedDebugAndroidTest`，可以按类筛选 `PluginComponentsInteractionTest`。

浏览器隔离入口：Web 示例目录执行 `node scripts/preview-plugin-kit.mjs`，只监听 `127.0.0.1:5198`，`/mobile` 使用 390px iframe。它组合真实 SDK/Kit 与显式内存沙箱，没有业务 API、真实钱包或支付。最终边界及证据见工作区的插件 UI 验证报告。

## 控制台插件工作区的紧凑查询

`FlarePluginForm`可显式传入`presentation="filters"`，以同行、自动换行的小尺寸输入和操作呈现原有类型字段；可选枚举使用共享选择器的“全部”项。`cancelLabel`可将原cancel事件标记为“重置”。字段校验、类型、busy锁及submit/cancel事件保持一致，默认表单外观不受影响。

插件rows的table布局保留首列阅读空间，其余长值采用共享DataTable省略与完整title；管理table显式采用共享DataTable的`responsive="scroll"`与固定表头／操作列；窄内容区也保留横向列结构，仅在表格内部滚动，避免一条业务记录展开成大块详情。默认DataTable仍为`responsive="stack"`，其他列表和插件list布局不受影响。详情、游标与操作不变。

控制台的管理 rows 统一使用 `FlarePluginAdminList` → `FlareAdminList`，由同一个容器承载查询字段、查询/重置、业务操作、刷新/列设置、表格及底部分页；客户端的 cards 声明不再使后台退回另一个容器。精确总数使用宿主提供的分页快照；只有游标的查询在同一页脚显示“已加载 N 条”和“加载更多”，不推算总数或最后一页。原生查询字段使用内容固有的标签宽度，窄容器仍继承顶部标签，避免中文标签被控件挤压。管理查询中的枚举筛选使用 Naive UI 的浮层选择器，菜单挂载到查询裁剪区之外，避免被折叠区域遮挡。分页页脚保留大号间距 token 的底部内边距。宿主可通过 `PluginAdminPage` 的 `tools` 插槽把页面辅助操作放入同一操作区，插槽接收当前 `disabled` 状态；业务页不添加插件配置跳转。

## 控制台详情与配置布局

`FlareAdminSection`从admin入口导出，用于详情和编辑器的无卡片分组。`title`为可访问标题，`description`为普通说明；显式`collapsible`使用原生details/summary，`v-model:open`可控，折叠保留同一份字段DOM与草稿，不触发请求或写入。

`FlareSchemaForm :columns="2"`只在自身容器至少600px时使用两列，窄容器单列；默认一列。分组、顺序、精确金额字符串、空值、未知JSON键、secret输入和disabled语义仍由原schema契约决定，布局不改变数据。

动态目录选择使用 `selections: Record<string, SchemaSelection>`，键为包含数组下标的绝对 JSON Pointer，例如 `/fundingAssets/0/assetId`。每项提供 `options`、`loading`、`error`、`invalid`、`disabled`、`hasMore` 和可选的 `emptyOptionLabel`。`selectionLabels` 由宿主提供本地化文本。表单复用 `FlareAdminEntitySelect`，不会退回任意文本输入；搜索、分页和重试分别发出 `selection-search(path, text)`、`selection-more(path)`、`selection-retry(path)`。宿主负责权限、目录请求、关联校验和旧请求隔离，组件不访问服务或理解钱包规则。

用户目录选项统一以头像、名称和可选账号横向单行显示；选中后保留头像和名称。长文本省略并通过完整标题提示查看，不换行撑高选项。标签由内部模板组件持有作用域样式，确保在下拉浮层和已选成员列表中同样生效。

选择器只接受可用选项，失效的已保存值以禁用项显示；必填字段不提供清空入口；可选字段的空选项移除覆盖值，不保存空字符串 ID。有 `emptyOptionLabel` 时使用选择器内的默认项，不再重复展示字段重置链接。复杂对象和对象数组占满网格行，嵌套表单继承列数、字段顺序与 `groupLabels`，包括对象数组中的分组标题；容器不足 600px 时保持单列。红包配置页通过这些能力展示资金与钱包名称，并由宿主在引用失效或目录不可用时禁止保存。


Console插件编辑复用Naive模态框，详情复用Drawer；底部保留固定操作。低频命令使用admin入口导出的现有`FlareActionMenu`，选择时宿主重新映射当前权限、状态和锁；确认、原因、revision/idempotency和未知写入保护继续归原workspace。JSON高级区与可视字段始终编辑同一草稿，JSON失效时展开修复并禁用保存，不通过折叠隐藏错误。

管理表格的`stickyActions`仅在表格布局时固定操作列；滚动区域具有可访问名称，可用键盘聚焦并横向浏览。改变响应式模式不重建数据行、不触发业务请求、不改写排序或选择状态。

## 管理端插件操作的目录选择与记录编辑

`FlarePluginForm` 的 `selections` 以输入 id 为键复用 `SchemaSelection`，支持单个文本引用与 `options` 数组引用。组件使用 `FlareAdminEntitySelect`；`remote=false` 用于完整且有界的本地目录。`selectionLabels` 由宿主本地化，搜索、重试和续页分别发出 `selection-search`、`selection-retry`、`selection-more`。目录加载、错误、停用或缺失引用会阻止提交，目录响应更新不清除用户已编辑的其他字段，精确金额始终保留字符串。新建的目录数组不使用文本列表的空白占位项。

`FlarePluginView` 通过 `formInitialValues(actionId, row)` 在用户打开某个操作时捕获初值，使用原有类型表单提交，不读取业务服务或解析声明路径。`formSelections`、`selectionLabels` 和选择器事件沿用上述契约。`formChangeActions` 可指定必须有实际修改才允许提交的操作 id；底层 `FlarePluginForm.requireChange` 对比清理后的类型值，默认关闭。

这些是 Vue 宿主的管理端组合能力，不改变插件 wire 的表单类型或其他平台合同。Console 的钱包适配层负责有界目录分页、名称映射、权限撤回和应用切换隔离；钱包服务负责生成草稿编号、记录目标基准版本、双人发布和并发决定，组件不拥有这些业务规则。


### Administrative rows presenters

`FlarePluginView` provides an optional `rows` scoped slot (`block`, `busy`, `run`). Hosts can compose the shared admin card grid and policy cards while retaining the view's confirmation, form validation, row binding and settle pipeline. `run(action, row, input, proposedValues?)` treats proposed values as an initial edit, not a command. The original host values remain the change-detection baseline; returning to that baseline disables an unchanged save. Without the slot, existing table/list rendering is unchanged.

## 管理页声明能力

下面四项来自 Manifest，由 `FlarePluginView`、`FlarePluginForm`、`FlareSchemaForm` 渲染，控制台不写插件分支。只有 Vue Kit 实现；SwiftUI、Compose、Flutter 不渲染管理块。

**字段格式。** 字段的 `format` 和列的 `valueFormat` 取 `money`、`enum`、`person`、`reference`、`time`。解析结果的 `value` 始终是纯文本，`format` 只补充更好的呈现：

| 格式 | 声明 | Kit 呈现 |
|---|---|---|
| `money` | `assetPath`，`scale` 或 `scalePath` | 数据里有精度时直接显示；否则用宿主的 `assetScale(assetId)` 换算，查不到显示最小单位 |
| `enum` | `labels` | 显示映射后的文案，未映射的值原样显示 |
| `person` | 无 | 通过 `resolveUser` 显示人员，查不到显示 ID 尾号 |
| `reference` | `labelPath` | 显示同一记录里的名称，没有名称时显示「暂不可用」，不显示内部 ID |
| `time` | 无 | 按查看者时区显示 |

消息卡片和其他平台不认识的格式都退回纯文本。

**引用选择。** 表单输入的 `reference`，以及配置 `uiHints` 里字段的 `reference`，声明 `{plugin?, operation, valuePath, labelPath, search?, params?, parents?}`。`parents` 把操作入参映射到同级控件，用于级联选择。Kit 只负责状态：

- 控件在宿主给出 `selections` 之前保持禁用，父级没有值时也禁用，不会退回自由文本。
- 目录声明、父级值或当前选值变化时发 `reference-load`（`FlarePluginView` 上是 `referenceLoad`），带 `{id, reference, parents, selected}`。`id` 是输入 id，配置字段是绝对指针。仅选值变化时，宿主同步 `selected` 并保留同一目录的已有选项，无需重新读取；后续搜索、分页和重试携带当前选值。
- 搜索、续页、重试沿用 `selection-search`、`selection-more`、`selection-retry`。
- 查看者没有权限时，宿主不给选项，控件保持禁用。可选控件留空不阻止提交，必填控件阻止提交。

**配置文案。** 配置 `uiHints` 的 `label`、`description`、`options` 是按语言写的文案，`FlareSchemaForm` 按 `locale`（缺省用 Kit 的语言）读取，宿主传的 `presentation` 优先，没有对应语言时退回 Schema 的 `title`、`description`。`groupLabels` 可以直接传 Manifest 的 `admin.settings.groupLabels`。

**固定选项的多选。** `options` 输入声明 `choices` 时从中多选，不能手填，也不用宿主加载。

宿主用 `GET /admin/v1/apps/{app}/plugin-admin/references/{plugin}` 查询每个引用的读取路径和是否可读，用 `POST /admin/v1/apps/{app}/plugins/{owner}/admin/{permission}/references` 读取。读取用查看者自己在所属插件上的权限，不用声明方插件的权限代读。

**配置表单。** `FlareSchemaForm` 读 `configurationSchema` 的 `title`、`description` 和 `oneOf` 的 `title`，`uiHints` 给 `group`、`order`。`uiHints` 的 `fields` 描述对象或对象数组里的字段。分组标题来自 `admin.settings.groupLabels`，宿主传入 `groupLabels`。

**卡片呈现。** 列表块 `presentation: "cards"` 在表格布局下每行一张 `FlareAdminPolicyCard`：第一列是标题，第二列是说明，其余列是详情，行操作放在卡片控件位。插件页面的列表布局忽略这个值。

**受保护材料。** 块类型 `protected-media`，只能出现在管理页。Kit 只列出条目，查看时先收集原因，再发 `protectedMediaRead`，带 `{action, item, reason, urlPath, formValues}`。宿主通过页面动作接口执行，原因放 `x-audit-reason`，用 `flarePluginProtectedMediaUrl(result, urlPath)` 取地址，取到内容后写入 `protectedMedia[item.id]`（`{url, loading, error}`）。Kit 只显示 `blob:`、`https:` 和 `data:image/` 地址。发布时校验读取操作必须要求原因并声明审计目标；查看者没有该操作权限时，平台不下发这个块。

**外部操作反馈。** 使用全局 Message 的宿主应给 `FlarePluginView` 和 `FlarePluginDetailSheet` 传 `error-presentation="external"`、`note-presentation="plain"`。前者仅移除错误横条，仍须传真实 `error`、`formErrors`、`settleToken`，以保留失败表单及已输入内容；后者把插件静态说明改为无背景正文，不反复弹出消息。默认值保持现有内嵌错误和有色说明，组件本身不依赖宿主的 Message Provider。成功/失败消息的去重、作用域和寿命由宿主持有，关闭消息不得释放未知提交锁或重新生成幂等意图。这是 Vue 管理页呈现能力，不改变插件业务合同或原生消息卡片。

## Vue Web 包页面

`FlarePluginScreen` 按页面容器宽度用 FR-110 计算 `singlePane`、`dualPane`、`triplePane`。它组合 `FlareScreen` 和带返回键的 `FlareScreenHeader`。单栏动作区固定在底部并计入安全区。宽面板将动作放在正文后。`flush` 的独立滚动主从布局可保留固定动作区，`phoneFooter` 将动作区限制在单栏。页面可把 `textScale` 传给 FR-110，以便放大字号时预留阅读空间。

`FlarePageState` 用骨架和状态条表示读取过程及失败，向宿主页面发出重试、返回动作。`FlareSelect` 的 `overlay` 在手机用底部弹层、宽面板用居中弹窗，适用于限制运行时样式的 iframe。长标签用对应组件的 `wrap` 属性。金额使用 `FlareAmount`，保持数字在同一行。
