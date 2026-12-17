## 未发布

- `FlareNotificationDeliverySettings` 新增可选属性 `launchAtLogin`（`boolean | null`，默认 null 不显示）：桌面宿主传入后显示「开机时自动启动」开关（行 key `launchAtLogin`，说明「电脑开机后在后台接收消息」），切换发事件 `launchAtLogin`（新的布尔值）；`#section` 插槽新增 `toggle(item, on)`。新增文案 `notificationDeliverySettings.launchAtLogin`、`notificationDeliverySettings.launchAtLoginHint`、`desktopTray.open`、`desktopTray.quit`（托盘菜单文案，宿主自己画托盘）。

- 新增 `FlareNotificationDiagnostics`（「消息提醒检测」页主体）：`diagnosis`（`FlareReachDiagnosis` / `FlareReachCheck`，null 时画骨架）、`failed`（带重试）、`actions`（宿主处理的动作 id）、`exporting`、`exportOutcome`，事件 `action`、`export`、`retry`（只在宿主监听时画复制行和重试）。`./utils` 新增 `flareNotificationDiagnostics`、`flareNotificationDiagnosticsTextKey`、`flareReachCheckText`、`flareReachLevel`、`flareReachStatusTone`、`flareReachStatusIcon`、`FLARE_REACH_CHECK_IDS`、`FLARE_REACH_ACTIONS`，与 `spec/notification-diagnostics-vectors.json` 一致（Flutter 共跑）；新增文案 `notificationDiagnostics.*`。

- `MessageList` 只挂载读者附近的一段消息（打开时 30 条，某一端视口外已布局内容不足 1000px 就补行，整行在视口外 2500px 以外就卸掉，行高取真实布局），不再在 25000 条以下全部挂载；删除内部 `VIRTUALIZATION_THRESHOLD` 与估算行高的上下占位。定位、翻页锚定、贴底、新消息提示、多选与画廊照旧；不在挂载范围内的行不在 DOM 里，宿主按 DOM 查行时要先定位（`scrollToMessage`）。时间线的 `role="log"` 改为 `aria-live="off"`：滚动补行、跳转重挂、宿主读入的页都不再被读屏当成新消息播报；别人发来、加在末尾的消息由新的礼貌播报区读出（一条读「发送者：摘要」，新增文案 `timeline.arrived`；多条读「N 条新消息」），自己发的不播。

- 连接提示分级（`spec/connection-notice-vectors.json` v2）：2 秒内恢复的断线不显示；断线或补收满 2 秒，新增的 `FlareConnectionLabel` 在标题位显示「连接中… / 等待网络… / 收取中…」（`FlareScreenHeader` 与 `ConversationHeader` 新增 `connection`，安静时显示原内容，不移动页面），至少保留 1 秒；`FlareConnectionNotice` 只在断网满 5 秒、连续失败两轮（配「重试」）、服务端明确报告不可用（配「诊断」）或需要处理（danger）时出现，固定一行高，进出 200 ms 高度过渡。删除倒计时：`FlareConnectionNoticeModel` 删除 `pulse`、`countdown`，新增 `label`（`FlareConnectionLabelText`）；`FlareConnectionNoticeText` 删除 `connecting`、`syncing`、`switching`；`flareConnectionCountdown`、`FLARE_CONNECTION_SWITCHING_DELAY_MS`、`FLARE_CONNECTION_RECONNECTING_MIN_SHOWN_MS` 删除，新增 `FLARE_CONNECTION_LABEL_DELAY_MS`、`FLARE_CONNECTION_LABEL_MIN_SHOWN_MS`、`FLARE_CONNECTION_OFFLINE_STRIP_DELAY_MS`、`FLARE_CONNECTION_UNSTABLE_STRIP_ATTEMPT`；文案键删除 `connection.switching`、`connection.retryIn`，新增 `connection.waiting`。删除第二条连接通道：`FlareConversationWorkspace` 删除 `banner` 与事件 `bannerAction`，`FlareWorkspaceState` 删除 `banner`，`FlareWorkspaceFrame` 删除事件 `bannerAction`，`WorkspaceBanner`、`WorkspaceBannerTone`、`workspaceBannerVisible`、`workspaceBannerActionVisible`、`workspaceBannerTone` 删除。`EnhancedComposer` 的 `sendBlocked` 改为「要发的内容不能排队等网络」，由宿主按动作判断，普通消息任何连接状态都可发；说明改为「联网后可用」。 接入诊断恢复中的首条提示改为网络层：`FlareAccessNoticeText` 新增 `reconnecting`（「网络不太稳定，正在重试…」），只有 `connectionPhase` 为 serviceUnavailable 时才说「服务暂时不可用」。

- 五端 UI 对齐（公开面）：`FlareContactDetail` 删除事件 `edit`、`editDescription`、`toggleStar` 与属性 `description`，新增事件 `remarkAndTags`、`moments`、`permissions`（每一行只在宿主监听时出现）；`FlareGroupDetail` 新增 `searchHistory`（宿主监听时画「查找聊天记录」行）；`FlareGroupMemberGrid` 删除 `ownerId`、`adminIds`、`columns`；`FlareMomentCard` 的 ⋯ 菜单不再放赞与评论；`FlareAdaptiveNavigation` 删除 `appearance`；`FlareModal` 新增 `placement="start"`（贴着导航栏、不压暗内容的面板）；`FlareComposerSendButton` 删除 `glyphSize`；`EnhancedComposer` 删除 `moreTitleVisible`，`ComposerMoreSurface` 删除 `titleVisible`；`EmojiStickerPicker` 删除 `canSend`、`showSendButton` 与事件 `sendText`；`FlareFileMessage` 删除 `embedded`；`FlareConversationIdentity` 删除 `avatarUrl`、`presence`；`MessageActionSheet` 删除事件 `emoji-expanded`；连接提示的 `FlareConnectionNoticeTone` 改为 `neutral` | `danger`（能自行恢复的状态都是灰色条，只有 actionRequired 是 danger）。

- 图标按 Flutter 对齐：`mark` 改为 Lucide `BookmarkPlus`（原为旗子），`report` 改为 `Flag`（原为 `OctagonAlert`），`reaction` 改为不带加号的笑脸 `FaceSlightlySmiling`；shim 删除 `AddReactionOutline`、`AlertOctagonOutline`，新增 `BookmarkAddOutline`。

- 消息不再成组（`spec/message-grouping-vectors.json`）：删除 `FlareMessageGroupPosition`、`messageGroupPosition`、`messagesShareGroup`、`FLARE_MESSAGE_GROUP_GAP_MS` 与 `FlareMessageBubble` 的 `groupPosition`；每条消息自己画头像、名字与气泡尾。

- 搜索：删除 `FlareRecentSearches`、`flareRememberSearch` 与文案 `recentSearches.*`。查询为空时，宿主在 `FlareSearchPanel` 的 `idle` 插槽里放最近会话与快捷访问，由 `flareLayoutGlobalSearch` 排布（`docs/recipes/build-search.md`）。

- 新组件与导出（已登记进 `spec/components.json`）：`FlareIconTile`（`icon`、`size`: `row` | `quick`）与伴随导出 `flareTileTone`、类型 `FlareTileTone`；`FlareQuickTiles`（`items`，事件 `select`）；`FlareProfileOverview`（`user`，事件 `edit`）；`FlareSettingsNotice`（`text`）；`./contracts` 新增 `flareCapabilityIcon`。

- 会话行不再区分标题强调：删除内部规则 `conversationTitleEmphasis`、向量 `spec/conversation-state-vectors.json` 的 `titleEmphasis` 与 `expectedEmphasis`，以及文案 `conversation.mentionBadge`。

