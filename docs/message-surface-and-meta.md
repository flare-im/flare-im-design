# 消息表面与元信息

时间线里一行消息画在哪种表面上、时间与状态放在哪、回执怎么显示，由 Kit 按内容类型统一决定，四端（Vue、Flutter、SwiftUI、Compose）读同一份 spec 向量实现，示例 app 不再各自登记或映射。

规则编号 C1–C6 被四端源码注释引用，改规则时同步改向量和本文。

## C1 消息表面 `MessageSurface`

| 表面 | 内容 | 外观 |
| --- | --- | --- |
| `bubble` | 文本、富文本、语音、文件、相册、带说明的视频、带引用的气泡内容 | 有色气泡（收发面色差），尾角规则不变 |
| `bareMedia` | 图片、不带说明的视频、贴纸、emoji、单独一个表情的文本 | 无底，媒体本身就是表面 |
| `card` | 插件卡片（含红包、投票等全部插件）、位置、名片、链接卡、任务、日程、公告、小程序、合并转发、话题 | 卡片组件自己的外壳就是表面；`MessageBubble` 对 card 不画底、边框、内边距 |
| `centered` | 系统消息、通知、撤回提示、删除提示 | 居中提示行 |

为什么卡片不套气泡：己方气泡是饱和紫，插件卡片的按钮、进度条、危险操作、状态徽标都按中性面配色，放到紫色面上每种块都要再做一套配色。插件卡片是会话全员共享状态的文档，不是「我说的话」，用发送者颜色区分它意义很小。所以卡片是独立表面，和飞书、企业微信、iMessage 一样单层。

- 己方 / 对方靠对齐区分；群聊对方加头像和昵称；不加品牌色描边。
- 引用加卡片：引用条画在卡片外壳内部顶部（卡片组件的 `quote` 插槽），不退回气泡。
- 卡片宽度统一由 `richCardWidth` 决定，不受气泡内边距挤压。
- 宿主登记用 `surface: "card" | "bareMedia"`，默认值由 Kit 按上表给出；宿主只在增加新内容类型时登记。

## C2 元信息位置 `MessageMetaPlacement`

| 表面 | 位置 |
| --- | --- |
| `bubble` 文本 | `inline`：跟在最后一行行尾；放不下时降为气泡内右下单独一行 |
| `bubble` 其他 | `bubbleFooter`：气泡内右下 |
| `bareMedia`、`card` | `below`：表面下方 `spacing.xs`，靠尾侧，默认色板（`message.metaForeground`，已读用品牌色）；发送失败时这里放「发送失败，重试」 |
| `centered` | `none` |

不叠时间胶囊，也不把时间画进卡片内部：那样 Kit 布局会和插件声明的块耦合，每种卡片外壳都要开元信息插槽。代价是卡片下方多出约 18px。

## C3 回执投影 `MessageReceiptView`

由 Core 引擎给出，app 不映射：

```
status: pending | sending | sent | read | failed
readSummary?: { readCount, unreadCount, total }   // 仅群聊、己方消息
```

- 单聊两态：单勾 = 已到服务端，双勾 = 对方已读。没有 `delivered` 视觉态：没有真实投递数据，而且与已读同形只靠颜色区分，违反 WCAG 1.4.1。
- 群聊己方消息：元信息显示「N 人未读」或「全部已读」，可点，发出 `readReceiptOpen(messageId)`，宿主用 SDK 查询填充 `ReadReceiptSheet`。引擎只给成员数在阈值以内的群算摘要，超过时 `readSummary` 为空，界面不显示，不做假数字。阈值与数据来源见知识库 `flare-im-engineering` 的 `flows/message-flow.md`「已读与未读」。
- 失败重试：热区不小于 `layout.touchTarget`（44 / 48），四端都要有；文本气泡保留红边。

## C4 分组与日期

- 同一发送者、间隔不超过 5 分钟为一组。断开分组：系统消息、撤回、删除提示；日期胶囊、未读分隔线；表面从 `bubble` 切到 `card`（卡片没有尾角，按 single 处理）。
- 只在跨本地自然日时插日期胶囊（今天 / 昨天 / 日期），不加日内时间分隔。胶囊底色与画布有色差。
- 气泡时间只显示时钟，语言跟 Kit 与 app 的 locale，不跟设备，不带日期前缀。
- 单聊也显示对方头像。
- 气泡最大宽按窗格宽算，不按屏宽。
- 四端实现 `messageGroupPosition` 与 `messageRowPresentation` 两个纯函数，读 `spec/message-grouping-vectors.json`。

## C5 交互与状态

- 桌面形态（Flutter 桌面与 Web、SwiftUI 的 macOS 与 iPad 指针）有右键菜单（同一份菜单模型）和悬停工具条（表情、回复、更多）。
- 多选态：内容渲染上下文带 `selectionMode`，选择态下卡片与内容控件不响应，点整行切换选中；Flutter 系统返回先退出多选。
- 批量操作：逐条转发、合并转发、删除。
- 头像：`avatarTap` 四端都有，宿主进资料页。
- 状态：deleted 渲染为居中「消息已删除」；媒体失败统一为「失败占位 + 点击重试」；媒体地址缺失显示加载中或失败，不显示「不支持的消息类型」。
- 插件卡刷新由事件驱动（共享状态与本人层版本变化时重新呈现），不用逐卡片定时器。

## C6 无障碍

一条消息的读屏单元 = 发送者 + 内容摘要（复用 `messagePreview`）+ 时间 + 状态 + 已读摘要；自定义动作：回复、打开菜单、重试（失败时）。日期胶囊、系统提示、昵称的字号随动态字体缩放。

## 向量与门禁

| 文件 | 内容 |
| --- | --- |
| `spec/message-surface-vectors.json` | 内容类型、子类型、引用、说明、撤回 / 删除、宿主登记的表面 → 表面（C1） |
| `spec/message-meta-placement-vectors.json` | 表面与内容 → 元信息位置（C2） |
| `spec/message-receipt-vectors.json` | 回执投影与行的读屏名称（C3、C6） |
| `spec/message-grouping-vectors.json` | 分组、头像、昵称、尾角、日期胶囊（C4） |
| `spec/components.json` | `MessageBubble` 的 `surface`、`readReceiptOpen` 事件；卡片组件的 `quote` 插槽；内容上下文的 `selectionMode` |

四端单测读同一份向量；跨端视觉门禁包含重试命中区尺寸。
