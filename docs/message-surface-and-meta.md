# 消息表面与元信息

时间线里一行消息画在哪种表面上、时间与状态放在哪、回执怎么显示，由 Kit 按内容类型统一决定，四端（Vue、Flutter、SwiftUI、Compose）读同一份 spec 向量实现，示例 app 不再各自登记或映射。五个参考应用看到的是同一种画法。

规则编号 C1–C6 被四端源码注释引用，改规则时同步改向量和本文。

## C1 消息表面 `MessageSurface`

| 表面 | 内容 | 外观 |
| --- | --- | --- |
| `bubble` | 文本、富文本、语音、相册、带说明的视频、带引用的气泡内容 | 收到的是浅灰画布（`message.canvas`）上的白色气泡、不加阴影，自己的是品牌紫；每条都在靠头像一侧的上角画 4 的尾角，其余圆角 14 |
| `bareMedia` | 图片、不带说明的视频、贴纸、emoji、单独一个表情的文本 | 无底，媒体本身就是表面 |
| `card` | 文件、插件卡片（含红包、投票等全部插件）、位置、名片、链接卡、任务、日程、公告、小程序、合并转发、话题 | 卡片组件自己的外壳就是表面；`MessageBubble` 对 card 不画底、边框、内边距 |
| `centered` | 系统消息、通知、撤回提示、删除提示 | 居中提示行 |

为什么卡片不套气泡：己方气泡是饱和紫，插件卡片的按钮、进度条、危险操作、状态徽标都按中性面配色，放到紫色面上每种块都要再做一套配色。插件卡片是会话全员共享状态的文档，不是「我说的话」，用发送者颜色区分它意义很小。所以卡片是独立表面，和飞书、企业微信、iMessage 一样单层。

- 气泡色区分己方与对方。消息列表按行的起始侧或末尾侧排列，不加品牌色描边。
- 引用加卡片：引用条画在卡片外壳内部顶部（卡片组件的 `quote` 插槽），不退回气泡。
- 卡片宽度统一由 `richCardWidth` 决定，不受气泡内边距挤压。
- 宿主登记用 `surface: "card" | "bareMedia"`，默认值由 Kit 按上表给出；宿主只在增加新内容类型时登记。

## C2 元信息位置 `MessageMetaPlacement`

| 表面 | 位置 |
| --- | --- |
| `bubble` 文本 | `inline`：跟在最后一行行尾；放不下时降为气泡内右下单独一行 |
| `bubble` 语音 | `below`：语音气泡保持紧凑，时间放在气泡下方 |
| `bubble` 其他 | `bubbleFooter`：气泡内右下 |
| `bareMedia`、`card` | `below`：表面下方 `spacing.xs`，靠尾侧，默认色板（`message.metaForeground`，已读用品牌色） |
| `centered` | `none` |

不叠时间胶囊，也不把时间画进卡片内部：那样 Kit 布局会和插件声明的块耦合，每种卡片外壳都要开元信息插槽。代价是卡片下方多出约 18px。

## C3 回执投影 `MessageReceiptView`

由 Core 引擎给出，app 不映射：

```
status: pending | sending | sent | read | failed
readSummary?: { readCount, unreadCount, total }   // 仅群聊、己方消息
```

- 发送状态只画在己方消息上：待发三点，发送中静态时钟（不转），已发单勾，对方已读双勾（`status.read`）。没有 `delivered` 视觉态：没有真实投递数据，而且与已读同形只靠颜色区分，违反 WCAG 1.4.1。单勾、双勾在悬停、聚焦和读屏时给出全名「已发送」「对方已读」。
- 发送失败：气泡或媒体外侧一个红色圆形叹号，不在元信息里，也没有「重试」文字。点按原位重发同一条（读屏名 `messageSendFailedRetry`），热区不小于 `layout.touchTarget`。离线时叹号保留、重试禁用，悬停或点按说明原因。文本气泡保留失败面色。
- 群聊己方消息（已发或已读，且摘要有效）：时间后画 17（`sizes.component.readReceiptRingSize`）的阅读环。无人已读是空环，部分已读是从 12 点顺时针增长的扇形（比例 `readCount / total`），全部已读是带勾的实心圆。气泡内用白色，表面上用品牌强调色。悬停或聚焦显示「n 人已读，m 人未读」（全读时「全部已读」）。
- 宿主监听 `readReceiptOpen(messageId)` 时阅读环是按钮，点按、Enter 或空格打开两页名单，有未读成员时默认停在未读页，Esc 把焦点还给环；不监听时只是图形。名单由宿主用 SDK 查询填充 `ReadReceiptSheet`。
- 摘要缺失、自相矛盾或总数为 0 时退回发送状态，群消息此时只画单勾、没有名单入口，不做假数字。引擎只给成员数在阈值以内的群算摘要，阈值与数据来源见知识库 `flare-im-engineering` 的 `flows/message-flow.md`「已读与未读」。