- 输入栏（P6-1 至 P6-5）：一行还是两行改为实测——文字宽度（镜像节点）超过编辑区减去同排按钮的宽度、或有换行才换两行（新 `composerNeedsTwoRows`，`useComposerEditor` 的 56 字阈值 `isMultiline` 删除）；展开、富文本、回复、编辑不再强制两行，展开后按钮贴底。焦点线：指针获焦只把上边线换成 `border.hover`，键盘获焦在上沿画 `focusRingWidth` 的强调色线。桌面的表情和「+」面板改为锚在各自按钮上的浮层（末端对齐按钮末端、留 spacingSm 边距、上方 spacingXs 间隔，表情 `emojiPanelWidth`×`emojiPanelHeight`，「+」`composerPanelWidth`，高度不超过按钮上方的空间），打开时焦点进面板，Esc 或在外面点击收起并把焦点还给按钮；手机仍在输入栏下方原位展开，@ 照旧在行内。`FlareComposerActionPanel` 支持方向键（左右按阅读顺序、RTL 镜像，上下按列，跳过禁用格）。
- 表情（P6-3，`spec/emoji-recent-vectors.json`）：`./contracts` 新增 `FLARE_EMOJI_RECENT_MAX`（8）、`flareRecordEmojiUse`、`flareVisibleRecentEmoji`（原 prep 文件）。`EmojiStickerPicker` 新增 `recentEmoji`（宿主按应用与账号存的最近列表，面板打开时读一次，本次打开内不跳动）和表情搜索框（按键名、中文名、英文名，无结果时「没有匹配的表情」）；kit 自己存最近表情的 localStorage 删除，最近贴纸照旧。贴纸页底部固定「点按即发送」。
- 语音（P6-6、P6-7）：`formatVoiceDuration` 改为 `m:ss`（0:08）。`ComposerVoicePanel` 待录时写「最长 65 秒」，丢弃就地确认（「放弃这段录音？」取消 / 删除录音），不足 250 毫秒提示过短并禁用发送；录到 65 秒自动走发送。`FlareVoicePlayer` 新增 `framed`（默认 true）、`disabled`，进度条改为可拖动的 slider（拖动时预览、松手定位，方向键 ±5%、Home / End，RTL 镜像），倍速键名称带当前倍速。时间线语音（`AudioView`）改用 `FlareVoicePlayer`（`framed: false`），1 / 1.5 / 2 倍速循环，静止写总长、播放后写剩余。
- 媒体保存（P6-8）：`MessageMediaDownloadUiState` 新增 `moved`、`failed`；`useMessageMediaSaves` 把找不到的已存文件记为 `moved`、失败的下载记为 `failed`，都在消息上就地写一行可点的「文件已移走 · 重新保存」「下载失败 · 重试」（`.message-media-issue`），不再靠宿主 toast。相册只保存按住或右键的那一张：`MessageMediaDownloadSource` 新增 `imageIndex`，`MessageMenuResolveContext` 新增 `pictureIndex`，`buildMessageMenuContext` / `buildMessageContextSheetModel` / `buildMessageMenuItems` 新增可选的按住图片序号（相册不在某张图上打开菜单时不给保存 / 定位）；`MessageMenu.openMenu(point?, pressed?)`，`mediaAction` 事件（`MessageMenu`、`MessageBubble`、`FlareMessageList`）新增第三个参数 `pictureIndex`；相册格带 `data-album-index`，新 `flareAlbumPictureIndex(target)`；`MessageMediaSaveHost.save` 收到的 source 带 `imageIndex`。图片预览的保存也走应用的保存与定位：相册经 `MessageContentView` / `ContentView` 新增的 `pictureMediaAction(index)`（`useMessageBubbleMediaAction` 按 `resolveMediaAction` 与按住序号算出）把那一张的下载或「在文件夹中显示」交给图库与相册自己的预览，`media-action` 带上图片序号；宿主不给保存时仍由浏览器下载。
- 图片预览（P6-9）：`ImagePreviewModal` 新增 `author`、`timeLabel`（顶部写发送者与日期时间）、`thumbnails`（两张及以上时底部画缩略图条，当前一张描边、其余压暗，跟随当前位置居中）与事件 `select`；从消息列表打开时作者与时间取每张图自己的消息，缩略图用已画出的地址或消息自带的缩略图地址，不额外请求解析。`TimelineImageGallery` 新增 `show(index)`、`messageOf(item)`。← → Esc 照旧。

- 启动与恢复（P7，`spec/restore-screen-vectors.json`）：`./contracts` 新增 `flareResolveRestoreScreen(state, elapsedMs)`、`FLARE_RESTORE_SLOW_AFTER_MS`（10 秒）与类型 `FlareRestoreState`、`FlareRestoreScreen`、`FlareRestoreCopy`（原在 prep/ts/restoreScreen.ts）。新增 `FlareRestoreScreenView`（`screen`、`product`、`copy`、`description`，事件 `action`: `retry` | `signIn`）：等待页画 60 的品牌标志（`restoreLogoSize`）、应用名和一行礼貌播报的状态，不给重试；失败页和失效页各是独立页面，到达时焦点落在标题上，失败页给「重试」和「使用其他账号登录」，失效页只给「重新登录」；`none` / `signIn` 不画。
- 名片（P6-10、P6-11）：`FlareContactMessage` 新增 `kind`（`personal` 默认 | `group` | `generic`）。个人名片宽 `personalCardWidth`（300，窄窗口可收窄）、头像 `personalCardAvatarSize`（48，改用 `FlareAvatar`），底沿 1px 分隔线下写「个人名片」，可点时才画 ›；群名片只读，底沿「群名片 · 仅供查看」，不论宿主是否监听都不可点；`generic` 不画类型行、不可点。消息里的名片由 `cardType` 决定：空或 `user` 为个人、`group` 为群，其他为 `generic`，原始类型串不显示。新文案 `card.personal`、`card.groupReadOnly`。`FlareContactDetail` 新增 `contextLines`（签名下的几行来历说明，如「这是我」「由 X 推荐」，空行不画）。

- 消息操作与状态（P5，`spec/message-menu-layout-vectors.json`、`spec/message-receipt-vectors.json` 的 `marks` / `labels`）：`./contracts` 新增 `flareLayoutMessageMenu(actions) -> {quick, list, danger}`；`MessageContextSheetModel` 改为 `{showReactions, quick, list, danger}`（原 `quickActions` / `listActions` 删除，`buildMessageMenuSheetItems` 删除）。菜单动作 id 统一为规范词：`delete` → `deleteSelf`、`downloadMedia` → `save`、`openMediaFolder` → `locate`、`multi-select` → `multiSelect`；宿主附加动作按 id 归区（`deleteForMembers` 进红色分区，`report`、`scan` 进列表），`FlareMessageActionExtension` 的 `group`、`destructive` 删除，`interaction-state` 的 `resolveMessageActions` / `MessageActionGroup` 删除。`MessageMenuConfig` 新增 `retryUnavailableReason`（离线时重试仍在但禁用并显示原因）。指针菜单宽 184，第一段后多一行「表情回应 ›」打开 224 宽的选择器，Esc 回到菜单；`FlareActionItem` 新增 `submenu`，`FlareActionMenu` 新增 `width`。长按面板用 `FlareBottomSheet` 新增的 `variant="message"`（上角 18、拖柄 34×4、最高 72%、宽屏居中最宽 520，拖柄固定内容滚动）。平板接鼠标也有悬停工具条，只留「…」。回执：`flareMessageReceiptPresentation` 改返回 `{mark, ring}`，新增 `flareMessageReceiptLabel`、`flareMessageReadRingLabel`、`flareListSeparator`；待发三点、发送中静态时钟、单聊勾提示「已发送 / 对方已读」，群消息有效摘要画 17 的已读环（空环 / 扇形 / 实心勾），无有效摘要只画单勾。失败改为气泡外红色圆形叹号（`FlareMessageStatus` 新增 `retryUnavailableReason`），`FlareMessageMeta` 不再画文字重试、不再发 `resend`；`flareMessageRetryForm` 由 `flareMessageShowsFailedBadge` 取代。
- 联系人与搜索（P4，`spec/global-search-layout-vectors.json`）：`./contracts` 新增 `flareLayoutGlobalSearch`；`FlareSearchResults` / `FlareSearchPanel` 新增 `lookupText`、`emptyText` 与事件 `lookup`（宿主监听时末行画「查找用户或群号」）；搜索结果类型新增 `service`。`FlareContactList` 字母索引每项至少 44、名称「跳到 X」、字母多时压缩、可拖选（`contactIndexVisibleLetters`）。`FlareContactDetail` 新增 `after` 插槽。

- 我页（P3，`spec/me-page-vectors.json`）：`./utils` 用 `flareMePage(menu, labels?, summaries?, locale?)` 和类型 `FlareMePage`、`FlareMeServices` 取代 `flareMeMenuSections`（已删除）。结果分成服务、本人记录和设置三段，服务不读摘要。`FlareProfilePanel` 新增 `services` 与事件 `allServices`：一项服务画成本名行，两项及以上画「常用服务」标题、「全部服务 ›」和最多三个并排快捷入口，字号大到放不下时纵排。身份行去掉卡片，头像改用 `sizes.component.meIdentityAvatarSize`（64），二维码键单独占 48 点击区。

- 插件表单：`FlarePluginForm` 新增 `overlay`，`FlareDatePicker`、`FlareTimePicker` 也新增 `overlay`（同 `FlareSelect`）。打开后下拉、日期、时间都用 kit 的底部面板（桌面为 kit 弹窗），不再用 Naive 的下拉和浮层。插件 Web 包的 CSP 不允许运行时 `<style>`，Naive 的样式注入会被丢掉，手机上下拉箭头会画成整屏大，日期和时间面板会溢出屏幕。插件包里的表单要传 `overlay`。

- 管理端确认弹层：`FlareAdminPopconfirm` 从 `FlareActionMenu` 菜单项打开时，锚在拥有这个菜单的触发按钮上，不再锚在选完即卸载的菜单项上；此前任何滚动（包括原因输入框文字溢出时的横向滚动）都会把弹层当成锚点消失而取消，确定发不出请求。

- 管理端页签栏：新增 `FlareAdminPageTabs`（admin 入口导出）。宿主给出已打开页面（`fixed` 首页、`pinned` 固定页）、当前页和每个页签的 `FlareActionItem` 菜单；组件负责画页签、左右滚动、×／中键关闭普通页签、右键与「更多」菜单、同组内拖拽排序（只发 `reorder`），可选刷新按钮。路由、页面缓存和固定顺序的保存都留给宿主。文案 `pageTabs.*`（中／英，日文随 `registerFlareAdminJapanese`）。

- 管理表单：`FlareAdminForm` 经 provide 把响应式标签位置（宽屏在左、窄屏在上）和 `labelWidth` 交给内部的 `FlareFormField`，字段自己写的 `labelPlacement`／`labelWidth` 优先；表单直接包着的相邻 `FlareFormField` 之间留 8px（同 `FlareAdminFormGrid` 行距）。`FlareFormField` 新增 `hint` 插槽，放链接或按钮；`hint` 属性仍用于纯文字。

- 插件页 K3（`docs/plugin-experience.md` R2.3、R10）：`FlarePluginFormat` 的 money 新增 `currency`，scale 已知时经付款格式化 `flarePaymentAmountText` 写成「¥1,234.56」「1,234 LABPOINT」，负号留在最前（`spec/plugin-view-vectors.json` formats2）；`rows` 的行唯一动作是打开页面（无 form、非 danger）时整行为一个按钮、行尾 chevron、不画键（新纯规则 `flarePluginRowTap`，向量 rowTap），label rows 照旧。

- 插件页 K1：`FlarePluginInput` 新增 `help`（插件已翻译的说明），插件表单把它画在字段下方（R6，筛选条不画）。

- 插件页 K2：`FlarePluginPage`、`FlareRedPacketPage` 新增 `memberCount`（宿主按自己的群资料给的群人数，含自己），群里发红包的「本群共 N 人」读它，不再数 `members`；红包金额（`flareRedPacketMoney`：发红包总额、详情与领取明细；确认页金额）统一走付款面板的 `flarePaymentAmountText`（R10：有符号的币种符号在前，JPY 写「JP¥」，其余代码写在数字后，如「3 LABPOINT」）；`FlareSelect` 打开或获焦为 1px `border.selected` 边加 focusRing 光晕（§12.22，同输入框），不再用主色边；`FlareRedPacketArch` 改为贴页头下沿的整宽弧（§4.2，compact 32 高）。

- 真机对照（web，`docs/plugin-experience.md` §3.3、§3.4、§4.2、§5.8、§6.5）：`FlareCallControls` 手机控件条占满舞台宽（键距 spacing.lg，4 键一行，挂断不再被挤到第二行），「翻转」只在手机视频出现，PC 视频与群视频不画；`FlareGroupCallView` 视频铺满格子（cover），说话描边改用 `::after` 盖在视频上；`FlareRedPacketPage` 专属红包没选人提示「请选择发给谁」（新文案 `redPacket.chooseRecipient`），不再是「专属接收人: 必填」；`FlareCapabilityConsent` 的 PC 授权对话框 480 → 400（`component.paymentDialogWidth`，与付款面板同宽）；`rows` 记录行的 36 圆底改 `bg.tertiary`（rules.rowsIcon）；`FlarePluginPage` 日期组标题吸顶时贴滚动区上沿，记录不再从标题上方的缝里透出。

- 红包页（`docs/plugin-experience.md` §11）：视图的 `presentation.renderer` 为 `redPacket.compose` / `redPacket.review` / `redPacket.detail` 时，`FlarePluginPage` 画 kit 红包页 `FlareRedPacketPage`（发红包，群里在个数下写「本群共 N 人」；确认页画 `FlareRedPacketReview`；拆红包面板叠在详情上，经宿主领取），映射不上时画通用文档，不看插件 id。新属性 `contentState`（发红包草稿），新纯函数 `flareRedPacketComposePlan`、`flareRedPacketReviewPlan`、`flareRedPacketDetailPlan`、`flareRedPacketPagePlan`；映射不上的红包页按通用文档画，不再由通用视图盖上确认页；`PLUGIN_UI_VOCABULARY.renderers` 加这两个名字。`FlareRedPacketComposer` 总额为 0 或有字段错时主键禁用，祝福语最多 24 字，各行同高；`FlareRedPacketOpenSheet` 拆的过程中不能关闭，信封上按 Enter 拆，头像 56，标题 15/600，祝福语 20/600 两行，圆角 18，翻转 0.8 秒，减弱动效时转圈，颜色走 token；`FlareRedPacketDetail` 领取金额 16/600，手气最佳星 12 与 12 号字用 warning 色；`FlareRedPacketCard` 白字与阴影改用 token。
- 红包记录（`docs/plugin-experience.md` 4.7，`spec/plugin-view-vectors.json` 的 `pageTabs`、`rowsIcon`）：`FlarePluginPage` 新增事件 `tab`，视图带 `tabs` 时正文顶部画 `FlareSegmentedControl`（tablist），所选页加载期间保留页签；`rows` 块带 `icon` 时每行画成记录行（36 圆底图标、标题与时间行、行尾金额与状态 Tag），空态用该图标；页面列表里 `person` 格显示名字。新公开 `flarePluginRecordLine`、`FlarePluginPageTab`。
- 插件体验（`docs/plugin-experience.md`，`spec/plugin-view-vectors.json` 的 `actionRoles` 至 `statusCard`、`spec/plugin-refresh-vectors.json` 的 `afterAction`）：
  - `FlarePluginPage` 按页面原型（总览、任务、记录）摆动作，列表卡用 `FlareSettingsRow`，页面上不再有文字链接；消息卡片脚最多 3 个键，其余进「⋯」。
  - 刷新：`refresh` 带原因（`FlarePluginRefreshReason`：pull / key / timer / action / return），动作成功结算后 Kit 自己发 `refresh("action")`；刷新键只在数据页出现。
  - 新属性 `offline`、新事件 `done`；`appearance` 不传时按页面结构推导账户外观，宿主不再按插件 id 选。
  - 状态值画成 `FlareTag`，取值表外的值写「未知状态」；单号收进「单号与凭据」。块绑定的输入不画成字段。
  - 表单：≤4 个字段用面板，`select` 无选项时禁用，计数器只在输入后出现，6 位数字密码画成 6 格。
  - 新块 `result`（`FlareResultView`）与 `status.card` 渲染器。
  - 加载 300 毫秒后画骨架，读取失败、离线、动作失败、空数据块各有画法。
- 通话：语音和视频共用一块深色舞台（`colors.call.*`）；`FlareIncomingCall` 新增 `presentation="banner"`（PC 非模态横幅）与 `acceptAudio`；`FlareCallView` 新增 `ended` 状态与 `close` 事件；失败时控件条换成「关闭」「重拨」；本地预览可拖动、可互换；`FlareCallSurface` 按新 token 定窗口大小，手机全屏，PC 可拖动。
- 红包与付款：新增 `FlareRedPacketReview`（`redPacket.review` 渲染器）与 `FlareRedPacketArch`；`FlareRedPacketComposer` 主键改为「塞钱进红包」，金额范围只在出错时显示；`FlarePaymentConfirmation` 新增 `shortfall`、`topUp`、`startAgain`，订单号默认折叠；`FlareRedPacketDetail` 新增 `deposited`。
- 证件：新增 `FlareDocumentSlot`；`FlareDocumentCapture` 的取景框按证件比例画四角标与提示。
- 基础组件：`FlareEmptyState` 新增 `compact`，`FlareRadioGroup` 的 `optionLayout` 新增 `cards`，`FlareSkeleton` 的 `variant` 新增 `card`、`list`、`form`，`FlareSettingsRow` 新增 `loading`；新增 `FlarePinInput`（6 格，输满发出 `complete`）。
- `FlareComposerActionPanel` 新增 `loading`（插件项未到时画骨架方块，面板立即打开），`EnhancedComposer` 经 `actionsLoading` 透传；`FlareRedPacketComposer` 新增 `currencySymbol`；`FlareCallSurface` 新增 `update:expanded`；`FlareGroupCallView` 点格子放大为主画面。

- 群头像标记：`FlareAvatar` 新增 `group`（右下角实心小圆章：底色取头像色板的字色、图标取色板底色，外圈 2px 表面色描边，读屏「群聊」，取代群没有的在线点）；`FlareConversationRowModel` 新增 `kind`，会话行在 `kind === "group"` 时给头像画上标记。
- `FlareSearchBar` 的输入框关闭拼写检查、自动更正与自动大写：WebKit（Safari、Tauri 桌面）不再在搜索词下弹出更正气泡。

- SearchBar 增加可选 compact 密度；PluginForm 增加全高页面布局与初始焦点，长插件表单底部操作保持可达。聊天输入区的延迟聚焦遵循当前模态面的焦点归属，功能面板的分页点击区满足触控下限。

- `FlareMomentComposer` 新增 `layout="page"`：全高编辑、固定操作栏、书写焦点与忙时草稿锁定；默认保留独立卡片布局。
- Web 交互打磨：`FlareFormSheet` 新增可选 `fill` / `maxHeight`，长表单滚动字段时保留底部操作；`FlareScreen` 自带页头作为浮层 chrome，避免抽屉打开时返回键抢走搜索焦点；好友申请的资料区域支持原生按钮键盘操作；设置行图标继承语义前景色，修复深色主题的黑色图标。