## C4 分组与日期

- Vue 和 Flutter 消息列表接收 `alignment`。默认 `split`，自己的消息在行末，对方在行首。设为 `leading` 时，包括卡片在内的消息都在行首。
- 两种对齐都不分组。每条消息单独一行并显示自己的头像。群聊里每条行首侧消息都显示发送者名字，包括 `leading` 模式下自己发的消息。单聊不显示发送者名字。
- Flutter 和 Vue 在每个群主或管理员的名字旁显示对应的身份标签，包括全部靠左时自己发的消息。读屏读出同一条消息的身份标签。
- 位置、尾角和行的交互随逻辑侧变化，RTL 下镜像。气泡颜色、发送状态、回执和权限按发送者判断。读屏用「我」读出自己的消息。
- 只在跨本地自然日时插日期（今天 / 昨天 / 日期），画成居中的次要色说明文字，不加底色，也不加日内时间分隔。未读分隔线写「以下是新消息」，两侧短线，不带条数。
- 气泡时间只显示时钟，语言跟 Kit 与 app 的 locale，不跟设备，不带日期前缀。
- 气泡最大宽按窗格宽算，不按屏宽。
- 四端实现 `messageRowPresentation` 纯函数，读 `spec/message-grouping-vectors.json`。

## C5 交互与状态

- Vue 和 Flutter 的消息列表通过 `intent`／`onIntent` 上报消息动作，载荷包含行标识和动作参数。宿主用 `availableIntents` 表达可处理的动作，逐条消息的能力与状态进一步限制可用性。翻页、到达底部、文件拖入和画廊可见各有独立通知。
- 桌面形态（Flutter 桌面与 Web、SwiftUI 的 macOS 与 iPad 指针）有右键菜单（同一份菜单模型）和悬停工具条（表情、回复、更多）。
- 多选态：内容渲染上下文带 `selectionMode`，选择态下卡片与内容控件不响应，点整行切换选中；Flutter 系统返回先退出多选。
- 批量操作：逐条转发、合并转发、删除。
- 点头像由宿主打开资料页。Vue 和 Flutter 从消息意图读取发送者，SwiftUI 和 Compose 使用 `avatarTap`。
- 状态：deleted 渲染为居中「消息已删除」；媒体失败统一为「失败占位 + 点击重试」；媒体地址缺失显示加载中或失败，不显示「不支持的消息类型」。
- 插件卡刷新由事件驱动（共享状态与本人层版本变化时重新呈现），不用逐卡片定时器。

## C6 无障碍

一条消息的读屏单元 = 发送者 + 内容摘要（复用 `messagePreview`）+ 时间 + 己方消息的状态名（画了阅读环时用环的说明）；自定义动作：回复、打开菜单、重试（失败时）、查看群消息回执（阅读环是按钮时）。日期胶囊、系统提示、昵称的字号随动态字体缩放。

## 向量与门禁

| 文件 | 内容 |
| --- | --- |
| `spec/message-surface-vectors.json` | 内容类型、子类型、引用、说明、撤回 / 删除、宿主登记的表面 → 表面（C1） |
| `spec/message-meta-placement-vectors.json` | 表面与内容 → 元信息位置、失败叹号（C2、C3） |
| `spec/message-receipt-vectors.json` | `statuses`、`marks`、`labels`、`markRules`：状态图形、阅读环与行的读屏名称（C3、C6） |
| `spec/message-grouping-vectors.json` | 头像、昵称、尾角、日期、未读分隔（C4）。`alignmentCases` 验证 Vue 和 Flutter 的两种对齐、连续消息、卡片与 RTL |
| `spec/components.json` | `MessageBubble` 的 `surface`、`readReceiptOpen` 事件；卡片组件的 `quote` 插槽；内容上下文的 `selectionMode` |

四端单测读同一份向量。失败叹号命中区和阅读环尺寸分别取 `layout.touchTarget` 与 `sizes.component.readReceiptRingSize`，不写裸数字。