- 对齐 Flutter IM 应用：新增 `FlareUnreadBadge`、`FlareActivityList`（与类型 `FlareActivityItem`）、`useFlareLoadMoreWhenVisible`（`./composables`、包根）与 `flareSwipeReplyGesture`（`./contracts`）；`FlareMessageList` 新增 `openFile`、`swipeReply`，`FlareMessageBubble` / `FlareMessageContentView` 新增 `openFile`；`FlareMomentCard` 的赞与评论跟随监听规则，`FlareMomentActionPopover` 新增 `canLike` / `canComment`；Composer 的 `camera` 意图经 `pickImages({ camera: true })` 自己拍照；`FlareConversationListContainer` 新增 `refreshing` 与 `refresh`（触摸下拉、指针设备刷新键）；`FlareProfilePanel` 画分组标题与页脚；`FlareAvatar` 绑定 `@click` 时是按钮，新增 `ariaLabel`；词条 `listRefresh.*`、`activityList.unreadSuffix`。
- 插件动作带上 `target`（`FlarePluginActionTarget`）：页面上一个原生动作的 `into` 指向本页表单的上传或定位输入时，Kit 不再把动作发出去，而是走那个输入自己的键（文件输入发 `fileAction` 的 choose/replace，定位输入发 `locationAction` 的 locate），宿主拿到表单的 scope，引擎写回的结果直接进表单，不用先碰一下输入（`spec/plugin-native-into-vectors.json`，四端同一份；`flarePluginNativeIntoKey`、`FLARE_PLUGIN_UPLOAD_CAPABILITIES`；`FlarePluginForm` 暴露 `nativeInto`）。`flareCapabilityConsentAnswer` 改为直接返回 `{decision}`，引擎只记「始终允许」，宿主不再撤销。合同导出补上 `FlarePluginLocationAction`、`FlarePluginLocationState`、`FlarePluginLocationValue`、`flarePluginLocationValue`。
- 宿主能力组件（`docs/plugin-components.md`「宿主能力组件」，`spec/capability-ui-vectors.json`，四端同一份）：新增 `FlareCapabilityConsent`（仅本次允许、始终允许、不允许；一次性定位不给「始终」）、`FlareDocumentCapture`（宿主相机画面放 `preview` 插槽，Kit 画取景框，用画布按方向重画并压成不带元数据的 JPEG）、`FlarePaymentConfirmation`（金额只取订单、按服务端时钟倒计时、过期不能确认，`credential` 插槽给宿主的密码框）。导出规则 `flareCapabilityConsentAnswer`、`flareCapabilityLabelKey`、`flarePaymentAmountText`、`flarePaymentCountdown`、`flareDocumentFrameAspect`、`flareProcessDocumentPhoto`、`flareJpegIsStripped`、`flareJpegStrippingMetadata` 等。**删除** `FlareRedPacketPayConfirm` 和 `redPacket.pay`、`payment.confirm` 渲染器（这两个名字按普通文档画）与 `redPacket.pay.*` 文案。新输入 `location`（`precision`，显示定位与精度、「获取位置」「清除」，事件 `locationAction`，属性 `locationStates`）。受保护媒体在块未声明 `reasonInput` 时点一次即读（本人页面），图片不可拖拽、无右键菜单；`FlarePluginPage` 转发 `protectedMedia`、`protectedMediaRead`。`PLUGIN_UI_VOCABULARY` 的 `native` 加 `documentCapture`、`paymentConfirmation`、`locationOnce`，`renderers` 只剩 `redPacket.card`。
- 插件 `chart` 块改用图表 token `--flare-color-chart-series1`–`series6`，不再借用语义状态色。
- 插件第 2 版词汇（`docs/plugin-components.md`「第 2 版词汇」，`spec/plugin-view-vectors.json` 的 `formats2`、`blocks2`、`moneyInput`、`upgradeNotice`，四端同一份）：`FlarePluginView` 画 `section`（可折叠的分组标题）、`stats`、`chart`（柱、线、环，SVG，不用图表库）、`image`（新属性 `resolveImage`）、`qr`（过期后发出 `qrRefresh`）、`hero`、`steps`、`banner`、`timeline`；格式 `count`、`duration` 按读者语言书写，`percent`、`bytes` 保持原文本；输入 `money`、`image`、`document`。新增 `FlarePluginUpgradeNotice`（卡片行、入口标记、整页），`FlarePluginView`、`FlarePluginPage` 在 `unavailableReason` 为 `upgrade_required` 时自己画，新属性 `upgradeStatus`、`onUpdate`、`upgradeBusy`。导出 `PLUGIN_UI_VOCABULARY`（由 `spec/plugin-ui-vocabulary.json` 生成），宿主交给引擎的 `plugin.set_host_profile`。`FlareMetricTile` 新增 `trendText`、`trendDirection`。删除 `redPacket.composer`、`redPacket.detail` 渲染器分支，`FlarePluginPage` 不再按 `presentation.renderer = "account"` 选账户布局（宿主显式传 `appearance="account"`）。
- Console 管理页（`./admin`）：`FlareAdminList` 新增 `layout="content"`，不是列表的页面沿用同一查询栏、提示和工具栏，正文走 `content` 插槽，没有列设置，工具栏为空时不画；新增 `FlareAdminFormGrid`，把表单项排成至多 2（或 1、3）列，容器变窄逐级退到一列，`data-flare-span="full"` 占满整行；`FlareAdminModal` 新增 `size`（`small` 480、`medium` 560 缺省、`large` 720、`wide` 920，显式 `width` 优先）；`FlareAdminForm` 里相邻的 `FlareAdminSection` 之间画分隔线（`docs/admin-naive-form.md`、`docs/admin-naive-list.md`）。
- 新增 `applyFlareResourceOverlay(packs)`（`./i18n`、包根）与类型 `FlareResourcePack`：把 `update.get_resources` 的结果折进 Kit，文案走 `registerFlareMessages`，颜色写 CSS 变量和 Naive 主题，表情进运行时目录（`spec/resource-overlay-vectors.json`，四端同一张表）。
- `t()`、`translateFlare` 跟随 `registerFlareMessages`：首屏后才到的文案能换到已挂载的组件上。
- 红点（只有 Vue）：`FlareIconButton` 新增 `dot`，`FlareActionItem` 新增 `dot`，缺省都是 false。画法和 `FlareSettingsRow` 的红点相同，读屏文案是 `settingsRow.badge`，写进按钮的名字。`FlareConversationHeader` 里动作收进「更多」菜单时，红点同时画在「更多」按钮和菜单项上。
- `FlareUpdatePrompt` 新增 `reason`（`UpdateStatus.blockReason`）：强制提示的 offer 阶段用它代替固定文案，为空时保留固定文案。
- 导出 `readStoredLocale()`（`./i18n`、包根）：用户在 App 内选定的语言，宿主不再直接读存储键。
- `FlareCallDevicePicker` 在没有选中设备的分组里画出 `placeholder`，未传时取 `callDevicePicker.placeholder`。
- 「+」面板的分页（四端同一规则）：`FlareComposerActionPanel` 新增 `formFactor`（缺省 `mobile`）与 `rows`。`mobile` 横向分页，每页 rows × columns，带名为「第 N 页」的页码点按钮，用滚动吸附翻页（触屏可滑动，聚焦到别页的项会滚过去）；`desktop` 最多显示 rows 行（缺省 3），其余在面板内滚动。列表变化时停在原来那一页，页数变少时夹到最后一页；保留的项移动、新项淡入 150 毫秒。`ComposerMoreSurface` 去掉自己的 8 个一页分页与「列表一变就回第一页」，`EnhancedComposer` 新增 `formFactor`（缺省 `desktop`）。菜单为空时不显示「+」，打开着的面板在菜单变空时收起并发出 `toggle-panel(null)`（原来打开一个「暂无可用内容」的空面板）。
- 新增 `FlareAdminChecklist` 与 `FlareAdminHeatGrid`（`./admin`）：只读的发布前检查清单，把通过、未通过和未知分开；按行列展示读数的表格，缺数据的格子显示宿主给的文字而不是 0。`./admin` 同时导出 `FlareDescriptionList` 与 `FlareMetricTile`。
- 新增 `FlareAdminSortableList`（`./admin`）：拖动手柄、Alt+↑ / Alt+↓、行菜单（上移、下移、移到最前）调整顺序，发出 `update:items` 并播报新位置，`item` / `trailing` 插槽（`docs/admin-sortable-list.md`）。文案 `sortableList.*`；`./icon-glyphs` 新增 `ReorderTwoOutline`（Lucide `GripVertical`）。
- 读者是否在底部（`spec/message-list-paging-vectors.json` 的 `atBottom`，四端同一份）：`FlareMessageList` 的 `atBottomChange` 改按共享规则发出——末尾低于视口底部不超过 80 px（`FLARE_MESSAGE_LIST_BOTTOM_WITHIN_PX`）算在底部，只在回答变化时发，第一次布局后（含空列表、换会话）发一次。宿主没经读者要求就整体换掉的窗口、`scrollToMessage` 定位，立即发 false 并保持，直到读者用滚轮、触摸、指针或按键移动列表，点了新消息键，自己的消息追加在末尾，读者要的最新窗口到了，或窗口被清空。原来列表每次自己滚到底都发 true（围绕某条消息打开窗口时也发），空列表不发。
- 整体替换的窗口与定位（`spec/message-list-paging-vectors.json` 的 `windows`、`locateAfterReplace`）：`FlareMessageList` 新增 `windowId`，名字换了、读者要的最新窗口到了或没有共同的行时是整体替换。替换后在最新一行打开，作废旧窗口的前插锚点，读者用滚轮、触摸、指针或按键移动之前不自动请求。`scrollToMessage` 接管阅读位置：作废之前记下的锚点，之后落下的一页以定位的行为锚点留在中间，高度变化不再把读者拉到底。原来锚点窗口替换后滚动位置会被留在 0（Chromium 焦点修正），触发一次多余的往旧，前插的位置恢复又打断滚到目标。整体替换的窗口不再给每一行播入场动画。
- 计数角标的「还有更多」（`spec/count-badge-vectors.json`，四端同一张表）：`FlareNavigationBadge` 新增 `more`，`FlareFilterTabOption` 与 `FlareSettingsItem` 新增 `badgeMore`，缺省为 false；`./contracts` 新增 `flareCountBadgeText`、`flareCountBadgeDrawn`。`more` 或超过 99 时写 99+；`FlareFilterTabs` 超过 99 时也写 99+（原来写原数），筛选标签与设置行不再画 0 以下的数。
- 引用的发送者（`spec/display-name-vectors.json` 的 `quoteSender`）：`./utils` 新增 `flareQuoteSenderText` 与 `FlareQuoteSender`。消息列表的引用读 `quotedSender`（`FlareDisplayName`）、`quotedSenderName`、`quotedSenderId`，没有名字时写「用户 末四位」或「未知用户」，不再显示 `quotedSenderId`。
- `./contracts` 新增 `flareLocationPlaceFrom`，把IM SDK 的 `GeoPlace` 读成 `FlareLocationPlace`，坐标不合法时为 null（`spec/location-vectors.json` 的 `placeFrom`）。
- 消息列表的两端（`spec/message-list-paging-vectors.json`，四端同一张表）：`FlareMessageList` 新增 `hasNewer`、`loadingNewer`、`newerError` 与事件 `load-newer`、`jump-to-latest`，缺省时行为不变。脱离最新的窗口在时间线下方画往新的一端（加载中只有转圈，否则错误与「加载更新的消息」/重试），显示不带计数的回到最新键；点了发出 `jump-to-latest`，宿主换上的最新窗口打开在最新一条；读进来的更新一页不移动读者。往旧与往新都在距边 160 px 以内自动请求（往旧原来是 72 px），失败后只有重试会请求；没有监听 `load-older` 时不再画加载更早按钮。文案新增 `chat.loadNewer`、`chat.loadingNewer`。`./utils` 新增 `flareLocateMessageAround` 与 `FlareLocateAnchor`（`spec/locate-orchestration-vectors.json` `around`），`flareLocateMessage` 保留（`docs/message-list-paging.md`）。
- 名字渲染（`spec/display-name-vectors.json`，四端同一张表）：`./contracts` 新增 `FlareDisplayName`（核心 SDK 的 `DisplayName`，wire 为 camelCase：`named` / `members` / `unnamed`）、`FlareDisplayNameSource`、`FlareDisplayNameEntity` 与 `flareIdTail(id)`（去首尾空白后的末 4 个 Unicode 标量）；`./utils` 新增 `flareDisplayNameText(name, strings?)`，`strings` 传 `useFlareI18n().t` 或 locale，不传用运行时语言。文案 `displayName.*`（user、unknownUser、group、system、ai、customer、channel、broadcast、temp、separator、membersMore）；`membersMore` 收 `names`、`total`、`others`，中文「等 {total} 人」用含本人的总数，英文「and {others} other(s)」用名字以外、不含本人的人数。新增 `flareDisplayNameFrom(value)`：不认识的 `entity` 按 person、不认识的 `kind` 按「未知用户」整理，`flareDisplayNameText` 先经它，不会因新值出错。`flarePluginFallbackName` 改为调用 `flareIdTail`。组件属性不变，宿主在接线处调用（`docs/display-names.md`）。
- 位置卡按 `spec/location-vectors.json` 的 `cardLines` 画，不再画空白粗体行：没有地点名时第一行为地址，再没有时为坐标行，没有坐标时为 `location.place`（位置 / Location）。新增纯函数 `flareLocationCardLines(location, place)`、类型 `FlareLocationCardLines` 与常量 `FLARE_LOCATION_CARD_MAP`（264 × 132，`cardMap`）。`isValidFlareLocation` 把 0, 0 判为无效，0, 0 不再生成链接与坐标行，选点器也不能发出它。
- 系统消息事件名按IM 服务端写的 `SystemContent.event_kind` 补齐：`systemEvent.group` 新增 `profile_updated`、`member_roles_changed`、`muted`、`unmuted`，`announcement_updated` 改为服务端实际发的 `announcement`，去掉没人发的 `member_removed`；新增 `systemEventNamed.group.profile_updated`（「群名称已改为「{name}」」），事件参数 `p.display_name` / `p.name` 带名字时用它（`spec/message-preview-vectors.json` `stored`）。`SystemView`、`NotificationView` 读摘要 token 时传入读者语言，英文界面不再读出中文回落文案。

- 服务端时钟：`./utils` 新增 `setFlareServerClockOffset(offsetMs)`、`flareServerClockOffset()`、`flareServerNowMs()` 与纯函数 `flareServerNow(deviceNowMs, offsetMs)`（`spec/server-clock-vectors.json`）。宿主把核心 SDK 的估计（`connection.getServerClock` 的 `offsetMs`）交进来后，插件时间块的倒计时与「已截止」、插件行与账户明细的时间、红包详情的时间、邀请码的重新生成冷却，以及 `formatRelativeTime` 的默认「现在」，都按服务端时间算；没交时为本机时钟。此前设备时钟快几分钟，投票会提前显示已截止、冷却会提前解除。

- 群管理入口只跟宿主权限来源的答案走：`FlareGroupDetailModel` 去掉 `canManage`、`isOwner`，改收 `capabilities: FlareGroupCapabilities` 与按成员 id 的 `memberActions: Record<string, FlareMemberActions>`；`FlareGroupDetail` 的设置行、改名与公告编辑、添加成员格、解散走 `groupManagementEntries`，成员面板走 `groupDetailMemberActions`，没有条目的成员不打开面板，空分区不画。`FlareMemberRoleSheet` 去掉 `viewerRole`、`capabilities` 与身份等级规则，改收 `actions`；`FlareGroupPermissionMatrix` 的 `canManage` 换成 `capabilities`。`contracts/application.ts` 里未被使用的旧 `FlareGroupCapabilities` 删除。共用用例 `spec/group-management-vectors.json`。

- 图片、视频、语音的地址解析为空（且不在解析中）时，时间线画「图片暂时无法加载」等（`mediaMessage.unavailableImage` / `unavailableVideo` / `unavailableAudio`），不再画不能播放的播放器；与原生三端 Kit 同一画法。

- `displayTextFromStoredPreview` 按共享表 `stored`（`spec/message-preview-vectors.json`）读核心存的摘要 token：没有文字的 token（空正文、不认识的类型）读作空串，不再显示原始 JSON。新增测试逐条跑这张表。

- 失败气泡外观、打开着的消息菜单、几处触控与可及性回归：
  - 新增 `flareMessageBubbleTone(self, status)`（`spec/message-surface-vectors.json` 新增 `palette`）：失败面（失败底色、失败前景、1px 红边）只属于本人失败的消息；别人的消息即使带 failed 状态，也按来件色板画。外观本身不变，由四端同一张表锁住。
  - 打开着的消息菜单就地跟随快照：`menuConfig.availability` 读的是响应式状态时快照一变，或宿主换了 `menuConfig`，菜单就地收窄，不关闭。行为原本如此，这次补测试锁住。
  - 窄屏输入行最小高度由 44 改为 46，与原生三端窄屏的 46 带一致；原来展开键与发送键的命中区上下叠了 3px。
  - `FlareSchemaForm` 的 integer 字段不再显示步进键（naive-ui 的步进键没有可及名称），仍是带标签的 spinbutton，方向键照常步进。
  - `FlareReadReceiptSheet` 表头右内边距由 xs 改为 `spacing.sm`，关闭键的命中区不再被卡片圆角裁掉。

- 批量工具条与消息菜单的转发可用性、身份占位头像、合并转发条目色板、开发构建探测：
  - `FlareMessageBatchToolbar` 新增 `unforwardableIds`（已选中但核心判定不可转发的 id，默认空）：逐条转发需要至少 1 个、合并转发至少 2 个可转发 id，这两个动作只上报可转发 id（保持选择顺序）；选择里有不可转发项时计数下方显示 `batch.unforwardable`（「N 条不支持转发」，英文分单复数）。`./contracts` 新增 `messageBatchActionIds`、`messageBatchUnforwardableCount`、`messageBatchForwardActions`，`messageBatchActionsAvailable` 新增可选参数 `unforwardableIds`（`spec/message-batch-vectors.json` 的 forward）。
  - `MessageMenuConfig` 新增 `availability(message)`：宿主手里核心 `MessageActionAvailability` 的快照（与原生 `MessageMenuSource.availability` 同语义），为 false 的标志关掉对应菜单项、不会打开任何项；多层配置逐层收窄。新增 `narrowMessageActionAvailability`，`./utils` 导出 `MessageMenuAvailability` 与 `MessageActionAvailability` 类型。
  - `FlareUserIdentity` 在 loading / unavailable 时画中性头像（人形图标），不再取提示文字的首字。
  - 合并转发只有一条时内联画的条目按别人的消息画（`spec/message-forward-vectors.json` rules.palette），不再沿用转发者本人的样式。
  - `flareIconNameOrFallback` 的开发构建判断不再用 `import.meta`（按 `process.env.NODE_ENV` 由打包器替换），以脚本方式加载源码时不再语法错误；Vite 开发 / 构建与测试下的行为不变。

- 通话记录卡片：新增 `FlareCallRecordCard`（props `media`、`scope`、`state`、`endReason`、`durationSeconds`、`joinedCount`、`viewerIsInitiator`、`canJoin`、`canCallBack`、`disabled`、`busy`；事件 `join`、`callBack`），`./contracts` 新增 `FlareCallRecordScope`、`FlareCallRecordState`、`FlareCallEndReason`、`FlareCallRecordStatus` 与 `flareCallRecordStatus` / `flareCallRecordTone` / `flareCallRecordAction` / `flareCallDurationLabel`（`spec/call-record-vectors.json`），i18n 新增 `callRecord.*`。

- `displayTextFromStoredPreview` 可注入 `StoredPreviewOptions.resolveSystemText` 解析产品自己的系统消息键、参数与回退文案；通用预览与引用的解码继续由 Kit 提供。

- 已读名单的分页持有者与抽屉里自带页头的页面：
  - 新增 `useFlareReadReceiptList(key, page)`（`./composables`）：宿主只给按栏取一页的 `page(column, cursor?)`（名单不开放时返回 null），两栏第一页、按栏翻页、整张名单的状态与每栏的忙 / 失败标记都由 Kit 持有；`sheet` 直接 `v-bind` 给 `FlareReadReceiptSheet`，标签数字仍由宿主传这条消息当前的摘要。规则与步骤向量见 `spec/read-receipt-list-vectors.json`，四端同名。
  - `FlareDrawer` 认得自带页头的页面：带返回键的 `FlareScreen`（如 `FlarePluginPage`）推进抽屉时声明自带页头，抽屉不再画页头行（`title` 只作可及名称），Escape 与平台返回先在那一页里退一页，里面没有能返回的页时才关抽屉。`useFlareSheetOwnHeader` 新增可选的 `{ active, back }`。

- 「我」页内置项副标题、合并转发条目文字与抽屉头像：
  - `flareMeMenuSections` 的 `summaries` 按项 id 对内置项同样生效（宿主给「我的邀请」的副标题）。
  - 合并转发条目的 `plainText` 是核心给的可读文字，按正文摘要的读法画（Markdown 转纯文本、表情包键按读者语言）；抽屉头像首字取发送者名字，没有名字画「?」（原来取「未知发送者」的「未」），新增 `flareForwardSenderInitial`。

- 已读名单分页、渲染器拿到发送者、红包已退回与币种小数位、「我」页菜单、图标回落、合并转发记录与复数（契约与向量四端共用）：
  - **已读名单**：`FlareReadReceiptSheet` 新增 `readCount` / `unreadCount`（标签数字只取宿主传的摘要人数，不再取名单长度；不传时标签不带数字）、`state`（ready / loading / error / unavailable：读取中转圈，失败可重试并发 `retry`，不可查看只给提示）、两栏各自分页（`readHasMore` / `unreadHasMore`、`loadingMore`、`loadMoreFailed`，名单末尾「加载更多」或「加载失败，点按重试」发 `loadMore(column)`）与 `initialTab`。宽度随容器：不在 Kit 浮层里时自画卡片，最宽 320；放进 `FlareBottomSheet` 时不画外壳并声明自带标题，宿主用 `fill` 打开，面板标题不再重复。新增 `./contracts` 的 `flareReadReceiptPresentation`（`spec/read-receipt-vectors.json`）与内部的 `useFlareInsideSheet`。
  - **自定义渲染器拿得到发送者**：渲染器 props 新增 `senderId` 与 `senderName`（宿主给的显示名，去空白，没有就不传，不回落到 id）；`FlareMessageContentView` 新增 `senderId`、`senderDisplayName`，`FlareMessageBubble` 自动传入。
  - **红包**：`FlareRedPacketOpenSheet` 的 `state` 新增 `refunded`（「红包已退回」，与 expired 一样按 `canViewDetails` 给详情键）；`FlareRedPacketComposer` 新增 `currencyExponent`（默认 2）：金额框最多保留这么多位小数（0 位时不收小数点、数字键盘），占位按小数位写，换成小数位更少的币种时裁掉已输入的多余小数。`sanitizeRedPacketAmount(raw, exponent = 2)`，新增 `flareRedPacketAmountMinor(text, exponent)`（输入换成最小单位整数字符串，不经浮点）与 `flareRedPacketExponent`。
  - **「我」页菜单**：新增 `flareMeMenuSections(menu, labels?, summaries?, locale?)`（`./utils`）：IM SDK `features.meMenu` 的结果原样传入，内置项文案（`meMenu.*`）、插件项标题与回落、图标回落、插件副标题、设置单独成组都由 Kit 给出（`spec/me-menu-vectors.json`）。
  - **图标**：注册表追加 `wallet`（109 个）。不认识的图标名四端统一画 `plugin` 字形（开发构建每个名字告警一次），不再留空；新增 `flareIconNameOrFallback` 与 `FLARE_ICON_FALLBACK`，`FlareGlyph` 经它解析（emoji 与单个字符仍原样画）。
  - **合并转发记录**：`ForwardView` 的标题、条数、预览、「还有 N 条」与抽屉标题由新的 `utils/forwardRecord.ts`（`flareForwardRecordView`）给出，原生三端照同一份 `spec/message-forward-vectors.json` 实现；卡片读屏名中文用「，」（`forward.cardLabel`），多选时卡片不可点，抽屉里的时间跟 Kit locale。
  - **复数**：消息树的值可以是复数形态 `{one?, other, …}`，`t(key, {count})` 按 `Intl.PluralRules` 选形态，缺的形态用 other；宿主注册的语言可带任意 CLDR 形态，注册时整组替换。英文计数文案补上单数（投票「1 vote」、合并转发、成员数、选项数、图片数、置顶条数、邀请人数、文件数）。新增 `flarePluralCategory`、`flarePluralForm`、`isFlarePluralMessage`；`flarePluginEntryGroupHeader` 的第二个参数改为 `(count) => string`（破坏性）。
  - **投票卡片不再重复**：choices 块的页脚不再画 total（它只是百分比的分母，可能是人数也可能是票数之和）：页脚只有多选上限提示与「已结束」，「N 票」只用于选项；参与人数由插件自己的行给出。
  - `useFlareContentSelection` 从公共入口（composables）导出。

- 第八轮消息表面与插件体验（`docs/message-surface-and-meta.md`、投票第二版 §6、红包第五版 §1–§3、插件平台第二版 §4）：
  - **消息表面**：`./contracts` 新增 `FlareMessageSurface`（bubble / bareMedia / card / centered）与 `flareMessageSurface(input)`，`./utils` 新增 `messageSurfaceOf(message, registry)`（规则见 `spec/message-surface-vectors.json`）。一切 custom / 插件内容（含红包、投票、`custom:flare.plugin.message.v1`）默认是 card：`FlareMessageBubble` 不在外面画底色、边框、内边距、尾角和阴影，卡片外壳就是表面；引用回复的卡片仍是卡片，引用画在外壳顶部（`FlarePluginView` 新增 `quote` 插槽，时间线经注入自动放进去；其余卡片由行画同一条引用）。`FlareMessageBubble` 新增 `surface`（MessageList 传入它分组用的表面）。**删除**内容渲染器登记的 `bare`，改为 `surface: "card" | "bareMedia"`，只给 Kit 不认识的内容类型用；删除 `utils/messageBubbleChromeless`（`isChromelessMediaBubble` / `isChromelessCardBubble`）。
  - **元信息位置**：`FlareMessageMeta` 新增 `placement`（inline / bubbleFooter / below / none，`spec/message-meta-placement-vectors.json`）。**删除** `overlay` 叠加胶囊：卡片与图片的时间都在表面下方、尾侧、默认色板；失败时在下方显示「发送失败，重试」文字键，气泡内仍是失败图标即重试键，命中区都不小于 `layout.touchTarget`；没有 resend 监听时不可点。
  - **回执**：`MessageStatusState` 收为五态 pending / sending / sent / read / failed，**删除** delivered 与 retrying（`lifecycleToMessageStatus` 对 delivered 返回 sent），`FlareMessageStatus` 删除 `bubbleOverlay` 变体。`MessageLike` 新增 `readSummary {readCount, unreadCount, total}`（SDK 的群已读摘要）；群聊本人消息在 sent / read 时以「N 人未读 / 全部已读」替代勾形，宿主监听 `readReceiptOpen` 时可点（`FlareMessageMeta`、`FlareMessageBubble`、`FlareMessageList` 新增该事件）。规则见 `spec/message-receipt-vectors.json`。
  - **分组**：`./contracts` 的分组函数改为读 `FlareMessageGroupingItem {id, senderId, atMs, surface}`，新增 `flareTimelineRows`（日期胶囊、未读分隔线、位置与呈现一次给出）与 `flareTimelineDateLabel`；撤回、删除、系统提示与 card ↔ 其他表面的切换都会断组，`FlareMessageRowPresentation` 新增 `tail`（只有 bubble 画尾角）。`FlareMessageList` 改用它，规则见 `spec/message-grouping-vectors.json`。
  - **多选**：`FlareMessageContentView` 新增 `selectionMode`；多选时内容区 `inert`，点整行任意处切换选中；自定义渲染器收到 `selectionMode: true`，Kit 内容组件经 `useFlareContentSelection()` 得知并禁用自身控件。
  - **无障碍**：消息行的读屏名改为「发送者，内容摘要，时间，状态或已读摘要」（`flareMessageAccessibilityLabel`）。已删除的消息（lifecycle mutation deleted）显示居中「消息已删除」。
  - **插件卡片**：`FlarePluginView` 渲染 `view.menuActions`（标题行末尾的 ⋯ 键，用 `FlareActionMenu`；embedded 时作为按钮排在动作之后）、分组 entries（组头「选项 · N 票 · P%」，新增 `flarePluginEntryGroupHeader`，`viewerId` 那一行带「我」）、`view.unavailableReason` 的七种原因文案（`pluginView.unavailable.*`，新增 `displayName` 作为前缀），unbound_copy 只读并注明「副本，仅供查看」。`FlarePluginDetailSheet` 新增 `viewerId`。
  - **新组件 `FlarePluginPage`**：插件 page 贡献的通用页面宿主（钱包等）：Screen 页头与返回、触屏下拉刷新、指针设备刷新键、内嵌 PluginView、「加载更多」（同一游标只请求一次），有文档页与 demo。
  - **插件页面的数据与动作**（`spec/plugin-view-vectors.json` 的 `rules.page`、`pageRows`、`pagePaging`、`pageFilters` 与同名四段）：
    - `FlarePluginPage` 新增必填的 `page: FlarePluginPageRef`（`{pluginId, page}`）；`view` 改为 `FlarePluginPageViewModel`，带 `data`。
    - 页面里执行的每个动作都发出 `action(id, FlarePluginPageActionPayload)`，载荷为 `{page, data?, row?, selection?, formValues?}`，在确认与表单之后。它就是 `invokePageAction` 的请求。
    - 新增 `filters` 与 `filter(values)`：rows 块列出的 select 输入画成 FilterTabs，「全部」在前。
    - 不可用的页面显示原因空态，只有 catalog_unreachable 带重试；页头保留宿主标题。
    - **删除** `openDetail`，页面视图没有详情。
  - **rows 的列表画法**：`FlarePluginView` 新增 `rowsLayout`（`table` 为默认，用于控制台；`list` 用于插件页面）。
    - 列表的每一项是徽标加第一格，其下是其余单元格（以「 · 」连接），行尾是动作键。
    - 两种画法都按 key 去重，保留第一次出现的行。
  - **收尾（四端对齐）**：
    - 刷新结束（`refreshing` 由真变假）也会忘掉已请求的游标，刷新回第一页拿到同一游标时「加载更多」不会一直转圈。
    - 行动作只有发起的那一行转圈，同一动作 id 的其余行禁用但不转。
    - `FlareFilterTabs` 新增 `enabled`（默认 true）：为假时整行变淡、每个标签禁用、不报告选择；页面筛选改用它，不再包 fieldset。
    - `FlareFilterTabs` 的 filled 行（md 与 sm）保持胶囊画出来的高度，命中区用 `::after` 补到 `layout.touchTarget`，滚动行以内距给出空间、负外距收回，版面不变高；粗指针下不再把胶囊撑到 48。grid 与 quiet 行不变。
  - **徽标**：entries 的条目与 rows 的行支持 `badge {text, tone}`，用 `FlareTag` 画；未知 tone 按 neutral（`flarePluginBadgeTone`）。
  - **多选上限**：choices 支持 `maxSelections`。草稿选满后，草稿以外的选项 `aria-disabled` 且变灰；提交要求不超过上限；页脚显示「最多选 {n} 项」。新增 `flarePluginChoiceCap`、`flarePluginChoiceCapped`、`flarePluginWithinCap`。
  - 新增纯函数 `flarePluginRowsOnce`、`flarePluginRowLines`、`flarePluginPageState`、`flarePluginPageFilters`、`flarePluginPageFilterValues`、`flarePluginPagePayload`，以及文案 `pluginView.all`、`pluginView.maxSelections`。
  - **红包第五版**：`FlareRedPacketCard` **删除** `amount` 与 `kindLabel`，新增 `kind`（拼手气、专属角标）与 `recipientName`（「给 某某」），`state` 改为 `FlareRedPacketCardState`（unopened / viewable / claimed / finished / expired / refunded；`flareRedPacketCardState` 由公开层与本人层得出），卡片永不显示金额。`FlareRedPacketOpenSheet` 新增 `canViewDetails`，notEligible 永不给详情入口。`FlareRedPacketDetail` 改为按 `viewerRole` 渲染服务端结果：新增 `details: FlareRedPacketDetailsView` 与 `designatedName`，**删除** `blessing`、`kindLabel`、`amount`、`amountNote`、`summary`、`note`；`FlareRedPacketClaim` 改为 `{id, name, avatar?, amountMinor, claimedAtMs, best}`。新增 `flareRedPacketAmountText` / `flareRedPacketMoney`（按 `currencyExponent` 整数运算）、`flareRedPacketDetailTexts`、`flareRedPacketTime` 等纯函数，规则见 `spec/red-packet-vectors.json`。
- 第七轮 Kit 小缺口（app 接线反馈）：
  - `FlareContactDetail` 新增 `primaryActionBusy`：宿主执行主操作（如发送好友申请）期间，主按钮以转圈代替图标、禁用并带 `aria-busy`，颜色不变；发消息、通话、资料行和页脚照常可用。`busy` 仍禁用全部。
  - `FlareContactPicker` 新增 `sending`（与 `FlareLocationPicker` 的 `sending` 同义）：单选时被点的那一行高亮转圈（`aria-busy`、`aria-selected`），多选时确认键转圈；各行与确认键禁用，取消、搜索和标签照常。清掉后单选忘掉那一行，多选保留已选供重发。
  - `./contracts` 新增 `flareLocationWebMapUrl(location, provider?)`（宿主自己打开地点时的网页地图地址：参数优先、其次内容、默认 osm；缺坐标、超范围或线上的 0, 0 返回 null）和 `flareLocationProviderFrom(value)`（`chat.location` 配置值转服务商：`amap` 去空白不区分大小写为高德，其余为 osm）。规则见 `spec/location-vectors.json` 的 `webMapUrl`、`providerFrom`。时间线的位置适配层改用后者读载荷的 provider。
  - `./utils` 新增 `createFlareBrowserLocationHost(options?)`：浏览器 / webview 的 `ensurePermission` 与 `requestCurrentLocation`。Permissions API 能答就照答；prompt 或答不上来时发起一次定位弹出授权框，只有拒绝算 false；非安全上下文或没有 geolocation 直接 false；授权那一步拿到的定位留给下一次定位。导入时不读 `navigator`。
- 第六轮验收修复（插件卡片详情入口、inset）：
  - `FlarePluginView` 卡片级「查看详情」：`view.detail` 为真、没有 entries 块在显示「查看全部」、可用、非 embedded、没有 rows 块，并且宿主监听了 `openDetail` 时，在动作区下方画整宽的 quiet 文字按钮（size sm，文案 `pluginView.detail`），点击发出不带 row 的 `openDetail`；`busy` / `busyActionId` 时禁用。投票、日程、任务、公告卡片因此能打开详情。
  - `FlarePluginViewInset` 新增 `sheetTop`（上 md、左右 lg、下不留），用于 PluginForm 上方的前言，两者之间只剩表单自己的 md。
  - `inset` 现在作用于所有状态：embedded 的内容（含不可用态），以及宿主留在面板里的卡片外壳（加在外壳外面）。不可用的 embedded 视图把标题显示为一行次要文字。
- 插件卡片结算信号：`FlarePluginView` 新增 `settleToken`（整数，宿主每完成一次动作加 1，并且先设好这次结果的 `error` / `formErrors`）。每次变化都结算：没有错误时关闭已提交的表单面板，乐观选中保留到新视图；有 `error` 时撤回乐观选中，表单留着并显示它；有 `formErrors` 时表单留着，表单携带的选中一并撤回。`busyActionId` 离开该动作仍作为兜底。宿主在同一帧里设上又清掉 `busyActionId` 时，只能靠 `settleToken` 结算。规则见 `spec/plugin-view-vectors.json` 的 `rules.settle` 和新增的 optimistic 场景。
- `FlarePluginView` 新增 `inset`（`FlarePluginViewInset`：`none` / `sheet`）：embedded 加 `inset="sheet"` 时，按底部面板留白（上 md、左右 lg、下 xl，与 `FlarePluginForm` 一致），直接放进 `FlareBottomSheet` 时不用再包一层。
- `FlarePluginDetailSheet` 新增 `actionError`、`formErrors`、`members`、`settleToken`，原样交给内嵌 PluginView。详情里的动作在面板内转圈、出错、收表单、结算，失败不会落到面板下面的卡片上。已有的 `error` 仍表示加载失败。
- `FlarePluginDetailSheet` 支持 detail 分页：
  - 视图带 `nextCursor` 时，在内嵌视图下方显示「加载更多」，点击发出 `loadMore(cursor)`。新增 prop `loadingMore`。
  - 已请求的页在游标换掉之前不会再请求；`loadingMore` 由真变假、`settleToken` 变化或 `actionError` 变为非空后允许重试。
  - `FlarePluginViewModel` 新增 `nextCursor`，rows 块新增 `filters`。
  - 新增纯函数 `flarePluginNextCursor`、`flarePluginFilterInputs`（`./contracts`，后者也从 `./admin` 导出）。管理页筛选栏只显示 `filters` 列出的输入，不带 filters 时显示全部输入。
- `FlareBottomSheet` 新增 `fill`（定高模式，同 `FlareModal` 的 `fill`）：面板占满整个 `maxHeight`，内容撑满剩余高度并自己滚动。新增 `useFlareSheetOwnHeader()`（`./composables`）：自带标题栏的内容在 setup 里声明后，fill 面板只把 `title` 当可及名称，不画第二个标题。`FlareLocationPicker`、`FlareContactPicker` 已声明。`FlarePluginForm` 的成员选择改用 fill。
- `FlareLocationPicker` 新增：
  - `sending`：发送键转圈并禁用，不会重复发送。
  - `ensurePermission`：返回 `Promise<boolean>`，每次定位前先等它；系统权限弹框的等待不计入 `locateTimeoutMs`，返回 false 时直接进入 denied。
  - previewUrl 的宽高按 `flareLocationPreviewSize`（新导出，`./contracts`）计算：逻辑尺寸乘屏幕倍率（限制在 1 到 2 之间）后取整，见 `spec/location-vectors.json` 的 `previewSize`。
- `FlareFriendRequest` 新增 `source`，`FlareNewFriendRequests` 把它画在验证消息下方单独一行（次要文本、单行省略）。
- `FlareContactDetail` 新增 `primaryActionLabel` 与 `primaryAction` 事件：给陌生人的主操作（如「添加到通讯录」）排在操作行首位，作为主按钮；此时「发消息」改为次要键。它不放进页脚的 `extraActions`。
- 「+」面板默认集去掉 poll，改为 image、camera、video、file、voice、location、card。投票改由插件提供；`FlarePollComposer`、`FlareVoteMessage` 保留，用于显示历史消息。
- `registerFlareMessages` 合并时复制子树，Kit 的文案树不再引用宿主的对象。
- `@flare-im/vue-ui/admin` 新增导出 `FlarePluginView`、`FlarePluginForm`、`FlarePluginDetailSheet` 和插件视图类型。
- 包的 `tsconfig.json` 打开 `noUnusedLocals`、`noUnusedParameters`。开了这两项的宿主现在可以直接编译 Kit 源码，清掉了 13 处未用到的局部变量和导入，`FlareRadioGroup` 的 `props` 是其中之一；`EnhancedComposer` 的 `v-model:richTitle` 保留。
- 插件卡片 v2：`FlarePluginView` 渲染核心 SDK 的 ResolvedPluginView v2——外壳与 Kit 业务卡片一致（宽 richCardWidth，标题行图标位 `icon`），块 text（`maxLines` 加「展开」）、fields、choices（单选点即提交、多选键名取块动作的 label、结果条 / 百分比 / 票数、打勾、「已结束」、乐观选中与失败撤回）、entries（「查看全部（total）」发 `openDetail`）、people、status、progress、time（本地时区格式化与倒计时）、divider、note、rows（控制台管理页：FlareDataTable、行动作、点行打开详情、`loadMore(cursor, source)`）；动作 `style`、`confirm`（Kit DangerConfirm）、`form`（底部面板里的 `FlarePluginForm`）。新增 prop `busyActionId`、`embedded`、`resolveUser`、`members`、`formErrors`；**破坏性**：`action` 改为 `(actionId, payload)`，payload 为 `{selection?, formValues?, row?}`。v1 视图照旧显示。
- 新增 `FlarePluginForm`（text、textarea 带计数，number，toggle，select 单选列表，datetime 用 Kit DatePicker 与 TimePicker，options 可增删的行，members 用 `FlareContactPicker`；客户端只查必填和长度，宿主 `errors` 优先）与 `FlarePluginDetailSheet`（加载中、出错重试、内嵌 PluginView）。新增 `FlarePluginViewModel` 等 v2 类型与 `flarePluginTimeText`、`flarePluginCountdown`、`flarePluginCheckForm`、`flarePluginFormValues`、`flarePluginIssueText`、`flarePluginFallbackName` 等纯函数（`./contracts`），规则见 `spec/plugin-view-vectors.json`。新增文案 `pluginView.*`、`pluginForm.*`。
- 位置：provider 为 osm 时，`FlareLocationMessage` 与 `FlareLocationPicker` 在静态图右下角显示「© OpenStreetMap contributors」（`location.osmAttribution`），amap 时不显示；`FlareLocationPicker` 新增 `provider`（默认 osm）。
- 位置：新增 `FlareLocationPicker`（选点面板内容：静态地图加中心点与「定位到当前位置」键、搜索框、首行为当前位置的地点列表、发送键）。定位、逆地址、周边搜索和静态图都由宿主回调提供（`requestCurrentLocation`、`reverseGeocode`、`searchNearby`、`previewUrl`），`initialLocation` 立即显示上次位置，`locateTimeoutMs`（默认 5000）后先用它；状态 locating / located / denied / searching / noResults / mapUnavailable。
- **破坏性**：`FlareLocationMessage` 的 `mapImage` 改名为 `snapshotUrl`，新增 `latitude`、`longitude`、`provider`（osm / amap）；没有静态图或加载失败时画地图底纹加中心点；不监听 `open` 时按服务商链接到 OpenStreetMap 或高德网页地图（`spec/location-vectors.json`），不再链接 Google 地图。新增 `flareLocationMapLinks`、`flareLocationCoordinateLabel`、`flareLocationDistanceLabel` 与类型 `FlareLocationProvider` / `FlareLocationCoordinate` / `FlareLocationAddress` / `FlareLocationPlace` / `FlareLocationValue`（`./contracts`）。
- 名片：新增 `FlareContactPicker`（分组标签、搜索、超过 60 行开窗的列表、空态，自己的行带「（我）」；单选点一行即 `select`，多选由「确定」回传，按勾选顺序）与 `FlareContactPickerEntry`、`FlareContactPickerGroup`、`matchesFlareContactPickerEntry`。`FlareContactMessage` 新增 `userId`，`open` 回传它；不监听时只展示，不画箭头。
- `MessageList`、`MessageBubble`、`MessageContentView` 新增 `cardOpen`（消息 ID、用户 ID）与 `locationOpen`（消息 ID、`FlareLocationValue`）；时间线把线上的 0, 0 当作没有坐标。
- 「+」面板默认集改为 image、camera、video、file、voice、location、card、poll（`FLARE_DEFAULT_COMPOSER_ACTION_IDS`）。
- 图标 `locate`（注册表最后一项，共 108 个，Lucide `LocateFixed`）：选点面板「定位到当前位置」键的准星，与地图钉 `location` 区分。新增文案 `location.*`、`contactPicker.*`。
- 输入栏：`FlareComposerCapabilities` 新增 `availableToolIds`（`FlareComposerToolId`：`emoji` / `mention` / `voice` / `image` / `richText` / `attachments`，`attachments` 即「+」按钮），不传时全部显示，传了只显示列出的工具，语义与 Flutter 一致；收回某个工具时同时关掉它打开的面板，草稿保留，`richMode` 也不再呈现。新增 `composerToolAvailable`、`FLARE_COMPOSER_TOOL_IDS`（`./contracts`）。
- 「+」面板默认集改为内置功能 image、video、file、voice、card、poll（图标 image / video / file / mic / card / poll），去掉 location 与 contact；`FlareComposer` 与 `FlareComposerActionPanel` 共用 `FLARE_DEFAULT_COMPOSER_ACTION_IDS` / `FLARE_COMPOSER_ACTION_ICONS`。**破坏性**：`FlareComposerAction.label` 改为可选，不传时按 id 取 Kit 文案（`labelComposerActions`、`FLARE_COMPOSER_ACTION_LABEL_KEYS`，新增 `composer.poll`）；新增可选 `kind`（`FlareComposerActionKind`：feature / plugin）。
- 图标 `plugin`（注册表最后一项，共 107 个，Lucide `Puzzle`）：「+」面板里图标名不在注册表里的项画它（`resolveComposerActionIcon`）。
- 新增 `FlareFilterBar`、`FlareDescriptionList`、`FlareCodeBlock`、`FlareTag` 与类型 `FlareDescriptionItem` / `FlareDescriptionLabelPlacement` / `FlareDescriptionValue`（`./components`）、`FlareConfirmReason` / `FlareConfirmInput` 与 `confirmReasonBytes`（`./contracts`）：控制台查询栏、详情描述列表、原始报文代码块与状态标签；`FlareDataTablePagination.total` 可省略并新增 `hasNext`（游标分页）；`FlareDangerConfirm` / `useFlareConfirm` 新增 `reason` 与 `confirmPhrase`，`confirm` 上报 `{ reason }` 并交给 `action`；`FlareConfirmRequest` 新增 `id`；`FlareStatusBanner` 新增 `title`、`dismissible` 与 `dismiss` 事件；`FlareNavigationItem.href` 让导航项成为链接（修饰键点击交给浏览器，href 过新增的 `safeNavigationHref`）。详见仓库根 CHANGELOG。
- 新增 `FlareDataTable`、`FlarePermissionTree` 与类型 `FlareDataTableColumn` / `FlareDataTablePagination` / `FlareDataTableSort` / `FlarePermissionNode`（`./components`）：控制台数据表格（排序 / 分页只上报意图、跨页三态多选与批量工具条、列设置、窄容器堆叠）与三态权限树（只接叶子权限码、搜索保留祖先、WAI-ARIA 树键盘）。详见仓库根 CHANGELOG。
- 新增 `FlareMetricTile`、`FlareChartCard` 与类型 `FlareChartPoint`（`./components`）：仪表盘指标卡与柱状 / 折线图卡片，纯 SVG、只用 token，数值同时以文字提供。详见仓库根 CHANGELOG。
- 图片、视频、文件保存后，下载键变成「在文件夹中显示」；宿主发现文件被删后传回 idle，键回到下载。收发两侧的消息时间都在右侧。详见仓库根 CHANGELOG。
- 新增 `useMessageMediaSaves`（宿主只接 save / isSaved / reveal）；`FlareFileMessage` 新增 `reveal` 事件，`VideoPlayerModal` 新增 `saved` + `reveal`；`MessageMediaDownloadUiState` 从 `./contracts` 导出。
- **许可证由 MIT 变更为 Apache-2.0。** 已发布的 1.0.5 及更早版本仍按 MIT 授权，
  本次变更仅对之后的版本生效。Apache-2.0 含显式专利授权条款。

## 1.0.5

- 修正 README 引入说明：改为从公共仓库/GitHub 引入，不再是 monorepo 本地路径。
- 修正 README 内指向仓库其他目录的相对链接（发布产物中为死链），改为 GitHub 绝对地址。

## 1.0.4

首个公开发布版本。

### 组件文案可覆盖
- 组件不再把界面语言写死：默认文案为中文，宿主可整体覆盖。
- Android 新增 `FlareStrings` 环境值，用 `CompositionLocalProvider` 一处覆盖；
  取值方式与 `flareColors()` 一致，组件内无需逐层传参。
- Flutter 沿用该端既有惯例（构造默认值 / `?? 回退` / `labels`），补齐尚未可覆盖的项。
- 两端日期组件的星期名与年月标题改用各自框架的区域数据，随宿主 locale 自动切换。
