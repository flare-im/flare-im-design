import 'package:flutter/widgets.dart';

/// 组件内联文案（无障碍标签、状态提示、空态等）。
///
/// 这些串原先直接写死在组件 build 里，宿主无法覆盖——对一个跨端组件库而言等于把
/// 界面语言焊死。改为环境值后默认仍是中文，需要其他语言的宿主在根部覆盖一次即可：
///
/// ```dart
/// FlareStringsScope(
///   strings: const FlareStrings().copyWith(send: 'Send'),
///   child: const MyApp(),
/// )
/// ```
///
/// 与 Android 的 `FlareStrings` / `LocalFlareStrings` 字段一一对应，方便两端对照。
/// 已有 `FlareXxxLabels` 参数的组件不受影响，两者可共存：组件优先用宿主传入的
/// labels，未传时回落到这里。
@immutable
class FlareStrings {
  /// The legacy labels object uses this value as its const default. Components
  /// treat that default as "use the environment string", while an explicit
  /// different label still wins.
  static const groupDetailDiscoverableDefault = '允许搜索到本群';

  const FlareStrings({
    this.scanAllowAddByQr = "扫码添加我",
    this.scanOpenExternal = "使用浏览器打开",
    this.scanRetryable = "暂时无法获取扫码信息，请重试",
    this.reauthFailed = "验证未完成，请重试",
    this.reauthTitle = "验证身份",
    this.reauthDestination = "验证方式",
    this.reauthCode = "验证码",
    this.reauthSendCode = "发送验证码",
    this.reauthResendIn = "重新发送（{seconds}秒）",
    this.reauthUnavailable = "没有可用的验证方式",
    this.scanContinueLogin = "登录后继续",
    this.scanProvidedBy = "由 {name} 提供",
    this.scanLoginRequired = "登录后继续处理扫码结果",
    this.scanForeignCode = "这是其他应用或环境的二维码",
    this.scanText = "二维码内容",
    this.scanExternalLink = "外部链接",
    this.scanPending = "申请已提交",
    this.scanUnknown = "操作结果待确认",
    this.scanTitle = "扫一扫",
    this.scanAlbum = "从图片识别",
    this.scanPaste = "粘贴",
    this.scanTorchOn = "打开手电筒",
    this.scanTorchOff = "关闭手电筒",
    this.scanChooseCode = "选择二维码",
    this.scanPreparing = "正在准备相机…",
    this.scanLive = "将二维码放入画面",
    this.scanLowLight = "光线较暗，可打开手电筒",
    this.scanLocked = "已识别",
    this.scanChoosing = "发现多个二维码，请点选要识别的码",
    this.scanPaused = "扫描已暂停",
    this.scanImageDecoding = "正在识别图片…",
    this.scanImageError = "图片识别失败，请重试或选择其他图片",
    this.scanNoCodeInImage = "图片中没有二维码",
    this.scanRescan = "重新扫描",
    this.scanNoCamera = "此设备没有可用相机",
    this.scanInsecureContext = "相机需要安全连接，请选择图片",
    this.scanCameraBusy = "视频通话正在使用相机",
    this.scanCameraError = "相机暂不可用，请重试或选择图片",
    this.scanNotInviteCode = "这不是邀请码，请扫描邀请二维码",
    this.scanResult = "识别结果",
    this.scanUpgradeRequired = "请更新应用后使用此操作",
    this.scanSaveCode = "保存二维码",
    this.scanShareCode = "分享二维码",
    this.scanCodeExpired = "二维码已过期，请刷新",
    // 通话
    this.microphone = '麦克风',
    this.camera = '摄像头',
    this.flipCamera = '翻转',
    this.speaker = '扬声器',
    this.hangUp = '挂断',
    this.callWaitingAnswer = '等待对方接受邀请…',
    this.callDockWaiting = '等待接听',
    this.callEnded = '通话已结束 · {duration}',
    this.callAnswerAudio = '语音接听',
    this.callDecline = '拒接',
    this.callEncrypted = '端到端加密',
    this.callYou = '我',
    this.callRedial = '重拨',
    this.callMaxParticipants = '最多 {count} 人同时通话',
    this.callInterrupted = '通话中断',
    this.callCalling = '正在呼叫…',
    this.callSwapVideo = '互换画面',
    this.callRinging = '对方响铃中…',
    this.callConnected = '已接通',
    this.callReconnecting = '网络不稳定，正在重连…',
    this.callReconnectingShort = '正在重连',
    this.callFailed = '通话连接失败',
    this.callReturn = '返回通话', // en: Return to call
    this.callMinimize = '最小化', // en: Minimize
    this.callExpand = '展开', // en: Expand
    this.callCollapse = '收起', // en: Collapse
    this.callPeerMuted = '对方已静音', // en: Peer muted
    this.callSwitchToVideo = '切换到视频', // en: Switch to video
    // 输入区
    this.send = '发送',
    this.cancelReply = '取消回复',
    // 空态
    this.noContacts = '暂无联系人', // en: No contacts yet
    this.noResults = '未找到结果',
    this.noMessages = '暂无消息',
    this.noContent = '暂无内容',
    // 通用动作
    this.close = '关闭',
    this.drawerLabel = '侧边面板', // en: Side panel
    this.modalLabel = '对话框', // en: Dialog
    this.closePreview = '关闭预览', // en: Close preview
    this.imagePreviewPrevious = '上一张', // en: Previous image
    this.imagePreviewNext = '下一张', // en: Next image
    this.imagePreviewPosition = _imagePreviewPosition, // en: {index} of {count}
    this.delete = '删除',
    this.report = '举报',
    this.manage = '管理',
    this.selectAll = '全选',
    this.retry = '重试',
    this.save = '保存',
    this.loadMore = '加载更多',
    this.unread = '未读',
    this.pluginFileChoose = '选择文件', // en: Choose file
    this.pluginFileSelected = '等待上传完成', // en: Waiting for upload
    this.pluginFileUploading = '上传中', // en: Uploading
    this.pluginFileUploaded = '已上传', // en: Uploaded
    this.pluginFileFailed =
        '上传未完成，请重试或重新选择', // en: Upload is incomplete. Retry or choose another file
    this.pluginFileReplace = '替换', // en: Replace
    this.pluginFileRemove = '移除', // en: Remove
    this.pluginFilePreview = '预览', // en: Preview
    this.pluginFileRejected =
        '请选择符合格式与大小限制的文件', // en: Choose a file within the allowed format and size limits
    this.loading = '加载中',
    this.messagePending = '等待发送',
    this.messageSending = '发送中',
    this.messageSent = '已发送',
    this.messageRead = '已读',
    this.messageFailed = '发送失败',
    this.messageReadSummaryUnread = '{count} 人未读',
    this.messageReadSummaryAllRead = '全部已读',
    this.messageSendFailedRetry = '发送失败，重试',
    this.messageDeleted = '消息已删除',
    this.messageEdited = '已编辑',
    this.messageReadOnce = '仅可查看一次',
    this.messageBurnAfterRead = '阅后即焚',
    this.messageExpired = '已过期',
    // 消息操作
    this.addReaction = '添加表情回复',
    this.readReceipt = '已读回执',
    this.readTab = _readTab,
    this.unreadTab = _unreadTab,
    this.noReadersYet = '还没有人读过',
    this.everyoneHasRead = '所有人都已读',
    this.selectedSuffix = '已选',
    this.forwardEach = '逐条转发',
    this.forwardMerged = '合并转发',
    this.messageBatchPin = '置顶', // en: Pin
    this.messageBatchPinSelf = '仅自己置顶', // en: Pin for me
    this.messageBatchClear = '清除选择', // en: Clear selection
    this.messageBatchUnforwardable =
        '{count} 条不支持转发', // en: {count} messages can't be forwarded
    this.messageBatchUnforwardableOne =
        '{count} 条不支持转发', // en: {count} message can't be forwarded
    this.messageBatchExit = '退出多选', // en: Exit multi-select
    // 提及
    this.searchMembers = '搜索成员',
    this.everyone = '所有人',
    this.notifyEveryone = '通知所有成员',
    this.noMatchingMembers = '没有匹配的成员',
    // 快捷短语
    this.quickPhrases = '快捷短语',
    this.viewAll = _viewAll,
    // 正在输入 / 新消息
    this.typing = '正在输入…',
    this.typingOne = _typingOne,
    this.typingMany = _typingMany,
    this.newMessages = _newMessages,
    this.scrollToLatest = '回到最新', // en: Back to latest
    // 名片 / 群通话
    this.sendMessage = '发消息',
    this.groupCall = '群通话',
    this.joinedCount = _joinedCount,
    this.selfSuffix = _selfSuffix,
    // 转发选择
    this.forwardTo = '转发给',
    this.searchConversations = '搜索会话',
    this.noMatchingConversations = '没有匹配的会话',
    this.selectedCount = _selectedCount,
    // 群公告
    this.groupAnnouncement = '群公告',
    this.collapse = '收起',
    this.expand = '展开',
    // 红包
    this.packetFinished = '已被领完',
    this.packetTapToClaim = '领取红包',
    this.packetBrand = 'Flare 红包',
    this.packetBusy = '处理中…',
    this.packetUnavailable = '暂不可用',
    this.packetStateClaimed = '已领取',
    this.packetStateExpired = '已过期',
    this.packetKindLucky = '拼手气红包',
    this.packetKindNormal = '普通红包',
    this.packetKindExclusive = '专属红包',
    this.packetKindPicker = '红包类型',
    this.packetFromSender = _packetFromSender,
    this.packetOpenAction = '開',
    this.packetMissed = '手慢了，红包派完了',
    this.packetExpiredNotice = '红包已过期',
    this.packetNotEligible = '你不能领取这个红包',
    this.packetOpenFailed = '没有领到，请重试',
    this.packetViewDetails = '查看领取详情',
    this.packetViewResult = '查看结果',
    this.packetRefundNotice = '未领取的红包将于 24 小时后退回',
    this.packetGroupMembers = '本群共 {count} 人',
    this.packetCountLimit = '最多可发 {n} 个红包',
    this.packetClaimPendingReview = '红包已存入钱包；原操作仍待确认，可在下方查看。',
    this.packetCountUnit = '个',
    this.packetChooseRecipient = '请选择发给谁',
    this.packetSend = '发红包',
    this.packetBestLuck = '手气最佳',
    this.packetNoClaims = '暂无人领取',
    this.packetClaims = '领取记录',
    this.packetDetailTitle = '红包详情',
    this.packetView = '查看红包',
    this.packetRefunded = '已退回',
    this.packetBadgeLucky = '拼手气',
    this.packetBadgeLuckyShort = '拼',
    this.packetBadgeExclusive = '专属',
    this.packetForRecipient = '给 {name}',
    this.packetNotEligibleName = '仅 {name} 可领取',
    this.packetDeposited = '已存入钱包',
    this.packetSummarySender =
        '已领取 {claimed}/{shares} 个，共 {claimedMoney}/{totalMoney}',
    this.packetSummaryCompleted = '{shares} 个红包共 {totalMoney}，{duration}被抢光',
    this.packetSummaryCount = '已领取 {claimed}/{shares} 个',
    this.packetRefundAt = '未领取部分将于 {time} 退回',
    this.packetRefundedNote = '已退回 {money} · {time}',
    this.packetDurationSeconds = '{n} 秒',
    this.packetDurationMinutes = '{n} 分钟',
    this.packetDurationHours = '{n} 小时',
    this.packetDurationDays = '{n} 天',
    // 通话记录卡片（FlareCallRecordCard）
    this.callRecordVoice = '语音通话',
    this.callRecordVideo = '视频通话',
    this.callRecordWaitingAnswer = '等待对方接听',
    this.callRecordIncoming = '邀请你通话',
    this.callRecordGroupRinging = '群通话呼叫中',
    this.callRecordInCall = '通话中',
    this.callRecordGroupOngoing = '群通话进行中 · {n} 人',
    this.callRecordGroupInProgress = '群通话进行中',
    this.callRecordDuration = '通话时长 {duration}',
    this.callRecordGroupEndedDuration = '群通话已结束 · 时长 {duration}',
    this.callRecordGroupEnded = '群通话已结束',
    this.callRecordCancelledByYou = '已取消',
    this.callRecordCancelledByCaller = '对方已取消',
    this.callRecordDeclinedByPeer = '对方已拒绝',
    this.callRecordDeclinedByYou = '已拒绝',
    this.callRecordNoAnswer = '对方未接听',
    this.callRecordMissed = '未接听',
    this.callRecordPeerBusy = '对方忙线中',
    this.callRecordMissedBusy = '忙线未接听',
    this.callRecordUnavailable = '通话不可用',
    this.callRecordFailed = '通话失败',
    this.callRecordJoin = '加入',
    this.callRecordCallBack = '回拨',
    this.callRecordConfirmCallBack = '确认回拨此通话？',
    // 已读名单的纯文字标签（无摘要人数）、状态与分页；红包已退回；「我」页菜单；合并转发记录（*One 是复数 one 形态，flarePlural 选用）；指针菜单读取中
    this.readReceiptRead = '已读',
    this.readReceiptUnread = '未读',
    this.readReceiptLoadFailed = '名单读取失败',
    this.readReceiptUnavailable = '这条消息的已读名单不可查看',
    this.readReceiptLoadMore = '加载更多',
    this.readReceiptLoadMoreFailed = '加载失败，点按重试',
    this.packetRefundedNotice = '红包已退回',
    this.meMenuMoments = '圈子',
    this.meMenuReports = '我的举报',
    this.meMenuInvite = '我的邀请',
    this.meMenuSettings = '设置',
    this.meMenuPluginFallback = '插件',
    this.forwardRecordTitle = '合并转发',
    this.forwardRecordTotal = '共 {count} 条消息',
    this.forwardRecordTotalOne = '共 {count} 条消息',
    this.forwardRecordMore = '还有 {count} 条消息…',
    this.forwardRecordMoreOne = '还有 {count} 条消息…',
    this.forwardRecordViewDetails = '点击查看详情',
    this.forwardRecordUnknownSender = '未知发送者',
    this.forwardRecordEmpty = '暂无转发内容',
    this.forwardRecordCountSuffix = '（{count} 条）',
    this.forwardRecordCardLabel = '{title}，{subtitle}',
    this.pluginViewVotesOne = '{count} 票',
    this.myInviteCountOnlyOne = '{count} 人',
    this.messageMenuLoading = '正在读取…',
    // 位置选点与名片选择
    this.locationTitle = '位置',
    this.locationSend = '发送',
    this.locationLocateMe = '定位到当前位置',
    this.locationLocating = '正在定位…',
    this.locationDenied = '无法获取定位，可以搜索地点',
    this.locationSearchPlaceholder = '搜索地点',
    this.locationNoResults = '附近没有找到地点',
    this.locationMapUnavailable = '地图暂不可用',
    this.locationOpenInMaps = '在地图中打开',
    this.locationCurrent = '当前位置',
    this.locationCardPlace = '位置', // en: Location
    this.contactPickerTitle = '选择联系人',
    this.contactPickerFriends = '好友',
    this.contactPickerGroupMembers = '群成员',
    this.contactPickerSearch = '搜索',
    this.contactPickerEmpty = '没有联系人',
    this.contactPickerSelfSuffix = '（我）',
    // 插件卡片 v2、位置署名
    this.locationOsmAttribution = '© OpenStreetMap contributors',
    this.pluginViewSubmit = '提交',
    this.pluginViewCopyReference = '复制{label}',
    this.pluginViewEnded = '已结束',
    this.pluginViewDeadlinePassed = '已截止',
    this.pluginViewSeeAll = '查看全部（{count}）',
    this.pluginViewDetail = '查看详情',
    this.pluginViewMore = '更多操作',
    this.pluginViewUnknownStatus = '未知状态',
    this.pluginViewOffline = '网络不可用，显示的是上次读取的内容',
    this.pluginViewAvailableOnline = '联网后可用',
    this.pluginViewLoadFailedTitle = '没有读到内容',
    this.pluginViewNoOptions = '暂无可选项',
    this.pluginViewNoOptionsHelp = '暂时无法选择，请稍后再试',
    this.pluginViewUploading = '正在上传 {done}/{total}',
    this.pluginViewGroupCommon = '常用',
    this.pluginViewGroupRecords = '记录与设置',
    this.pluginViewDone = '完成',
    this.pluginViewEndOfList = '没有更多了',
    this.pluginViewReferences = '单号与凭据',
    this.pluginViewFilterEmpty = '这个筛选下没有记录',
    this.pluginViewClearFilter = '清除筛选',
    this.pluginViewMe = '我',
    this.pluginViewUnavailableDisabled = '插件已停用',
    this.pluginViewUnavailableNotInstalled = '插件未安装',
    this.pluginViewUnavailableNoPermission = '没有使用该插件的权限',
    this.pluginViewUnavailableUnsupportedPlatform = '该插件不支持此设备',
    this.pluginViewUnavailableIncompatibleVersion = '请更新应用后查看',
    this.pluginViewUnavailableCatalogUnreachable = '暂时无法加载，请稍后再试',
    this.pluginViewUnavailableUnboundCopy = '副本，仅供查看',
    this.pluginPageRefresh = '刷新',
    this.pluginViewMaxSelections = '最多选 {n} 项',
    this.pluginViewAll = '全部',
    this.accountTransactions = '交易记录',
    this.accountEmpty = '暂无交易记录',
    this.accountEmptyDescription = '收支明细会显示在这里',
    this.accountInformation = '账户说明与规则',
    this.accountOtherWallets = '其他钱包',
    this.accountEntryDetails = '交易详情',
    this.accountEntryId = '记录编号',
    this.accountType = '类型',
    this.accountToday = '今天',
    this.accountYesterday = '昨天',
    this.walletSetupTitle = '开通钱包',
    this.walletSetupBody = '开通后可充值、提现、收付款和查看账单',
    this.realnamePhotosNeeded = '还差 {count} 张照片',
    this.realnamePhotosNeededOne = '还差 {count} 张照片',
    this.accountOtherEntries = '其他记录',
    this.accountShowBalance = '显示余额',
    this.accountHideBalance = '隐藏余额',
    this.accountBalanceHidden = '余额已隐藏',
    this.accountDayFormat = 'M月d日',
    this.accountDayYearFormat = 'y年M月d日',
    this.pluginViewEmpty = '暂无记录',
    this.pluginViewLoading = '正在加载',
    this.pluginViewLoadMore = '加载更多',
    this.pluginFormMoneyRange = '金额范围：{min}–{max} {currency}',
    this.pluginViewStepPosition = '第 {index} 步，共 {count} 步',
    this.pluginViewUnavailableUpgradeRequired = '更新应用后查看',
    this.pluginUpgradeAction = '去更新',
    this.pluginUpgradeNotAvailable = '当前版本暂不支持，新版本发布后可用',
    this.pluginUpgradeBadge = '需更新',
    this.pluginUpgradeTitle = '需要更新应用',
    this.pluginUpgradeDescription = '此内容需要更新到新版本后才能使用',
    this.pluginViewQrExpired = '二维码已失效',
    this.pluginViewQrRefresh = '刷新二维码',
    this.pluginViewStepPending = '未开始',
    this.pluginViewStepCurrent = '进行中',
    this.pluginViewStepDone = '已完成',
    this.pluginViewStepFailed = '未通过',
    this.pluginViewTrendUp = '上升',
    this.pluginViewTrendDown = '下降',
    this.pluginViewTrendFlat = '持平',
    this.pluginViewImageUnavailable = '图片无法显示',
    this.pluginFormatSeconds = '{n} 秒',
    this.pluginFormatCountUnits = '4:万|8:亿',
    this.pluginFormChooseImage = '选择图片',
    this.pluginFormCaptureDocument = '拍摄证件',
    this.pluginFormDocumentFront = '证件正面',
    this.pluginFormDocumentBack = '证件反面',
    this.pluginFormDocumentHolding = '手持证件',
    this.capabilityConsentTitle = '「{plugin}」想要使用',
    this.capabilityConsentPurpose = '用途',
    this.capabilityConsentAllowOnce = '仅本次允许',
    this.capabilityConsentAllowAlways = '始终允许',
    this.capabilityConsentDeny = '不允许',
    this.capabilityConsentNote = '可以随时在设置里撤销授权',
    this.capabilityDocumentCapture = '相机，用于拍摄证件',
    this.capabilityPaymentConfirmation = '付款，每次付款都需你确认',
    this.capabilityLocationCoarse = '你的大致位置（仅本次）',
    this.capabilityLocationFine = '你的精确位置（仅本次）',
    this.capabilityCamera = '相机',
    this.capabilityMicrophone = '麦克风',
    this.capabilityRtcSession = '语音和视频通话',
    this.capabilityGeneric = '设备上的一项能力',
    this.documentCaptureHintFront = '将证件人像面放入框内',
    this.documentCaptureHintBack = '将证件国徽面放入框内',
    this.documentCaptureHintHolding = '手持证件，人脸与证件都要清晰',
    this.documentCaptureShoot = '拍摄',
    this.documentCaptureRetake = '重拍',
    this.documentCaptureUse = '使用照片',
    this.documentCaptureHintGlare = '避免反光和遮挡',
    this.documentSlotTapToCapture = '点击拍摄',
    this.documentSlotUploadFailed = '上传失败，点按重试',
    this.documentSlotUploading = '正在上传 {percent}%',
    this.documentSlotCaptured = '已拍摄',
    this.documentSlotCapturedRetake = '已拍摄，点按重拍',
    this.documentCaptureFromAlbum = '相册',
    this.documentCaptureProcessing = '正在处理',
    this.documentCaptureCameraUnavailable = '无法使用相机，可从相册选择',
    this.documentCaptureTooLarge = '照片超过 5 MB，请换一张',
    this.documentCaptureFailed = '没有处理成功，请重拍',
    this.documentCaptureFormat = '只支持 JPG 和 PNG',
    this.documentCaptureNotAccepted = '这里不接受照片，请联系服务提供方',
    this.paymentConfirmationTitle = '确认付款',
    this.paymentConfirmationPayee = '收款方',
    this.paymentConfirmationItem = '付款说明',
    this.paymentConfirmationOrder = '订单号',
    this.paymentConfirmationRequestedBy = '由「{plugin}」发起',
    this.paymentConfirmationExpiresIn = '{time} 内有效',
    this.paymentConfirmationExpired = '付款已过期',
    this.paymentConfirmationInvalid = '订单金额无法识别，不能付款',
    this.pluginBundleOpening = '正在打开…',
    this.pluginBundleUnavailable = '页面暂时无法打开',
    this.pluginBundleCrashed = '页面意外停止',
    this.pluginBundleCrashedHint = '重新加载后可以继续使用',
    this.pluginBundleReload = '重新加载',
    this.pluginBundleClosed = '页面已关闭',
    this.pluginBundleExternalTitle = '打开外部链接',
    this.pluginBundleExternalMessage = '将在浏览器中打开以下地址，请确认来源可信。',
    this.pluginBundleExternalOpen = '打开',
    this.pluginBundleCopied = '已复制',
    this.pluginBridgeErrorInvalidEnvelope = '请求格式不正确',
    this.pluginBridgeErrorUnsupportedBridge = '当前版本不支持该页面',
    this.pluginBridgeErrorNotReady = '页面还没准备好',
    this.pluginBridgeErrorMethodNotFound = '不支持该操作',
    this.pluginBridgeErrorInvalidParams = '请求参数不正确',
    this.pluginBridgeErrorPayloadTooLarge = '请求内容过大',
    this.pluginBridgeErrorPermissionDenied = '没有权限执行该操作',
    this.pluginBridgeErrorRateLimited = '操作太频繁，请稍后再试',
    this.pluginBridgeErrorCancelled = '已取消',
    this.pluginBridgeErrorGestureRequired = '请先点按页面再试',
    this.pluginBridgeErrorQuotaExceeded = '存储空间已满',
    this.pluginBridgeErrorNotFound = '找不到要打开的内容',
    this.pluginBridgeErrorUnavailable = '暂时不可用，请稍后再试',
    this.pluginBridgeErrorTimeout = '请求超时，请重试',
    this.pluginBridgeErrorOperationFailed = '操作失败',
    this.pluginBridgeErrorRevoked = '页面已被停用',
    this.pluginBridgeErrorInternal = '出现问题，请稍后再试',
    this.paymentConfirmationConfirm = '确认付款',
    this.paymentConfirmationVerifying = '正在验证身份…',
    this.paymentConfirmationInsufficient = '余额不足，还差 {amount}',
    this.paymentConfirmationTopUp = '去充值',
    this.paymentConfirmationStartAgain = '重新发起',
    this.pinInputProgress = '{label}，已输入 {count} 位',
    this.pluginProtectedMediaReason = '查看原因',
    this.pluginProtectedMediaNotice = '查看受保护材料需要说明原因，操作会留下审计记录。',
    this.pluginProtectedMediaOwnNotice = '仅你本人可查看，图片不会保存到设备。',
    this.pluginProtectedMediaView = '查看',
    this.pluginProtectedMediaTapToView = '{label}，点按查看',
    this.pluginProtectedMediaHide = '隐藏',
    this.pluginProtectedMediaUnavailable = '无法显示，请重试',
    this.pluginProtectedMediaNotPreviewable = '此类文件不能在这里预览',
    this.pluginLocationLocate = '获取位置',
    this.pluginLocationRelocate = '重新获取',
    this.pluginLocationClear = '清除',
    this.pluginLocationLocating = '正在获取位置',
    this.pluginLocationEmpty = '尚未获取位置',
    this.pluginLocationCoarse = '大致位置',
    this.pluginLocationFine = '精确位置',
    this.pluginLocationAccuracy = '精度约 {m} 米',
    this.pluginViewVotes = '{count} 票',
    this.pluginViewRemaining = '剩余 {time}',
    this.pluginViewDateTimeFormat = 'M月d日 HH:mm',
    this.pluginViewDateTimeYearFormat = 'y年M月d日 HH:mm',
    this.pluginFormRequired = '必填',
    this.pluginFormTooLong = '超出长度',
    this.pluginFormOutOfRange = '超出范围',
    this.pluginFormTooFewItems = '至少 {n} 项',
    this.pluginFormTooManyItems = '最多 {n} 项',
    this.pluginFormDuplicateItem = '不能重复',
    this.pluginFormInvalid = '格式不正确',
    this.select = '选择',
    this.selectDate = '选择日期',
    this.selectTime = '选择时间',
    this.packetFieldTotal = '总金额',
    this.packetFieldEach = '单个金额',
    this.packetFieldAmount = '金额',
    this.packetFieldCount = '红包个数',
    this.packetCountPlaceholder = '填写个数',
    this.packetFieldRecipient = '发给谁',
    this.packetGreetingLabel = '祝福语',
    this.packetDefaultGreeting = '恭喜发财，大吉大利',
    this.packetSubmit = '塞钱进红包',
    this.packetPayTitle = '确认付款',
    this.packetPayMethod = '支付方式',
    this.packetPayConfirm = '确认支付',
    this.packetInsufficient = '余额不足',
    // 命令 / 翻译 / 名片码
    this.commands = '命令',
    this.noMatchingCommands = '没有匹配的命令',
    this.translating = '翻译中…',
    this.translatedBy = _translatedBy,
    this.translated = '已翻译',
    this.hideOriginal = '隐藏原文',
    this.showOriginal = '显示原文',
    this.scanToAddMe = '扫一扫加我',
    // 录音 / 投票
    this.cancel = '取消',
    this.releaseToCancel = '松开取消',
    this.voiceRecordingCancel = '取消录音', // en: Cancel recording
    this.voiceRecordingSend = '发送语音', // en: Send voice message
    this.conversationRowDraft = '[草稿] ',
    this.conversationRowMention = '[@我] ',
    this.createPoll = '发起投票',
    this.pollQuestionHint = '请输入问题',
    this.pollOptionHint = _pollOptionHint,
    this.removeOption = '删除选项',
    this.addOption = '添加选项',
    this.allowMultiple = '允许多选',
    this.submitPoll = '创建投票',
    this.chatBackground = '聊天背景',
    this.chatReactionFailed = '表情回应失败', // en: Reaction failed
    // 步进 / 日历
    this.decrease = '减少',
    this.increase = '增加',
    this.previousMonth = '上个月',
    this.nextMonth = '下个月',
    this.yearMonth = _yearMonth,
    this.ratingStars = _ratingStars, // en: {count} stars
    // 朋友圈
    this.unlike = '取消赞',
    this.like = '赞',
    this.comment = '评论',
    this.changeCover = '换封面',
    this.post = '发表',
    this.momentTextHint = '这一刻的想法…',
    this.addImage = '添加图片',
    this.pickLocation = '所在位置',
    this.pickVisibility = '谁可以看',
    this.more = '更多',
    this.searchViewMore = '查看更多', // en: See more
    this.momentActions = '动态操作', // en: Moment actions
    this.removeImage = '移除图片', // en: Remove image
    // 语音转文字 / 表情贴纸
    this.hideTranscript = '隐藏文字',
    this.showTranscript = '转文字',
    this.recent = '最近',
    this.searchEmoji = '搜索表情',
    this.noMatchingEmoji = '没有匹配的表情',
    this.emptyStickerPack = '该表情包暂无贴纸',
    this.sticker = '贴纸',
    // 加号面板
    this.actionImage = '图片',
    this.actionCamera = '拍摄',
    this.actionFile = '文件',
    this.actionLocation = '位置',
    this.actionCard = '名片',
    this.actionVote = '投票',
    this.actionTask = '任务',
    this.actionSchedule = '日程',
    this.actionVideo = '视频',
    this.actionLink = '链接',
    this.actionAnnouncement = '公告',
    this.actionNotification = '通知',
    this.actionMiniProgram = '小程序',
    this.actionTranslate = '翻译',
    // 来电
    this.incomingVideoCall = '邀请你视频通话',
    this.incomingVoiceCall = '邀请你语音通话',
    this.reject = '拒绝',
    this.accept = '接听',
    // 通用
    this.back = '返回',
    this.confirm = '确定',
    this.confirmCount = _confirmCount,
    this.memberCount = _memberCount,
    this.clear = '清除',
    this.wordCharCount = _wordCharCount,
    this.changeAvatar = '更换头像',
    this.qrCode = '二维码',
    this.myQrCode = '我的二维码', // en: My QR code
    this.play = '播放',
    this.pause = '暂停', // en: Pause
    this.download = '下载', // en: Download
    this.showInFolder = '在文件夹中显示', // en: Show in folder
    this.downloading = '下载中', // en: Downloading
    this.downloaded = '已下载', // en: Downloaded
    this.voicePlaybackFailed = '播放失败', // en: Playback failed
    this.videoLoadFailed = '视频无法播放', // en: This video can't be played
    this.mediaUnavailableImage =
        '图片暂时无法加载', // en: Image isn't available right now
    this.mediaUnavailableVideo =
        '视频暂时无法加载', // en: Video isn't available right now
    this.mediaUnavailableAudio =
        '语音暂时无法加载', // en: Voice message isn't available right now
    // 权限提示（名词 / 动词短语 / 状态 / 说明）
    this.permissionNotifications = '通知',
    this.permissionStorage = '存储空间',
    this.permissionPhotos = '相册',
    this.permissionContacts = '通讯录',
    this.permissionLocation = '位置信息',
    this.permissionScreen = '屏幕录制',
    this.permissionVerbMicrophone = '使用麦克风',
    this.permissionVerbCamera = '使用摄像头',
    this.permissionVerbNotifications = '发送通知',
    this.permissionVerbStorage = '访问存储空间',
    this.permissionVerbPhotos = '访问相册',
    this.permissionVerbContacts = '访问通讯录',
    this.permissionVerbLocation = '获取位置信息',
    this.permissionVerbScreen = '录制屏幕内容',
    this.permissionThisFeature = '此功能',
    this.permissionTitle = _permissionTitle,
    this.permissionUndeterminedDescription = _permissionUndeterminedDescription,
    this.permissionDeniedDescription = _permissionDeniedDescription,
    this.permissionRestrictedDescription = _permissionRestrictedDescription,
    this.permissionUnavailableDescription = _permissionUnavailableDescription,
    this.permissionAllow = '允许',
    this.permissionOpenSettings = '前往设置',
    this.permissionStateUndetermined = '未授权',
    this.permissionStateDenied = '已拒绝',
    this.permissionStateRestricted = '受限制',
    this.permissionStateUnavailable = '不可用',
    this.permissionStateGranted = '已允许',
    // iOS 同名通用字段（Flutter 此前缺失）
    this.search = '搜索',
    this.noGroups = '暂无群聊',
    this.noConversations = '暂无会话', // en: No conversations
    this.groupMembers = '群成员',
    this.groupOwner = '群主',
    this.groupAdmin = '管理员',
    this.addMember = '加成员',
    this.loginDevices = '登录设备',
    this.currentDevice = '当前设备',
    this.filesAndMedia = '文件与媒体',
    this.notificationSettings = '通知设置',
    // 通知送达设置（FlareNotificationDeliverySettings）
    this.notificationDeliveryTitle = '通知',
    this.notificationDeliveryNewMessages = '新消息通知',
    this.notificationStatusOn = '已开启',
    this.notificationStatusOff = '已关闭',
    this.notificationStatusNotTurnedOn = '未开启',
    this.backgroundDeliveryLabel = '后台接收消息',
    this.backgroundDeliveryUnrestricted = '不受限制',
    this.backgroundDeliveryOptimized = '已优化',
    this.backgroundDeliveryRestricted = '受限制',
    this.backgroundDeliveryExplanation =
        '新消息到达时，应用需要在后台短暂运行，才能同步消息并提醒你。系统限制后台运行时，提醒可能延迟或收不到。',
    this.backgroundDeliveryAutoStartHint = '这台手机还会管理哪些应用能在后台启动，请允许本应用自启动。',
    this.backgroundDeliveryBattery = '电池使用',
    this.backgroundDeliveryAutoStart = '自启动管理',
    // 应用内新消息横幅与个人通知偏好（FlareInAppNotificationBanner / FlareNotificationAlertSettings）
    this.inAppNotificationLabel = '新消息',
    this.inAppNotificationOpenHint = '打开会话',
    this.inAppNotificationMention = '[有人@我]',
    this.inAppNotificationUrgent = '[加急]',
    this.quietHoursTitle = '勿扰',
    this.quietHoursLabel = '勿扰时段',
    this.quietHoursStart = '开始时间',
    this.quietHoursEnd = '结束时间',
    this.quietHoursRepeat = '重复',
    this.quietHoursAllowMentions = '@我的消息照常提醒',
    this.quietHoursFooter = '勿扰时段内新消息静默送达，不响铃也不振动；加急消息仍会提醒。',
    this.weekdayEveryDay = '每天',
    this.weekdayWeekdays = '工作日',
    this.weekdayWeekends = '周末',
    this.weekdayMonday = '周一',
    this.weekdayTuesday = '周二',
    this.weekdayWednesday = '周三',
    this.weekdayThursday = '周四',
    this.weekdayFriday = '周五',
    this.weekdaySaturday = '周六',
    this.weekdaySunday = '周日',
    this.notificationPreviewTitle = '通知内容',
    this.notificationPreviewLabel = '通知预览',
    this.notificationPreviewFull = '发送者和内容',
    this.notificationPreviewSenderOnly = '仅发送者',
    this.notificationPreviewHidden = '不显示',
    this.notificationPreviewFooter = '锁屏和通知横幅里显示的内容。选择「不显示」时只提示有新消息。',
    this.multiDeviceTitle = '多设备',
    this.multiDeviceLabel = '其他设备活跃时',
    this.multiDeviceDelay = '稍后提醒',
    this.multiDeviceImmediate = '立即提醒',
    this.multiDeviceBadgeOnly = '只更新角标',
    this.multiDeviceFooter = '你在电脑等其他设备上使用时，手机怎样提醒。稍后提醒会等待片刻，这期间在其他设备上看过就不再提醒。',
    this.inAppNotificationCount = _inAppNotificationCount,
    this.quietHoursNextDay = _quietHoursNextDay,
    this.confirmAction = '确认',
    this.transferQueue = '传输队列',
    this.noTransfers = '暂无传输任务',
    this.retryFailedTransfers = '重试失败任务',
    this.reload = '重新加载',
    this.today = '今天',
    this.yesterday = '昨天', // en: Yesterday
    this.timeRange = '时间范围',
    this.searchIdleHint = '输入关键词或选择类型',
    this.searchPanelSearching = '正在搜索…', // en: Searching…
    // 最近搜索（FlareRecentSearches）
    this.recentSearchesTitle = '最近搜索', // en: Recent searches
    this.recentSearchesClear = '清除', // en: Clear
    this.recentSearchesClearLabel = '清除最近搜索', // en: Clear recent searches
    this.permissionDismiss = '知道了',
    // 权限提示的轻询问（FlarePermissionPrompt(softAsk: true)）
    this.permissionNotNow = '以后再说',
    this.permissionSoftAskNotificationsTitle = '及时收到新消息',
    this.permissionSoftAskNotificationsBody = '开启通知后，应用不在前台时也能收到新消息提醒。',
    this.permissionSoftAskNotificationsDeniedBody =
        '通知已关闭。前往系统设置，在本应用的通知里打开「允许通知」，就能收到新消息提醒。',
    this.permissionSoftAskNotificationsAction = '开启通知',
    // Composer（输入区工具 / 富文本工具条 / 按住说话）
    this.composerPlaceholder = '发送消息',
    this.composerAttachmentPreview = '发送附件', // en: Send attachments
    this.composerImageCaption = '添加图片说明',
    this.composerImagePreview = '发送图片',
    this.composerVideoCaption = '添加视频说明',
    this.composerReply = '回复',
    this.composerEditingMessage = '编辑消息',
    this.composerCancelEdit = '取消编辑',
    this.composerSaveEdit = '保存编辑',
    this.composerEditingPlaceholder = '编辑这条消息',
    this.composerVoice = '按住 说话',
    this.composerVoiceRecording = '松开发送 · 上滑取消',
    this.composerVoiceCancel = '松开手指，取消发送',
    this.composerBold = '粗体',
    this.composerItalic = '斜体',
    this.composerStrike = '删除线',
    this.composerUnderline = '下划线',
    this.composerCode = '代码',
    this.composerCodeBlock = '代码块',
    this.composerLink = '链接',
    this.composerParagraph = '正文',
    this.composerDivider = '分隔线',
    this.composerHeading = '标题',
    this.composerQuote = '引用',
    this.composerList = '列表',
    this.composerOrderedList = '有序列表',
    this.composerEmoji = '表情',
    this.composerMention = '提及',
    this.composerVoiceInput = '语音',
    this.composerRichText = '富文本',
    this.composerExpandInput = '展开输入',
    // InlineVoice（录音条）
    this.inlineVoiceMicrophoneUnavailable = '无法使用麦克风，请检查权限',
    this.inlineVoiceSendFailed = '发送失败，可重试',
    this.inlineVoiceKeyboard = '返回键盘并删除录音',
    this.inlineVoicePause = '暂停录音',
    this.inlineVoiceStart = '开始录音',
    this.inlineVoicePreview = '试听 / 暂停',
    this.inlineVoiceResume = '继续录音',
    this.inlineVoiceDiscard = '删除录音',
    // MessageList / UnknownMessage / EmojiPicker / StickerPanel / QuickPhrases / QrCard
    this.messageListLoadOlder = '加载更早消息',
    this.messageListLoadNewer = '加载更新的消息',
    this.messageRecalledSelf = '你撤回了一条消息',
    this.messageRecalledPeer = '对方撤回了一条消息',
    this.messageRecalledGroupOther = _messageRecalledGroupOther,
    this.quotedMessage = _quotedMessage, // en: Quoted {name}: {summary}
    this.jumpedToMessage =
        _jumpedToMessage, // en: Jumped to {name}'s message: {summary}
    // 一句话摘要（会话行 / 回复条 / 气泡引用块）。与 Vue 的 `preview.*` 同名同义，
    // 规则见 spec/message-preview-vectors.json。
    this.previewMessage = '[消息]', // en: [Message]
    this.previewRichText = '[富文本]', // en: [Rich text]
    this.previewGif = '[动图]', // en: [GIF]
    this.previewImage = '[图片]', // en: [Image]
    this.previewImageNamed = _previewImageNamed, // en: [Image] {label}
    this.previewVideo = '[视频]', // en: [Video]
    this.previewAudio = '[语音]', // en: [Voice]
    this.previewFile = '[文件]', // en: [File]
    this.previewFileNamed = _previewFileNamed, // en: [File] {name}
    this.previewLocation = '[位置]', // en: [Location]
    this.previewLocationNamed = _previewLocationNamed, // en: [Location] {label}
    this.previewCard = '[名片]', // en: [Contact]
    this.previewCardNamed = _previewCardNamed, // en: [Contact] {label}
    this.previewSticker = '[贴纸]', // en: [Sticker]
    this.previewEmoji = '[表情]', // en: [Emoji]
    this.previewQuote = '[引用]', // en: [Quote]
    this.previewLink = '[链接]', // en: [Link]
    this.previewForward = '[转发]', // en: [Forward]
    this.previewThread = '[话题]', // en: [Thread]
    this.previewForwardCount =
        _previewForwardCount, // en: [Forward] {count} messages
    this.previewMiniProgram = '[小程序]', // en: [Mini Program]
    this.previewImageGroup = '[多图]', // en: [Album]
    this.previewImageGroupCount =
        _previewImageGroupCount, // en: [Album] {count}
    this.previewSystem = '[系统消息]', // en: [System]
    this.previewNotification = '[通知]', // en: [Notification]
    this.previewVote = '[投票]', // en: [Poll]
    this.previewTask = '[任务]', // en: [Task]
    this.previewSchedule = '[日程]', // en: [Schedule]
    this.previewAnnouncement = '[公告]', // en: [Announcement]
    this.previewCustom = '[自定义]', // en: [Custom]
    this.previewPlaceholder = '[占位]', // en: [Placeholder]
    this.previewUnknown = '[未知]', // en: [Unknown]
    this.systemEventGroupCreated = '群聊已创建', // en: Group created
    this.systemEventGroupMemberJoined =
        '新成员加入了群聊', // en: A new member joined the group
    this.systemEventGroupMemberRemoved =
        '有成员被移出群聊', // en: A member was removed from the group
    this.systemEventGroupMemberLeft = '有成员退出了群聊', // en: A member left the group
    this.systemEventGroupMemberMuted = '有成员被禁言', // en: A member was muted
    this.systemEventGroupMemberUnmuted = '有成员被解除禁言', // en: A member was unmuted
    this.systemEventGroupOwnerTransferred =
        '群主已转让', // en: Group ownership was transferred
    this.systemEventGroupDissolved = '群聊已解散', // en: The group was dissolved
    this.systemEventGroupAnnouncementUpdated =
        '群公告已更新', // en: Group announcement updated
    this.systemEventFriendshipEstablished =
        '你们已成为好友，可以开始聊天了', // en: You are now friends. Say hi!
    this.systemEventGroupProfileUpdated = '群名称已更新', // en: Group name updated
    this.systemEventGroupProfileUpdatedNamed =
        _systemEventGroupProfileUpdatedNamed, // en: Group renamed to {name}
    this.systemEventGroupMemberRolesChanged =
        '有成员的群角色已变更', // en: A member's group role was changed
    this.systemEventGroupMuted = '已开启全员禁言', // en: All members were muted
    this.systemEventGroupUnmuted = '已解除全员禁言', // en: All members were unmuted
    this.displayNameUser = _displayNameUser, // en: User {idTail}
    this.displayNameUnknownUser = '未知用户', // en: Unknown user
    this.displayNameGroup = '群聊', // en: Group chat
    this.displayNameSystem = '系统通知', // en: System notifications
    this.displayNameAi = 'AI 助手', // en: AI assistant
    this.displayNameCustomer = '客服', // en: Customer service
    this.displayNameChannel = '频道', // en: Channel
    this.displayNameBroadcast = '广播', // en: Broadcast
    this.displayNameTemp = '临时会话', // en: Temporary chat
    this.displayNameSeparator = '、', // en: ,
    this.displayNameMembersMore =
        _displayNameMembersMore, // en: {names} and {others} others
    this.unknownMessageHint = '当前版本无法显示这条消息',
    this.unknownMessageUnsupported = '不支持的消息类型',
    this.unknownMessageDiagnostic = '消息类型',
    this.emojiPickerEmpty = '暂无表情',
    this.stickerPanelEmpty = '暂无贴纸',
    this.quickPhrasesTitle = '常用语',
    this.qrCardHint = '扫一扫，加我为好友',
    this.qrCardUnavailable = '二维码暂不可用',
    // AnnouncementReadBar
    this.announcementReadBarConfirmRead = '已读',
    this.announcementReadBarViewUnread = '查看未读',
    this.announcementReadBarReadCount = _announcementReadBarReadCount,
    // Contacts：NewFriendRequests / ContactMatchList / StartConversationSheet / UnknownUserPlaceholder
    this.newFriendRequestsEmpty = '暂无新的好友申请',
    this.newFriendRequestsAccept = '接受',
    this.newFriendRequestsReject = '拒绝', // en: Decline
    this.newFriendRequestsPending = '等待验证', // en: Pending
    this.newFriendRequestsWithdraw = '撤回', // en: Withdraw
    this.contactMatchListAdd = '添加',
    this.contactMatchListEmpty = '通讯录里还没有已注册的联系人',
    this.startConversationSheetSearchPlaceholder = '搜索联系人',
    this.startConversationSheetEmpty = '未找到联系人',
    this.unknownUserPlaceholderUnknown = '未知用户',
    this.unknownUserPlaceholderDeactivated = '该账号已注销',
    this.unknownUserPlaceholderBlocked = '该账号已被屏蔽',
    this.unknownUserPlaceholderUnreachable = '暂时无法联系该账号',
    // ContactDetail
    this.contactDetailInfo = '资料',
    this.contactDetailRemark = '备注',
    this.contactDetailDescription = '描述',
    this.contactDetailStar = '星标好友',
    this.contactDetailNotSet = '未设置',
    this.contactDetailVoice = '语音通话',
    this.contactDetailVideo = '视频通话',
    this.contactDetailBlock = '加入黑名单',
    this.contactDetailRemove = '删除好友',
    // RelationActionBar
    this.relationActionBarAdd = '添加好友',
    this.relationActionBarAccept = '接受',
    this.relationActionBarRemove = '删除好友',
    this.relationActionBarBlock = '加入黑名单',
    this.relationActionBarUnblock = '移出黑名单',
    this.relationActionBarPending = '等待对方验证',
    this.relationActionBarBusy = '处理中',
    this.relationActionBarDismissError = '关闭错误提示',
    this.relationActionBarEmpty = '暂无可用操作',
    // MemberRoleSheet
    this.memberRoleSheetMemberRole = '成员',
    this.memberRoleSheetMuted = '已禁言',
    this.memberRoleSheetPromote = '设为管理员',
    this.memberRoleSheetDemote = '取消管理员',
    this.memberRoleSheetMute = '禁言',
    this.memberRoleSheetUnmute = '解除禁言',
    this.memberRoleSheetRemove = '移出群聊',
    this.memberRoleSheetTransferOwner = '转让群主',
    this.memberRoleSheetDangerGroup = '危险操作',
    this.memberRoleSheetEmpty = '你没有管理权限',
    this.memberRoleSheetOwnerProtected = '群主不可被管理',
    // GroupPermissionMatrix
    this.groupPermissionMatrixTitle = '群设置',
    this.groupPermissionMatrixReadOnlyHint = '仅群主和管理员可修改',
    this.groupPermissionMatrixJoinPolicy = '加群方式',
    this.groupPermissionMatrixJoinPolicyDescription = '决定他人如何加入本群',
    this.groupPermissionMatrixJoinInvite = '仅邀请',
    this.groupPermissionMatrixJoinApproval = '需管理员审批',
    this.groupPermissionMatrixJoinOpen = '允许直接加入',
    this.groupPermissionMatrixUnknownJoinPolicy = '当前加群方式未知，请重新选择',
    this.groupPermissionMatrixMuteAll = '全员禁言',
    this.groupPermissionMatrixMuteAllDescription = '开启后仅群主和管理员可发言',
    this.groupPermissionMatrixOnlyAdminCanAtAll = '仅管理员可 @所有人',
    this.groupPermissionMatrixOnlyAdminCanAtAllDescription = '限制 @所有人 的使用范围',
    this.groupPermissionMatrixOnlyAdminCanPin = '仅管理员可置顶消息',
    this.groupPermissionMatrixOnlyAdminCanPinDescription = '限制群内置顶消息的权限',
    this.groupPermissionMatrixShareCardPermission = '允许分享群名片',
    this.groupPermissionMatrixShareCardPermissionDescription =
        '关闭后成员不能把本群分享给他人',
    this.groupPermissionMatrixOn = '已开启',
    this.groupPermissionMatrixOff = '已关闭',
    this.groupPermissionMatrixBusy = '提交中',
    this.groupPermissionMatrixDismissError = '忽略此错误',
    // GroupDetail
    this.groupDetailGroupFallback = '群聊',
    this.groupDetailInfo = '群信息',
    this.groupDetailName = '群名称',
    this.groupDetailNotSet = '未设置',
    // "Unavailable right now": a setting the host could not read.
    this.groupDetailSettingUnavailable = '暂时无法读取',
    this.groupDetailMyInGroup = '我在本群',
    this.groupDetailMyNickname = '我的群昵称',
    this.groupDetailNicknamePlaceholder = '群内显示名',
    this.groupDetailMuteNotif = '消息免打扰',
    this.groupDetailPinGroup = '置顶该群',
    this.groupDetailManage = '群管理',
    this.groupDetailDiscoverable = groupDetailDiscoverableDefault,
    this.groupDetailJoinMode = '进群方式',
    this.groupDetailJoinOpen = '允许任何人加入',
    this.groupDetailJoinApproval = '需管理员审批',
    this.groupDetailJoinInvite = '仅邀请加入',
    this.groupDetailJoinRequests = '入群申请',
    this.groupDetailMuteAll = '全员禁言',
    this.groupDetailInviteLink = '群邀请链接',
    this.groupDetailInviteLinkHint = '将邀请码分享给好友，对方可凭码加入本群。',
    this.groupDetailCopyCode = '复制邀请码',
    this.groupDetailCannotGenerate = '暂无法生成邀请链接，请稍后重试。',
    this.groupDetailPerms = '群权限',
    this.groupDetailOnlyAdminAtAll = '仅管理员可@全体成员',
    this.groupDetailOnlyAdminPin = '仅管理员可置顶消息',
    this.groupDetailShareCard = '允许分享群名片',
    this.groupDetailForbidFriendRequests = '禁止群内加好友',
    this.groupDetailRequestFriend = '加好友',
    this.groupDetailLeave = '退出群聊',
    this.groupDetailDissolve = '解散群聊',
    this.groupDetailLeaveConfirm = '退出后将不再接收该群消息。',
    this.groupDetailDissolveConfirm = '解散后群聊将被永久删除，无法恢复。',
    this.groupDetailSave = '保存',
    this.groupDetailEditName = '修改群名称',
    this.groupDetailEditAnnouncement = '修改群公告',
    this.groupDetailMemberManage = '成员管理',
    this.groupDetailSetAdmin = '设为管理员',
    this.groupDetailUnsetAdmin = '取消管理员',
    this.groupDetailMute = '禁言',
    this.groupDetailUnmute = '解除禁言',
    this.groupDetailTransferOwner = '转让群主',
    this.groupDetailConfirmTransfer = '确认转让',
    this.groupDetailRemoveMember = '移出群聊',
    this.groupDetailInvite = '邀请成员',
    this.groupDetailInviteEmpty = '没有可邀请的好友。',
    this.groupDetailApprove = '通过',
    this.groupDetailLoading = '加载中…',
    this.groupDetailNoRequests = '暂无入群申请。',
    this.groupDetailUnavailable = '群信息不可用',
    this.groupDetailUnavailableHint = '未连接服务时无法加载。',
    this.groupDetailMemberCount = _groupDetailMemberCount,
    this.groupDetailInviteConfirm = _groupDetailInviteConfirm,
    this.groupDetailTransferConfirm = _groupDetailTransferConfirm,
    // Conversation：ActionSheet / Details / BatchToolbar / Workspace
    this.conversationActionSheetPin = '置顶',
    this.conversationActionSheetUnpin = '取消置顶',
    this.conversationActionSheetMute = '免打扰',
    this.conversationActionSheetUnmute = '取消免打扰',
    this.conversationActionSheetMarkRead = '标为已读',
    this.conversationActionSheetMarkUnread = '标为未读', // en: Mark as unread
    this.conversationActionSheetArchive = '归档',
    this.conversationActionSheetUnarchive = '取消归档',
    this.conversationActionSheetHide = '隐藏',
    this.conversationActionSheetClearHistory =
        '清空聊天记录', // en: Clear chat history
    this.conversationActionSheetEmpty = '暂无可用操作',
    this.conversationHeaderAddActions =
        '添加会话操作', // en: Add conversation actions
    this.conversationHeaderMoreActions =
        '更多会话操作', // en: More conversation actions
    this.messageActionSheetLabel = '消息操作',
    this.messageActionSheetEmpty = '暂无可用操作',
    this.messageSpoilerReveal = '剧透内容，点按显示', // en: Spoiler, select to reveal
    this.messageImageGroupLabel = _messageImageGroupLabel, // en: {count} images
    this.messageImageGroupItem =
        _messageImageGroupItem, // en: Image {index} of {count}
    this.messageImageGroupItemMore =
        _messageImageGroupItemMore, // en: Image {index} of {count}, {more} more not shown
    this.messageActionReply = '回复',
    this.messageActionForward = '转发',
    this.messageActionRecall = '撤回',
    this.messageActionResend = '重新发送',
    this.messageActionMultiSelect = '多选',
    this.messageActionMark = '标记',
    this.messageActionPin = '置顶消息',
    this.messageActionPinSelf = '仅自己置顶',
    this.messageActionUnpin = '取消置顶',
    this.messageActionCopy = '复制',
    this.messageActionPreview = '预览',
    this.messageActionSave = '保存',
    this.messageActionEdit = '编辑',
    this.messageActionDelete = '删除',
    this.conversationDetailsMessages = '消息',
    this.conversationDetailsMute = '消息免打扰',
    this.conversationDetailsPin = '置顶会话',
    this.conversationDetailsMarkRead = '标为已读',
    this.conversationDetailsMarkUnread = '标为未读',
    this.conversationDetailsSync = '同步会话',
    this.conversationDetailsArchive = '归档会话',
    this.conversationDetailsUnarchive = '取消归档',
    this.conversationDetailsClearHistory = '清空聊天记录',
    this.conversationDetailsDelete = '删除会话',
    this.conversationBatchToolbarSelected = '已选',
    this.conversationBatchToolbarEmpty = '请选择会话',
    this.conversationBatchToolbarMarkRead = '标为已读',
    this.conversationBatchToolbarMute = '免打扰',
    this.conversationBatchToolbarArchive = '归档',
    this.conversationBatchToolbarCancel = '取消选择',
    this.conversationBatchToolbarBusy = '处理中',
    this.conversationBatchToolbarSucceededSummary =
        _conversationBatchToolbarSucceededSummary,
    this.conversationBatchToolbarFailedSummary =
        _conversationBatchToolbarFailedSummary,
    this.conversationBatchToolbarRetryFailed = '重试失败项',
    this.conversationBatchToolbarDismiss = '关闭结果',
    this.conversationBatchToolbarExpand = '查看详情',
    this.conversationBatchToolbarMaxSelection =
        _conversationBatchToolbarMaxSelection,
    // 工作区外壳（WorkspaceFrame）——通用兜底，不能提“会话”
    this.workspaceFrameLoading = '正在加载',
    this.workspaceFrameEmpty = '暂无内容',
    this.workspaceFrameFailure = '加载失败',
    this.workspaceFrameRetry = '重试',
    this.conversationWorkspaceChatEmpty = '选择一个会话开始聊天',
    this.conversationWorkspaceDetailEmpty = '暂无详情',
    this.conversationWorkspaceListFailure = '会话列表加载失败',
    this.conversationWorkspaceChatFailure = '消息加载失败',
    this.conversationWorkspaceDetailFailure = '详情加载失败',
    this.conversationWorkspaceListLoading = '正在加载会话列表',
    this.conversationWorkspaceChatLoading = '正在加载消息',
    this.conversationWorkspaceDetailLoading = '正在加载详情',
    // General: SearchDateRangeFilter / StorageUsage / ScreenShare
    this.searchDateRangeFilterCustom = '自定义',
    this.searchDateRangeFilterFrom = '起始日期',
    this.searchDateRangeFilterTo = '结束日期',
    this.searchDateRangeFilterUnlimited = '不限时间',
    this.searchDateRangeFilterInvalid = '起始日期不能晚于结束日期',
    this.inviteCodeLabel = '邀请码',
    this.inviteCodePlaceholder = '请输入邀请码',
    this.inviteCodeOptional = '选填',
    this.inviteCodeChecking = '正在校验邀请码…',
    this.inviteCodeValid = '邀请码可用',
    this.inviteCodeInviter = '邀请人：{name}',
    this.inviteCodeInvalid = '邀请码无效',
    this.inviteCodeScan = '扫码填入邀请码',
    this.myInviteTitle = '我的邀请',
    this.myInviteCodeLabel = '我的邀请码',
    this.myInviteCodeUnavailable = '邀请码暂不可用',
    this.myInviteCopy = '复制',
    this.myInviteQrHint = '扫码注册',
    this.myInviteShare = '分享',
    this.myInviteRegenerate = '重新生成',
    this.myInviteRegenerating = '生成中…',
    this.myInviteCooldown = '{time} 后可重新生成',
    this.myInviteUnitMinutes = '{n} 分钟',
    this.myInviteUnitHours = '{n} 小时',
    this.myInviteUnitDays = '{n} 天',
    this.myInviteStatsTitle = '我的团队',
    this.myInviteDirect = '直接邀请',
    this.myInviteLevel2 = '二级',
    this.myInviteLevel3 = '三级',
    this.myInviteTotal = '团队总数',
    this.myInviteInviteesTitle = '直接邀请的人',
    this.myInviteInviterTitle = '邀请人',
    this.myInviteNoInviter = '暂无邀请人',
    this.myInviteRelationships = '邀请关系',
    this.myInviteNoChildren = '暂无下级',
    this.myInviteCollapse = '收起 {name}',
    this.myInviteExpand = '展开 {name}',
    this.myInviteInviterUnavailable = '暂无法读取邀请人',
    this.myInviteCurrentUser = '当前用户',
    this.myInviteEmpty = '还没有人通过你的邀请码加入',
    this.myInviteLoadMore = '加载更多',
    this.myInviteLoading = '正在加载邀请信息',
    this.myInviteJoined = '{date} 加入',
    this.myInviteCountOnly = '{count} 人',
    this.storageUsageTitle = '存储空间',
    this.storageUsageUnknownSize = '未知',
    this.storageUsageAtLeast = '至少',
    this.storageUsageClear = '清理',
    this.storageUsageClearing = '清理中',
    this.storageUsageTotal = '总计',
    this.storageUsageDeviceFree = '可用空间',
    this.storageUsageReload = '重新统计',
    this.storageUsageRetry = '失败重试',
    this.storageUsageDismissError = '忽略此错误',
    this.storageUsageLoading = '正在统计存储占用',
    this.storageUsageEmpty = '没有可统计的存储分类',
    this.storageUsageFileCount = _storageUsageFileCount,
    this.screenShareTitle = '屏幕共享',
    this.screenShareIdle = '未在共享',
    this.screenShareRequesting = '正在请求共享',
    this.screenShareSharing = '正在共享屏幕',
    this.screenShareViewing = '正在观看共享',
    this.screenShareUnavailable = '当前环境不支持屏幕共享',
    this.screenShareSourceRow = '共享内容',
    this.screenSharePresenterRow = '共享者',
    this.screenShareStart = '共享屏幕',
    this.screenShareStop = '停止共享',
    this.screenShareCancel = '取消请求',
    // Moments：AudienceSheet / VisibilityRuleList
    this.momentAudienceSheetPublic = '公开',
    this.momentAudienceSheetPublicHint = '所有人可见',
    this.momentAudienceSheetFriends = '朋友可见',
    this.momentAudienceSheetFriendsHint = '你的好友可见',
    this.momentAudienceSheetPrivate = '私密',
    this.momentAudienceSheetPrivateHint = '仅自己可见',
    this.momentAudienceSheetInclude = '部分可见',
    this.momentAudienceSheetIncludeHint = '仅选中的朋友可见',
    this.momentAudienceSheetExclude = '不给谁看',
    this.momentAudienceSheetExcludeHint = '选中的朋友看不到',
    this.momentAudienceSheetPick = '选择朋友',
    this.momentAudienceSheetDone = '完成',
    this.momentAudienceSheetSelected = _momentAudienceSheetSelected,
    this.momentsVisibilityHideFromTitle = '不让他看我的朋友圈',
    this.momentsVisibilityHideFromHint = '名单中的人看不到你发的内容',
    this.momentsVisibilityMuteTitle = '不看他的朋友圈',
    this.momentsVisibilityMuteHint = '你不会看到名单中的人发的内容',
    this.momentsVisibilityEmpty = '名单为空',
    this.momentsVisibilityRemove = '移出',
    this.momentsVisibilityAdd = '添加到名单', // en: Add to list
    this.conversationHeaderSearch = '搜索消息', // en: Search messages
    this.conversationHeaderAudioCall = '发起语音通话', // en: Start audio call
    this.conversationHeaderVideoCall = '发起视频通话', // en: Start video call
    this.conversationHeaderAddMember = '添加成员', // en: Add member
    this.conversationHeaderShare = '分享会话', // en: Share conversation
    this.conversationHeaderDetails = '会话详情', // en: Details
    this.conversationHeaderMemberCount =
        _conversationHeaderMemberCount, // en: {count} members
    this.presenceOnline = '在线', // en: Online
    this.presenceOffline = '离线', // en: Offline
    this.presenceBusy = '忙碌', // en: Busy
    this.presenceAway = '离开', // en: Away
    this.imageLoadFailed = '图片加载失败', // en: Image failed to load
    this.connectionConnecting = '正在连接…', // en: Connecting…
    this.connectionSyncing = '正在同步消息…', // en: Syncing messages…
    this.connectionSwitching = '正在切换线路…', // en: Switching connection…
    this.connectionReconnecting =
        '连接已断开，正在重连…', // en: Connection lost. Reconnecting…
    this.connectionWaitingForNetwork =
        '网络不可用，恢复后会自动重连', // en: No network. Reconnects when it is back.
    this.connectionServiceUnavailable =
        '服务暂时不可用，正在自动恢复…', // en: Service temporarily unavailable. Recovering…
    this.connectionKicked = '已在其他设备登录', // en: Signed in on another device
    this.connectionExpired = '登录已过期', // en: Your sign-in has expired
    this.connectionUpgradeRequired =
        '需要更新后才能继续使用', // en: Update the app to keep using it
    this.connectionTenantUnavailable = '服务已暂停', // en: Service suspended
    this.connectionRetryIn = _connectionRetryIn, // en: Retrying in {seconds}s
    this.connectionRetry = '立即重试', // en: Retry now
    this.connectionSignIn = '重新登录', // en: Sign in again
    this.connectionUpdate = '立即更新', // en: Update now
    this.connectionDiagnose = '诊断', // en: Diagnose
    this.connectionDevelopmentMode = '开发模式', // en: Development mode
    this.accessDiagnosticsTitle = '网络与线路', // en: Network and lines
    this.accessDiagnosticsCurrent = '当前线路', // en: Current line
    this.accessDiagnosticsLines = '全部线路', // en: All lines
    this.accessDiagnosticsRecovery = '恢复工具', // en: Recovery
    this.accessDiagnosticsAccessPoint = '接入点', // en: Access point
    this.accessDiagnosticsRegion = '区域', // en: Region
    this.accessDiagnosticsProtocol = '协议', // en: Protocol
    this.accessDiagnosticsRtt = '延迟', // en: Latency
    this.accessDiagnosticsSerial = '清单版本', // en: Manifest version
    this.accessDiagnosticsSource = '清单来源', // en: Manifest source
    this.accessDiagnosticsManifest = '清单状态', // en: Manifest status
    this.accessDiagnosticsReportedAccessPoint =
        '服务端报告的接入点', // en: Reported by the server
    this.accessDiagnosticsRecoveryRounds =
        '已尝试恢复轮数', // en: Recovery rounds so far
    this.accessDiagnosticsManifestValid = '有效', // en: Valid
    this.accessDiagnosticsManifestStale = '已过期', // en: Expired
    this.accessDiagnosticsManifestNone = '暂无清单', // en: None yet
    this.accessDiagnosticsOn = '开启', // en: On
    this.accessDiagnosticsOff = '关闭', // en: Off
    this.accessDiagnosticsRttGood = '良好', // en: Good
    this.accessDiagnosticsRttFair = '一般', // en: Fair
    this.accessDiagnosticsRttPoor = '较差', // en: Poor
    this.accessDiagnosticsSourceSeed = '内置种子', // en: Built-in seed
    this.accessDiagnosticsSourceMirror = '镜像', // en: Mirror
    this.accessDiagnosticsSourceRecovery = '恢复链接', // en: Recovery link
    this.accessDiagnosticsSourceDevelopment =
        '开发配置', // en: Development configuration
    this.accessDiagnosticsSourceNone = '无', // en: None
    this.accessDiagnosticsStatusActive = '可用', // en: Available
    this.accessDiagnosticsStatusDraining = '即将下线', // en: Draining
    this.accessDiagnosticsStatusDisabled = '已停用', // en: Disabled
    this.accessDiagnosticsStatusUnknown = '未知', // en: Unknown
    this.accessDiagnosticsBreakerOpen = '已熔断', // en: Circuit open
    this.accessDiagnosticsBreakerHalfOpen = '试探中', // en: Testing
    this.accessDiagnosticsCurrentTag = '当前', // en: Current
    this.accessDiagnosticsPinnedTag = '已固定', // en: Pinned
    this.accessDiagnosticsPin = '固定', // en: Pin
    this.accessDiagnosticsUnpin = '取消固定', // en: Unpin
    this.accessDiagnosticsNoLines = '暂无可用线路', // en: No lines available
    this.accessDiagnosticsRefresh = '立即刷新', // en: Refresh now
    this.accessDiagnosticsExport = '复制诊断', // en: Copy diagnostics
    this.accessDiagnosticsImport = '导入', // en: Import
    this.accessDiagnosticsImportLabel = '导入恢复链接', // en: Import a recovery link
    this.accessDiagnosticsImportPlaceholder =
        '粘贴 flare-recover:// 链接', // en: Paste a flare-recover:// link
    this.accessDiagnosticsImportHint =
        '线路一直无法恢复时，可向客服索取恢复链接。', // en: If the service does not come back, ask support for a recovery link.
    this.accessDiagnosticsHealthy = '线路正常', // en: Connection is healthy
    this.accessDiagnosticsNotConnected = '当前没有连接', // en: Not connected
    this.accessDiagnosticsAccessPointMismatch =
        '服务端报告的接入点与当前线路不一致，连接不受影响', // en: The server reports a different access point. The connection is not affected.
    this.accessDiagnosticsManifestStaleNotice =
        '线路清单已过期，仍可连接，正在更新', // en: The line manifest has expired. You can still connect while it updates.
    this.accessDiagnosticsRefreshAdopted = '线路已更新', // en: Lines updated
    this.accessDiagnosticsRefreshUpToDate =
        '线路已是最新', // en: Lines are up to date
    this.accessDiagnosticsRefreshFailed =
        '暂时无法更新线路，稍后会自动重试', // en: Could not update the lines. Retrying automatically.
    this.accessDiagnosticsRefreshSkipped =
        '开发模式下线路由配置决定', // en: In development mode the lines come from the configuration.
    this.accessDiagnosticsImportAdopted =
        '恢复链接已导入，正在切换线路', // en: Recovery link imported. Switching lines.
    this.accessDiagnosticsImportUnchanged =
        '这条链接已经导入过', // en: This link was already imported.
    this.accessDiagnosticsImportRollback =
        '这条链接比本机线路旧，不需要导入', // en: This link is older than the lines on this device.
    this.accessDiagnosticsImportExpired =
        '这条链接已过期，请重新获取', // en: This link has expired. Ask for a new one.
    this.accessDiagnosticsImportWrongApp =
        '这条链接不属于当前应用', // en: This link belongs to another app.
    this.accessDiagnosticsImportDevelopmentMode =
        '开发模式不使用恢复链接', // en: Recovery links are not used in development mode.
    this.accessDiagnosticsImportUntrusted =
        '链接校验失败，请确认它来自官方渠道', // en: This link could not be verified. Make sure it came from an official channel.
    this.accessDiagnosticsImportMalformed =
        '链接格式不正确，请完整复制后重试', // en: This link is malformed. Copy the whole link and try again.
    this.accessDiagnosticsImportRejected =
        '无法导入这条链接', // en: This link cannot be imported.
    this.accessDiagnosticsExportCopied = '诊断信息已复制', // en: Diagnostics copied
    this.accessDiagnosticsExportFailed =
        '复制失败，请重试', // en: Could not copy. Try again.
    this.updatePromptTitleAvailable = '发现新版本', // en: New version available
    this.updatePromptTitleRequired = '需要更新', // en: Update required
    this.updatePromptTitleMetered =
        '使用计费网络下载？', // en: Download on a metered network?
    this.updatePromptTitleDownloading = '正在下载更新', // en: Downloading update
    this.updatePromptTitleVerifying = '正在校验更新', // en: Verifying update
    this.updatePromptTitleReady = '更新已就绪', // en: Update ready
    this.updatePromptTitleInstalling = '正在安装更新', // en: Installing update
    this.updatePromptTitleFailed = '更新失败', // en: Update failed
    this.updatePromptVersion = '版本', // en: Version
    this.updatePromptNotes = '更新内容', // en: What's new
    this.updatePromptMessageRequired =
        '当前版本已停止支持，更新后才能继续使用。', // en: This version is no longer supported. Update to keep using the app.
    this.updatePromptMessageRequiredReadOnly =
        '更新后才能发送消息，现在可以继续浏览本地内容。', // en: Update to send messages. You can keep browsing what is on this device.
    this.composerReadOnlyUpdate =
        '更新后才能发送消息', // en: Update to send messages. You can keep browsing what is on this device.
    this.updatePromptMessageMetered =
        '当前是计费网络，这次下载约', // en: You are on a metered network. This download is about
    this.updatePromptMessageMeteredUnknown =
        '当前是计费网络，下载会消耗流量。', // en: You are on a metered network. The download will use data.
    this.updatePromptMessageReady =
        '重启后新版本生效，应用不会自动重启。', // en: The new version starts after a restart. The app will not restart by itself.
    this.updatePromptFailManifestUnavailable =
        '暂时获取不到更新信息，请检查网络后重试。', // en: Could not get the update information. Check your network and try again.
    this.updatePromptFailManifestRejected =
        '更新信息未通过校验。', // en: The update information failed verification.
    this.updatePromptFailNoArtifact =
        '这个版本暂时没有适合本设备的安装包。', // en: This version has no package for this device yet.
    this.updatePromptFailInsufficientSpace =
        '存储空间不足，清理后重试。', // en: Not enough storage. Free up some space and try again.
    this.updatePromptFailDownload =
        '下载失败，请检查网络后重试。', // en: The download failed. Check your network and try again.
    this.updatePromptFailHashMismatch =
        '下载的文件未通过校验，请重试。', // en: The download failed verification. Try again.
    this.updatePromptFailInstall =
        '安装失败，请重试。', // en: The installation failed. Try again.
    this.updatePromptFailSignatureMismatch =
        '安装包签名不匹配，已停止安装。', // en: The package signature does not match. Installation stopped.
    this.updatePromptFailDowngrade =
        '不能安装比当前更旧的版本。', // en: A version older than this one cannot be installed.
    this.updatePromptFailNotSkippable =
        '这个版本不能跳过。', // en: This version cannot be skipped.
    this.updatePromptFailUnknown =
        '更新没有完成，请稍后重试。', // en: The update did not finish. Try again later.
    this.updatePromptContinueDownload = '继续下载', // en: Continue download
    this.updatePromptRestart = '重启以完成更新', // en: Restart to finish updating
    this.updatePromptRetry = '重试', // en: Try again
    this.updatePromptFallbackWebsite =
        '前往官网下载', // en: Download from the website
    this.updatePromptFallbackStore = '前往应用商店', // en: Go to the app store
    this.updatePromptLater = '稍后', // en: Later
    this.updatePromptBackground = '后台下载', // en: Download in background
    this.updatePromptSkip = '跳过此版本', // en: Skip this version
    this.updatePromptContinueReadOnly = '继续浏览', // en: Keep browsing
    this.progressBarLabel = '进度', // en: Progress
    this.progressBarLoading = '进行中', // en: In progress
    this.versionPanelTitle = '版本信息', // en: Version information
    this.versionPanelVersion = '版本', // en: Version
    this.versionPanelBuild = '构建号', // en: Build
    this.versionPanelChannel = '渠道', // en: Channel
    this.versionPanelChannelStable = '正式版', // en: Stable
    this.versionPanelChannelBeta = '测试版', // en: Beta
    this.versionPanelChannelInternal = '内部版', // en: Internal
    this.versionPanelCheck = '检查更新', // en: Check for updates
    this.versionPanelChecking = '正在检查…', // en: Checking…
    this.versionPanelUpToDate = '已是最新版本', // en: Up to date
    this.settingsRowBadge = '有新内容', // en: New
    this.groupDetailMembersTitle =
        _groupDetailMembersTitle, // en: Members ({count})
    this.groupDetailSearchMembers = '搜索群成员', // en: Search members
    this.groupDetailNoMatchingMembers = '没有匹配的群成员', // en: No matching members
    this.profilePanelEditProfile =
        _profilePanelEditProfile, // en: {name}, edit profile
    this.profilePanelMenuIncomplete =
        '部分入口暂时未能加载，请重试。', // en: Some entries could not be loaded. Try again.
    this.momentReplyTo = '回复', // en: replying to
    this.momentReplyToComment =
        _momentReplyToComment, // en: Reply to {name}: {text}
    this.momentCommentsTitle = '评论', // en: Comments
    this.momentNoComments = '还没有评论', // en: No comments yet
    this.momentLocatedComment = '已定位评论', // en: Located comment
    this.momentDetailTitle = '动态详情', // en: Post details
    this.favorites = '收藏', // en: Favorites
    this.moments = '圈子', // en: Moments
    this.settings = '设置', // en: Settings
    // 主题模式的三个选项，宿主的设置页画（`spec/theme-mode-vectors.json`）
    this.themeSystem = '跟随系统', // en: System
    this.themeLight = '浅色', // en: Light
    this.themeDark = '深色', // en: Dark
    // 密码框的显隐键（`revealable`）
    this.inputReveal = '显示密码', // en: Show password
    this.inputHide = '隐藏密码', // en: Hide password
    // 应用壳默认导航
    this.navigationChats = '消息', // en: Chats
    this.navigationContacts = '通讯录', // en: Contacts
    this.navigationProfile = '我', // en: Profile
    this.navigationFriends = '好友', // en: Friends
    this.navigationGroups = '群组', // en: Groups
    this.navigationNewFriends = '新的朋友', // en: New Friends
    // 设备选择器 / 资料编辑 / 表情面板：原来是英文默认值
    this.callDevicePickerPlaceholder = '选择设备', // en: Choose a device
    this.profileEditorNickname = '昵称', // en: Nickname
    this.profileEditorBio = '个性签名', // en: Bio
    this.profileEditorBioPlaceholder = '介绍一下自己', // en: Tell us about yourself
    this.profileEditorCancel = '取消', // en: Cancel
    this.profileEditorSave = '保存', // en: Save
    this.emojiPickerEmoji = '表情', // en: Emoji
  });

  // 通话
  final String microphone;
  final String camera;
  final String flipCamera;
  final String speaker;
  final String hangUp;
  final String callWaitingAnswer;
  final String callDockWaiting;
  final String callEnded;
  final String callAnswerAudio;
  final String callDecline;
  final String callEncrypted;
  final String callYou;
  final String callRedial;
  final String callMaxParticipants;
  final String callInterrupted;
  final String callCalling;
  final String callSwapVideo;
  final String callRinging;
  final String callConnected;
  final String callReconnecting;
  final String callReconnectingShort;
  final String callFailed;

  /// The call dock's main control, which returns to the full call.
  final String callReturn;

  /// The group call's minimize control.
  final String callMinimize;
  final String callExpand;
  final String callCollapse;

  /// The peer's mic-off badge on [FlareCallView], read by screen readers.
  final String callPeerMuted;

  /// The call keys' "switch to video" key, drawn in an audio call when the
  /// host can turn it into a video call.
  final String callSwitchToVideo;
  // 输入区
  final String send;
  final String cancelReply;
  // 空态
  final String noContacts;
  final String noResults;
  final String noMessages;
  final String noContent;
  // 通用动作
  final String close;

  /// FlareDrawer 既无标题也无 label 时的可及名称。
  final String drawerLabel;

  /// FlareModal 既无标题也无 label 时的可及名称。
  final String modalLabel;

  /// The image preview's close control.
  final String closePreview;

  /// A gallery preview's paging keys, and where it is, as assistive
  /// technology names them.
  final String imagePreviewPrevious;
  final String imagePreviewNext;
  final String Function(int index, int count) imagePreviewPosition;
  final String delete;

  /// 举报这一条（他人的动态/消息/资料）。与 [delete] 同层：都是「对这一条动作」，二者互斥。
  final String report;
  final String manage;
  final String selectAll;
  final String retry;
  final String save;
  final String loadMore;
  final String unread;
  final String pluginFileChoose;
  final String pluginFileSelected;
  final String pluginFileUploading;
  final String pluginFileUploaded;
  final String pluginFileFailed;
  final String pluginFileReplace;
  final String pluginFileRemove;
  final String pluginFilePreview;
  final String pluginFileRejected;
  final String loading;
  final String messagePending;
  final String messageSending;
  final String messageSent;
  final String messageRead;
  final String messageFailed;
  final String messageReadSummaryUnread;
  final String messageReadSummaryAllRead;
  final String messageSendFailedRetry;
  final String messageDeleted;
  final String messageEdited;
  final String messageReadOnce;
  final String messageBurnAfterRead;
  final String messageExpired;
  // 消息操作
  final String addReaction;
  final String readReceipt;
  final String Function(int count) readTab;
  final String Function(int count) unreadTab;
  final String noReadersYet;
  final String everyoneHasRead;
  final String selectedSuffix;
  final String forwardEach;
  final String forwardMerged;

  /// The message batch toolbar's exit control.
  final String messageBatchPin;
  final String messageBatchPinSelf;
  final String messageBatchClear;

  /// The batch toolbar's count of selected messages the forward keys leave
  /// out (`{count}`), and its one form.
  final String messageBatchUnforwardable;
  final String messageBatchUnforwardableOne;
  final String messageBatchExit;
  // 提及
  final String searchMembers;
  final String everyone;
  final String notifyEveryone;
  final String noMatchingMembers;
  // 快捷短语
  final String quickPhrases;
  final String Function(int total) viewAll;
  // 正在输入 / 新消息
  final String typing;
  final String Function(String name) typingOne;
  final String Function(int count) typingMany;
  final String Function(int count) newMessages;

  /// The timeline's go-to-newest control (`FlareScrollToLatest`).
  final String scrollToLatest;
  // 名片 / 群通话
  final String sendMessage;
  final String groupCall;
  final String Function(int count, String status) joinedCount;
  final String Function(String name) selfSuffix;
  // 转发选择
  final String forwardTo;
  final String searchConversations;
  final String noMatchingConversations;
  final String Function(int count) selectedCount;
  // 群公告
  final String groupAnnouncement;
  final String collapse;
  final String expand;
  // 红包
  final String packetFinished;
  final String packetTapToClaim;
  final String packetBrand;
  final String packetBusy;
  final String packetUnavailable;
  final String packetStateClaimed;
  final String packetStateExpired;
  final String packetKindLucky;
  final String packetKindNormal;
  final String packetKindExclusive;
  final String packetKindPicker;
  final String Function(String name) packetFromSender;
  final String packetOpenAction;
  final String packetMissed;
  final String packetExpiredNotice;
  final String packetNotEligible;
  final String packetOpenFailed;
  final String packetViewDetails;
  final String packetViewResult;
  final String packetRefundNotice;
  final String packetGroupMembers;
  final String packetCountLimit;
  final String packetClaimPendingReview;
  final String packetCountUnit;
  final String packetChooseRecipient;
  final String packetSend;
  final String packetBestLuck;
  final String packetNoClaims;
  final String packetClaims;
  final String packetDetailTitle;
  final String packetView;
  final String packetRefunded;
  final String packetBadgeLucky;
  final String packetBadgeLuckyShort;
  final String packetBadgeExclusive;
  final String packetForRecipient;
  final String packetNotEligibleName;
  final String packetDeposited;
  final String packetSummarySender;
  final String packetSummaryCompleted;
  final String packetSummaryCount;
  final String packetRefundAt;
  final String packetRefundedNote;
  final String packetDurationSeconds;
  final String packetDurationMinutes;
  final String packetDurationHours;
  final String packetDurationDays;

  // 通话记录卡片（FlareCallRecordCard）
  final String callRecordVoice;
  final String callRecordVideo;
  final String callRecordWaitingAnswer;
  final String callRecordIncoming;
  final String callRecordGroupRinging;
  final String callRecordInCall;
  final String callRecordGroupOngoing;
  final String callRecordGroupInProgress;
  final String callRecordDuration;
  final String callRecordGroupEndedDuration;
  final String callRecordGroupEnded;
  final String callRecordCancelledByYou;
  final String callRecordCancelledByCaller;
  final String callRecordDeclinedByPeer;
  final String callRecordDeclinedByYou;
  final String callRecordNoAnswer;
  final String callRecordMissed;
  final String callRecordPeerBusy;
  final String callRecordMissedBusy;
  final String callRecordUnavailable;
  final String callRecordFailed;
  final String callRecordJoin;
  final String callRecordCallBack;
  final String callRecordConfirmCallBack;

  // 已读名单状态与分页、红包已退回、「我」页菜单（flareMeMenuSections）、合并转发记录。
  // `{count}`、`{title}`、`{subtitle}` 由组件替换；*One 字段是复数 one 形态（flarePlural）。
  final String readReceiptRead;
  final String readReceiptUnread;
  final String readReceiptLoadFailed;
  final String readReceiptUnavailable;
  final String readReceiptLoadMore;
  final String readReceiptLoadMoreFailed;
  final String packetRefundedNotice;
  final String meMenuMoments;
  final String meMenuReports;
  final String meMenuInvite;
  final String meMenuSettings;
  final String meMenuPluginFallback;
  final String forwardRecordTitle;
  final String forwardRecordTotal;
  final String forwardRecordTotalOne;
  final String forwardRecordMore;
  final String forwardRecordMoreOne;
  final String forwardRecordViewDetails;
  final String forwardRecordUnknownSender;
  final String forwardRecordEmpty;
  final String forwardRecordCountSuffix;
  final String forwardRecordCardLabel;
  final String pluginViewVotesOne;
  final String myInviteCountOnlyOne;
  final String messageMenuLoading;

  // 位置选点（FlareLocationPicker、FlareLocationMessage）与名片选择（FlareContactPicker）
  final String locationTitle;
  final String locationSend;
  final String locationLocateMe;
  final String locationLocating;
  final String locationDenied;
  final String locationSearchPlaceholder;
  final String locationNoResults;
  final String locationMapUnavailable;
  final String locationOpenInMaps;
  final String locationCurrent;

  /// The first line of a location card with no title, no address and no
  /// coordinate (spec/location-vectors.json cardLines).
  final String locationCardPlace;
  final String contactPickerTitle;
  final String contactPickerFriends;
  final String contactPickerGroupMembers;
  final String contactPickerSearch;
  final String contactPickerEmpty;
  final String contactPickerSelfSuffix;

  /// OpenStreetMap's data credit (ODbL), drawn on its static maps; not translated.
  final String locationOsmAttribution;
  final String pluginViewSubmit;
  final String pluginViewCopyReference;
  final String pluginViewEnded;
  final String pluginViewDeadlinePassed;
  final String pluginViewSeeAll;

  /// The card's key to the detail view when no entries block offers "see all".
  final String pluginViewDetail;
  final String pluginViewMore;
  final String pluginViewUnknownStatus;
  final String pluginViewOffline;
  final String pluginViewAvailableOnline;
  final String pluginViewLoadFailedTitle;
  final String pluginViewNoOptions;
  final String pluginViewNoOptionsHelp;
  final String pluginViewUploading;
  final String pluginViewGroupCommon;
  final String pluginViewGroupRecords;
  final String pluginViewDone;
  final String pluginViewEndOfList;
  final String pluginViewReferences;
  final String pluginViewFilterEmpty;
  final String pluginViewClearFilter;
  final String pluginViewMe;
  final String pluginViewUnavailableDisabled;
  final String pluginViewUnavailableNotInstalled;
  final String pluginViewUnavailableNoPermission;
  final String pluginViewUnavailableUnsupportedPlatform;
  final String pluginViewUnavailableIncompatibleVersion;
  final String pluginViewUnavailableCatalogUnreachable;
  final String pluginViewUnavailableUnboundCopy;
  final String pluginPageRefresh;

  /// The hint that leads a capped multiple choice's footer; {n} is the cap.
  final String pluginViewMaxSelections;

  /// The first tab of a plugin page's filter: no filter.
  final String pluginViewAll;

  /// A plugin page with nothing to show: rows without their own empty text, an unavailable page without a reason.
  final String accountTransactions;
  final String accountEmpty;
  final String accountEmptyDescription;
  final String accountInformation;
  final String accountOtherWallets;
  final String accountEntryDetails;
  final String accountEntryId;
  final String accountType;
  final String accountToday;
  final String accountYesterday;
  final String walletSetupTitle;
  final String walletSetupBody;
  final String realnamePhotosNeeded;
  final String realnamePhotosNeededOne;
  final String accountOtherEntries;
  final String accountShowBalance;
  final String accountHideBalance;
  final String accountBalanceHidden;
  final String accountDayFormat;
  final String accountDayYearFormat;
  final String pluginViewEmpty;
  final String pluginViewLoading;
  final String pluginViewLoadMore;
  final String pluginFormMoneyRange;
  final String pluginViewStepPosition;
  final String pluginViewUnavailableUpgradeRequired;
  final String pluginUpgradeAction;
  final String pluginUpgradeNotAvailable;
  final String pluginUpgradeBadge;
  final String pluginUpgradeTitle;
  final String pluginUpgradeDescription;
  final String pluginViewQrExpired;
  final String pluginViewQrRefresh;
  final String pluginViewStepPending;
  final String pluginViewStepCurrent;
  final String pluginViewStepDone;
  final String pluginViewStepFailed;
  final String pluginViewTrendUp;
  final String pluginViewTrendDown;
  final String pluginViewTrendFlat;
  final String pluginViewImageUnavailable;
  final String pluginFormatSeconds;
  final String pluginFormatCountUnits;
  final String pluginFormChooseImage;
  final String pluginFormCaptureDocument;
  final String pluginFormDocumentFront;
  final String pluginFormDocumentBack;
  final String pluginFormDocumentHolding;
  final String capabilityConsentTitle;
  final String capabilityConsentPurpose;
  final String capabilityConsentAllowOnce;
  final String capabilityConsentAllowAlways;
  final String capabilityConsentDeny;
  final String capabilityConsentNote;
  final String capabilityDocumentCapture;
  final String capabilityPaymentConfirmation;
  final String capabilityLocationCoarse;
  final String capabilityLocationFine;
  final String capabilityCamera;
  final String capabilityMicrophone;
  final String capabilityRtcSession;
  final String capabilityGeneric;
  final String documentCaptureHintFront;
  final String documentCaptureHintBack;
  final String documentCaptureHintHolding;
  final String documentCaptureShoot;
  final String documentCaptureRetake;
  final String documentCaptureUse;
  final String documentCaptureHintGlare;
  final String documentSlotTapToCapture;
  final String documentSlotUploadFailed;
  final String documentSlotUploading;
  final String documentSlotCaptured;
  final String documentSlotCapturedRetake;
  final String documentCaptureFromAlbum;
  final String documentCaptureProcessing;
  final String documentCaptureCameraUnavailable;
  final String documentCaptureTooLarge;
  final String documentCaptureFailed;
  final String documentCaptureFormat;
  final String documentCaptureNotAccepted;
  final String paymentConfirmationTitle;
  final String paymentConfirmationPayee;
  final String paymentConfirmationItem;
  final String paymentConfirmationOrder;
  final String paymentConfirmationRequestedBy;
  final String paymentConfirmationExpiresIn;
  final String paymentConfirmationExpired;
  final String paymentConfirmationInvalid;

  // Plugin web bundle host (L3): its states, the external link confirmation, and the bridge error words.
  final String pluginBundleOpening;
  final String pluginBundleUnavailable;
  final String pluginBundleCrashed;
  final String pluginBundleCrashedHint;
  final String pluginBundleReload;
  final String pluginBundleClosed;
  final String pluginBundleExternalTitle;
  final String pluginBundleExternalMessage;
  final String pluginBundleExternalOpen;
  final String pluginBundleCopied;
  final String pluginBridgeErrorInvalidEnvelope;
  final String pluginBridgeErrorUnsupportedBridge;
  final String pluginBridgeErrorNotReady;
  final String pluginBridgeErrorMethodNotFound;
  final String pluginBridgeErrorInvalidParams;
  final String pluginBridgeErrorPayloadTooLarge;
  final String pluginBridgeErrorPermissionDenied;
  final String pluginBridgeErrorRateLimited;
  final String pluginBridgeErrorCancelled;
  final String pluginBridgeErrorGestureRequired;
  final String pluginBridgeErrorQuotaExceeded;
  final String pluginBridgeErrorNotFound;
  final String pluginBridgeErrorUnavailable;
  final String pluginBridgeErrorTimeout;
  final String pluginBridgeErrorOperationFailed;
  final String pluginBridgeErrorRevoked;
  final String pluginBridgeErrorInternal;
  final String paymentConfirmationConfirm;
  final String paymentConfirmationVerifying;
  final String paymentConfirmationInsufficient;
  final String paymentConfirmationTopUp;
  final String paymentConfirmationStartAgain;
  final String pinInputProgress;
  final String pluginProtectedMediaReason;
  final String pluginProtectedMediaNotice;
  final String pluginProtectedMediaOwnNotice;
  final String pluginProtectedMediaView;
  final String pluginProtectedMediaTapToView;
  final String pluginProtectedMediaHide;
  final String pluginProtectedMediaUnavailable;
  final String pluginProtectedMediaNotPreviewable;
  final String pluginLocationLocate;
  final String pluginLocationRelocate;
  final String pluginLocationClear;
  final String pluginLocationLocating;
  final String pluginLocationEmpty;
  final String pluginLocationCoarse;
  final String pluginLocationFine;
  final String pluginLocationAccuracy;
  final String pluginViewVotes;
  final String pluginViewRemaining;

  /// Date-time pattern of plugin time blocks: y year, M month, MMM Jan..Dec, d day, HH hour, mm minute; other characters are literal.
  final String pluginViewDateTimeFormat;

  /// The same, for an instant outside the current year.
  final String pluginViewDateTimeYearFormat;
  final String pluginFormRequired;
  final String pluginFormTooLong;
  final String pluginFormOutOfRange;
  final String pluginFormTooFewItems;
  final String pluginFormTooManyItems;
  final String pluginFormDuplicateItem;
  final String pluginFormInvalid;
  final String select;
  final String selectDate;
  final String selectTime;

  final String packetFieldTotal;
  final String packetFieldEach;
  final String packetFieldAmount;
  final String packetFieldCount;
  final String packetCountPlaceholder;
  final String packetFieldRecipient;
  final String packetGreetingLabel;
  final String packetDefaultGreeting;
  final String packetSubmit;
  final String packetPayTitle;
  final String packetPayMethod;
  final String packetPayConfirm;
  final String packetInsufficient;
  // 命令 / 翻译 / 名片码
  final String commands;
  final String noMatchingCommands;
  final String translating;
  final String Function(String provider) translatedBy;
  final String translated;
  final String hideOriginal;
  final String showOriginal;
  final String scanToAddMe;
  // 录音 / 投票
  final String cancel;
  final String releaseToCancel;

  /// The voice recording bar's cancel and send controls.
  final String voiceRecordingCancel;
  final String voiceRecordingSend;

  /// 会话行的草稿 / 被提及前缀（与 iOS `conversationRowDraft` / `conversationRowMention` 同名）。
  final String conversationRowDraft;
  final String conversationRowMention;
  final String createPoll;
  final String pollQuestionHint;
  final String Function(int index) pollOptionHint;
  final String removeOption;
  final String addOption;
  final String allowMultiple;
  final String submitPoll;
  final String chatBackground;

  /// A reaction the user added or removed did not go through.
  final String chatReactionFailed;
  // 步进 / 日历
  final String decrease;
  final String increase;
  final String previousMonth;
  final String nextMonth;
  final String Function(int year, int month) yearMonth;

  /// One star of a rating control, named by the value it sets.
  final String Function(int count) ratingStars;
  // 朋友圈
  final String unlike;
  final String like;
  final String comment;
  final String changeCover;
  final String post;
  final String momentTextHint;
  final String addImage;
  final String pickLocation;
  final String pickVisibility;
  final String more;

  /// A search result group's key to its own scope when it found more than it shows.
  final String searchViewMore;

  /// The moment card's ··· control, which opens like / comment / delete.
  final String momentActions;

  /// The moment composer's control that removes one picked image.
  final String removeImage;
  // 语音转文字 / 表情贴纸
  final String hideTranscript;
  final String showTranscript;
  final String recent;
  final String searchEmoji;
  final String noMatchingEmoji;
  final String emptyStickerPack;
  final String sticker;
  // 加号面板
  final String actionImage;
  final String actionCamera;
  final String actionFile;
  final String actionLocation;
  final String actionCard;
  final String actionVote;
  final String actionTask;
  final String actionSchedule;
  final String actionVideo;
  final String actionLink;
  final String actionAnnouncement;
  final String actionNotification;
  final String actionMiniProgram;
  final String actionTranslate;
  // 来电
  final String incomingVideoCall;
  final String incomingVoiceCall;
  final String reject;
  final String accept;
  // 通用
  final String back;
  final String confirm;
  final String Function(int count) confirmCount;
  final String Function(int count) memberCount;
  final String clear;
  final String Function(int words, int chars) wordCharCount;
  final String changeAvatar;
  final String qrCode;

  /// The profile panel's control that opens the user's own QR code.
  final String myQrCode;
  final String play;
  final String pause;
  final String download;

  /// A saved file's key: shows it in its folder (desktop), or where it was saved.
  final String showInFolder;

  /// A media download in progress, and one that finished.
  final String downloading;
  final String downloaded;

  /// A voice message that could not be played; its control then retries.
  final String voicePlaybackFailed;

  /// The video player's failed state, shown above its retry and close keys.
  final String videoLoadFailed;
  final String mediaUnavailableImage;
  final String mediaUnavailableVideo;
  final String mediaUnavailableAudio;
  // 权限提示（名词 / 动词短语 / 状态 / 说明）
  final String permissionNotifications;
  final String permissionStorage;
  final String permissionPhotos;
  final String permissionContacts;
  final String permissionLocation;
  final String permissionScreen;
  final String permissionVerbMicrophone;
  final String permissionVerbCamera;
  final String permissionVerbNotifications;
  final String permissionVerbStorage;
  final String permissionVerbPhotos;
  final String permissionVerbContacts;
  final String permissionVerbLocation;
  final String permissionVerbScreen;
  final String permissionThisFeature;
  final String Function(String noun) permissionTitle;
  final String Function(String feature, String verb)
  permissionUndeterminedDescription;
  final String Function(String feature, String verb)
  permissionDeniedDescription;
  final String Function(String feature, String verb)
  permissionRestrictedDescription;
  final String Function(String feature, String verb)
  permissionUnavailableDescription;
  final String permissionAllow;
  final String permissionOpenSettings;
  final String permissionStateUndetermined;
  final String permissionStateDenied;
  final String permissionStateRestricted;
  final String permissionStateUnavailable;
  final String permissionStateGranted;
  // iOS 同名通用字段（Flutter 此前缺失）
  final String search;
  final String noGroups;
  final String noConversations;
  final String groupMembers;
  final String groupOwner;
  final String groupAdmin;
  final String addMember;
  final String loginDevices;
  final String currentDevice;
  final String filesAndMedia;
  final String notificationSettings;
  // 通知送达设置（FlareNotificationDeliverySettings）
  final String notificationDeliveryTitle;
  final String notificationDeliveryNewMessages;
  final String notificationStatusOn;
  final String notificationStatusOff;
  final String notificationStatusNotTurnedOn;
  final String backgroundDeliveryLabel;
  final String backgroundDeliveryUnrestricted;
  final String backgroundDeliveryOptimized;
  final String backgroundDeliveryRestricted;
  final String backgroundDeliveryExplanation;
  final String backgroundDeliveryAutoStartHint;
  final String backgroundDeliveryBattery;
  final String backgroundDeliveryAutoStart;
  final String inAppNotificationLabel;
  final String inAppNotificationOpenHint;
  final String inAppNotificationMention;
  final String inAppNotificationUrgent;
  final String quietHoursTitle;
  final String quietHoursLabel;
  final String quietHoursStart;
  final String quietHoursEnd;
  final String quietHoursRepeat;
  final String quietHoursAllowMentions;
  final String quietHoursFooter;
  final String weekdayEveryDay;
  final String weekdayWeekdays;
  final String weekdayWeekends;
  final String weekdayMonday;
  final String weekdayTuesday;
  final String weekdayWednesday;
  final String weekdayThursday;
  final String weekdayFriday;
  final String weekdaySaturday;
  final String weekdaySunday;
  final String notificationPreviewTitle;
  final String notificationPreviewLabel;
  final String notificationPreviewFull;
  final String notificationPreviewSenderOnly;
  final String notificationPreviewHidden;
  final String notificationPreviewFooter;
  final String multiDeviceTitle;
  final String multiDeviceLabel;
  final String multiDeviceDelay;
  final String multiDeviceImmediate;
  final String multiDeviceBadgeOnly;
  final String multiDeviceFooter;
  final String Function(int count) inAppNotificationCount;
  final String Function(String time) quietHoursNextDay;
  final String confirmAction;
  final String transferQueue;
  final String noTransfers;
  final String retryFailedTransfers;
  final String reload;
  final String today;
  final String yesterday;
  final String timeRange;
  final String searchIdleHint;

  /// A search panel's first search is running and has nothing to show yet.
  final String searchPanelSearching;
  final String recentSearchesTitle;
  final String recentSearchesClear;
  final String recentSearchesClearLabel;
  final String permissionDismiss;
  // 权限提示的轻询问（FlarePermissionPrompt(softAsk: true)）
  final String permissionNotNow;
  final String permissionSoftAskNotificationsTitle;
  final String permissionSoftAskNotificationsBody;
  final String permissionSoftAskNotificationsDeniedBody;
  final String permissionSoftAskNotificationsAction;
  // Composer（输入区工具 / 富文本工具条 / 按住说话）
  final String composerPlaceholder;

  /// The sheet that shows picked pictures or a file before they are sent.
  final String composerAttachmentPreview;
  final String composerImageCaption;
  final String composerImagePreview;
  final String composerVideoCaption;
  final String composerReply;

  /// The strip over the field while the composer holds a sent message being
  /// edited, its close control, and the send key's name meanwhile.
  final String composerEditingMessage;
  final String composerCancelEdit;
  final String composerSaveEdit;
  final String composerEditingPlaceholder;
  final String composerVoice;
  final String composerVoiceRecording;
  final String composerVoiceCancel;
  final String composerBold;
  final String composerItalic;
  final String composerStrike;
  final String composerUnderline;
  final String composerCode;
  final String composerCodeBlock;
  final String composerLink;
  final String composerParagraph;
  final String composerDivider;
  final String composerHeading;
  final String composerQuote;
  final String composerList;
  final String composerOrderedList;
  final String composerEmoji;
  final String composerMention;
  final String composerVoiceInput;
  final String composerRichText;
  final String composerExpandInput;
  // InlineVoice（录音条）
  final String inlineVoiceMicrophoneUnavailable;
  final String inlineVoiceSendFailed;
  final String inlineVoiceKeyboard;
  final String inlineVoicePause;
  final String inlineVoiceStart;
  final String inlineVoicePreview;
  final String inlineVoiceResume;
  final String inlineVoiceDiscard;
  // MessageList / UnknownMessage / EmojiPicker / StickerPanel / QuickPhrases / QrCard
  final String messageListLoadOlder;

  /// The load button below a window detached from the latest (spec/message-list-paging-vectors.json).
  final String messageListLoadNewer;
  final String messageRecalledSelf;
  final String messageRecalledPeer;
  final String Function(String name) messageRecalledGroupOther;
  final String Function(String name, String summary) quotedMessage;

  /// What a screen reader is told once a jump lands: the ring says which row it is to everyone who
  /// can see it, and this says the same thing to a reader who cannot.
  final String Function(String name, String summary) jumpedToMessage;

  /// 一句话摘要词汇（`flareMessagePreviewText`）。内容自带文字时用那段文字，
  /// 没有时用这里的词；带名字的用 `…Named`，数量型用 `…Count`。
  final String previewMessage;
  final String previewRichText;
  final String previewGif;
  final String previewImage;

  /// An image named by its alt text inside a markdown line (`flareMarkdownToPlainText`).
  final String Function(String label) previewImageNamed;
  final String previewVideo;
  final String previewAudio;
  final String previewFile;
  final String Function(String name) previewFileNamed;
  final String previewLocation;
  final String Function(String label) previewLocationNamed;
  final String previewCard;
  final String Function(String label) previewCardNamed;
  final String previewSticker;
  final String previewEmoji;
  final String previewQuote;
  final String previewLink;
  final String previewForward;
  final String previewThread;
  final String Function(int count) previewForwardCount;
  final String previewMiniProgram;

  /// An album with no images: it says what it is, never "0 of them".
  final String previewImageGroup;
  final String Function(int count) previewImageGroupCount;
  final String previewSystem;
  final String previewNotification;
  final String previewVote;
  final String previewTask;
  final String previewSchedule;
  final String previewAnnouncement;
  final String previewCustom;
  final String previewPlaceholder;
  final String previewUnknown;
  final String systemEventGroupCreated;
  final String systemEventGroupMemberJoined;
  final String systemEventGroupMemberRemoved;
  final String systemEventGroupMemberLeft;
  final String systemEventGroupMemberMuted;
  final String systemEventGroupMemberUnmuted;
  final String systemEventGroupOwnerTransferred;
  final String systemEventGroupDissolved;
  final String systemEventGroupAnnouncementUpdated;
  final String systemEventFriendshipEstablished;
  final String systemEventGroupProfileUpdated;
  final String Function(String name) systemEventGroupProfileUpdatedNamed;
  final String systemEventGroupMemberRolesChanged;
  final String systemEventGroupMuted;
  final String systemEventGroupUnmuted;

  /// Names (spec/display-name-vectors.json, flareDisplayNameText): an unnamed
  /// person, group or conversation, and a group named by its members.
  final String Function(String idTail) displayNameUser;
  final String displayNameUnknownUser;
  final String displayNameGroup;
  final String displayNameSystem;
  final String displayNameAi;
  final String displayNameCustomer;
  final String displayNameChannel;
  final String displayNameBroadcast;
  final String displayNameTemp;
  final String displayNameSeparator;

  /// names, total (the group's size, the reader included), others
  /// (total - names - 1): Chinese counts the group.
  final String Function(String names, int total, int others)
  displayNameMembersMore;
  final String unknownMessageHint;
  final String unknownMessageUnsupported;
  final String unknownMessageDiagnostic;
  final String emojiPickerEmpty;
  final String stickerPanelEmpty;
  final String quickPhrasesTitle;
  final String qrCardHint;

  /// FlareQRCard frame without a code (en: "QR code unavailable").
  final String qrCardUnavailable;
  // AnnouncementReadBar
  final String announcementReadBarConfirmRead;
  final String announcementReadBarViewUnread;
  final String Function(int read, int total) announcementReadBarReadCount;
  // Contacts：NewFriendRequests / ContactMatchList / StartConversationSheet / UnknownUserPlaceholder
  final String newFriendRequestsEmpty;
  final String newFriendRequestsAccept;
  final String newFriendRequestsReject;
  final String newFriendRequestsPending;
  final String newFriendRequestsWithdraw;
  final String contactMatchListAdd;
  final String contactMatchListEmpty;
  final String startConversationSheetSearchPlaceholder;
  final String startConversationSheetEmpty;
  final String unknownUserPlaceholderUnknown;
  final String unknownUserPlaceholderDeactivated;
  final String unknownUserPlaceholderBlocked;
  final String unknownUserPlaceholderUnreachable;
  // ContactDetail
  final String contactDetailInfo;
  final String contactDetailRemark;
  final String contactDetailDescription;
  final String contactDetailStar;
  final String contactDetailNotSet;
  final String contactDetailVoice;
  final String contactDetailVideo;
  final String contactDetailBlock;
  final String contactDetailRemove;
  // RelationActionBar
  final String relationActionBarAdd;
  final String relationActionBarAccept;
  final String relationActionBarRemove;
  final String relationActionBarBlock;
  final String relationActionBarUnblock;
  final String relationActionBarPending;
  final String relationActionBarBusy;
  final String relationActionBarDismissError;
  final String relationActionBarEmpty;
  // MemberRoleSheet
  final String memberRoleSheetMemberRole;
  final String memberRoleSheetMuted;
  final String memberRoleSheetPromote;
  final String memberRoleSheetDemote;
  final String memberRoleSheetMute;
  final String memberRoleSheetUnmute;
  final String memberRoleSheetRemove;
  final String memberRoleSheetTransferOwner;
  final String memberRoleSheetDangerGroup;
  final String memberRoleSheetEmpty;
  final String memberRoleSheetOwnerProtected;
  // GroupPermissionMatrix
  final String groupPermissionMatrixTitle;
  final String groupPermissionMatrixReadOnlyHint;
  final String groupPermissionMatrixJoinPolicy;
  final String groupPermissionMatrixJoinPolicyDescription;
  final String groupPermissionMatrixJoinInvite;
  final String groupPermissionMatrixJoinApproval;
  final String groupPermissionMatrixJoinOpen;
  final String groupPermissionMatrixUnknownJoinPolicy;
  final String groupPermissionMatrixMuteAll;
  final String groupPermissionMatrixMuteAllDescription;
  final String groupPermissionMatrixOnlyAdminCanAtAll;
  final String groupPermissionMatrixOnlyAdminCanAtAllDescription;
  final String groupPermissionMatrixOnlyAdminCanPin;
  final String groupPermissionMatrixOnlyAdminCanPinDescription;
  final String groupPermissionMatrixShareCardPermission;
  final String groupPermissionMatrixShareCardPermissionDescription;
  final String groupPermissionMatrixOn;
  final String groupPermissionMatrixOff;
  final String groupPermissionMatrixBusy;
  final String groupPermissionMatrixDismissError;
  // GroupDetail
  final String groupDetailGroupFallback;
  final String groupDetailInfo;
  final String groupDetailName;
  final String groupDetailNotSet;
  final String groupDetailSettingUnavailable;
  final String groupDetailMyInGroup;
  final String groupDetailMyNickname;
  final String groupDetailNicknamePlaceholder;
  final String groupDetailMuteNotif;
  final String groupDetailPinGroup;
  final String groupDetailManage;
  final String groupDetailDiscoverable;
  final String groupDetailJoinMode;
  final String groupDetailJoinOpen;
  final String groupDetailJoinApproval;
  final String groupDetailJoinInvite;
  final String groupDetailJoinRequests;
  final String groupDetailMuteAll;
  final String groupDetailInviteLink;
  final String groupDetailInviteLinkHint;
  final String groupDetailCopyCode;
  final String groupDetailCannotGenerate;
  final String groupDetailPerms;
  final String groupDetailOnlyAdminAtAll;
  final String groupDetailOnlyAdminPin;
  final String groupDetailShareCard;
  final String groupDetailForbidFriendRequests;
  final String groupDetailRequestFriend;
  final String groupDetailLeave;
  final String groupDetailDissolve;
  final String groupDetailLeaveConfirm;
  final String groupDetailDissolveConfirm;
  final String groupDetailSave;
  final String groupDetailEditName;
  final String groupDetailEditAnnouncement;
  final String groupDetailMemberManage;
  final String groupDetailSetAdmin;
  final String groupDetailUnsetAdmin;
  final String groupDetailMute;
  final String groupDetailUnmute;
  final String groupDetailTransferOwner;
  final String groupDetailConfirmTransfer;
  final String groupDetailRemoveMember;
  final String groupDetailInvite;
  final String groupDetailInviteEmpty;
  final String groupDetailApprove;
  final String groupDetailLoading;
  final String groupDetailNoRequests;
  final String groupDetailUnavailable;
  final String groupDetailUnavailableHint;
  final String Function(int count) groupDetailMemberCount;
  final String Function(int count) groupDetailInviteConfirm;
  final String Function(String name) groupDetailTransferConfirm;
  // Conversation：ActionSheet / Details / BatchToolbar / Workspace
  final String conversationActionSheetPin;
  final String conversationActionSheetUnpin;
  final String conversationActionSheetMute;
  final String conversationActionSheetUnmute;
  final String conversationActionSheetMarkRead;
  final String conversationActionSheetMarkUnread;
  final String conversationActionSheetArchive;
  final String conversationActionSheetUnarchive;
  final String conversationActionSheetHide;
  final String conversationActionSheetClearHistory;
  final String conversationActionSheetEmpty;

  /// The conversation header's add and more menus: their accessible names and,
  /// on phones, their sheet titles.
  final String conversationHeaderAddActions;
  final String conversationHeaderMoreActions;
  final String messageActionSheetLabel;
  final String messageActionSheetEmpty;

  /// A covered spoiler in a rich-text body, as assistive technology names it.
  final String messageSpoilerReveal;

  /// An album body and its tiles, as assistive technology names them.
  final String Function(int count) messageImageGroupLabel;
  final String Function(int index, int count) messageImageGroupItem;
  final String Function(int index, int count, int more)
  messageImageGroupItemMore;
  final String messageActionReply;
  final String messageActionForward;
  final String messageActionRecall;
  final String messageActionResend;
  final String messageActionMultiSelect;
  final String messageActionMark;
  final String messageActionPin;
  final String messageActionPinSelf;
  final String messageActionUnpin;
  final String messageActionCopy;
  final String messageActionPreview;
  final String messageActionSave;
  final String messageActionEdit;
  final String messageActionDelete;
  final String conversationDetailsMessages;
  final String conversationDetailsMute;
  final String conversationDetailsPin;
  final String conversationDetailsMarkRead;
  final String conversationDetailsMarkUnread;
  final String conversationDetailsSync;
  final String conversationDetailsArchive;
  final String conversationDetailsUnarchive;
  final String conversationDetailsClearHistory;
  final String conversationDetailsDelete;
  final String conversationBatchToolbarSelected;
  final String conversationBatchToolbarEmpty;
  final String conversationBatchToolbarMarkRead;
  final String conversationBatchToolbarMute;
  final String conversationBatchToolbarArchive;
  final String conversationBatchToolbarCancel;
  final String conversationBatchToolbarBusy;
  final String Function(int count) conversationBatchToolbarSucceededSummary;
  final String Function(int count) conversationBatchToolbarFailedSummary;
  final String conversationBatchToolbarRetryFailed;
  final String conversationBatchToolbarDismiss;
  final String conversationBatchToolbarExpand;
  final String Function(int max) conversationBatchToolbarMaxSelection;
  final String workspaceFrameLoading;
  final String workspaceFrameEmpty;
  final String workspaceFrameFailure;
  final String workspaceFrameRetry;
  final String conversationWorkspaceChatEmpty;
  final String conversationWorkspaceDetailEmpty;
  final String conversationWorkspaceListFailure;
  final String conversationWorkspaceChatFailure;
  final String conversationWorkspaceDetailFailure;
  final String conversationWorkspaceListLoading;
  final String conversationWorkspaceChatLoading;
  final String conversationWorkspaceDetailLoading;
  // General: SearchDateRangeFilter / StorageUsage / ScreenShare
  final String searchDateRangeFilterCustom;
  final String searchDateRangeFilterFrom;
  final String searchDateRangeFilterTo;
  final String searchDateRangeFilterUnlimited;
  final String searchDateRangeFilterInvalid;
  final String inviteCodeLabel;
  final String inviteCodePlaceholder;
  final String inviteCodeOptional;
  final String inviteCodeChecking;
  final String inviteCodeValid;
  final String inviteCodeInviter;
  final String inviteCodeInvalid;
  final String inviteCodeScan;
  final String myInviteTitle;
  final String myInviteCodeLabel;
  final String myInviteCodeUnavailable;
  final String myInviteCopy;
  final String myInviteQrHint;
  final String myInviteShare;
  final String myInviteRegenerate;
  final String myInviteRegenerating;
  final String myInviteCooldown;
  final String myInviteUnitMinutes;
  final String myInviteUnitHours;
  final String myInviteUnitDays;
  final String myInviteStatsTitle;
  final String myInviteDirect;
  final String myInviteLevel2;
  final String myInviteLevel3;
  final String myInviteTotal;
  final String myInviteInviteesTitle;
  final String myInviteInviterTitle;
  final String myInviteNoInviter;
  final String myInviteRelationships;
  final String myInviteNoChildren;
  final String myInviteCollapse;
  final String myInviteExpand;
  final String myInviteInviterUnavailable;
  final String myInviteCurrentUser;
  final String myInviteEmpty;
  final String myInviteLoadMore;
  final String myInviteLoading;
  final String myInviteJoined;
  final String myInviteCountOnly;
  final String storageUsageTitle;
  final String storageUsageUnknownSize;
  final String storageUsageAtLeast;
  final String storageUsageClear;
  final String storageUsageClearing;
  final String storageUsageTotal;
  final String storageUsageDeviceFree;
  final String storageUsageReload;
  final String storageUsageRetry;
  final String storageUsageDismissError;
  final String storageUsageLoading;
  final String storageUsageEmpty;
  final String Function(int count) storageUsageFileCount;
  final String screenShareTitle;
  final String screenShareIdle;
  final String screenShareRequesting;
  final String screenShareSharing;
  final String screenShareViewing;
  final String screenShareUnavailable;
  final String screenShareSourceRow;
  final String screenSharePresenterRow;
  final String screenShareStart;
  final String screenShareStop;
  final String screenShareCancel;
  // Moments：AudienceSheet / VisibilityRuleList
  final String momentAudienceSheetPublic;
  final String momentAudienceSheetPublicHint;
  final String momentAudienceSheetFriends;
  final String momentAudienceSheetFriendsHint;
  final String momentAudienceSheetPrivate;
  final String momentAudienceSheetPrivateHint;
  final String momentAudienceSheetInclude;
  final String momentAudienceSheetIncludeHint;
  final String momentAudienceSheetExclude;
  final String momentAudienceSheetExcludeHint;
  final String momentAudienceSheetPick;
  final String momentAudienceSheetDone;
  final String Function(int count) momentAudienceSheetSelected;
  final String momentsVisibilityHideFromTitle;
  final String momentsVisibilityHideFromHint;
  final String momentsVisibilityMuteTitle;
  final String momentsVisibilityMuteHint;
  final String momentsVisibilityEmpty;
  final String momentsVisibilityRemove;

  /// The visibility rule list's control that adds a person to the rule.
  final String momentsVisibilityAdd;
  final String conversationHeaderSearch;
  final String conversationHeaderAudioCall;
  final String conversationHeaderVideoCall;
  final String conversationHeaderAddMember;
  final String conversationHeaderShare;
  final String conversationHeaderDetails;
  final String Function(int count) conversationHeaderMemberCount;
  final String presenceOnline;
  final String presenceOffline;
  final String presenceBusy;
  final String presenceAway;
  final String imageLoadFailed;
  final String connectionConnecting;
  final String connectionSyncing;
  final String connectionSwitching;
  final String connectionReconnecting;
  final String connectionWaitingForNetwork;
  final String connectionServiceUnavailable;
  final String connectionKicked;
  final String connectionExpired;
  final String connectionUpgradeRequired;
  final String connectionTenantUnavailable;
  final String Function(int seconds) connectionRetryIn;
  final String connectionRetry;
  final String connectionSignIn;
  final String connectionUpdate;
  final String connectionDiagnose;
  final String connectionDevelopmentMode;
  final String accessDiagnosticsTitle;
  final String accessDiagnosticsCurrent;
  final String accessDiagnosticsLines;
  final String accessDiagnosticsRecovery;
  final String accessDiagnosticsAccessPoint;
  final String accessDiagnosticsRegion;
  final String accessDiagnosticsProtocol;
  final String accessDiagnosticsRtt;
  final String accessDiagnosticsSerial;
  final String accessDiagnosticsSource;
  final String accessDiagnosticsManifest;
  final String accessDiagnosticsReportedAccessPoint;
  final String accessDiagnosticsRecoveryRounds;
  final String accessDiagnosticsManifestValid;
  final String accessDiagnosticsManifestStale;
  final String accessDiagnosticsManifestNone;
  final String accessDiagnosticsOn;
  final String accessDiagnosticsOff;
  final String accessDiagnosticsRttGood;
  final String accessDiagnosticsRttFair;
  final String accessDiagnosticsRttPoor;
  final String accessDiagnosticsSourceSeed;
  final String accessDiagnosticsSourceMirror;
  final String accessDiagnosticsSourceRecovery;
  final String accessDiagnosticsSourceDevelopment;
  final String accessDiagnosticsSourceNone;
  final String accessDiagnosticsStatusActive;
  final String accessDiagnosticsStatusDraining;
  final String accessDiagnosticsStatusDisabled;
  final String accessDiagnosticsStatusUnknown;
  final String accessDiagnosticsBreakerOpen;
  final String accessDiagnosticsBreakerHalfOpen;
  final String accessDiagnosticsCurrentTag;
  final String accessDiagnosticsPinnedTag;
  final String accessDiagnosticsPin;
  final String accessDiagnosticsUnpin;
  final String accessDiagnosticsNoLines;
  final String accessDiagnosticsRefresh;
  final String accessDiagnosticsExport;
  final String accessDiagnosticsImport;
  final String accessDiagnosticsImportLabel;
  final String accessDiagnosticsImportPlaceholder;
  final String accessDiagnosticsImportHint;
  final String accessDiagnosticsHealthy;
  final String accessDiagnosticsNotConnected;
  final String accessDiagnosticsAccessPointMismatch;
  final String accessDiagnosticsManifestStaleNotice;
  final String accessDiagnosticsRefreshAdopted;
  final String accessDiagnosticsRefreshUpToDate;
  final String accessDiagnosticsRefreshFailed;
  final String accessDiagnosticsRefreshSkipped;
  final String accessDiagnosticsImportAdopted;
  final String accessDiagnosticsImportUnchanged;
  final String accessDiagnosticsImportRollback;
  final String accessDiagnosticsImportExpired;
  final String accessDiagnosticsImportWrongApp;
  final String accessDiagnosticsImportDevelopmentMode;
  final String accessDiagnosticsImportUntrusted;
  final String accessDiagnosticsImportMalformed;
  final String accessDiagnosticsImportRejected;
  final String accessDiagnosticsExportCopied;
  final String accessDiagnosticsExportFailed;
  final String updatePromptTitleAvailable;
  final String updatePromptTitleRequired;
  final String updatePromptTitleMetered;
  final String updatePromptTitleDownloading;
  final String updatePromptTitleVerifying;
  final String updatePromptTitleReady;
  final String updatePromptTitleInstalling;
  final String updatePromptTitleFailed;
  final String updatePromptVersion;
  final String updatePromptNotes;
  final String updatePromptMessageRequired;
  final String updatePromptMessageRequiredReadOnly;
  final String composerReadOnlyUpdate;
  final String updatePromptMessageMetered;
  final String updatePromptMessageMeteredUnknown;
  final String updatePromptMessageReady;
  final String updatePromptFailManifestUnavailable;
  final String updatePromptFailManifestRejected;
  final String updatePromptFailNoArtifact;
  final String updatePromptFailInsufficientSpace;
  final String updatePromptFailDownload;
  final String updatePromptFailHashMismatch;
  final String updatePromptFailInstall;
  final String updatePromptFailSignatureMismatch;
  final String updatePromptFailDowngrade;
  final String updatePromptFailNotSkippable;
  final String updatePromptFailUnknown;
  final String updatePromptContinueDownload;
  final String updatePromptRestart;
  final String updatePromptRetry;
  final String updatePromptFallbackWebsite;
  final String updatePromptFallbackStore;
  final String updatePromptLater;
  final String updatePromptBackground;
  final String updatePromptSkip;
  final String updatePromptContinueReadOnly;
  final String progressBarLabel;
  final String progressBarLoading;
  final String versionPanelTitle;
  final String versionPanelVersion;
  final String versionPanelBuild;
  final String versionPanelChannel;
  final String versionPanelChannelStable;
  final String versionPanelChannelBeta;
  final String versionPanelChannelInternal;
  final String versionPanelCheck;
  final String versionPanelChecking;
  final String versionPanelUpToDate;
  final String settingsRowBadge;
  final String Function(int count) groupDetailMembersTitle;
  final String groupDetailSearchMembers;
  final String groupDetailNoMatchingMembers;

  /// The profile panel's identity control, which opens the profile editor.
  final String Function(String name) profilePanelEditProfile;

  /// The account page's notice when the menu the SDK returned is incomplete
  /// (`me_menu` answered `complete: false` or could not be read); the host
  /// offers a retry beside it.
  final String profilePanelMenuIncomplete;

  /// Between a comment's author and the person it replies to.
  final String momentReplyTo;

  /// A moment comment row that replies to [name]'s comment [text].
  final String Function(String name, String text) momentReplyToComment;

  /// The comments heading of a moment's detail view (followed by the count).
  final String momentCommentsTitle;

  /// A moment's detail view without comments.
  final String momentNoComments;

  /// The tag on the comment a detail view was opened to.
  final String momentLocatedComment;

  /// The title of the moment detail surface.
  final String momentDetailTitle;

  /// The profile panel's default entry for the user's favorites.
  final String favorites;

  /// The profile panel's default entry for the user's moments.
  final String moments;

  /// The profile panel's default entry for settings.
  final String settings;

  /// The theme mode options a host draws in its settings.
  final String themeSystem;
  final String themeLight;
  final String themeDark;

  /// The reveal key of a secure input (`FlareInput.revealable`).
  final String inputReveal;
  final String inputHide;

  /// The app shell's default navigation names.
  final String navigationChats;
  final String navigationContacts;
  final String navigationProfile;
  final String navigationFriends;
  final String navigationGroups;
  final String navigationNewFriends;

  /// The call device picker's empty selection.
  final String callDevicePickerPlaceholder;

  /// The profile editor's fields and buttons.
  final String profileEditorNickname;
  final String profileEditorBio;
  final String profileEditorBioPlaceholder;
  final String profileEditorCancel;
  final String profileEditorSave;

  /// The emoji tab of the emoji / sticker picker.
  final String emojiPickerEmoji;

  /// 只覆盖需要改的串，其余保持不变。
  final String scanTitle;
  final String scanAlbum;
  final String scanPaste;
  final String scanTorchOn;
  final String scanTorchOff;
  final String scanChooseCode;
  final String scanPreparing;
  final String scanLive;
  final String scanLowLight;
  final String scanLocked;
  final String scanChoosing;
  final String scanPaused;
  final String scanImageDecoding;
  final String scanImageError;
  final String scanNoCodeInImage;
  final String scanRescan;
  final String scanNoCamera;
  final String scanInsecureContext;
  final String scanCameraBusy;
  final String scanCameraError;
  final String scanNotInviteCode;
  final String scanResult;
  final String scanUpgradeRequired;
  final String scanSaveCode;
  final String scanShareCode;
  final String scanCodeExpired;

  final String scanLoginRequired;
  final String scanForeignCode;
  final String scanText;
  final String scanExternalLink;
  final String scanPending;
  final String scanUnknown;

  final String scanAllowAddByQr;
  final String scanOpenExternal;
  final String scanRetryable;
  final String reauthFailed;
  final String reauthTitle;
  final String reauthDestination;
  final String reauthCode;
  final String reauthSendCode;
  final String reauthResendIn;
  final String reauthUnavailable;
  final String scanContinueLogin;
  final String scanProvidedBy;

  FlareStrings copyWith({
    String? scanAllowAddByQr,
    String? scanOpenExternal,
    String? scanRetryable,
    String? reauthFailed,
    String? reauthTitle,
    String? reauthDestination,
    String? reauthCode,
    String? reauthSendCode,
    String? reauthResendIn,
    String? reauthUnavailable,
    String? scanContinueLogin,
    String? scanProvidedBy,

    String? scanLoginRequired,
    String? scanForeignCode,
    String? scanText,
    String? scanExternalLink,
    String? scanPending,
    String? scanUnknown,

    String? scanTitle,
    String? scanAlbum,
    String? scanPaste,
    String? scanTorchOn,
    String? scanTorchOff,
    String? scanChooseCode,
    String? scanPreparing,
    String? scanLive,
    String? scanLowLight,
    String? scanLocked,
    String? scanChoosing,
    String? scanPaused,
    String? scanImageDecoding,
    String? scanImageError,
    String? scanNoCodeInImage,
    String? scanRescan,
    String? scanNoCamera,
    String? scanInsecureContext,
    String? scanCameraBusy,
    String? scanCameraError,
    String? scanNotInviteCode,
    String? scanResult,
    String? scanUpgradeRequired,
    String? scanSaveCode,
    String? scanShareCode,
    String? scanCodeExpired,

    String? microphone,
    String? camera,
    String? flipCamera,
    String? speaker,
    String? hangUp,
    String? callWaitingAnswer,
    String? callDockWaiting,
    String? callEnded,
    String? callAnswerAudio,
    String? callDecline,
    String? callEncrypted,
    String? callYou,
    String? callRedial,
    String? callMaxParticipants,
    String? callInterrupted,
    String? callCalling,
    String? callSwapVideo,
    String? callRinging,
    String? callConnected,
    String? callReconnecting,
    String? callReconnectingShort,
    String? callFailed,
    String? callReturn,
    String? callMinimize,
    String? callExpand,
    String? callCollapse,
    String? callPeerMuted,
    String? callSwitchToVideo,
    String? send,
    String? cancelReply,
    String? noContacts,
    String? noResults,
    String? noMessages,
    String? noContent,
    String? close,
    String? drawerLabel,
    String? modalLabel,
    String? closePreview,
    String? imagePreviewPrevious,
    String? imagePreviewNext,
    String Function(int index, int count)? imagePreviewPosition,
    String? delete,
    String? report,
    String? manage,
    String? selectAll,
    String? retry,
    String? save,
    String? loadMore,
    String? unread,
    String? pluginFileChoose,
    String? pluginFileSelected,
    String? pluginFileUploading,
    String? pluginFileUploaded,
    String? pluginFileFailed,
    String? pluginFileReplace,
    String? pluginFileRemove,
    String? pluginFilePreview,
    String? pluginFileRejected,
    String? loading,
    String? messagePending,
    String? messageSending,
    String? messageSent,
    String? messageRead,
    String? messageFailed,
    String? messageReadSummaryUnread,
    String? messageReadSummaryAllRead,
    String? messageSendFailedRetry,
    String? messageDeleted,
    String? messageEdited,
    String? messageReadOnce,
    String? messageBurnAfterRead,
    String? messageExpired,
    String? addReaction,
    String? readReceipt,
    String Function(int count)? readTab,
    String Function(int count)? unreadTab,
    String? noReadersYet,
    String? everyoneHasRead,
    String? selectedSuffix,
    String? forwardEach,
    String? forwardMerged,
    String? messageBatchPin,
    String? messageBatchPinSelf,
    String? messageBatchClear,
    String? messageBatchUnforwardable,
    String? messageBatchUnforwardableOne,
    String? messageBatchExit,
    String? searchMembers,
    String? everyone,
    String? notifyEveryone,
    String? noMatchingMembers,
    String? quickPhrases,
    String Function(int total)? viewAll,
    String? typing,
    String Function(String name)? typingOne,
    String Function(int count)? typingMany,
    String Function(int count)? newMessages,
    String? scrollToLatest,
    String? sendMessage,
    String? groupCall,
    String Function(int count, String status)? joinedCount,
    String Function(String name)? selfSuffix,
    String? forwardTo,
    String? searchConversations,
    String? noMatchingConversations,
    String Function(int count)? selectedCount,
    String? groupAnnouncement,
    String? collapse,
    String? expand,
    String? packetFinished,
    String? packetTapToClaim,
    String? packetBrand,
    String? packetBusy,
    String? packetUnavailable,
    String? packetStateClaimed,
    String? packetStateExpired,
    String? packetKindLucky,
    String? packetKindNormal,
    String? packetKindExclusive,
    String? packetKindPicker,
    String Function(String name)? packetFromSender,
    String? packetOpenAction,
    String? packetMissed,
    String? packetExpiredNotice,
    String? packetNotEligible,
    String? packetOpenFailed,
    String? packetViewDetails,
    String? packetViewResult,
    String? packetRefundNotice,
    String? packetGroupMembers,
    String? packetCountLimit,
    String? packetClaimPendingReview,
    String? packetCountUnit,
    String? packetChooseRecipient,
    String? packetSend,
    String? packetBestLuck,
    String? packetNoClaims,
    String? packetClaims,
    String? packetDetailTitle,
    String? packetView,
    String? packetRefunded,
    String? packetBadgeLucky,
    String? packetBadgeLuckyShort,
    String? packetBadgeExclusive,
    String? packetForRecipient,
    String? packetNotEligibleName,
    String? packetDeposited,
    String? packetSummarySender,
    String? packetSummaryCompleted,
    String? packetSummaryCount,
    String? packetRefundAt,
    String? packetRefundedNote,
    String? packetDurationSeconds,
    String? packetDurationMinutes,
    String? packetDurationHours,
    String? packetDurationDays,
    String? callRecordVoice,
    String? callRecordVideo,
    String? callRecordWaitingAnswer,
    String? callRecordIncoming,
    String? callRecordGroupRinging,
    String? callRecordInCall,
    String? callRecordGroupOngoing,
    String? callRecordGroupInProgress,
    String? callRecordDuration,
    String? callRecordGroupEndedDuration,
    String? callRecordGroupEnded,
    String? callRecordCancelledByYou,
    String? callRecordCancelledByCaller,
    String? callRecordDeclinedByPeer,
    String? callRecordDeclinedByYou,
    String? callRecordNoAnswer,
    String? callRecordMissed,
    String? callRecordPeerBusy,
    String? callRecordMissedBusy,
    String? callRecordUnavailable,
    String? callRecordFailed,
    String? callRecordJoin,
    String? callRecordCallBack,
    String? callRecordConfirmCallBack,
    String? readReceiptRead,
    String? readReceiptUnread,
    String? readReceiptLoadFailed,
    String? readReceiptUnavailable,
    String? readReceiptLoadMore,
    String? readReceiptLoadMoreFailed,
    String? packetRefundedNotice,
    String? meMenuMoments,
    String? meMenuReports,
    String? meMenuInvite,
    String? meMenuSettings,
    String? meMenuPluginFallback,
    String? forwardRecordTitle,
    String? forwardRecordTotal,
    String? forwardRecordTotalOne,
    String? forwardRecordMore,
    String? forwardRecordMoreOne,
    String? forwardRecordViewDetails,
    String? forwardRecordUnknownSender,
    String? forwardRecordEmpty,
    String? forwardRecordCountSuffix,
    String? forwardRecordCardLabel,
    String? pluginViewVotesOne,
    String? myInviteCountOnlyOne,
    String? messageMenuLoading,
    String? locationTitle,
    String? locationSend,
    String? locationLocateMe,
    String? locationLocating,
    String? locationDenied,
    String? locationSearchPlaceholder,
    String? locationNoResults,
    String? locationMapUnavailable,
    String? locationOpenInMaps,
    String? locationCurrent,
    String? locationCardPlace,
    String? contactPickerTitle,
    String? contactPickerFriends,
    String? contactPickerGroupMembers,
    String? contactPickerSearch,
    String? contactPickerEmpty,
    String? contactPickerSelfSuffix,
    String? locationOsmAttribution,
    String? pluginViewSubmit,
    String? pluginViewCopyReference,
    String? pluginViewEnded,
    String? pluginViewDeadlinePassed,
    String? pluginViewSeeAll,
    String? pluginViewDetail,
    String? pluginViewMore,
    String? pluginViewUnknownStatus,
    String? pluginViewOffline,
    String? pluginViewAvailableOnline,
    String? pluginViewLoadFailedTitle,
    String? pluginViewNoOptions,
    String? pluginViewNoOptionsHelp,
    String? pluginViewUploading,
    String? pluginViewGroupCommon,
    String? pluginViewGroupRecords,
    String? pluginViewDone,
    String? pluginViewEndOfList,
    String? pluginViewReferences,
    String? pluginViewFilterEmpty,
    String? pluginViewClearFilter,
    String? pluginViewMe,
    String? pluginViewUnavailableDisabled,
    String? pluginViewUnavailableNotInstalled,
    String? pluginViewUnavailableNoPermission,
    String? pluginViewUnavailableUnsupportedPlatform,
    String? pluginViewUnavailableIncompatibleVersion,
    String? pluginViewUnavailableCatalogUnreachable,
    String? pluginViewUnavailableUnboundCopy,
    String? pluginPageRefresh,
    String? pluginViewMaxSelections,
    String? pluginViewAll,
    String? accountTransactions,
    String? accountEmpty,
    String? accountEmptyDescription,
    String? accountInformation,
    String? accountOtherWallets,
    String? accountEntryDetails,
    String? accountEntryId,
    String? accountType,
    String? accountToday,
    String? accountYesterday,
    String? walletSetupTitle,
    String? walletSetupBody,
    String? realnamePhotosNeeded,
    String? realnamePhotosNeededOne,
    String? accountOtherEntries,
    String? accountShowBalance,
    String? accountHideBalance,
    String? accountBalanceHidden,
    String? accountDayFormat,
    String? accountDayYearFormat,
    String? pluginViewEmpty,
    String? pluginViewLoading,
    String? pluginViewLoadMore,
    String? pluginFormMoneyRange,
    String? pluginViewStepPosition,
    String? pluginViewUnavailableUpgradeRequired,
    String? pluginUpgradeAction,
    String? pluginUpgradeNotAvailable,
    String? pluginUpgradeBadge,
    String? pluginUpgradeTitle,
    String? pluginUpgradeDescription,
    String? pluginViewQrExpired,
    String? pluginViewQrRefresh,
    String? pluginViewStepPending,
    String? pluginViewStepCurrent,
    String? pluginViewStepDone,
    String? pluginViewStepFailed,
    String? pluginViewTrendUp,
    String? pluginViewTrendDown,
    String? pluginViewTrendFlat,
    String? pluginViewImageUnavailable,
    String? pluginFormatSeconds,
    String? pluginFormatCountUnits,
    String? pluginFormChooseImage,
    String? pluginFormCaptureDocument,
    String? pluginFormDocumentFront,
    String? pluginFormDocumentBack,
    String? pluginFormDocumentHolding,
    String? capabilityConsentTitle,
    String? capabilityConsentPurpose,
    String? capabilityConsentAllowOnce,
    String? capabilityConsentAllowAlways,
    String? capabilityConsentDeny,
    String? capabilityConsentNote,
    String? capabilityDocumentCapture,
    String? capabilityPaymentConfirmation,
    String? capabilityLocationCoarse,
    String? capabilityLocationFine,
    String? capabilityCamera,
    String? capabilityMicrophone,
    String? capabilityRtcSession,
    String? capabilityGeneric,
    String? documentCaptureHintFront,
    String? documentCaptureHintBack,
    String? documentCaptureHintHolding,
    String? documentCaptureShoot,
    String? documentCaptureRetake,
    String? documentCaptureUse,
    String? documentCaptureHintGlare,
    String? documentSlotTapToCapture,
    String? documentSlotUploadFailed,
    String? documentSlotUploading,
    String? documentSlotCaptured,
    String? documentSlotCapturedRetake,
    String? documentCaptureFromAlbum,
    String? documentCaptureProcessing,
    String? documentCaptureCameraUnavailable,
    String? documentCaptureTooLarge,
    String? documentCaptureFailed,
    String? documentCaptureFormat,
    String? documentCaptureNotAccepted,
    String? paymentConfirmationTitle,
    String? paymentConfirmationPayee,
    String? paymentConfirmationItem,
    String? paymentConfirmationOrder,
    String? paymentConfirmationRequestedBy,
    String? paymentConfirmationExpiresIn,
    String? paymentConfirmationExpired,
    String? paymentConfirmationInvalid,
    String? pluginBundleOpening,
    String? pluginBundleUnavailable,
    String? pluginBundleCrashed,
    String? pluginBundleCrashedHint,
    String? pluginBundleReload,
    String? pluginBundleClosed,
    String? pluginBundleExternalTitle,
    String? pluginBundleExternalMessage,
    String? pluginBundleExternalOpen,
    String? pluginBundleCopied,
    String? pluginBridgeErrorInvalidEnvelope,
    String? pluginBridgeErrorUnsupportedBridge,
    String? pluginBridgeErrorNotReady,
    String? pluginBridgeErrorMethodNotFound,
    String? pluginBridgeErrorInvalidParams,
    String? pluginBridgeErrorPayloadTooLarge,
    String? pluginBridgeErrorPermissionDenied,
    String? pluginBridgeErrorRateLimited,
    String? pluginBridgeErrorCancelled,
    String? pluginBridgeErrorGestureRequired,
    String? pluginBridgeErrorQuotaExceeded,
    String? pluginBridgeErrorNotFound,
    String? pluginBridgeErrorUnavailable,
    String? pluginBridgeErrorTimeout,
    String? pluginBridgeErrorOperationFailed,
    String? pluginBridgeErrorRevoked,
    String? pluginBridgeErrorInternal,
    String? paymentConfirmationConfirm,
    String? paymentConfirmationVerifying,
    String? paymentConfirmationInsufficient,
    String? paymentConfirmationTopUp,
    String? paymentConfirmationStartAgain,
    String? pinInputProgress,
    String? pluginProtectedMediaReason,
    String? pluginProtectedMediaNotice,
    String? pluginProtectedMediaOwnNotice,
    String? pluginProtectedMediaView,
    String? pluginProtectedMediaTapToView,
    String? pluginProtectedMediaHide,
    String? pluginProtectedMediaUnavailable,
    String? pluginProtectedMediaNotPreviewable,
    String? pluginLocationLocate,
    String? pluginLocationRelocate,
    String? pluginLocationClear,
    String? pluginLocationLocating,
    String? pluginLocationEmpty,
    String? pluginLocationCoarse,
    String? pluginLocationFine,
    String? pluginLocationAccuracy,
    String? pluginViewVotes,
    String? pluginViewRemaining,
    String? pluginViewDateTimeFormat,
    String? pluginViewDateTimeYearFormat,
    String? pluginFormRequired,
    String? pluginFormTooLong,
    String? pluginFormOutOfRange,
    String? pluginFormTooFewItems,
    String? pluginFormTooManyItems,
    String? pluginFormDuplicateItem,
    String? pluginFormInvalid,
    String? select,
    String? selectDate,
    String? selectTime,
    String? packetFieldTotal,
    String? packetFieldEach,
    String? packetFieldAmount,
    String? packetFieldCount,
    String? packetCountPlaceholder,
    String? packetFieldRecipient,
    String? packetGreetingLabel,
    String? packetDefaultGreeting,
    String? packetSubmit,
    String? packetPayTitle,
    String? packetPayMethod,
    String? packetPayConfirm,
    String? packetInsufficient,
    String? commands,
    String? noMatchingCommands,
    String? translating,
    String Function(String provider)? translatedBy,
    String? translated,
    String? hideOriginal,
    String? showOriginal,
    String? scanToAddMe,
    String? cancel,
    String? releaseToCancel,
    String? voiceRecordingCancel,
    String? voiceRecordingSend,
    String? conversationRowDraft,
    String? conversationRowMention,
    String? createPoll,
    String? pollQuestionHint,
    String Function(int index)? pollOptionHint,
    String? removeOption,
    String? addOption,
    String? allowMultiple,
    String? submitPoll,
    String? chatBackground,
    String? chatReactionFailed,
    String? decrease,
    String? increase,
    String? previousMonth,
    String? nextMonth,
    String Function(int year, int month)? yearMonth,
    String Function(int count)? ratingStars,
    String? unlike,
    String? like,
    String? comment,
    String? changeCover,
    String? post,
    String? momentTextHint,
    String? addImage,
    String? pickLocation,
    String? pickVisibility,
    String? more,
    String? searchViewMore,
    String? momentActions,
    String? removeImage,
    String? hideTranscript,
    String? showTranscript,
    String? recent,
    String? searchEmoji,
    String? noMatchingEmoji,
    String? emptyStickerPack,
    String? sticker,
    String? actionImage,
    String? actionCamera,
    String? actionFile,
    String? actionLocation,
    String? actionCard,
    String? actionVote,
    String? actionTask,
    String? actionSchedule,
    String? actionVideo,
    String? actionLink,
    String? actionAnnouncement,
    String? actionNotification,
    String? actionMiniProgram,
    String? actionTranslate,
    String? incomingVideoCall,
    String? incomingVoiceCall,
    String? reject,
    String? accept,
    String? back,
    String? confirm,
    String Function(int count)? confirmCount,
    String Function(int count)? memberCount,
    String? clear,
    String Function(int words, int chars)? wordCharCount,
    String? changeAvatar,
    String? qrCode,
    String? myQrCode,
    String? play,
    String? pause,
    String? download,
    String? showInFolder,
    String? downloading,
    String? downloaded,
    String? voicePlaybackFailed,
    String? videoLoadFailed,
    String? mediaUnavailableImage,
    String? mediaUnavailableVideo,
    String? mediaUnavailableAudio,
    String? permissionNotifications,
    String? permissionStorage,
    String? permissionPhotos,
    String? permissionContacts,
    String? permissionLocation,
    String? permissionScreen,
    String? permissionVerbMicrophone,
    String? permissionVerbCamera,
    String? permissionVerbNotifications,
    String? permissionVerbStorage,
    String? permissionVerbPhotos,
    String? permissionVerbContacts,
    String? permissionVerbLocation,
    String? permissionVerbScreen,
    String? permissionThisFeature,
    String Function(String noun)? permissionTitle,
    String Function(String feature, String verb)?
    permissionUndeterminedDescription,
    String Function(String feature, String verb)? permissionDeniedDescription,
    String Function(String feature, String verb)?
    permissionRestrictedDescription,
    String Function(String feature, String verb)?
    permissionUnavailableDescription,
    String? permissionAllow,
    String? permissionOpenSettings,
    String? permissionStateUndetermined,
    String? permissionStateDenied,
    String? permissionStateRestricted,
    String? permissionStateUnavailable,
    String? permissionStateGranted,
    String? search,
    String? noGroups,
    String? noConversations,
    String? groupMembers,
    String? groupOwner,
    String? groupAdmin,
    String? addMember,
    String? loginDevices,
    String? currentDevice,
    String? filesAndMedia,
    String? notificationSettings,
    String? notificationDeliveryTitle,
    String? notificationDeliveryNewMessages,
    String? notificationStatusOn,
    String? notificationStatusOff,
    String? notificationStatusNotTurnedOn,
    String? backgroundDeliveryLabel,
    String? backgroundDeliveryUnrestricted,
    String? backgroundDeliveryOptimized,
    String? backgroundDeliveryRestricted,
    String? backgroundDeliveryExplanation,
    String? backgroundDeliveryAutoStartHint,
    String? backgroundDeliveryBattery,
    String? backgroundDeliveryAutoStart,
    String? inAppNotificationLabel,
    String? inAppNotificationOpenHint,
    String? inAppNotificationMention,
    String? inAppNotificationUrgent,
    String? quietHoursTitle,
    String? quietHoursLabel,
    String? quietHoursStart,
    String? quietHoursEnd,
    String? quietHoursRepeat,
    String? quietHoursAllowMentions,
    String? quietHoursFooter,
    String? weekdayEveryDay,
    String? weekdayWeekdays,
    String? weekdayWeekends,
    String? weekdayMonday,
    String? weekdayTuesday,
    String? weekdayWednesday,
    String? weekdayThursday,
    String? weekdayFriday,
    String? weekdaySaturday,
    String? weekdaySunday,
    String? notificationPreviewTitle,
    String? notificationPreviewLabel,
    String? notificationPreviewFull,
    String? notificationPreviewSenderOnly,
    String? notificationPreviewHidden,
    String? notificationPreviewFooter,
    String? multiDeviceTitle,
    String? multiDeviceLabel,
    String? multiDeviceDelay,
    String? multiDeviceImmediate,
    String? multiDeviceBadgeOnly,
    String? multiDeviceFooter,
    String Function(int count)? inAppNotificationCount,
    String Function(String time)? quietHoursNextDay,
    String? confirmAction,
    String? transferQueue,
    String? noTransfers,
    String? retryFailedTransfers,
    String? reload,
    String? today,
    String? yesterday,
    String? timeRange,
    String? searchIdleHint,
    String? searchPanelSearching,
    String? recentSearchesTitle,
    String? recentSearchesClear,
    String? recentSearchesClearLabel,
    String? permissionDismiss,
    String? permissionNotNow,
    String? permissionSoftAskNotificationsTitle,
    String? permissionSoftAskNotificationsBody,
    String? permissionSoftAskNotificationsDeniedBody,
    String? permissionSoftAskNotificationsAction,
    String? composerPlaceholder,
    String? composerAttachmentPreview,
    String? composerImageCaption,
    String? composerImagePreview,
    String? composerVideoCaption,
    String? composerReply,
    String? composerEditingMessage,
    String? composerCancelEdit,
    String? composerSaveEdit,
    String? composerEditingPlaceholder,
    String? composerVoice,
    String? composerVoiceRecording,
    String? composerVoiceCancel,
    String? composerBold,
    String? composerItalic,
    String? composerStrike,
    String? composerUnderline,
    String? composerCode,
    String? composerCodeBlock,
    String? composerLink,
    String? composerParagraph,
    String? composerDivider,
    String? composerHeading,
    String? composerQuote,
    String? composerList,
    String? composerOrderedList,
    String? composerEmoji,
    String? composerMention,
    String? composerVoiceInput,
    String? composerRichText,
    String? composerExpandInput,
    String? inlineVoiceMicrophoneUnavailable,
    String? inlineVoiceSendFailed,
    String? inlineVoiceKeyboard,
    String? inlineVoicePause,
    String? inlineVoiceStart,
    String? inlineVoicePreview,
    String? inlineVoiceResume,
    String? inlineVoiceDiscard,
    String? messageListLoadOlder,
    String? messageListLoadNewer,
    String? messageRecalledSelf,
    String? messageRecalledPeer,
    String Function(String name)? messageRecalledGroupOther,
    String Function(String name, String summary)? quotedMessage,
    String Function(String name, String summary)? jumpedToMessage,
    String? previewMessage,
    String? previewRichText,
    String? previewGif,
    String? previewImage,
    String Function(String label)? previewImageNamed,
    String? previewVideo,
    String? previewAudio,
    String? previewFile,
    String Function(String name)? previewFileNamed,
    String? previewLocation,
    String Function(String label)? previewLocationNamed,
    String? previewCard,
    String Function(String label)? previewCardNamed,
    String? previewSticker,
    String? previewEmoji,
    String? previewQuote,
    String? previewLink,
    String? previewForward,
    String? previewThread,
    String Function(int count)? previewForwardCount,
    String? previewMiniProgram,
    String? previewImageGroup,
    String Function(int count)? previewImageGroupCount,
    String? previewSystem,
    String? previewNotification,
    String? previewVote,
    String? previewTask,
    String? previewSchedule,
    String? previewAnnouncement,
    String? previewCustom,
    String? previewPlaceholder,
    String? previewUnknown,
    String? systemEventGroupCreated,
    String? systemEventGroupMemberJoined,
    String? systemEventGroupMemberRemoved,
    String? systemEventGroupMemberLeft,
    String? systemEventGroupMemberMuted,
    String? systemEventGroupMemberUnmuted,
    String? systemEventGroupOwnerTransferred,
    String? systemEventGroupDissolved,
    String? systemEventGroupAnnouncementUpdated,
    String? systemEventFriendshipEstablished,
    String? systemEventGroupProfileUpdated,
    String Function(String name)? systemEventGroupProfileUpdatedNamed,
    String? systemEventGroupMemberRolesChanged,
    String? systemEventGroupMuted,
    String? systemEventGroupUnmuted,
    String Function(String idTail)? displayNameUser,
    String? displayNameUnknownUser,
    String? displayNameGroup,
    String? displayNameSystem,
    String? displayNameAi,
    String? displayNameCustomer,
    String? displayNameChannel,
    String? displayNameBroadcast,
    String? displayNameTemp,
    String? displayNameSeparator,
    String Function(String names, int total, int others)?
    displayNameMembersMore,
    String? unknownMessageHint,
    String? unknownMessageUnsupported,
    String? unknownMessageDiagnostic,
    String? emojiPickerEmpty,
    String? stickerPanelEmpty,
    String? quickPhrasesTitle,
    String? qrCardHint,
    String? qrCardUnavailable,
    String? announcementReadBarConfirmRead,
    String? announcementReadBarViewUnread,
    String Function(int read, int total)? announcementReadBarReadCount,
    String? newFriendRequestsEmpty,
    String? newFriendRequestsAccept,
    String? newFriendRequestsReject,
    String? newFriendRequestsPending,
    String? newFriendRequestsWithdraw,
    String? contactMatchListAdd,
    String? contactMatchListEmpty,
    String? startConversationSheetSearchPlaceholder,
    String? startConversationSheetEmpty,
    String? unknownUserPlaceholderUnknown,
    String? unknownUserPlaceholderDeactivated,
    String? unknownUserPlaceholderBlocked,
    String? unknownUserPlaceholderUnreachable,
    String? contactDetailInfo,
    String? contactDetailRemark,
    String? contactDetailDescription,
    String? contactDetailStar,
    String? contactDetailNotSet,
    String? contactDetailVoice,
    String? contactDetailVideo,
    String? contactDetailBlock,
    String? contactDetailRemove,
    String? relationActionBarAdd,
    String? relationActionBarAccept,
    String? relationActionBarRemove,
    String? relationActionBarBlock,
    String? relationActionBarUnblock,
    String? relationActionBarPending,
    String? relationActionBarBusy,
    String? relationActionBarDismissError,
    String? relationActionBarEmpty,
    String? memberRoleSheetMemberRole,
    String? memberRoleSheetMuted,
    String? memberRoleSheetPromote,
    String? memberRoleSheetDemote,
    String? memberRoleSheetMute,
    String? memberRoleSheetUnmute,
    String? memberRoleSheetRemove,
    String? memberRoleSheetTransferOwner,
    String? memberRoleSheetDangerGroup,
    String? memberRoleSheetEmpty,
    String? memberRoleSheetOwnerProtected,
    String? groupPermissionMatrixTitle,
    String? groupPermissionMatrixReadOnlyHint,
    String? groupPermissionMatrixJoinPolicy,
    String? groupPermissionMatrixJoinPolicyDescription,
    String? groupPermissionMatrixJoinInvite,
    String? groupPermissionMatrixJoinApproval,
    String? groupPermissionMatrixJoinOpen,
    String? groupPermissionMatrixUnknownJoinPolicy,
    String? groupPermissionMatrixMuteAll,
    String? groupPermissionMatrixMuteAllDescription,
    String? groupPermissionMatrixOnlyAdminCanAtAll,
    String? groupPermissionMatrixOnlyAdminCanAtAllDescription,
    String? groupPermissionMatrixOnlyAdminCanPin,
    String? groupPermissionMatrixOnlyAdminCanPinDescription,
    String? groupPermissionMatrixShareCardPermission,
    String? groupPermissionMatrixShareCardPermissionDescription,
    String? groupPermissionMatrixOn,
    String? groupPermissionMatrixOff,
    String? groupPermissionMatrixBusy,
    String? groupPermissionMatrixDismissError,
    String? groupDetailGroupFallback,
    String? groupDetailInfo,
    String? groupDetailName,
    String? groupDetailNotSet,
    String? groupDetailSettingUnavailable,
    String? groupDetailMyInGroup,
    String? groupDetailMyNickname,
    String? groupDetailNicknamePlaceholder,
    String? groupDetailMuteNotif,
    String? groupDetailPinGroup,
    String? groupDetailManage,
    String? groupDetailDiscoverable,
    String? groupDetailJoinMode,
    String? groupDetailJoinOpen,
    String? groupDetailJoinApproval,
    String? groupDetailJoinInvite,
    String? groupDetailJoinRequests,
    String? groupDetailMuteAll,
    String? groupDetailInviteLink,
    String? groupDetailInviteLinkHint,
    String? groupDetailCopyCode,
    String? groupDetailCannotGenerate,
    String? groupDetailPerms,
    String? groupDetailOnlyAdminAtAll,
    String? groupDetailOnlyAdminPin,
    String? groupDetailShareCard,
    String? groupDetailForbidFriendRequests,
    String? groupDetailRequestFriend,
    String? groupDetailLeave,
    String? groupDetailDissolve,
    String? groupDetailLeaveConfirm,
    String? groupDetailDissolveConfirm,
    String? groupDetailSave,
    String? groupDetailEditName,
    String? groupDetailEditAnnouncement,
    String? groupDetailMemberManage,
    String? groupDetailSetAdmin,
    String? groupDetailUnsetAdmin,
    String? groupDetailMute,
    String? groupDetailUnmute,
    String? groupDetailTransferOwner,
    String? groupDetailConfirmTransfer,
    String? groupDetailRemoveMember,
    String? groupDetailInvite,
    String? groupDetailInviteEmpty,
    String? groupDetailApprove,
    String? groupDetailLoading,
    String? groupDetailNoRequests,
    String? groupDetailUnavailable,
    String? groupDetailUnavailableHint,
    String Function(int count)? groupDetailMemberCount,
    String Function(int count)? groupDetailInviteConfirm,
    String Function(String name)? groupDetailTransferConfirm,
    String? conversationActionSheetPin,
    String? conversationActionSheetUnpin,
    String? conversationActionSheetMute,
    String? conversationActionSheetUnmute,
    String? conversationActionSheetMarkRead,
    String? conversationActionSheetMarkUnread,
    String? conversationActionSheetArchive,
    String? conversationActionSheetUnarchive,
    String? conversationActionSheetHide,
    String? conversationActionSheetClearHistory,
    String? conversationActionSheetEmpty,
    String? conversationHeaderAddActions,
    String? conversationHeaderMoreActions,
    String? messageActionSheetLabel,
    String? messageActionSheetEmpty,
    String? messageSpoilerReveal,
    String Function(int count)? messageImageGroupLabel,
    String Function(int index, int count)? messageImageGroupItem,
    String Function(int index, int count, int more)? messageImageGroupItemMore,
    String? messageActionReply,
    String? messageActionForward,
    String? messageActionRecall,
    String? messageActionResend,
    String? messageActionMultiSelect,
    String? messageActionMark,
    String? messageActionPin,
    String? messageActionPinSelf,
    String? messageActionUnpin,
    String? messageActionCopy,
    String? messageActionPreview,
    String? messageActionSave,
    String? messageActionEdit,
    String? messageActionDelete,
    String? conversationDetailsMessages,
    String? conversationDetailsMute,
    String? conversationDetailsPin,
    String? conversationDetailsMarkRead,
    String? conversationDetailsMarkUnread,
    String? conversationDetailsSync,
    String? conversationDetailsArchive,
    String? conversationDetailsUnarchive,
    String? conversationDetailsClearHistory,
    String? conversationDetailsDelete,
    String? conversationBatchToolbarSelected,
    String? conversationBatchToolbarEmpty,
    String? conversationBatchToolbarMarkRead,
    String? conversationBatchToolbarMute,
    String? conversationBatchToolbarArchive,
    String? conversationBatchToolbarCancel,
    String? conversationBatchToolbarBusy,
    String Function(int count)? conversationBatchToolbarSucceededSummary,
    String Function(int count)? conversationBatchToolbarFailedSummary,
    String? conversationBatchToolbarRetryFailed,
    String? conversationBatchToolbarDismiss,
    String? conversationBatchToolbarExpand,
    String Function(int max)? conversationBatchToolbarMaxSelection,
    String? workspaceFrameLoading,
    String? workspaceFrameEmpty,
    String? workspaceFrameFailure,
    String? workspaceFrameRetry,
    String? conversationWorkspaceChatEmpty,
    String? conversationWorkspaceDetailEmpty,
    String? conversationWorkspaceListFailure,
    String? conversationWorkspaceChatFailure,
    String? conversationWorkspaceDetailFailure,
    String? conversationWorkspaceListLoading,
    String? conversationWorkspaceChatLoading,
    String? conversationWorkspaceDetailLoading,
    String? searchDateRangeFilterCustom,
    String? searchDateRangeFilterFrom,
    String? searchDateRangeFilterTo,
    String? searchDateRangeFilterUnlimited,
    String? searchDateRangeFilterInvalid,
    String? inviteCodeLabel,
    String? inviteCodePlaceholder,
    String? inviteCodeOptional,
    String? inviteCodeChecking,
    String? inviteCodeValid,
    String? inviteCodeInviter,
    String? inviteCodeInvalid,
    String? inviteCodeScan,
    String? myInviteTitle,
    String? myInviteCodeLabel,
    String? myInviteCodeUnavailable,
    String? myInviteCopy,
    String? myInviteQrHint,
    String? myInviteShare,
    String? myInviteRegenerate,
    String? myInviteRegenerating,
    String? myInviteCooldown,
    String? myInviteUnitMinutes,
    String? myInviteUnitHours,
    String? myInviteUnitDays,
    String? myInviteStatsTitle,
    String? myInviteDirect,
    String? myInviteLevel2,
    String? myInviteLevel3,
    String? myInviteTotal,
    String? myInviteInviteesTitle,
    String? myInviteInviterTitle,
    String? myInviteNoInviter,
    String? myInviteRelationships,
    String? myInviteNoChildren,
    String? myInviteCollapse,
    String? myInviteExpand,
    String? myInviteInviterUnavailable,
    String? myInviteCurrentUser,
    String? myInviteEmpty,
    String? myInviteLoadMore,
    String? myInviteLoading,
    String? myInviteJoined,
    String? myInviteCountOnly,
    String? storageUsageTitle,
    String? storageUsageUnknownSize,
    String? storageUsageAtLeast,
    String? storageUsageClear,
    String? storageUsageClearing,
    String? storageUsageTotal,
    String? storageUsageDeviceFree,
    String? storageUsageReload,
    String? storageUsageRetry,
    String? storageUsageDismissError,
    String? storageUsageLoading,
    String? storageUsageEmpty,
    String Function(int count)? storageUsageFileCount,
    String? screenShareTitle,
    String? screenShareIdle,
    String? screenShareRequesting,
    String? screenShareSharing,
    String? screenShareViewing,
    String? screenShareUnavailable,
    String? screenShareSourceRow,
    String? screenSharePresenterRow,
    String? screenShareStart,
    String? screenShareStop,
    String? screenShareCancel,
    String? momentAudienceSheetPublic,
    String? momentAudienceSheetPublicHint,
    String? momentAudienceSheetFriends,
    String? momentAudienceSheetFriendsHint,
    String? momentAudienceSheetPrivate,
    String? momentAudienceSheetPrivateHint,
    String? momentAudienceSheetInclude,
    String? momentAudienceSheetIncludeHint,
    String? momentAudienceSheetExclude,
    String? momentAudienceSheetExcludeHint,
    String? momentAudienceSheetPick,
    String? momentAudienceSheetDone,
    String Function(int count)? momentAudienceSheetSelected,
    String? momentsVisibilityHideFromTitle,
    String? momentsVisibilityHideFromHint,
    String? momentsVisibilityMuteTitle,
    String? momentsVisibilityMuteHint,
    String? momentsVisibilityEmpty,
    String? momentsVisibilityRemove,
    String? momentsVisibilityAdd,
    String? conversationHeaderSearch,
    String? conversationHeaderAudioCall,
    String? conversationHeaderVideoCall,
    String? conversationHeaderAddMember,
    String? conversationHeaderShare,
    String? conversationHeaderDetails,
    String Function(int count)? conversationHeaderMemberCount,
    String? presenceOnline,
    String? presenceOffline,
    String? presenceBusy,
    String? presenceAway,
    String? imageLoadFailed,
    String? connectionConnecting,
    String? connectionSyncing,
    String? connectionSwitching,
    String? connectionReconnecting,
    String? connectionWaitingForNetwork,
    String? connectionServiceUnavailable,
    String? connectionKicked,
    String? connectionExpired,
    String? connectionUpgradeRequired,
    String? connectionTenantUnavailable,
    String Function(int seconds)? connectionRetryIn,
    String? connectionRetry,
    String? connectionSignIn,
    String? connectionUpdate,
    String? connectionDiagnose,
    String? connectionDevelopmentMode,
    String? accessDiagnosticsTitle,
    String? accessDiagnosticsCurrent,
    String? accessDiagnosticsLines,
    String? accessDiagnosticsRecovery,
    String? accessDiagnosticsAccessPoint,
    String? accessDiagnosticsRegion,
    String? accessDiagnosticsProtocol,
    String? accessDiagnosticsRtt,
    String? accessDiagnosticsSerial,
    String? accessDiagnosticsSource,
    String? accessDiagnosticsManifest,
    String? accessDiagnosticsReportedAccessPoint,
    String? accessDiagnosticsRecoveryRounds,
    String? accessDiagnosticsManifestValid,
    String? accessDiagnosticsManifestStale,
    String? accessDiagnosticsManifestNone,
    String? accessDiagnosticsOn,
    String? accessDiagnosticsOff,
    String? accessDiagnosticsRttGood,
    String? accessDiagnosticsRttFair,
    String? accessDiagnosticsRttPoor,
    String? accessDiagnosticsSourceSeed,
    String? accessDiagnosticsSourceMirror,
    String? accessDiagnosticsSourceRecovery,
    String? accessDiagnosticsSourceDevelopment,
    String? accessDiagnosticsSourceNone,
    String? accessDiagnosticsStatusActive,
    String? accessDiagnosticsStatusDraining,
    String? accessDiagnosticsStatusDisabled,
    String? accessDiagnosticsStatusUnknown,
    String? accessDiagnosticsBreakerOpen,
    String? accessDiagnosticsBreakerHalfOpen,
    String? accessDiagnosticsCurrentTag,
    String? accessDiagnosticsPinnedTag,
    String? accessDiagnosticsPin,
    String? accessDiagnosticsUnpin,
    String? accessDiagnosticsNoLines,
    String? accessDiagnosticsRefresh,
    String? accessDiagnosticsExport,
    String? accessDiagnosticsImport,
    String? accessDiagnosticsImportLabel,
    String? accessDiagnosticsImportPlaceholder,
    String? accessDiagnosticsImportHint,
    String? accessDiagnosticsHealthy,
    String? accessDiagnosticsNotConnected,
    String? accessDiagnosticsAccessPointMismatch,
    String? accessDiagnosticsManifestStaleNotice,
    String? accessDiagnosticsRefreshAdopted,
    String? accessDiagnosticsRefreshUpToDate,
    String? accessDiagnosticsRefreshFailed,
    String? accessDiagnosticsRefreshSkipped,
    String? accessDiagnosticsImportAdopted,
    String? accessDiagnosticsImportUnchanged,
    String? accessDiagnosticsImportRollback,
    String? accessDiagnosticsImportExpired,
    String? accessDiagnosticsImportWrongApp,
    String? accessDiagnosticsImportDevelopmentMode,
    String? accessDiagnosticsImportUntrusted,
    String? accessDiagnosticsImportMalformed,
    String? accessDiagnosticsImportRejected,
    String? accessDiagnosticsExportCopied,
    String? accessDiagnosticsExportFailed,
    String? updatePromptTitleAvailable,
    String? updatePromptTitleRequired,
    String? updatePromptTitleMetered,
    String? updatePromptTitleDownloading,
    String? updatePromptTitleVerifying,
    String? updatePromptTitleReady,
    String? updatePromptTitleInstalling,
    String? updatePromptTitleFailed,
    String? updatePromptVersion,
    String? updatePromptNotes,
    String? updatePromptMessageRequired,
    String? updatePromptMessageRequiredReadOnly,
    String? composerReadOnlyUpdate,
    String? updatePromptMessageMetered,
    String? updatePromptMessageMeteredUnknown,
    String? updatePromptMessageReady,
    String? updatePromptFailManifestUnavailable,
    String? updatePromptFailManifestRejected,
    String? updatePromptFailNoArtifact,
    String? updatePromptFailInsufficientSpace,
    String? updatePromptFailDownload,
    String? updatePromptFailHashMismatch,
    String? updatePromptFailInstall,
    String? updatePromptFailSignatureMismatch,
    String? updatePromptFailDowngrade,
    String? updatePromptFailNotSkippable,
    String? updatePromptFailUnknown,
    String? updatePromptContinueDownload,
    String? updatePromptRestart,
    String? updatePromptRetry,
    String? updatePromptFallbackWebsite,
    String? updatePromptFallbackStore,
    String? updatePromptLater,
    String? updatePromptBackground,
    String? updatePromptSkip,
    String? updatePromptContinueReadOnly,
    String? progressBarLabel,
    String? progressBarLoading,
    String? versionPanelTitle,
    String? versionPanelVersion,
    String? versionPanelBuild,
    String? versionPanelChannel,
    String? versionPanelChannelStable,
    String? versionPanelChannelBeta,
    String? versionPanelChannelInternal,
    String? versionPanelCheck,
    String? versionPanelChecking,
    String? versionPanelUpToDate,
    String? settingsRowBadge,
    String Function(int count)? groupDetailMembersTitle,
    String? groupDetailSearchMembers,
    String? groupDetailNoMatchingMembers,
    String Function(String name)? profilePanelEditProfile,
    String? profilePanelMenuIncomplete,
    String? momentReplyTo,
    String Function(String name, String text)? momentReplyToComment,
    String? momentCommentsTitle,
    String? momentNoComments,
    String? momentLocatedComment,
    String? momentDetailTitle,
    String? favorites,
    String? moments,
    String? settings,
    String? themeSystem,
    String? themeLight,
    String? themeDark,
    String? inputReveal,
    String? inputHide,
    String? navigationChats,
    String? navigationContacts,
    String? navigationProfile,
    String? navigationFriends,
    String? navigationGroups,
    String? navigationNewFriends,
    String? callDevicePickerPlaceholder,
    String? profileEditorNickname,
    String? profileEditorBio,
    String? profileEditorBioPlaceholder,
    String? profileEditorCancel,
    String? profileEditorSave,
    String? emojiPickerEmoji,
  }) {
    return FlareStrings(
      scanAllowAddByQr: scanAllowAddByQr ?? this.scanAllowAddByQr,
      scanOpenExternal: scanOpenExternal ?? this.scanOpenExternal,
      scanRetryable: scanRetryable ?? this.scanRetryable,
      reauthFailed: reauthFailed ?? this.reauthFailed,
      reauthTitle: reauthTitle ?? this.reauthTitle,
      reauthDestination: reauthDestination ?? this.reauthDestination,
      reauthCode: reauthCode ?? this.reauthCode,
      reauthSendCode: reauthSendCode ?? this.reauthSendCode,
      reauthResendIn: reauthResendIn ?? this.reauthResendIn,
      reauthUnavailable: reauthUnavailable ?? this.reauthUnavailable,
      scanContinueLogin: scanContinueLogin ?? this.scanContinueLogin,
      scanProvidedBy: scanProvidedBy ?? this.scanProvidedBy,

      scanLoginRequired: scanLoginRequired ?? this.scanLoginRequired,
      scanForeignCode: scanForeignCode ?? this.scanForeignCode,
      scanText: scanText ?? this.scanText,
      scanExternalLink: scanExternalLink ?? this.scanExternalLink,
      scanPending: scanPending ?? this.scanPending,
      scanUnknown: scanUnknown ?? this.scanUnknown,

      scanTitle: scanTitle ?? this.scanTitle,
      scanAlbum: scanAlbum ?? this.scanAlbum,
      scanPaste: scanPaste ?? this.scanPaste,
      scanTorchOn: scanTorchOn ?? this.scanTorchOn,
      scanTorchOff: scanTorchOff ?? this.scanTorchOff,
      scanChooseCode: scanChooseCode ?? this.scanChooseCode,
      scanPreparing: scanPreparing ?? this.scanPreparing,
      scanLive: scanLive ?? this.scanLive,
      scanLowLight: scanLowLight ?? this.scanLowLight,
      scanLocked: scanLocked ?? this.scanLocked,
      scanChoosing: scanChoosing ?? this.scanChoosing,
      scanPaused: scanPaused ?? this.scanPaused,
      scanImageDecoding: scanImageDecoding ?? this.scanImageDecoding,
      scanImageError: scanImageError ?? this.scanImageError,
      scanNoCodeInImage: scanNoCodeInImage ?? this.scanNoCodeInImage,
      scanRescan: scanRescan ?? this.scanRescan,
      scanNoCamera: scanNoCamera ?? this.scanNoCamera,
      scanInsecureContext: scanInsecureContext ?? this.scanInsecureContext,
      scanCameraBusy: scanCameraBusy ?? this.scanCameraBusy,
      scanCameraError: scanCameraError ?? this.scanCameraError,
      scanNotInviteCode: scanNotInviteCode ?? this.scanNotInviteCode,
      scanResult: scanResult ?? this.scanResult,
      scanUpgradeRequired: scanUpgradeRequired ?? this.scanUpgradeRequired,
      scanSaveCode: scanSaveCode ?? this.scanSaveCode,
      scanShareCode: scanShareCode ?? this.scanShareCode,
      scanCodeExpired: scanCodeExpired ?? this.scanCodeExpired,

      microphone: microphone ?? this.microphone,
      camera: camera ?? this.camera,
      flipCamera: flipCamera ?? this.flipCamera,
      speaker: speaker ?? this.speaker,
      hangUp: hangUp ?? this.hangUp,
      callWaitingAnswer: callWaitingAnswer ?? this.callWaitingAnswer,
      callDockWaiting: callDockWaiting ?? this.callDockWaiting,
      callEnded: callEnded ?? this.callEnded,
      callAnswerAudio: callAnswerAudio ?? this.callAnswerAudio,
      callDecline: callDecline ?? this.callDecline,
      callEncrypted: callEncrypted ?? this.callEncrypted,
      callYou: callYou ?? this.callYou,
      callRedial: callRedial ?? this.callRedial,
      callMaxParticipants: callMaxParticipants ?? this.callMaxParticipants,
      callInterrupted: callInterrupted ?? this.callInterrupted,
      callCalling: callCalling ?? this.callCalling,
      callSwapVideo: callSwapVideo ?? this.callSwapVideo,
      callRinging: callRinging ?? this.callRinging,
      callConnected: callConnected ?? this.callConnected,
      callReconnecting: callReconnecting ?? this.callReconnecting,
      callReconnectingShort:
          callReconnectingShort ?? this.callReconnectingShort,
      callFailed: callFailed ?? this.callFailed,
      callReturn: callReturn ?? this.callReturn,
      callMinimize: callMinimize ?? this.callMinimize,
      callExpand: callExpand ?? this.callExpand,
      callCollapse: callCollapse ?? this.callCollapse,
      callPeerMuted: callPeerMuted ?? this.callPeerMuted,
      callSwitchToVideo: callSwitchToVideo ?? this.callSwitchToVideo,
      send: send ?? this.send,
      cancelReply: cancelReply ?? this.cancelReply,
      noContacts: noContacts ?? this.noContacts,
      noResults: noResults ?? this.noResults,
      noMessages: noMessages ?? this.noMessages,
      noContent: noContent ?? this.noContent,
      close: close ?? this.close,
      drawerLabel: drawerLabel ?? this.drawerLabel,
      modalLabel: modalLabel ?? this.modalLabel,
      closePreview: closePreview ?? this.closePreview,
      imagePreviewPrevious: imagePreviewPrevious ?? this.imagePreviewPrevious,
      imagePreviewNext: imagePreviewNext ?? this.imagePreviewNext,
      imagePreviewPosition: imagePreviewPosition ?? this.imagePreviewPosition,
      delete: delete ?? this.delete,
      report: report ?? this.report,
      manage: manage ?? this.manage,
      selectAll: selectAll ?? this.selectAll,
      retry: retry ?? this.retry,
      save: save ?? this.save,
      loadMore: loadMore ?? this.loadMore,
      unread: unread ?? this.unread,
      pluginFileChoose: pluginFileChoose ?? this.pluginFileChoose,
      pluginFileSelected: pluginFileSelected ?? this.pluginFileSelected,
      pluginFileUploading: pluginFileUploading ?? this.pluginFileUploading,
      pluginFileUploaded: pluginFileUploaded ?? this.pluginFileUploaded,
      pluginFileFailed: pluginFileFailed ?? this.pluginFileFailed,
      pluginFileReplace: pluginFileReplace ?? this.pluginFileReplace,
      pluginFileRemove: pluginFileRemove ?? this.pluginFileRemove,
      pluginFilePreview: pluginFilePreview ?? this.pluginFilePreview,
      pluginFileRejected: pluginFileRejected ?? this.pluginFileRejected,
      loading: loading ?? this.loading,
      messagePending: messagePending ?? this.messagePending,
      messageSending: messageSending ?? this.messageSending,
      messageSent: messageSent ?? this.messageSent,
      messageRead: messageRead ?? this.messageRead,
      messageFailed: messageFailed ?? this.messageFailed,
      messageReadSummaryUnread:
          messageReadSummaryUnread ?? this.messageReadSummaryUnread,
      messageReadSummaryAllRead:
          messageReadSummaryAllRead ?? this.messageReadSummaryAllRead,
      messageSendFailedRetry:
          messageSendFailedRetry ?? this.messageSendFailedRetry,
      messageDeleted: messageDeleted ?? this.messageDeleted,
      messageEdited: messageEdited ?? this.messageEdited,
      messageReadOnce: messageReadOnce ?? this.messageReadOnce,
      messageBurnAfterRead: messageBurnAfterRead ?? this.messageBurnAfterRead,
      messageExpired: messageExpired ?? this.messageExpired,
      addReaction: addReaction ?? this.addReaction,
      readReceipt: readReceipt ?? this.readReceipt,
      readTab: readTab ?? this.readTab,
      unreadTab: unreadTab ?? this.unreadTab,
      noReadersYet: noReadersYet ?? this.noReadersYet,
      everyoneHasRead: everyoneHasRead ?? this.everyoneHasRead,
      selectedSuffix: selectedSuffix ?? this.selectedSuffix,
      forwardEach: forwardEach ?? this.forwardEach,
      forwardMerged: forwardMerged ?? this.forwardMerged,
      messageBatchPin: messageBatchPin ?? this.messageBatchPin,
      messageBatchPinSelf: messageBatchPinSelf ?? this.messageBatchPinSelf,
      messageBatchClear: messageBatchClear ?? this.messageBatchClear,
      messageBatchUnforwardable:
          messageBatchUnforwardable ?? this.messageBatchUnforwardable,
      messageBatchUnforwardableOne:
          messageBatchUnforwardableOne ?? this.messageBatchUnforwardableOne,
      messageBatchExit: messageBatchExit ?? this.messageBatchExit,
      searchMembers: searchMembers ?? this.searchMembers,
      everyone: everyone ?? this.everyone,
      notifyEveryone: notifyEveryone ?? this.notifyEveryone,
      noMatchingMembers: noMatchingMembers ?? this.noMatchingMembers,
      quickPhrases: quickPhrases ?? this.quickPhrases,
      viewAll: viewAll ?? this.viewAll,
      typing: typing ?? this.typing,
      typingOne: typingOne ?? this.typingOne,
      typingMany: typingMany ?? this.typingMany,
      newMessages: newMessages ?? this.newMessages,
      scrollToLatest: scrollToLatest ?? this.scrollToLatest,
      sendMessage: sendMessage ?? this.sendMessage,
      groupCall: groupCall ?? this.groupCall,
      joinedCount: joinedCount ?? this.joinedCount,
      selfSuffix: selfSuffix ?? this.selfSuffix,
      forwardTo: forwardTo ?? this.forwardTo,
      searchConversations: searchConversations ?? this.searchConversations,
      noMatchingConversations:
          noMatchingConversations ?? this.noMatchingConversations,
      selectedCount: selectedCount ?? this.selectedCount,
      groupAnnouncement: groupAnnouncement ?? this.groupAnnouncement,
      collapse: collapse ?? this.collapse,
      expand: expand ?? this.expand,
      packetFinished: packetFinished ?? this.packetFinished,
      packetTapToClaim: packetTapToClaim ?? this.packetTapToClaim,
      packetBrand: packetBrand ?? this.packetBrand,
      packetBusy: packetBusy ?? this.packetBusy,
      packetUnavailable: packetUnavailable ?? this.packetUnavailable,
      packetStateClaimed: packetStateClaimed ?? this.packetStateClaimed,
      packetStateExpired: packetStateExpired ?? this.packetStateExpired,
      packetKindLucky: packetKindLucky ?? this.packetKindLucky,
      packetKindNormal: packetKindNormal ?? this.packetKindNormal,
      packetKindExclusive: packetKindExclusive ?? this.packetKindExclusive,
      packetKindPicker: packetKindPicker ?? this.packetKindPicker,
      packetFromSender: packetFromSender ?? this.packetFromSender,
      packetOpenAction: packetOpenAction ?? this.packetOpenAction,
      packetMissed: packetMissed ?? this.packetMissed,
      packetExpiredNotice: packetExpiredNotice ?? this.packetExpiredNotice,
      packetNotEligible: packetNotEligible ?? this.packetNotEligible,
      packetOpenFailed: packetOpenFailed ?? this.packetOpenFailed,
      packetViewDetails: packetViewDetails ?? this.packetViewDetails,
      packetViewResult: packetViewResult ?? this.packetViewResult,
      packetRefundNotice: packetRefundNotice ?? this.packetRefundNotice,
      packetGroupMembers: packetGroupMembers ?? this.packetGroupMembers,
      packetCountLimit: packetCountLimit ?? this.packetCountLimit,
      packetClaimPendingReview:
          packetClaimPendingReview ?? this.packetClaimPendingReview,
      packetCountUnit: packetCountUnit ?? this.packetCountUnit,
      packetChooseRecipient:
          packetChooseRecipient ?? this.packetChooseRecipient,
      packetSend: packetSend ?? this.packetSend,
      packetBestLuck: packetBestLuck ?? this.packetBestLuck,
      packetNoClaims: packetNoClaims ?? this.packetNoClaims,
      packetClaims: packetClaims ?? this.packetClaims,
      packetDetailTitle: packetDetailTitle ?? this.packetDetailTitle,
      packetView: packetView ?? this.packetView,
      packetRefunded: packetRefunded ?? this.packetRefunded,
      packetBadgeLucky: packetBadgeLucky ?? this.packetBadgeLucky,
      packetBadgeLuckyShort:
          packetBadgeLuckyShort ?? this.packetBadgeLuckyShort,
      packetBadgeExclusive: packetBadgeExclusive ?? this.packetBadgeExclusive,
      packetForRecipient: packetForRecipient ?? this.packetForRecipient,
      packetNotEligibleName:
          packetNotEligibleName ?? this.packetNotEligibleName,
      packetDeposited: packetDeposited ?? this.packetDeposited,
      packetSummarySender: packetSummarySender ?? this.packetSummarySender,
      packetSummaryCompleted:
          packetSummaryCompleted ?? this.packetSummaryCompleted,
      packetSummaryCount: packetSummaryCount ?? this.packetSummaryCount,
      packetRefundAt: packetRefundAt ?? this.packetRefundAt,
      packetRefundedNote: packetRefundedNote ?? this.packetRefundedNote,
      packetDurationSeconds:
          packetDurationSeconds ?? this.packetDurationSeconds,
      packetDurationMinutes:
          packetDurationMinutes ?? this.packetDurationMinutes,
      packetDurationHours: packetDurationHours ?? this.packetDurationHours,
      packetDurationDays: packetDurationDays ?? this.packetDurationDays,
      callRecordVoice: callRecordVoice ?? this.callRecordVoice,
      callRecordVideo: callRecordVideo ?? this.callRecordVideo,
      callRecordWaitingAnswer:
          callRecordWaitingAnswer ?? this.callRecordWaitingAnswer,
      callRecordIncoming: callRecordIncoming ?? this.callRecordIncoming,
      callRecordGroupRinging:
          callRecordGroupRinging ?? this.callRecordGroupRinging,
      callRecordInCall: callRecordInCall ?? this.callRecordInCall,
      callRecordGroupOngoing:
          callRecordGroupOngoing ?? this.callRecordGroupOngoing,
      callRecordGroupInProgress:
          callRecordGroupInProgress ?? this.callRecordGroupInProgress,
      callRecordDuration: callRecordDuration ?? this.callRecordDuration,
      callRecordGroupEndedDuration:
          callRecordGroupEndedDuration ?? this.callRecordGroupEndedDuration,
      callRecordGroupEnded: callRecordGroupEnded ?? this.callRecordGroupEnded,
      callRecordCancelledByYou:
          callRecordCancelledByYou ?? this.callRecordCancelledByYou,
      callRecordCancelledByCaller:
          callRecordCancelledByCaller ?? this.callRecordCancelledByCaller,
      callRecordDeclinedByPeer:
          callRecordDeclinedByPeer ?? this.callRecordDeclinedByPeer,
      callRecordDeclinedByYou:
          callRecordDeclinedByYou ?? this.callRecordDeclinedByYou,
      callRecordNoAnswer: callRecordNoAnswer ?? this.callRecordNoAnswer,
      callRecordMissed: callRecordMissed ?? this.callRecordMissed,
      callRecordPeerBusy: callRecordPeerBusy ?? this.callRecordPeerBusy,
      callRecordMissedBusy: callRecordMissedBusy ?? this.callRecordMissedBusy,
      callRecordUnavailable:
          callRecordUnavailable ?? this.callRecordUnavailable,
      callRecordFailed: callRecordFailed ?? this.callRecordFailed,
      callRecordJoin: callRecordJoin ?? this.callRecordJoin,
      callRecordCallBack: callRecordCallBack ?? this.callRecordCallBack,
      callRecordConfirmCallBack:
          callRecordConfirmCallBack ?? this.callRecordConfirmCallBack,
      readReceiptRead: readReceiptRead ?? this.readReceiptRead,
      readReceiptUnread: readReceiptUnread ?? this.readReceiptUnread,
      readReceiptLoadFailed:
          readReceiptLoadFailed ?? this.readReceiptLoadFailed,
      readReceiptUnavailable:
          readReceiptUnavailable ?? this.readReceiptUnavailable,
      readReceiptLoadMore: readReceiptLoadMore ?? this.readReceiptLoadMore,
      readReceiptLoadMoreFailed:
          readReceiptLoadMoreFailed ?? this.readReceiptLoadMoreFailed,
      packetRefundedNotice: packetRefundedNotice ?? this.packetRefundedNotice,
      meMenuMoments: meMenuMoments ?? this.meMenuMoments,
      meMenuReports: meMenuReports ?? this.meMenuReports,
      meMenuInvite: meMenuInvite ?? this.meMenuInvite,
      meMenuSettings: meMenuSettings ?? this.meMenuSettings,
      meMenuPluginFallback: meMenuPluginFallback ?? this.meMenuPluginFallback,
      forwardRecordTitle: forwardRecordTitle ?? this.forwardRecordTitle,
      forwardRecordTotal: forwardRecordTotal ?? this.forwardRecordTotal,
      forwardRecordTotalOne:
          forwardRecordTotalOne ?? this.forwardRecordTotalOne,
      forwardRecordMore: forwardRecordMore ?? this.forwardRecordMore,
      forwardRecordMoreOne: forwardRecordMoreOne ?? this.forwardRecordMoreOne,
      forwardRecordViewDetails:
          forwardRecordViewDetails ?? this.forwardRecordViewDetails,
      forwardRecordUnknownSender:
          forwardRecordUnknownSender ?? this.forwardRecordUnknownSender,
      forwardRecordEmpty: forwardRecordEmpty ?? this.forwardRecordEmpty,
      forwardRecordCountSuffix:
          forwardRecordCountSuffix ?? this.forwardRecordCountSuffix,
      forwardRecordCardLabel:
          forwardRecordCardLabel ?? this.forwardRecordCardLabel,
      pluginViewVotesOne: pluginViewVotesOne ?? this.pluginViewVotesOne,
      myInviteCountOnlyOne: myInviteCountOnlyOne ?? this.myInviteCountOnlyOne,
      messageMenuLoading: messageMenuLoading ?? this.messageMenuLoading,
      locationTitle: locationTitle ?? this.locationTitle,
      locationSend: locationSend ?? this.locationSend,
      locationLocateMe: locationLocateMe ?? this.locationLocateMe,
      locationLocating: locationLocating ?? this.locationLocating,
      locationDenied: locationDenied ?? this.locationDenied,
      locationSearchPlaceholder:
          locationSearchPlaceholder ?? this.locationSearchPlaceholder,
      locationNoResults: locationNoResults ?? this.locationNoResults,
      locationMapUnavailable:
          locationMapUnavailable ?? this.locationMapUnavailable,
      locationOpenInMaps: locationOpenInMaps ?? this.locationOpenInMaps,
      locationCurrent: locationCurrent ?? this.locationCurrent,
      locationCardPlace: locationCardPlace ?? this.locationCardPlace,
      contactPickerTitle: contactPickerTitle ?? this.contactPickerTitle,
      contactPickerFriends: contactPickerFriends ?? this.contactPickerFriends,
      contactPickerGroupMembers:
          contactPickerGroupMembers ?? this.contactPickerGroupMembers,
      contactPickerSearch: contactPickerSearch ?? this.contactPickerSearch,
      contactPickerEmpty: contactPickerEmpty ?? this.contactPickerEmpty,
      contactPickerSelfSuffix:
          contactPickerSelfSuffix ?? this.contactPickerSelfSuffix,
      locationOsmAttribution:
          locationOsmAttribution ?? this.locationOsmAttribution,
      pluginViewSubmit: pluginViewSubmit ?? this.pluginViewSubmit,
      pluginViewCopyReference:
          pluginViewCopyReference ?? this.pluginViewCopyReference,
      pluginViewEnded: pluginViewEnded ?? this.pluginViewEnded,
      pluginViewDeadlinePassed:
          pluginViewDeadlinePassed ?? this.pluginViewDeadlinePassed,
      pluginViewSeeAll: pluginViewSeeAll ?? this.pluginViewSeeAll,
      pluginViewDetail: pluginViewDetail ?? this.pluginViewDetail,
      pluginViewMore: pluginViewMore ?? this.pluginViewMore,
      pluginViewUnknownStatus:
          pluginViewUnknownStatus ?? this.pluginViewUnknownStatus,
      pluginViewOffline: pluginViewOffline ?? this.pluginViewOffline,
      pluginViewAvailableOnline:
          pluginViewAvailableOnline ?? this.pluginViewAvailableOnline,
      pluginViewLoadFailedTitle:
          pluginViewLoadFailedTitle ?? this.pluginViewLoadFailedTitle,
      pluginViewNoOptions: pluginViewNoOptions ?? this.pluginViewNoOptions,
      pluginViewNoOptionsHelp:
          pluginViewNoOptionsHelp ?? this.pluginViewNoOptionsHelp,
      pluginViewUploading: pluginViewUploading ?? this.pluginViewUploading,
      pluginViewGroupCommon:
          pluginViewGroupCommon ?? this.pluginViewGroupCommon,
      pluginViewGroupRecords:
          pluginViewGroupRecords ?? this.pluginViewGroupRecords,
      pluginViewDone: pluginViewDone ?? this.pluginViewDone,
      pluginViewEndOfList: pluginViewEndOfList ?? this.pluginViewEndOfList,
      pluginViewReferences: pluginViewReferences ?? this.pluginViewReferences,
      pluginViewFilterEmpty:
          pluginViewFilterEmpty ?? this.pluginViewFilterEmpty,
      pluginViewClearFilter:
          pluginViewClearFilter ?? this.pluginViewClearFilter,
      pluginViewMe: pluginViewMe ?? this.pluginViewMe,
      pluginViewUnavailableDisabled:
          pluginViewUnavailableDisabled ?? this.pluginViewUnavailableDisabled,
      pluginViewUnavailableNotInstalled:
          pluginViewUnavailableNotInstalled ??
          this.pluginViewUnavailableNotInstalled,
      pluginViewUnavailableNoPermission:
          pluginViewUnavailableNoPermission ??
          this.pluginViewUnavailableNoPermission,
      pluginViewUnavailableUnsupportedPlatform:
          pluginViewUnavailableUnsupportedPlatform ??
          this.pluginViewUnavailableUnsupportedPlatform,
      pluginViewUnavailableIncompatibleVersion:
          pluginViewUnavailableIncompatibleVersion ??
          this.pluginViewUnavailableIncompatibleVersion,
      pluginViewUnavailableCatalogUnreachable:
          pluginViewUnavailableCatalogUnreachable ??
          this.pluginViewUnavailableCatalogUnreachable,
      pluginViewUnavailableUnboundCopy:
          pluginViewUnavailableUnboundCopy ??
          this.pluginViewUnavailableUnboundCopy,
      pluginPageRefresh: pluginPageRefresh ?? this.pluginPageRefresh,
      pluginViewMaxSelections:
          pluginViewMaxSelections ?? this.pluginViewMaxSelections,
      pluginViewAll: pluginViewAll ?? this.pluginViewAll,
      accountTransactions: accountTransactions ?? this.accountTransactions,
      accountEmpty: accountEmpty ?? this.accountEmpty,
      accountEmptyDescription:
          accountEmptyDescription ?? this.accountEmptyDescription,
      accountInformation: accountInformation ?? this.accountInformation,
      accountOtherWallets: accountOtherWallets ?? this.accountOtherWallets,
      accountEntryDetails: accountEntryDetails ?? this.accountEntryDetails,
      accountEntryId: accountEntryId ?? this.accountEntryId,
      accountType: accountType ?? this.accountType,
      accountToday: accountToday ?? this.accountToday,
      accountYesterday: accountYesterday ?? this.accountYesterday,
      walletSetupTitle: walletSetupTitle ?? this.walletSetupTitle,
      walletSetupBody: walletSetupBody ?? this.walletSetupBody,
      realnamePhotosNeeded: realnamePhotosNeeded ?? this.realnamePhotosNeeded,
      realnamePhotosNeededOne:
          realnamePhotosNeededOne ?? this.realnamePhotosNeededOne,
      accountOtherEntries: accountOtherEntries ?? this.accountOtherEntries,
      accountShowBalance: accountShowBalance ?? this.accountShowBalance,
      accountHideBalance: accountHideBalance ?? this.accountHideBalance,
      accountBalanceHidden: accountBalanceHidden ?? this.accountBalanceHidden,
      accountDayFormat: accountDayFormat ?? this.accountDayFormat,
      accountDayYearFormat: accountDayYearFormat ?? this.accountDayYearFormat,
      pluginViewEmpty: pluginViewEmpty ?? this.pluginViewEmpty,
      pluginViewLoading: pluginViewLoading ?? this.pluginViewLoading,
      pluginViewLoadMore: pluginViewLoadMore ?? this.pluginViewLoadMore,
      pluginFormMoneyRange: pluginFormMoneyRange ?? this.pluginFormMoneyRange,
      pluginViewStepPosition:
          pluginViewStepPosition ?? this.pluginViewStepPosition,
      pluginViewUnavailableUpgradeRequired:
          pluginViewUnavailableUpgradeRequired ??
          this.pluginViewUnavailableUpgradeRequired,
      pluginUpgradeAction: pluginUpgradeAction ?? this.pluginUpgradeAction,
      pluginUpgradeNotAvailable:
          pluginUpgradeNotAvailable ?? this.pluginUpgradeNotAvailable,
      pluginUpgradeBadge: pluginUpgradeBadge ?? this.pluginUpgradeBadge,
      pluginUpgradeTitle: pluginUpgradeTitle ?? this.pluginUpgradeTitle,
      pluginUpgradeDescription:
          pluginUpgradeDescription ?? this.pluginUpgradeDescription,
      pluginViewQrExpired: pluginViewQrExpired ?? this.pluginViewQrExpired,
      pluginViewQrRefresh: pluginViewQrRefresh ?? this.pluginViewQrRefresh,
      pluginViewStepPending:
          pluginViewStepPending ?? this.pluginViewStepPending,
      pluginViewStepCurrent:
          pluginViewStepCurrent ?? this.pluginViewStepCurrent,
      pluginViewStepDone: pluginViewStepDone ?? this.pluginViewStepDone,
      pluginViewStepFailed: pluginViewStepFailed ?? this.pluginViewStepFailed,
      pluginViewTrendUp: pluginViewTrendUp ?? this.pluginViewTrendUp,
      pluginViewTrendDown: pluginViewTrendDown ?? this.pluginViewTrendDown,
      pluginViewTrendFlat: pluginViewTrendFlat ?? this.pluginViewTrendFlat,
      pluginViewImageUnavailable:
          pluginViewImageUnavailable ?? this.pluginViewImageUnavailable,
      pluginFormatSeconds: pluginFormatSeconds ?? this.pluginFormatSeconds,
      pluginFormatCountUnits:
          pluginFormatCountUnits ?? this.pluginFormatCountUnits,
      pluginFormChooseImage:
          pluginFormChooseImage ?? this.pluginFormChooseImage,
      pluginFormCaptureDocument:
          pluginFormCaptureDocument ?? this.pluginFormCaptureDocument,
      pluginFormDocumentFront:
          pluginFormDocumentFront ?? this.pluginFormDocumentFront,
      pluginFormDocumentBack:
          pluginFormDocumentBack ?? this.pluginFormDocumentBack,
      pluginFormDocumentHolding:
          pluginFormDocumentHolding ?? this.pluginFormDocumentHolding,
      capabilityConsentTitle:
          capabilityConsentTitle ?? this.capabilityConsentTitle,
      capabilityConsentPurpose:
          capabilityConsentPurpose ?? this.capabilityConsentPurpose,
      capabilityConsentAllowOnce:
          capabilityConsentAllowOnce ?? this.capabilityConsentAllowOnce,
      capabilityConsentAllowAlways:
          capabilityConsentAllowAlways ?? this.capabilityConsentAllowAlways,
      capabilityConsentDeny:
          capabilityConsentDeny ?? this.capabilityConsentDeny,
      capabilityConsentNote:
          capabilityConsentNote ?? this.capabilityConsentNote,
      capabilityDocumentCapture:
          capabilityDocumentCapture ?? this.capabilityDocumentCapture,
      capabilityPaymentConfirmation:
          capabilityPaymentConfirmation ?? this.capabilityPaymentConfirmation,
      capabilityLocationCoarse:
          capabilityLocationCoarse ?? this.capabilityLocationCoarse,
      capabilityLocationFine:
          capabilityLocationFine ?? this.capabilityLocationFine,
      capabilityCamera: capabilityCamera ?? this.capabilityCamera,
      capabilityMicrophone: capabilityMicrophone ?? this.capabilityMicrophone,
      capabilityRtcSession: capabilityRtcSession ?? this.capabilityRtcSession,
      capabilityGeneric: capabilityGeneric ?? this.capabilityGeneric,
      documentCaptureHintFront:
          documentCaptureHintFront ?? this.documentCaptureHintFront,
      documentCaptureHintBack:
          documentCaptureHintBack ?? this.documentCaptureHintBack,
      documentCaptureHintHolding:
          documentCaptureHintHolding ?? this.documentCaptureHintHolding,
      documentCaptureShoot: documentCaptureShoot ?? this.documentCaptureShoot,
      documentCaptureRetake:
          documentCaptureRetake ?? this.documentCaptureRetake,
      documentCaptureUse: documentCaptureUse ?? this.documentCaptureUse,
      documentCaptureHintGlare:
          documentCaptureHintGlare ?? this.documentCaptureHintGlare,
      documentSlotTapToCapture:
          documentSlotTapToCapture ?? this.documentSlotTapToCapture,
      documentSlotUploadFailed:
          documentSlotUploadFailed ?? this.documentSlotUploadFailed,
      documentSlotUploading:
          documentSlotUploading ?? this.documentSlotUploading,
      documentSlotCaptured: documentSlotCaptured ?? this.documentSlotCaptured,
      documentSlotCapturedRetake:
          documentSlotCapturedRetake ?? this.documentSlotCapturedRetake,
      documentCaptureFromAlbum:
          documentCaptureFromAlbum ?? this.documentCaptureFromAlbum,
      documentCaptureProcessing:
          documentCaptureProcessing ?? this.documentCaptureProcessing,
      documentCaptureCameraUnavailable:
          documentCaptureCameraUnavailable ??
          this.documentCaptureCameraUnavailable,
      documentCaptureTooLarge:
          documentCaptureTooLarge ?? this.documentCaptureTooLarge,
      documentCaptureFailed:
          documentCaptureFailed ?? this.documentCaptureFailed,
      documentCaptureFormat:
          documentCaptureFormat ?? this.documentCaptureFormat,
      documentCaptureNotAccepted:
          documentCaptureNotAccepted ?? this.documentCaptureNotAccepted,
      paymentConfirmationTitle:
          paymentConfirmationTitle ?? this.paymentConfirmationTitle,
      paymentConfirmationPayee:
          paymentConfirmationPayee ?? this.paymentConfirmationPayee,
      paymentConfirmationItem:
          paymentConfirmationItem ?? this.paymentConfirmationItem,
      paymentConfirmationOrder:
          paymentConfirmationOrder ?? this.paymentConfirmationOrder,
      paymentConfirmationRequestedBy:
          paymentConfirmationRequestedBy ?? this.paymentConfirmationRequestedBy,
      paymentConfirmationExpiresIn:
          paymentConfirmationExpiresIn ?? this.paymentConfirmationExpiresIn,
      paymentConfirmationExpired:
          paymentConfirmationExpired ?? this.paymentConfirmationExpired,
      paymentConfirmationInvalid:
          paymentConfirmationInvalid ?? this.paymentConfirmationInvalid,
      pluginBundleOpening: pluginBundleOpening ?? this.pluginBundleOpening,
      pluginBundleUnavailable:
          pluginBundleUnavailable ?? this.pluginBundleUnavailable,
      pluginBundleCrashed: pluginBundleCrashed ?? this.pluginBundleCrashed,
      pluginBundleCrashedHint:
          pluginBundleCrashedHint ?? this.pluginBundleCrashedHint,
      pluginBundleReload: pluginBundleReload ?? this.pluginBundleReload,
      pluginBundleClosed: pluginBundleClosed ?? this.pluginBundleClosed,
      pluginBundleExternalTitle:
          pluginBundleExternalTitle ?? this.pluginBundleExternalTitle,
      pluginBundleExternalMessage:
          pluginBundleExternalMessage ?? this.pluginBundleExternalMessage,
      pluginBundleExternalOpen:
          pluginBundleExternalOpen ?? this.pluginBundleExternalOpen,
      pluginBundleCopied: pluginBundleCopied ?? this.pluginBundleCopied,
      pluginBridgeErrorInvalidEnvelope:
          pluginBridgeErrorInvalidEnvelope ??
          this.pluginBridgeErrorInvalidEnvelope,
      pluginBridgeErrorUnsupportedBridge:
          pluginBridgeErrorUnsupportedBridge ??
          this.pluginBridgeErrorUnsupportedBridge,
      pluginBridgeErrorNotReady:
          pluginBridgeErrorNotReady ?? this.pluginBridgeErrorNotReady,
      pluginBridgeErrorMethodNotFound:
          pluginBridgeErrorMethodNotFound ??
          this.pluginBridgeErrorMethodNotFound,
      pluginBridgeErrorInvalidParams:
          pluginBridgeErrorInvalidParams ?? this.pluginBridgeErrorInvalidParams,
      pluginBridgeErrorPayloadTooLarge:
          pluginBridgeErrorPayloadTooLarge ??
          this.pluginBridgeErrorPayloadTooLarge,
      pluginBridgeErrorPermissionDenied:
          pluginBridgeErrorPermissionDenied ??
          this.pluginBridgeErrorPermissionDenied,
      pluginBridgeErrorRateLimited:
          pluginBridgeErrorRateLimited ?? this.pluginBridgeErrorRateLimited,
      pluginBridgeErrorCancelled:
          pluginBridgeErrorCancelled ?? this.pluginBridgeErrorCancelled,
      pluginBridgeErrorGestureRequired:
          pluginBridgeErrorGestureRequired ??
          this.pluginBridgeErrorGestureRequired,
      pluginBridgeErrorQuotaExceeded:
          pluginBridgeErrorQuotaExceeded ?? this.pluginBridgeErrorQuotaExceeded,
      pluginBridgeErrorNotFound:
          pluginBridgeErrorNotFound ?? this.pluginBridgeErrorNotFound,
      pluginBridgeErrorUnavailable:
          pluginBridgeErrorUnavailable ?? this.pluginBridgeErrorUnavailable,
      pluginBridgeErrorTimeout:
          pluginBridgeErrorTimeout ?? this.pluginBridgeErrorTimeout,
      pluginBridgeErrorOperationFailed:
          pluginBridgeErrorOperationFailed ??
          this.pluginBridgeErrorOperationFailed,
      pluginBridgeErrorRevoked:
          pluginBridgeErrorRevoked ?? this.pluginBridgeErrorRevoked,
      pluginBridgeErrorInternal:
          pluginBridgeErrorInternal ?? this.pluginBridgeErrorInternal,
      paymentConfirmationConfirm:
          paymentConfirmationConfirm ?? this.paymentConfirmationConfirm,
      paymentConfirmationVerifying:
          paymentConfirmationVerifying ?? this.paymentConfirmationVerifying,
      paymentConfirmationInsufficient:
          paymentConfirmationInsufficient ??
          this.paymentConfirmationInsufficient,
      paymentConfirmationTopUp:
          paymentConfirmationTopUp ?? this.paymentConfirmationTopUp,
      paymentConfirmationStartAgain:
          paymentConfirmationStartAgain ?? this.paymentConfirmationStartAgain,
      pinInputProgress: pinInputProgress ?? this.pinInputProgress,
      pluginProtectedMediaReason:
          pluginProtectedMediaReason ?? this.pluginProtectedMediaReason,
      pluginProtectedMediaNotice:
          pluginProtectedMediaNotice ?? this.pluginProtectedMediaNotice,
      pluginProtectedMediaOwnNotice:
          pluginProtectedMediaOwnNotice ?? this.pluginProtectedMediaOwnNotice,
      pluginProtectedMediaView:
          pluginProtectedMediaView ?? this.pluginProtectedMediaView,
      pluginProtectedMediaTapToView:
          pluginProtectedMediaTapToView ?? this.pluginProtectedMediaTapToView,
      pluginProtectedMediaHide:
          pluginProtectedMediaHide ?? this.pluginProtectedMediaHide,
      pluginProtectedMediaUnavailable:
          pluginProtectedMediaUnavailable ??
          this.pluginProtectedMediaUnavailable,
      pluginProtectedMediaNotPreviewable:
          pluginProtectedMediaNotPreviewable ??
          this.pluginProtectedMediaNotPreviewable,
      pluginLocationLocate: pluginLocationLocate ?? this.pluginLocationLocate,
      pluginLocationRelocate:
          pluginLocationRelocate ?? this.pluginLocationRelocate,
      pluginLocationClear: pluginLocationClear ?? this.pluginLocationClear,
      pluginLocationLocating:
          pluginLocationLocating ?? this.pluginLocationLocating,
      pluginLocationEmpty: pluginLocationEmpty ?? this.pluginLocationEmpty,
      pluginLocationCoarse: pluginLocationCoarse ?? this.pluginLocationCoarse,
      pluginLocationFine: pluginLocationFine ?? this.pluginLocationFine,
      pluginLocationAccuracy:
          pluginLocationAccuracy ?? this.pluginLocationAccuracy,
      pluginViewVotes: pluginViewVotes ?? this.pluginViewVotes,
      pluginViewRemaining: pluginViewRemaining ?? this.pluginViewRemaining,
      pluginViewDateTimeFormat:
          pluginViewDateTimeFormat ?? this.pluginViewDateTimeFormat,
      pluginViewDateTimeYearFormat:
          pluginViewDateTimeYearFormat ?? this.pluginViewDateTimeYearFormat,
      pluginFormRequired: pluginFormRequired ?? this.pluginFormRequired,
      pluginFormTooLong: pluginFormTooLong ?? this.pluginFormTooLong,
      pluginFormOutOfRange: pluginFormOutOfRange ?? this.pluginFormOutOfRange,
      pluginFormTooFewItems:
          pluginFormTooFewItems ?? this.pluginFormTooFewItems,
      pluginFormTooManyItems:
          pluginFormTooManyItems ?? this.pluginFormTooManyItems,
      pluginFormDuplicateItem:
          pluginFormDuplicateItem ?? this.pluginFormDuplicateItem,
      pluginFormInvalid: pluginFormInvalid ?? this.pluginFormInvalid,
      select: select ?? this.select,
      selectDate: selectDate ?? this.selectDate,
      selectTime: selectTime ?? this.selectTime,
      packetFieldTotal: packetFieldTotal ?? this.packetFieldTotal,
      packetFieldEach: packetFieldEach ?? this.packetFieldEach,
      packetFieldAmount: packetFieldAmount ?? this.packetFieldAmount,
      packetFieldCount: packetFieldCount ?? this.packetFieldCount,
      packetCountPlaceholder:
          packetCountPlaceholder ?? this.packetCountPlaceholder,
      packetFieldRecipient: packetFieldRecipient ?? this.packetFieldRecipient,
      packetGreetingLabel: packetGreetingLabel ?? this.packetGreetingLabel,
      packetDefaultGreeting:
          packetDefaultGreeting ?? this.packetDefaultGreeting,
      packetSubmit: packetSubmit ?? this.packetSubmit,
      packetPayTitle: packetPayTitle ?? this.packetPayTitle,
      packetPayMethod: packetPayMethod ?? this.packetPayMethod,
      packetPayConfirm: packetPayConfirm ?? this.packetPayConfirm,
      packetInsufficient: packetInsufficient ?? this.packetInsufficient,
      commands: commands ?? this.commands,
      noMatchingCommands: noMatchingCommands ?? this.noMatchingCommands,
      translating: translating ?? this.translating,
      translatedBy: translatedBy ?? this.translatedBy,
      translated: translated ?? this.translated,
      hideOriginal: hideOriginal ?? this.hideOriginal,
      showOriginal: showOriginal ?? this.showOriginal,
      scanToAddMe: scanToAddMe ?? this.scanToAddMe,
      cancel: cancel ?? this.cancel,
      releaseToCancel: releaseToCancel ?? this.releaseToCancel,
      voiceRecordingCancel: voiceRecordingCancel ?? this.voiceRecordingCancel,
      voiceRecordingSend: voiceRecordingSend ?? this.voiceRecordingSend,
      conversationRowDraft: conversationRowDraft ?? this.conversationRowDraft,
      conversationRowMention:
          conversationRowMention ?? this.conversationRowMention,
      createPoll: createPoll ?? this.createPoll,
      pollQuestionHint: pollQuestionHint ?? this.pollQuestionHint,
      pollOptionHint: pollOptionHint ?? this.pollOptionHint,
      removeOption: removeOption ?? this.removeOption,
      addOption: addOption ?? this.addOption,
      allowMultiple: allowMultiple ?? this.allowMultiple,
      submitPoll: submitPoll ?? this.submitPoll,
      chatBackground: chatBackground ?? this.chatBackground,
      chatReactionFailed: chatReactionFailed ?? this.chatReactionFailed,
      decrease: decrease ?? this.decrease,
      increase: increase ?? this.increase,
      previousMonth: previousMonth ?? this.previousMonth,
      nextMonth: nextMonth ?? this.nextMonth,
      yearMonth: yearMonth ?? this.yearMonth,
      ratingStars: ratingStars ?? this.ratingStars,
      unlike: unlike ?? this.unlike,
      like: like ?? this.like,
      comment: comment ?? this.comment,
      changeCover: changeCover ?? this.changeCover,
      post: post ?? this.post,
      momentTextHint: momentTextHint ?? this.momentTextHint,
      addImage: addImage ?? this.addImage,
      pickLocation: pickLocation ?? this.pickLocation,
      pickVisibility: pickVisibility ?? this.pickVisibility,
      more: more ?? this.more,
      searchViewMore: searchViewMore ?? this.searchViewMore,
      momentActions: momentActions ?? this.momentActions,
      removeImage: removeImage ?? this.removeImage,
      hideTranscript: hideTranscript ?? this.hideTranscript,
      showTranscript: showTranscript ?? this.showTranscript,
      recent: recent ?? this.recent,
      searchEmoji: searchEmoji ?? this.searchEmoji,
      noMatchingEmoji: noMatchingEmoji ?? this.noMatchingEmoji,
      emptyStickerPack: emptyStickerPack ?? this.emptyStickerPack,
      sticker: sticker ?? this.sticker,
      actionImage: actionImage ?? this.actionImage,
      actionCamera: actionCamera ?? this.actionCamera,
      actionFile: actionFile ?? this.actionFile,
      actionLocation: actionLocation ?? this.actionLocation,
      actionCard: actionCard ?? this.actionCard,
      actionVote: actionVote ?? this.actionVote,
      actionTask: actionTask ?? this.actionTask,
      actionSchedule: actionSchedule ?? this.actionSchedule,
      actionVideo: actionVideo ?? this.actionVideo,
      actionLink: actionLink ?? this.actionLink,
      actionAnnouncement: actionAnnouncement ?? this.actionAnnouncement,
      actionNotification: actionNotification ?? this.actionNotification,
      actionMiniProgram: actionMiniProgram ?? this.actionMiniProgram,
      actionTranslate: actionTranslate ?? this.actionTranslate,
      incomingVideoCall: incomingVideoCall ?? this.incomingVideoCall,
      incomingVoiceCall: incomingVoiceCall ?? this.incomingVoiceCall,
      reject: reject ?? this.reject,
      accept: accept ?? this.accept,
      back: back ?? this.back,
      confirm: confirm ?? this.confirm,
      confirmCount: confirmCount ?? this.confirmCount,
      memberCount: memberCount ?? this.memberCount,
      clear: clear ?? this.clear,
      wordCharCount: wordCharCount ?? this.wordCharCount,
      changeAvatar: changeAvatar ?? this.changeAvatar,
      qrCode: qrCode ?? this.qrCode,
      myQrCode: myQrCode ?? this.myQrCode,
      play: play ?? this.play,
      pause: pause ?? this.pause,
      download: download ?? this.download,
      showInFolder: showInFolder ?? this.showInFolder,
      downloading: downloading ?? this.downloading,
      downloaded: downloaded ?? this.downloaded,
      voicePlaybackFailed: voicePlaybackFailed ?? this.voicePlaybackFailed,
      videoLoadFailed: videoLoadFailed ?? this.videoLoadFailed,
      mediaUnavailableImage:
          mediaUnavailableImage ?? this.mediaUnavailableImage,
      mediaUnavailableVideo:
          mediaUnavailableVideo ?? this.mediaUnavailableVideo,
      mediaUnavailableAudio:
          mediaUnavailableAudio ?? this.mediaUnavailableAudio,
      permissionNotifications:
          permissionNotifications ?? this.permissionNotifications,
      permissionStorage: permissionStorage ?? this.permissionStorage,
      permissionPhotos: permissionPhotos ?? this.permissionPhotos,
      permissionContacts: permissionContacts ?? this.permissionContacts,
      permissionLocation: permissionLocation ?? this.permissionLocation,
      permissionScreen: permissionScreen ?? this.permissionScreen,
      permissionVerbMicrophone:
          permissionVerbMicrophone ?? this.permissionVerbMicrophone,
      permissionVerbCamera: permissionVerbCamera ?? this.permissionVerbCamera,
      permissionVerbNotifications:
          permissionVerbNotifications ?? this.permissionVerbNotifications,
      permissionVerbStorage:
          permissionVerbStorage ?? this.permissionVerbStorage,
      permissionVerbPhotos: permissionVerbPhotos ?? this.permissionVerbPhotos,
      permissionVerbContacts:
          permissionVerbContacts ?? this.permissionVerbContacts,
      permissionVerbLocation:
          permissionVerbLocation ?? this.permissionVerbLocation,
      permissionVerbScreen: permissionVerbScreen ?? this.permissionVerbScreen,
      permissionThisFeature:
          permissionThisFeature ?? this.permissionThisFeature,
      permissionTitle: permissionTitle ?? this.permissionTitle,
      permissionUndeterminedDescription:
          permissionUndeterminedDescription ??
          this.permissionUndeterminedDescription,
      permissionDeniedDescription:
          permissionDeniedDescription ?? this.permissionDeniedDescription,
      permissionRestrictedDescription:
          permissionRestrictedDescription ??
          this.permissionRestrictedDescription,
      permissionUnavailableDescription:
          permissionUnavailableDescription ??
          this.permissionUnavailableDescription,
      permissionAllow: permissionAllow ?? this.permissionAllow,
      permissionOpenSettings:
          permissionOpenSettings ?? this.permissionOpenSettings,
      permissionStateUndetermined:
          permissionStateUndetermined ?? this.permissionStateUndetermined,
      permissionStateDenied:
          permissionStateDenied ?? this.permissionStateDenied,
      permissionStateRestricted:
          permissionStateRestricted ?? this.permissionStateRestricted,
      permissionStateUnavailable:
          permissionStateUnavailable ?? this.permissionStateUnavailable,
      permissionStateGranted:
          permissionStateGranted ?? this.permissionStateGranted,
      search: search ?? this.search,
      noGroups: noGroups ?? this.noGroups,
      noConversations: noConversations ?? this.noConversations,
      groupMembers: groupMembers ?? this.groupMembers,
      groupOwner: groupOwner ?? this.groupOwner,
      groupAdmin: groupAdmin ?? this.groupAdmin,
      addMember: addMember ?? this.addMember,
      loginDevices: loginDevices ?? this.loginDevices,
      currentDevice: currentDevice ?? this.currentDevice,
      filesAndMedia: filesAndMedia ?? this.filesAndMedia,
      notificationSettings: notificationSettings ?? this.notificationSettings,
      notificationDeliveryTitle:
          notificationDeliveryTitle ?? this.notificationDeliveryTitle,
      notificationDeliveryNewMessages:
          notificationDeliveryNewMessages ??
          this.notificationDeliveryNewMessages,
      notificationStatusOn: notificationStatusOn ?? this.notificationStatusOn,
      notificationStatusOff:
          notificationStatusOff ?? this.notificationStatusOff,
      notificationStatusNotTurnedOn:
          notificationStatusNotTurnedOn ?? this.notificationStatusNotTurnedOn,
      backgroundDeliveryLabel:
          backgroundDeliveryLabel ?? this.backgroundDeliveryLabel,
      backgroundDeliveryUnrestricted:
          backgroundDeliveryUnrestricted ?? this.backgroundDeliveryUnrestricted,
      backgroundDeliveryOptimized:
          backgroundDeliveryOptimized ?? this.backgroundDeliveryOptimized,
      backgroundDeliveryRestricted:
          backgroundDeliveryRestricted ?? this.backgroundDeliveryRestricted,
      backgroundDeliveryExplanation:
          backgroundDeliveryExplanation ?? this.backgroundDeliveryExplanation,
      backgroundDeliveryAutoStartHint:
          backgroundDeliveryAutoStartHint ??
          this.backgroundDeliveryAutoStartHint,
      backgroundDeliveryBattery:
          backgroundDeliveryBattery ?? this.backgroundDeliveryBattery,
      backgroundDeliveryAutoStart:
          backgroundDeliveryAutoStart ?? this.backgroundDeliveryAutoStart,
      inAppNotificationLabel:
          inAppNotificationLabel ?? this.inAppNotificationLabel,
      inAppNotificationOpenHint:
          inAppNotificationOpenHint ?? this.inAppNotificationOpenHint,
      inAppNotificationMention:
          inAppNotificationMention ?? this.inAppNotificationMention,
      inAppNotificationUrgent:
          inAppNotificationUrgent ?? this.inAppNotificationUrgent,
      quietHoursTitle: quietHoursTitle ?? this.quietHoursTitle,
      quietHoursLabel: quietHoursLabel ?? this.quietHoursLabel,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      quietHoursRepeat: quietHoursRepeat ?? this.quietHoursRepeat,
      quietHoursAllowMentions:
          quietHoursAllowMentions ?? this.quietHoursAllowMentions,
      quietHoursFooter: quietHoursFooter ?? this.quietHoursFooter,
      weekdayEveryDay: weekdayEveryDay ?? this.weekdayEveryDay,
      weekdayWeekdays: weekdayWeekdays ?? this.weekdayWeekdays,
      weekdayWeekends: weekdayWeekends ?? this.weekdayWeekends,
      weekdayMonday: weekdayMonday ?? this.weekdayMonday,
      weekdayTuesday: weekdayTuesday ?? this.weekdayTuesday,
      weekdayWednesday: weekdayWednesday ?? this.weekdayWednesday,
      weekdayThursday: weekdayThursday ?? this.weekdayThursday,
      weekdayFriday: weekdayFriday ?? this.weekdayFriday,
      weekdaySaturday: weekdaySaturday ?? this.weekdaySaturday,
      weekdaySunday: weekdaySunday ?? this.weekdaySunday,
      notificationPreviewTitle:
          notificationPreviewTitle ?? this.notificationPreviewTitle,
      notificationPreviewLabel:
          notificationPreviewLabel ?? this.notificationPreviewLabel,
      notificationPreviewFull:
          notificationPreviewFull ?? this.notificationPreviewFull,
      notificationPreviewSenderOnly:
          notificationPreviewSenderOnly ?? this.notificationPreviewSenderOnly,
      notificationPreviewHidden:
          notificationPreviewHidden ?? this.notificationPreviewHidden,
      notificationPreviewFooter:
          notificationPreviewFooter ?? this.notificationPreviewFooter,
      multiDeviceTitle: multiDeviceTitle ?? this.multiDeviceTitle,
      multiDeviceLabel: multiDeviceLabel ?? this.multiDeviceLabel,
      multiDeviceDelay: multiDeviceDelay ?? this.multiDeviceDelay,
      multiDeviceImmediate: multiDeviceImmediate ?? this.multiDeviceImmediate,
      multiDeviceBadgeOnly: multiDeviceBadgeOnly ?? this.multiDeviceBadgeOnly,
      multiDeviceFooter: multiDeviceFooter ?? this.multiDeviceFooter,
      inAppNotificationCount:
          inAppNotificationCount ?? this.inAppNotificationCount,
      quietHoursNextDay: quietHoursNextDay ?? this.quietHoursNextDay,
      confirmAction: confirmAction ?? this.confirmAction,
      transferQueue: transferQueue ?? this.transferQueue,
      noTransfers: noTransfers ?? this.noTransfers,
      retryFailedTransfers: retryFailedTransfers ?? this.retryFailedTransfers,
      reload: reload ?? this.reload,
      today: today ?? this.today,
      yesterday: yesterday ?? this.yesterday,
      timeRange: timeRange ?? this.timeRange,
      searchIdleHint: searchIdleHint ?? this.searchIdleHint,
      searchPanelSearching: searchPanelSearching ?? this.searchPanelSearching,
      recentSearchesTitle: recentSearchesTitle ?? this.recentSearchesTitle,
      recentSearchesClear: recentSearchesClear ?? this.recentSearchesClear,
      recentSearchesClearLabel:
          recentSearchesClearLabel ?? this.recentSearchesClearLabel,
      permissionDismiss: permissionDismiss ?? this.permissionDismiss,
      permissionNotNow: permissionNotNow ?? this.permissionNotNow,
      permissionSoftAskNotificationsTitle:
          permissionSoftAskNotificationsTitle ??
          this.permissionSoftAskNotificationsTitle,
      permissionSoftAskNotificationsBody:
          permissionSoftAskNotificationsBody ??
          this.permissionSoftAskNotificationsBody,
      permissionSoftAskNotificationsDeniedBody:
          permissionSoftAskNotificationsDeniedBody ??
          this.permissionSoftAskNotificationsDeniedBody,
      permissionSoftAskNotificationsAction:
          permissionSoftAskNotificationsAction ??
          this.permissionSoftAskNotificationsAction,
      composerPlaceholder: composerPlaceholder ?? this.composerPlaceholder,
      composerAttachmentPreview:
          composerAttachmentPreview ?? this.composerAttachmentPreview,
      composerImageCaption: composerImageCaption ?? this.composerImageCaption,
      composerImagePreview: composerImagePreview ?? this.composerImagePreview,
      composerVideoCaption: composerVideoCaption ?? this.composerVideoCaption,
      composerReply: composerReply ?? this.composerReply,
      composerEditingMessage:
          composerEditingMessage ?? this.composerEditingMessage,
      composerCancelEdit: composerCancelEdit ?? this.composerCancelEdit,
      composerSaveEdit: composerSaveEdit ?? this.composerSaveEdit,
      composerEditingPlaceholder:
          composerEditingPlaceholder ?? this.composerEditingPlaceholder,
      composerVoice: composerVoice ?? this.composerVoice,
      composerVoiceRecording:
          composerVoiceRecording ?? this.composerVoiceRecording,
      composerVoiceCancel: composerVoiceCancel ?? this.composerVoiceCancel,
      composerBold: composerBold ?? this.composerBold,
      composerItalic: composerItalic ?? this.composerItalic,
      composerStrike: composerStrike ?? this.composerStrike,
      composerUnderline: composerUnderline ?? this.composerUnderline,
      composerCode: composerCode ?? this.composerCode,
      composerCodeBlock: composerCodeBlock ?? this.composerCodeBlock,
      composerLink: composerLink ?? this.composerLink,
      composerParagraph: composerParagraph ?? this.composerParagraph,
      composerDivider: composerDivider ?? this.composerDivider,
      composerHeading: composerHeading ?? this.composerHeading,
      composerQuote: composerQuote ?? this.composerQuote,
      composerList: composerList ?? this.composerList,
      composerOrderedList: composerOrderedList ?? this.composerOrderedList,
      composerEmoji: composerEmoji ?? this.composerEmoji,
      composerMention: composerMention ?? this.composerMention,
      composerVoiceInput: composerVoiceInput ?? this.composerVoiceInput,
      composerRichText: composerRichText ?? this.composerRichText,
      composerExpandInput: composerExpandInput ?? this.composerExpandInput,
      inlineVoiceMicrophoneUnavailable:
          inlineVoiceMicrophoneUnavailable ??
          this.inlineVoiceMicrophoneUnavailable,
      inlineVoiceSendFailed:
          inlineVoiceSendFailed ?? this.inlineVoiceSendFailed,
      inlineVoiceKeyboard: inlineVoiceKeyboard ?? this.inlineVoiceKeyboard,
      inlineVoicePause: inlineVoicePause ?? this.inlineVoicePause,
      inlineVoiceStart: inlineVoiceStart ?? this.inlineVoiceStart,
      inlineVoicePreview: inlineVoicePreview ?? this.inlineVoicePreview,
      inlineVoiceResume: inlineVoiceResume ?? this.inlineVoiceResume,
      inlineVoiceDiscard: inlineVoiceDiscard ?? this.inlineVoiceDiscard,
      messageListLoadOlder: messageListLoadOlder ?? this.messageListLoadOlder,
      messageListLoadNewer: messageListLoadNewer ?? this.messageListLoadNewer,
      messageRecalledSelf: messageRecalledSelf ?? this.messageRecalledSelf,
      messageRecalledPeer: messageRecalledPeer ?? this.messageRecalledPeer,
      messageRecalledGroupOther:
          messageRecalledGroupOther ?? this.messageRecalledGroupOther,
      quotedMessage: quotedMessage ?? this.quotedMessage,
      jumpedToMessage: jumpedToMessage ?? this.jumpedToMessage,
      previewMessage: previewMessage ?? this.previewMessage,
      previewRichText: previewRichText ?? this.previewRichText,
      previewGif: previewGif ?? this.previewGif,
      previewImage: previewImage ?? this.previewImage,
      previewImageNamed: previewImageNamed ?? this.previewImageNamed,
      previewVideo: previewVideo ?? this.previewVideo,
      previewAudio: previewAudio ?? this.previewAudio,
      previewFile: previewFile ?? this.previewFile,
      previewFileNamed: previewFileNamed ?? this.previewFileNamed,
      previewLocation: previewLocation ?? this.previewLocation,
      previewLocationNamed: previewLocationNamed ?? this.previewLocationNamed,
      previewCard: previewCard ?? this.previewCard,
      previewCardNamed: previewCardNamed ?? this.previewCardNamed,
      previewSticker: previewSticker ?? this.previewSticker,
      previewEmoji: previewEmoji ?? this.previewEmoji,
      previewQuote: previewQuote ?? this.previewQuote,
      previewLink: previewLink ?? this.previewLink,
      previewForward: previewForward ?? this.previewForward,
      previewThread: previewThread ?? this.previewThread,
      previewForwardCount: previewForwardCount ?? this.previewForwardCount,
      previewMiniProgram: previewMiniProgram ?? this.previewMiniProgram,
      previewImageGroup: previewImageGroup ?? this.previewImageGroup,
      previewImageGroupCount:
          previewImageGroupCount ?? this.previewImageGroupCount,
      previewSystem: previewSystem ?? this.previewSystem,
      previewNotification: previewNotification ?? this.previewNotification,
      previewVote: previewVote ?? this.previewVote,
      previewTask: previewTask ?? this.previewTask,
      previewSchedule: previewSchedule ?? this.previewSchedule,
      previewAnnouncement: previewAnnouncement ?? this.previewAnnouncement,
      previewCustom: previewCustom ?? this.previewCustom,
      previewPlaceholder: previewPlaceholder ?? this.previewPlaceholder,
      previewUnknown: previewUnknown ?? this.previewUnknown,
      systemEventGroupCreated:
          systemEventGroupCreated ?? this.systemEventGroupCreated,
      systemEventGroupMemberJoined:
          systemEventGroupMemberJoined ?? this.systemEventGroupMemberJoined,
      systemEventGroupMemberRemoved:
          systemEventGroupMemberRemoved ?? this.systemEventGroupMemberRemoved,
      systemEventGroupMemberLeft:
          systemEventGroupMemberLeft ?? this.systemEventGroupMemberLeft,
      systemEventGroupMemberMuted:
          systemEventGroupMemberMuted ?? this.systemEventGroupMemberMuted,
      systemEventGroupMemberUnmuted:
          systemEventGroupMemberUnmuted ?? this.systemEventGroupMemberUnmuted,
      systemEventGroupOwnerTransferred:
          systemEventGroupOwnerTransferred ??
          this.systemEventGroupOwnerTransferred,
      systemEventGroupDissolved:
          systemEventGroupDissolved ?? this.systemEventGroupDissolved,
      systemEventGroupAnnouncementUpdated:
          systemEventGroupAnnouncementUpdated ??
          this.systemEventGroupAnnouncementUpdated,
      systemEventFriendshipEstablished:
          systemEventFriendshipEstablished ??
          this.systemEventFriendshipEstablished,
      systemEventGroupProfileUpdated:
          systemEventGroupProfileUpdated ?? this.systemEventGroupProfileUpdated,
      systemEventGroupProfileUpdatedNamed:
          systemEventGroupProfileUpdatedNamed ??
          this.systemEventGroupProfileUpdatedNamed,
      systemEventGroupMemberRolesChanged:
          systemEventGroupMemberRolesChanged ??
          this.systemEventGroupMemberRolesChanged,
      systemEventGroupMuted:
          systemEventGroupMuted ?? this.systemEventGroupMuted,
      systemEventGroupUnmuted:
          systemEventGroupUnmuted ?? this.systemEventGroupUnmuted,
      displayNameUser: displayNameUser ?? this.displayNameUser,
      displayNameUnknownUser:
          displayNameUnknownUser ?? this.displayNameUnknownUser,
      displayNameGroup: displayNameGroup ?? this.displayNameGroup,
      displayNameSystem: displayNameSystem ?? this.displayNameSystem,
      displayNameAi: displayNameAi ?? this.displayNameAi,
      displayNameCustomer: displayNameCustomer ?? this.displayNameCustomer,
      displayNameChannel: displayNameChannel ?? this.displayNameChannel,
      displayNameBroadcast: displayNameBroadcast ?? this.displayNameBroadcast,
      displayNameTemp: displayNameTemp ?? this.displayNameTemp,
      displayNameSeparator: displayNameSeparator ?? this.displayNameSeparator,
      displayNameMembersMore:
          displayNameMembersMore ?? this.displayNameMembersMore,
      unknownMessageHint: unknownMessageHint ?? this.unknownMessageHint,
      unknownMessageUnsupported:
          unknownMessageUnsupported ?? this.unknownMessageUnsupported,
      unknownMessageDiagnostic:
          unknownMessageDiagnostic ?? this.unknownMessageDiagnostic,
      emojiPickerEmpty: emojiPickerEmpty ?? this.emojiPickerEmpty,
      stickerPanelEmpty: stickerPanelEmpty ?? this.stickerPanelEmpty,
      quickPhrasesTitle: quickPhrasesTitle ?? this.quickPhrasesTitle,
      qrCardHint: qrCardHint ?? this.qrCardHint,
      qrCardUnavailable: qrCardUnavailable ?? this.qrCardUnavailable,
      announcementReadBarConfirmRead:
          announcementReadBarConfirmRead ?? this.announcementReadBarConfirmRead,
      announcementReadBarViewUnread:
          announcementReadBarViewUnread ?? this.announcementReadBarViewUnread,
      announcementReadBarReadCount:
          announcementReadBarReadCount ?? this.announcementReadBarReadCount,
      newFriendRequestsEmpty:
          newFriendRequestsEmpty ?? this.newFriendRequestsEmpty,
      newFriendRequestsAccept:
          newFriendRequestsAccept ?? this.newFriendRequestsAccept,
      newFriendRequestsReject:
          newFriendRequestsReject ?? this.newFriendRequestsReject,
      newFriendRequestsPending:
          newFriendRequestsPending ?? this.newFriendRequestsPending,
      newFriendRequestsWithdraw:
          newFriendRequestsWithdraw ?? this.newFriendRequestsWithdraw,
      contactMatchListAdd: contactMatchListAdd ?? this.contactMatchListAdd,
      contactMatchListEmpty:
          contactMatchListEmpty ?? this.contactMatchListEmpty,
      startConversationSheetSearchPlaceholder:
          startConversationSheetSearchPlaceholder ??
          this.startConversationSheetSearchPlaceholder,
      startConversationSheetEmpty:
          startConversationSheetEmpty ?? this.startConversationSheetEmpty,
      unknownUserPlaceholderUnknown:
          unknownUserPlaceholderUnknown ?? this.unknownUserPlaceholderUnknown,
      unknownUserPlaceholderDeactivated:
          unknownUserPlaceholderDeactivated ??
          this.unknownUserPlaceholderDeactivated,
      unknownUserPlaceholderBlocked:
          unknownUserPlaceholderBlocked ?? this.unknownUserPlaceholderBlocked,
      unknownUserPlaceholderUnreachable:
          unknownUserPlaceholderUnreachable ??
          this.unknownUserPlaceholderUnreachable,
      contactDetailInfo: contactDetailInfo ?? this.contactDetailInfo,
      contactDetailRemark: contactDetailRemark ?? this.contactDetailRemark,
      contactDetailDescription:
          contactDetailDescription ?? this.contactDetailDescription,
      contactDetailStar: contactDetailStar ?? this.contactDetailStar,
      contactDetailNotSet: contactDetailNotSet ?? this.contactDetailNotSet,
      contactDetailVoice: contactDetailVoice ?? this.contactDetailVoice,
      contactDetailVideo: contactDetailVideo ?? this.contactDetailVideo,
      contactDetailBlock: contactDetailBlock ?? this.contactDetailBlock,
      contactDetailRemove: contactDetailRemove ?? this.contactDetailRemove,
      relationActionBarAdd: relationActionBarAdd ?? this.relationActionBarAdd,
      relationActionBarAccept:
          relationActionBarAccept ?? this.relationActionBarAccept,
      relationActionBarRemove:
          relationActionBarRemove ?? this.relationActionBarRemove,
      relationActionBarBlock:
          relationActionBarBlock ?? this.relationActionBarBlock,
      relationActionBarUnblock:
          relationActionBarUnblock ?? this.relationActionBarUnblock,
      relationActionBarPending:
          relationActionBarPending ?? this.relationActionBarPending,
      relationActionBarBusy:
          relationActionBarBusy ?? this.relationActionBarBusy,
      relationActionBarDismissError:
          relationActionBarDismissError ?? this.relationActionBarDismissError,
      relationActionBarEmpty:
          relationActionBarEmpty ?? this.relationActionBarEmpty,
      memberRoleSheetMemberRole:
          memberRoleSheetMemberRole ?? this.memberRoleSheetMemberRole,
      memberRoleSheetMuted: memberRoleSheetMuted ?? this.memberRoleSheetMuted,
      memberRoleSheetPromote:
          memberRoleSheetPromote ?? this.memberRoleSheetPromote,
      memberRoleSheetDemote:
          memberRoleSheetDemote ?? this.memberRoleSheetDemote,
      memberRoleSheetMute: memberRoleSheetMute ?? this.memberRoleSheetMute,
      memberRoleSheetUnmute:
          memberRoleSheetUnmute ?? this.memberRoleSheetUnmute,
      memberRoleSheetRemove:
          memberRoleSheetRemove ?? this.memberRoleSheetRemove,
      memberRoleSheetTransferOwner:
          memberRoleSheetTransferOwner ?? this.memberRoleSheetTransferOwner,
      memberRoleSheetDangerGroup:
          memberRoleSheetDangerGroup ?? this.memberRoleSheetDangerGroup,
      memberRoleSheetEmpty: memberRoleSheetEmpty ?? this.memberRoleSheetEmpty,
      memberRoleSheetOwnerProtected:
          memberRoleSheetOwnerProtected ?? this.memberRoleSheetOwnerProtected,
      groupPermissionMatrixTitle:
          groupPermissionMatrixTitle ?? this.groupPermissionMatrixTitle,
      groupPermissionMatrixReadOnlyHint:
          groupPermissionMatrixReadOnlyHint ??
          this.groupPermissionMatrixReadOnlyHint,
      groupPermissionMatrixJoinPolicy:
          groupPermissionMatrixJoinPolicy ??
          this.groupPermissionMatrixJoinPolicy,
      groupPermissionMatrixJoinPolicyDescription:
          groupPermissionMatrixJoinPolicyDescription ??
          this.groupPermissionMatrixJoinPolicyDescription,
      groupPermissionMatrixJoinInvite:
          groupPermissionMatrixJoinInvite ??
          this.groupPermissionMatrixJoinInvite,
      groupPermissionMatrixJoinApproval:
          groupPermissionMatrixJoinApproval ??
          this.groupPermissionMatrixJoinApproval,
      groupPermissionMatrixJoinOpen:
          groupPermissionMatrixJoinOpen ?? this.groupPermissionMatrixJoinOpen,
      groupPermissionMatrixUnknownJoinPolicy:
          groupPermissionMatrixUnknownJoinPolicy ??
          this.groupPermissionMatrixUnknownJoinPolicy,
      groupPermissionMatrixMuteAll:
          groupPermissionMatrixMuteAll ?? this.groupPermissionMatrixMuteAll,
      groupPermissionMatrixMuteAllDescription:
          groupPermissionMatrixMuteAllDescription ??
          this.groupPermissionMatrixMuteAllDescription,
      groupPermissionMatrixOnlyAdminCanAtAll:
          groupPermissionMatrixOnlyAdminCanAtAll ??
          this.groupPermissionMatrixOnlyAdminCanAtAll,
      groupPermissionMatrixOnlyAdminCanAtAllDescription:
          groupPermissionMatrixOnlyAdminCanAtAllDescription ??
          this.groupPermissionMatrixOnlyAdminCanAtAllDescription,
      groupPermissionMatrixOnlyAdminCanPin:
          groupPermissionMatrixOnlyAdminCanPin ??
          this.groupPermissionMatrixOnlyAdminCanPin,
      groupPermissionMatrixOnlyAdminCanPinDescription:
          groupPermissionMatrixOnlyAdminCanPinDescription ??
          this.groupPermissionMatrixOnlyAdminCanPinDescription,
      groupPermissionMatrixShareCardPermission:
          groupPermissionMatrixShareCardPermission ??
          this.groupPermissionMatrixShareCardPermission,
      groupPermissionMatrixShareCardPermissionDescription:
          groupPermissionMatrixShareCardPermissionDescription ??
          this.groupPermissionMatrixShareCardPermissionDescription,
      groupPermissionMatrixOn:
          groupPermissionMatrixOn ?? this.groupPermissionMatrixOn,
      groupPermissionMatrixOff:
          groupPermissionMatrixOff ?? this.groupPermissionMatrixOff,
      groupPermissionMatrixBusy:
          groupPermissionMatrixBusy ?? this.groupPermissionMatrixBusy,
      groupPermissionMatrixDismissError:
          groupPermissionMatrixDismissError ??
          this.groupPermissionMatrixDismissError,
      groupDetailGroupFallback:
          groupDetailGroupFallback ?? this.groupDetailGroupFallback,
      groupDetailInfo: groupDetailInfo ?? this.groupDetailInfo,
      groupDetailName: groupDetailName ?? this.groupDetailName,
      groupDetailNotSet: groupDetailNotSet ?? this.groupDetailNotSet,
      groupDetailSettingUnavailable:
          groupDetailSettingUnavailable ?? this.groupDetailSettingUnavailable,
      groupDetailMyInGroup: groupDetailMyInGroup ?? this.groupDetailMyInGroup,
      groupDetailMyNickname:
          groupDetailMyNickname ?? this.groupDetailMyNickname,
      groupDetailNicknamePlaceholder:
          groupDetailNicknamePlaceholder ?? this.groupDetailNicknamePlaceholder,
      groupDetailMuteNotif: groupDetailMuteNotif ?? this.groupDetailMuteNotif,
      groupDetailPinGroup: groupDetailPinGroup ?? this.groupDetailPinGroup,
      groupDetailManage: groupDetailManage ?? this.groupDetailManage,
      groupDetailDiscoverable:
          groupDetailDiscoverable ?? this.groupDetailDiscoverable,
      groupDetailJoinMode: groupDetailJoinMode ?? this.groupDetailJoinMode,
      groupDetailJoinOpen: groupDetailJoinOpen ?? this.groupDetailJoinOpen,
      groupDetailJoinApproval:
          groupDetailJoinApproval ?? this.groupDetailJoinApproval,
      groupDetailJoinInvite:
          groupDetailJoinInvite ?? this.groupDetailJoinInvite,
      groupDetailJoinRequests:
          groupDetailJoinRequests ?? this.groupDetailJoinRequests,
      groupDetailMuteAll: groupDetailMuteAll ?? this.groupDetailMuteAll,
      groupDetailInviteLink:
          groupDetailInviteLink ?? this.groupDetailInviteLink,
      groupDetailInviteLinkHint:
          groupDetailInviteLinkHint ?? this.groupDetailInviteLinkHint,
      groupDetailCopyCode: groupDetailCopyCode ?? this.groupDetailCopyCode,
      groupDetailCannotGenerate:
          groupDetailCannotGenerate ?? this.groupDetailCannotGenerate,
      groupDetailPerms: groupDetailPerms ?? this.groupDetailPerms,
      groupDetailOnlyAdminAtAll:
          groupDetailOnlyAdminAtAll ?? this.groupDetailOnlyAdminAtAll,
      groupDetailOnlyAdminPin:
          groupDetailOnlyAdminPin ?? this.groupDetailOnlyAdminPin,
      groupDetailShareCard: groupDetailShareCard ?? this.groupDetailShareCard,
      groupDetailForbidFriendRequests:
          groupDetailForbidFriendRequests ??
          this.groupDetailForbidFriendRequests,
      groupDetailRequestFriend:
          groupDetailRequestFriend ?? this.groupDetailRequestFriend,
      groupDetailLeave: groupDetailLeave ?? this.groupDetailLeave,
      groupDetailDissolve: groupDetailDissolve ?? this.groupDetailDissolve,
      groupDetailLeaveConfirm:
          groupDetailLeaveConfirm ?? this.groupDetailLeaveConfirm,
      groupDetailDissolveConfirm:
          groupDetailDissolveConfirm ?? this.groupDetailDissolveConfirm,
      groupDetailSave: groupDetailSave ?? this.groupDetailSave,
      groupDetailEditName: groupDetailEditName ?? this.groupDetailEditName,
      groupDetailEditAnnouncement:
          groupDetailEditAnnouncement ?? this.groupDetailEditAnnouncement,
      groupDetailMemberManage:
          groupDetailMemberManage ?? this.groupDetailMemberManage,
      groupDetailSetAdmin: groupDetailSetAdmin ?? this.groupDetailSetAdmin,
      groupDetailUnsetAdmin:
          groupDetailUnsetAdmin ?? this.groupDetailUnsetAdmin,
      groupDetailMute: groupDetailMute ?? this.groupDetailMute,
      groupDetailUnmute: groupDetailUnmute ?? this.groupDetailUnmute,
      groupDetailTransferOwner:
          groupDetailTransferOwner ?? this.groupDetailTransferOwner,
      groupDetailConfirmTransfer:
          groupDetailConfirmTransfer ?? this.groupDetailConfirmTransfer,
      groupDetailRemoveMember:
          groupDetailRemoveMember ?? this.groupDetailRemoveMember,
      groupDetailInvite: groupDetailInvite ?? this.groupDetailInvite,
      groupDetailInviteEmpty:
          groupDetailInviteEmpty ?? this.groupDetailInviteEmpty,
      groupDetailApprove: groupDetailApprove ?? this.groupDetailApprove,
      groupDetailLoading: groupDetailLoading ?? this.groupDetailLoading,
      groupDetailNoRequests:
          groupDetailNoRequests ?? this.groupDetailNoRequests,
      groupDetailUnavailable:
          groupDetailUnavailable ?? this.groupDetailUnavailable,
      groupDetailUnavailableHint:
          groupDetailUnavailableHint ?? this.groupDetailUnavailableHint,
      groupDetailMemberCount:
          groupDetailMemberCount ?? this.groupDetailMemberCount,
      groupDetailInviteConfirm:
          groupDetailInviteConfirm ?? this.groupDetailInviteConfirm,
      groupDetailTransferConfirm:
          groupDetailTransferConfirm ?? this.groupDetailTransferConfirm,
      conversationActionSheetPin:
          conversationActionSheetPin ?? this.conversationActionSheetPin,
      conversationActionSheetUnpin:
          conversationActionSheetUnpin ?? this.conversationActionSheetUnpin,
      conversationActionSheetMute:
          conversationActionSheetMute ?? this.conversationActionSheetMute,
      conversationActionSheetUnmute:
          conversationActionSheetUnmute ?? this.conversationActionSheetUnmute,
      conversationActionSheetMarkRead:
          conversationActionSheetMarkRead ??
          this.conversationActionSheetMarkRead,
      conversationActionSheetMarkUnread:
          conversationActionSheetMarkUnread ??
          this.conversationActionSheetMarkUnread,
      conversationActionSheetArchive:
          conversationActionSheetArchive ?? this.conversationActionSheetArchive,
      conversationActionSheetUnarchive:
          conversationActionSheetUnarchive ??
          this.conversationActionSheetUnarchive,
      conversationActionSheetHide:
          conversationActionSheetHide ?? this.conversationActionSheetHide,
      conversationActionSheetClearHistory:
          conversationActionSheetClearHistory ??
          this.conversationActionSheetClearHistory,
      conversationActionSheetEmpty:
          conversationActionSheetEmpty ?? this.conversationActionSheetEmpty,
      conversationHeaderAddActions:
          conversationHeaderAddActions ?? this.conversationHeaderAddActions,
      conversationHeaderMoreActions:
          conversationHeaderMoreActions ?? this.conversationHeaderMoreActions,
      messageActionSheetLabel:
          messageActionSheetLabel ?? this.messageActionSheetLabel,
      messageActionSheetEmpty:
          messageActionSheetEmpty ?? this.messageActionSheetEmpty,
      messageSpoilerReveal: messageSpoilerReveal ?? this.messageSpoilerReveal,
      messageImageGroupLabel:
          messageImageGroupLabel ?? this.messageImageGroupLabel,
      messageImageGroupItem:
          messageImageGroupItem ?? this.messageImageGroupItem,
      messageImageGroupItemMore:
          messageImageGroupItemMore ?? this.messageImageGroupItemMore,
      messageActionReply: messageActionReply ?? this.messageActionReply,
      messageActionForward: messageActionForward ?? this.messageActionForward,
      messageActionRecall: messageActionRecall ?? this.messageActionRecall,
      messageActionResend: messageActionResend ?? this.messageActionResend,
      messageActionMultiSelect:
          messageActionMultiSelect ?? this.messageActionMultiSelect,
      messageActionMark: messageActionMark ?? this.messageActionMark,
      messageActionPin: messageActionPin ?? this.messageActionPin,
      messageActionPinSelf: messageActionPinSelf ?? this.messageActionPinSelf,
      messageActionUnpin: messageActionUnpin ?? this.messageActionUnpin,
      messageActionCopy: messageActionCopy ?? this.messageActionCopy,
      messageActionPreview: messageActionPreview ?? this.messageActionPreview,
      messageActionSave: messageActionSave ?? this.messageActionSave,
      messageActionEdit: messageActionEdit ?? this.messageActionEdit,
      messageActionDelete: messageActionDelete ?? this.messageActionDelete,
      conversationDetailsMessages:
          conversationDetailsMessages ?? this.conversationDetailsMessages,
      conversationDetailsMute:
          conversationDetailsMute ?? this.conversationDetailsMute,
      conversationDetailsPin:
          conversationDetailsPin ?? this.conversationDetailsPin,
      conversationDetailsMarkRead:
          conversationDetailsMarkRead ?? this.conversationDetailsMarkRead,
      conversationDetailsMarkUnread:
          conversationDetailsMarkUnread ?? this.conversationDetailsMarkUnread,
      conversationDetailsSync:
          conversationDetailsSync ?? this.conversationDetailsSync,
      conversationDetailsArchive:
          conversationDetailsArchive ?? this.conversationDetailsArchive,
      conversationDetailsUnarchive:
          conversationDetailsUnarchive ?? this.conversationDetailsUnarchive,
      conversationDetailsClearHistory:
          conversationDetailsClearHistory ??
          this.conversationDetailsClearHistory,
      conversationDetailsDelete:
          conversationDetailsDelete ?? this.conversationDetailsDelete,
      conversationBatchToolbarSelected:
          conversationBatchToolbarSelected ??
          this.conversationBatchToolbarSelected,
      conversationBatchToolbarEmpty:
          conversationBatchToolbarEmpty ?? this.conversationBatchToolbarEmpty,
      conversationBatchToolbarMarkRead:
          conversationBatchToolbarMarkRead ??
          this.conversationBatchToolbarMarkRead,
      conversationBatchToolbarMute:
          conversationBatchToolbarMute ?? this.conversationBatchToolbarMute,
      conversationBatchToolbarArchive:
          conversationBatchToolbarArchive ??
          this.conversationBatchToolbarArchive,
      conversationBatchToolbarCancel:
          conversationBatchToolbarCancel ?? this.conversationBatchToolbarCancel,
      conversationBatchToolbarBusy:
          conversationBatchToolbarBusy ?? this.conversationBatchToolbarBusy,
      conversationBatchToolbarSucceededSummary:
          conversationBatchToolbarSucceededSummary ??
          this.conversationBatchToolbarSucceededSummary,
      conversationBatchToolbarFailedSummary:
          conversationBatchToolbarFailedSummary ??
          this.conversationBatchToolbarFailedSummary,
      conversationBatchToolbarRetryFailed:
          conversationBatchToolbarRetryFailed ??
          this.conversationBatchToolbarRetryFailed,
      conversationBatchToolbarDismiss:
          conversationBatchToolbarDismiss ??
          this.conversationBatchToolbarDismiss,
      conversationBatchToolbarExpand:
          conversationBatchToolbarExpand ?? this.conversationBatchToolbarExpand,
      conversationBatchToolbarMaxSelection:
          conversationBatchToolbarMaxSelection ??
          this.conversationBatchToolbarMaxSelection,
      workspaceFrameLoading:
          workspaceFrameLoading ?? this.workspaceFrameLoading,
      workspaceFrameEmpty: workspaceFrameEmpty ?? this.workspaceFrameEmpty,
      workspaceFrameFailure:
          workspaceFrameFailure ?? this.workspaceFrameFailure,
      workspaceFrameRetry: workspaceFrameRetry ?? this.workspaceFrameRetry,
      conversationWorkspaceChatEmpty:
          conversationWorkspaceChatEmpty ?? this.conversationWorkspaceChatEmpty,
      conversationWorkspaceDetailEmpty:
          conversationWorkspaceDetailEmpty ??
          this.conversationWorkspaceDetailEmpty,
      conversationWorkspaceListFailure:
          conversationWorkspaceListFailure ??
          this.conversationWorkspaceListFailure,
      conversationWorkspaceChatFailure:
          conversationWorkspaceChatFailure ??
          this.conversationWorkspaceChatFailure,
      conversationWorkspaceDetailFailure:
          conversationWorkspaceDetailFailure ??
          this.conversationWorkspaceDetailFailure,
      conversationWorkspaceListLoading:
          conversationWorkspaceListLoading ??
          this.conversationWorkspaceListLoading,
      conversationWorkspaceChatLoading:
          conversationWorkspaceChatLoading ??
          this.conversationWorkspaceChatLoading,
      conversationWorkspaceDetailLoading:
          conversationWorkspaceDetailLoading ??
          this.conversationWorkspaceDetailLoading,
      searchDateRangeFilterCustom:
          searchDateRangeFilterCustom ?? this.searchDateRangeFilterCustom,
      searchDateRangeFilterFrom:
          searchDateRangeFilterFrom ?? this.searchDateRangeFilterFrom,
      searchDateRangeFilterTo:
          searchDateRangeFilterTo ?? this.searchDateRangeFilterTo,
      searchDateRangeFilterUnlimited:
          searchDateRangeFilterUnlimited ?? this.searchDateRangeFilterUnlimited,
      searchDateRangeFilterInvalid:
          searchDateRangeFilterInvalid ?? this.searchDateRangeFilterInvalid,
      inviteCodeLabel: inviteCodeLabel ?? this.inviteCodeLabel,
      inviteCodePlaceholder:
          inviteCodePlaceholder ?? this.inviteCodePlaceholder,
      inviteCodeOptional: inviteCodeOptional ?? this.inviteCodeOptional,
      inviteCodeChecking: inviteCodeChecking ?? this.inviteCodeChecking,
      inviteCodeValid: inviteCodeValid ?? this.inviteCodeValid,
      inviteCodeInviter: inviteCodeInviter ?? this.inviteCodeInviter,
      inviteCodeInvalid: inviteCodeInvalid ?? this.inviteCodeInvalid,
      inviteCodeScan: inviteCodeScan ?? this.inviteCodeScan,
      myInviteTitle: myInviteTitle ?? this.myInviteTitle,
      myInviteCodeLabel: myInviteCodeLabel ?? this.myInviteCodeLabel,
      myInviteCodeUnavailable:
          myInviteCodeUnavailable ?? this.myInviteCodeUnavailable,
      myInviteCopy: myInviteCopy ?? this.myInviteCopy,
      myInviteQrHint: myInviteQrHint ?? this.myInviteQrHint,
      myInviteShare: myInviteShare ?? this.myInviteShare,
      myInviteRegenerate: myInviteRegenerate ?? this.myInviteRegenerate,
      myInviteRegenerating: myInviteRegenerating ?? this.myInviteRegenerating,
      myInviteCooldown: myInviteCooldown ?? this.myInviteCooldown,
      myInviteUnitMinutes: myInviteUnitMinutes ?? this.myInviteUnitMinutes,
      myInviteUnitHours: myInviteUnitHours ?? this.myInviteUnitHours,
      myInviteUnitDays: myInviteUnitDays ?? this.myInviteUnitDays,
      myInviteStatsTitle: myInviteStatsTitle ?? this.myInviteStatsTitle,
      myInviteDirect: myInviteDirect ?? this.myInviteDirect,
      myInviteLevel2: myInviteLevel2 ?? this.myInviteLevel2,
      myInviteLevel3: myInviteLevel3 ?? this.myInviteLevel3,
      myInviteTotal: myInviteTotal ?? this.myInviteTotal,
      myInviteInviteesTitle:
          myInviteInviteesTitle ?? this.myInviteInviteesTitle,
      myInviteInviterTitle: myInviteInviterTitle ?? this.myInviteInviterTitle,
      myInviteNoInviter: myInviteNoInviter ?? this.myInviteNoInviter,
      myInviteExpand: myInviteExpand ?? this.myInviteExpand,
      myInviteCollapse: myInviteCollapse ?? this.myInviteCollapse,
      myInviteNoChildren: myInviteNoChildren ?? this.myInviteNoChildren,
      myInviteRelationships:
          myInviteRelationships ?? this.myInviteRelationships,
      myInviteInviterUnavailable:
          myInviteInviterUnavailable ?? this.myInviteInviterUnavailable,
      myInviteCurrentUser: myInviteCurrentUser ?? this.myInviteCurrentUser,
      myInviteEmpty: myInviteEmpty ?? this.myInviteEmpty,
      myInviteLoadMore: myInviteLoadMore ?? this.myInviteLoadMore,
      myInviteLoading: myInviteLoading ?? this.myInviteLoading,
      myInviteJoined: myInviteJoined ?? this.myInviteJoined,
      myInviteCountOnly: myInviteCountOnly ?? this.myInviteCountOnly,
      storageUsageTitle: storageUsageTitle ?? this.storageUsageTitle,
      storageUsageUnknownSize:
          storageUsageUnknownSize ?? this.storageUsageUnknownSize,
      storageUsageAtLeast: storageUsageAtLeast ?? this.storageUsageAtLeast,
      storageUsageClear: storageUsageClear ?? this.storageUsageClear,
      storageUsageClearing: storageUsageClearing ?? this.storageUsageClearing,
      storageUsageTotal: storageUsageTotal ?? this.storageUsageTotal,
      storageUsageDeviceFree:
          storageUsageDeviceFree ?? this.storageUsageDeviceFree,
      storageUsageReload: storageUsageReload ?? this.storageUsageReload,
      storageUsageRetry: storageUsageRetry ?? this.storageUsageRetry,
      storageUsageDismissError:
          storageUsageDismissError ?? this.storageUsageDismissError,
      storageUsageLoading: storageUsageLoading ?? this.storageUsageLoading,
      storageUsageEmpty: storageUsageEmpty ?? this.storageUsageEmpty,
      storageUsageFileCount:
          storageUsageFileCount ?? this.storageUsageFileCount,
      screenShareTitle: screenShareTitle ?? this.screenShareTitle,
      screenShareIdle: screenShareIdle ?? this.screenShareIdle,
      screenShareRequesting:
          screenShareRequesting ?? this.screenShareRequesting,
      screenShareSharing: screenShareSharing ?? this.screenShareSharing,
      screenShareViewing: screenShareViewing ?? this.screenShareViewing,
      screenShareUnavailable:
          screenShareUnavailable ?? this.screenShareUnavailable,
      screenShareSourceRow: screenShareSourceRow ?? this.screenShareSourceRow,
      screenSharePresenterRow:
          screenSharePresenterRow ?? this.screenSharePresenterRow,
      screenShareStart: screenShareStart ?? this.screenShareStart,
      screenShareStop: screenShareStop ?? this.screenShareStop,
      screenShareCancel: screenShareCancel ?? this.screenShareCancel,
      momentAudienceSheetPublic:
          momentAudienceSheetPublic ?? this.momentAudienceSheetPublic,
      momentAudienceSheetPublicHint:
          momentAudienceSheetPublicHint ?? this.momentAudienceSheetPublicHint,
      momentAudienceSheetFriends:
          momentAudienceSheetFriends ?? this.momentAudienceSheetFriends,
      momentAudienceSheetFriendsHint:
          momentAudienceSheetFriendsHint ?? this.momentAudienceSheetFriendsHint,
      momentAudienceSheetPrivate:
          momentAudienceSheetPrivate ?? this.momentAudienceSheetPrivate,
      momentAudienceSheetPrivateHint:
          momentAudienceSheetPrivateHint ?? this.momentAudienceSheetPrivateHint,
      momentAudienceSheetInclude:
          momentAudienceSheetInclude ?? this.momentAudienceSheetInclude,
      momentAudienceSheetIncludeHint:
          momentAudienceSheetIncludeHint ?? this.momentAudienceSheetIncludeHint,
      momentAudienceSheetExclude:
          momentAudienceSheetExclude ?? this.momentAudienceSheetExclude,
      momentAudienceSheetExcludeHint:
          momentAudienceSheetExcludeHint ?? this.momentAudienceSheetExcludeHint,
      momentAudienceSheetPick:
          momentAudienceSheetPick ?? this.momentAudienceSheetPick,
      momentAudienceSheetDone:
          momentAudienceSheetDone ?? this.momentAudienceSheetDone,
      momentAudienceSheetSelected:
          momentAudienceSheetSelected ?? this.momentAudienceSheetSelected,
      momentsVisibilityHideFromTitle:
          momentsVisibilityHideFromTitle ?? this.momentsVisibilityHideFromTitle,
      momentsVisibilityHideFromHint:
          momentsVisibilityHideFromHint ?? this.momentsVisibilityHideFromHint,
      momentsVisibilityMuteTitle:
          momentsVisibilityMuteTitle ?? this.momentsVisibilityMuteTitle,
      momentsVisibilityMuteHint:
          momentsVisibilityMuteHint ?? this.momentsVisibilityMuteHint,
      momentsVisibilityEmpty:
          momentsVisibilityEmpty ?? this.momentsVisibilityEmpty,
      momentsVisibilityRemove:
          momentsVisibilityRemove ?? this.momentsVisibilityRemove,
      momentsVisibilityAdd: momentsVisibilityAdd ?? this.momentsVisibilityAdd,
      conversationHeaderSearch:
          conversationHeaderSearch ?? this.conversationHeaderSearch,
      conversationHeaderAudioCall:
          conversationHeaderAudioCall ?? this.conversationHeaderAudioCall,
      conversationHeaderVideoCall:
          conversationHeaderVideoCall ?? this.conversationHeaderVideoCall,
      conversationHeaderAddMember:
          conversationHeaderAddMember ?? this.conversationHeaderAddMember,
      conversationHeaderShare:
          conversationHeaderShare ?? this.conversationHeaderShare,
      conversationHeaderDetails:
          conversationHeaderDetails ?? this.conversationHeaderDetails,
      conversationHeaderMemberCount:
          conversationHeaderMemberCount ?? this.conversationHeaderMemberCount,
      presenceOnline: presenceOnline ?? this.presenceOnline,
      presenceOffline: presenceOffline ?? this.presenceOffline,
      presenceBusy: presenceBusy ?? this.presenceBusy,
      presenceAway: presenceAway ?? this.presenceAway,
      imageLoadFailed: imageLoadFailed ?? this.imageLoadFailed,
      connectionConnecting: connectionConnecting ?? this.connectionConnecting,
      connectionSyncing: connectionSyncing ?? this.connectionSyncing,
      connectionSwitching: connectionSwitching ?? this.connectionSwitching,
      connectionReconnecting:
          connectionReconnecting ?? this.connectionReconnecting,
      connectionWaitingForNetwork:
          connectionWaitingForNetwork ?? this.connectionWaitingForNetwork,
      connectionServiceUnavailable:
          connectionServiceUnavailable ?? this.connectionServiceUnavailable,
      connectionKicked: connectionKicked ?? this.connectionKicked,
      connectionExpired: connectionExpired ?? this.connectionExpired,
      connectionUpgradeRequired:
          connectionUpgradeRequired ?? this.connectionUpgradeRequired,
      connectionTenantUnavailable:
          connectionTenantUnavailable ?? this.connectionTenantUnavailable,
      connectionRetryIn: connectionRetryIn ?? this.connectionRetryIn,
      connectionRetry: connectionRetry ?? this.connectionRetry,
      connectionSignIn: connectionSignIn ?? this.connectionSignIn,
      connectionUpdate: connectionUpdate ?? this.connectionUpdate,
      connectionDiagnose: connectionDiagnose ?? this.connectionDiagnose,
      connectionDevelopmentMode:
          connectionDevelopmentMode ?? this.connectionDevelopmentMode,
      accessDiagnosticsTitle:
          accessDiagnosticsTitle ?? this.accessDiagnosticsTitle,
      accessDiagnosticsCurrent:
          accessDiagnosticsCurrent ?? this.accessDiagnosticsCurrent,
      accessDiagnosticsLines:
          accessDiagnosticsLines ?? this.accessDiagnosticsLines,
      accessDiagnosticsRecovery:
          accessDiagnosticsRecovery ?? this.accessDiagnosticsRecovery,
      accessDiagnosticsAccessPoint:
          accessDiagnosticsAccessPoint ?? this.accessDiagnosticsAccessPoint,
      accessDiagnosticsRegion:
          accessDiagnosticsRegion ?? this.accessDiagnosticsRegion,
      accessDiagnosticsProtocol:
          accessDiagnosticsProtocol ?? this.accessDiagnosticsProtocol,
      accessDiagnosticsRtt: accessDiagnosticsRtt ?? this.accessDiagnosticsRtt,
      accessDiagnosticsSerial:
          accessDiagnosticsSerial ?? this.accessDiagnosticsSerial,
      accessDiagnosticsSource:
          accessDiagnosticsSource ?? this.accessDiagnosticsSource,
      accessDiagnosticsManifest:
          accessDiagnosticsManifest ?? this.accessDiagnosticsManifest,
      accessDiagnosticsReportedAccessPoint:
          accessDiagnosticsReportedAccessPoint ??
          this.accessDiagnosticsReportedAccessPoint,
      accessDiagnosticsRecoveryRounds:
          accessDiagnosticsRecoveryRounds ??
          this.accessDiagnosticsRecoveryRounds,
      accessDiagnosticsManifestValid:
          accessDiagnosticsManifestValid ?? this.accessDiagnosticsManifestValid,
      accessDiagnosticsManifestStale:
          accessDiagnosticsManifestStale ?? this.accessDiagnosticsManifestStale,
      accessDiagnosticsManifestNone:
          accessDiagnosticsManifestNone ?? this.accessDiagnosticsManifestNone,
      accessDiagnosticsOn: accessDiagnosticsOn ?? this.accessDiagnosticsOn,
      accessDiagnosticsOff: accessDiagnosticsOff ?? this.accessDiagnosticsOff,
      accessDiagnosticsRttGood:
          accessDiagnosticsRttGood ?? this.accessDiagnosticsRttGood,
      accessDiagnosticsRttFair:
          accessDiagnosticsRttFair ?? this.accessDiagnosticsRttFair,
      accessDiagnosticsRttPoor:
          accessDiagnosticsRttPoor ?? this.accessDiagnosticsRttPoor,
      accessDiagnosticsSourceSeed:
          accessDiagnosticsSourceSeed ?? this.accessDiagnosticsSourceSeed,
      accessDiagnosticsSourceMirror:
          accessDiagnosticsSourceMirror ?? this.accessDiagnosticsSourceMirror,
      accessDiagnosticsSourceRecovery:
          accessDiagnosticsSourceRecovery ??
          this.accessDiagnosticsSourceRecovery,
      accessDiagnosticsSourceDevelopment:
          accessDiagnosticsSourceDevelopment ??
          this.accessDiagnosticsSourceDevelopment,
      accessDiagnosticsSourceNone:
          accessDiagnosticsSourceNone ?? this.accessDiagnosticsSourceNone,
      accessDiagnosticsStatusActive:
          accessDiagnosticsStatusActive ?? this.accessDiagnosticsStatusActive,
      accessDiagnosticsStatusDraining:
          accessDiagnosticsStatusDraining ??
          this.accessDiagnosticsStatusDraining,
      accessDiagnosticsStatusDisabled:
          accessDiagnosticsStatusDisabled ??
          this.accessDiagnosticsStatusDisabled,
      accessDiagnosticsStatusUnknown:
          accessDiagnosticsStatusUnknown ?? this.accessDiagnosticsStatusUnknown,
      accessDiagnosticsBreakerOpen:
          accessDiagnosticsBreakerOpen ?? this.accessDiagnosticsBreakerOpen,
      accessDiagnosticsBreakerHalfOpen:
          accessDiagnosticsBreakerHalfOpen ??
          this.accessDiagnosticsBreakerHalfOpen,
      accessDiagnosticsCurrentTag:
          accessDiagnosticsCurrentTag ?? this.accessDiagnosticsCurrentTag,
      accessDiagnosticsPinnedTag:
          accessDiagnosticsPinnedTag ?? this.accessDiagnosticsPinnedTag,
      accessDiagnosticsPin: accessDiagnosticsPin ?? this.accessDiagnosticsPin,
      accessDiagnosticsUnpin:
          accessDiagnosticsUnpin ?? this.accessDiagnosticsUnpin,
      accessDiagnosticsNoLines:
          accessDiagnosticsNoLines ?? this.accessDiagnosticsNoLines,
      accessDiagnosticsRefresh:
          accessDiagnosticsRefresh ?? this.accessDiagnosticsRefresh,
      accessDiagnosticsExport:
          accessDiagnosticsExport ?? this.accessDiagnosticsExport,
      accessDiagnosticsImport:
          accessDiagnosticsImport ?? this.accessDiagnosticsImport,
      accessDiagnosticsImportLabel:
          accessDiagnosticsImportLabel ?? this.accessDiagnosticsImportLabel,
      accessDiagnosticsImportPlaceholder:
          accessDiagnosticsImportPlaceholder ??
          this.accessDiagnosticsImportPlaceholder,
      accessDiagnosticsImportHint:
          accessDiagnosticsImportHint ?? this.accessDiagnosticsImportHint,
      accessDiagnosticsHealthy:
          accessDiagnosticsHealthy ?? this.accessDiagnosticsHealthy,
      accessDiagnosticsNotConnected:
          accessDiagnosticsNotConnected ?? this.accessDiagnosticsNotConnected,
      accessDiagnosticsAccessPointMismatch:
          accessDiagnosticsAccessPointMismatch ??
          this.accessDiagnosticsAccessPointMismatch,
      accessDiagnosticsManifestStaleNotice:
          accessDiagnosticsManifestStaleNotice ??
          this.accessDiagnosticsManifestStaleNotice,
      accessDiagnosticsRefreshAdopted:
          accessDiagnosticsRefreshAdopted ??
          this.accessDiagnosticsRefreshAdopted,
      accessDiagnosticsRefreshUpToDate:
          accessDiagnosticsRefreshUpToDate ??
          this.accessDiagnosticsRefreshUpToDate,
      accessDiagnosticsRefreshFailed:
          accessDiagnosticsRefreshFailed ?? this.accessDiagnosticsRefreshFailed,
      accessDiagnosticsRefreshSkipped:
          accessDiagnosticsRefreshSkipped ??
          this.accessDiagnosticsRefreshSkipped,
      accessDiagnosticsImportAdopted:
          accessDiagnosticsImportAdopted ?? this.accessDiagnosticsImportAdopted,
      accessDiagnosticsImportUnchanged:
          accessDiagnosticsImportUnchanged ??
          this.accessDiagnosticsImportUnchanged,
      accessDiagnosticsImportRollback:
          accessDiagnosticsImportRollback ??
          this.accessDiagnosticsImportRollback,
      accessDiagnosticsImportExpired:
          accessDiagnosticsImportExpired ?? this.accessDiagnosticsImportExpired,
      accessDiagnosticsImportWrongApp:
          accessDiagnosticsImportWrongApp ??
          this.accessDiagnosticsImportWrongApp,
      accessDiagnosticsImportDevelopmentMode:
          accessDiagnosticsImportDevelopmentMode ??
          this.accessDiagnosticsImportDevelopmentMode,
      accessDiagnosticsImportUntrusted:
          accessDiagnosticsImportUntrusted ??
          this.accessDiagnosticsImportUntrusted,
      accessDiagnosticsImportMalformed:
          accessDiagnosticsImportMalformed ??
          this.accessDiagnosticsImportMalformed,
      accessDiagnosticsImportRejected:
          accessDiagnosticsImportRejected ??
          this.accessDiagnosticsImportRejected,
      accessDiagnosticsExportCopied:
          accessDiagnosticsExportCopied ?? this.accessDiagnosticsExportCopied,
      accessDiagnosticsExportFailed:
          accessDiagnosticsExportFailed ?? this.accessDiagnosticsExportFailed,
      updatePromptTitleAvailable:
          updatePromptTitleAvailable ?? this.updatePromptTitleAvailable,
      updatePromptTitleRequired:
          updatePromptTitleRequired ?? this.updatePromptTitleRequired,
      updatePromptTitleMetered:
          updatePromptTitleMetered ?? this.updatePromptTitleMetered,
      updatePromptTitleDownloading:
          updatePromptTitleDownloading ?? this.updatePromptTitleDownloading,
      updatePromptTitleVerifying:
          updatePromptTitleVerifying ?? this.updatePromptTitleVerifying,
      updatePromptTitleReady:
          updatePromptTitleReady ?? this.updatePromptTitleReady,
      updatePromptTitleInstalling:
          updatePromptTitleInstalling ?? this.updatePromptTitleInstalling,
      updatePromptTitleFailed:
          updatePromptTitleFailed ?? this.updatePromptTitleFailed,
      updatePromptVersion: updatePromptVersion ?? this.updatePromptVersion,
      updatePromptNotes: updatePromptNotes ?? this.updatePromptNotes,
      updatePromptMessageRequired:
          updatePromptMessageRequired ?? this.updatePromptMessageRequired,
      updatePromptMessageRequiredReadOnly:
          updatePromptMessageRequiredReadOnly ??
          this.updatePromptMessageRequiredReadOnly,
      composerReadOnlyUpdate:
          composerReadOnlyUpdate ?? this.composerReadOnlyUpdate,
      updatePromptMessageMetered:
          updatePromptMessageMetered ?? this.updatePromptMessageMetered,
      updatePromptMessageMeteredUnknown:
          updatePromptMessageMeteredUnknown ??
          this.updatePromptMessageMeteredUnknown,
      updatePromptMessageReady:
          updatePromptMessageReady ?? this.updatePromptMessageReady,
      updatePromptFailManifestUnavailable:
          updatePromptFailManifestUnavailable ??
          this.updatePromptFailManifestUnavailable,
      updatePromptFailManifestRejected:
          updatePromptFailManifestRejected ??
          this.updatePromptFailManifestRejected,
      updatePromptFailNoArtifact:
          updatePromptFailNoArtifact ?? this.updatePromptFailNoArtifact,
      updatePromptFailInsufficientSpace:
          updatePromptFailInsufficientSpace ??
          this.updatePromptFailInsufficientSpace,
      updatePromptFailDownload:
          updatePromptFailDownload ?? this.updatePromptFailDownload,
      updatePromptFailHashMismatch:
          updatePromptFailHashMismatch ?? this.updatePromptFailHashMismatch,
      updatePromptFailInstall:
          updatePromptFailInstall ?? this.updatePromptFailInstall,
      updatePromptFailSignatureMismatch:
          updatePromptFailSignatureMismatch ??
          this.updatePromptFailSignatureMismatch,
      updatePromptFailDowngrade:
          updatePromptFailDowngrade ?? this.updatePromptFailDowngrade,
      updatePromptFailNotSkippable:
          updatePromptFailNotSkippable ?? this.updatePromptFailNotSkippable,
      updatePromptFailUnknown:
          updatePromptFailUnknown ?? this.updatePromptFailUnknown,
      updatePromptContinueDownload:
          updatePromptContinueDownload ?? this.updatePromptContinueDownload,
      updatePromptRestart: updatePromptRestart ?? this.updatePromptRestart,
      updatePromptRetry: updatePromptRetry ?? this.updatePromptRetry,
      updatePromptFallbackWebsite:
          updatePromptFallbackWebsite ?? this.updatePromptFallbackWebsite,
      updatePromptFallbackStore:
          updatePromptFallbackStore ?? this.updatePromptFallbackStore,
      updatePromptLater: updatePromptLater ?? this.updatePromptLater,
      updatePromptBackground:
          updatePromptBackground ?? this.updatePromptBackground,
      updatePromptSkip: updatePromptSkip ?? this.updatePromptSkip,
      updatePromptContinueReadOnly:
          updatePromptContinueReadOnly ?? this.updatePromptContinueReadOnly,
      progressBarLabel: progressBarLabel ?? this.progressBarLabel,
      progressBarLoading: progressBarLoading ?? this.progressBarLoading,
      versionPanelTitle: versionPanelTitle ?? this.versionPanelTitle,
      versionPanelVersion: versionPanelVersion ?? this.versionPanelVersion,
      versionPanelBuild: versionPanelBuild ?? this.versionPanelBuild,
      versionPanelChannel: versionPanelChannel ?? this.versionPanelChannel,
      versionPanelChannelStable:
          versionPanelChannelStable ?? this.versionPanelChannelStable,
      versionPanelChannelBeta:
          versionPanelChannelBeta ?? this.versionPanelChannelBeta,
      versionPanelChannelInternal:
          versionPanelChannelInternal ?? this.versionPanelChannelInternal,
      versionPanelCheck: versionPanelCheck ?? this.versionPanelCheck,
      versionPanelChecking: versionPanelChecking ?? this.versionPanelChecking,
      versionPanelUpToDate: versionPanelUpToDate ?? this.versionPanelUpToDate,
      settingsRowBadge: settingsRowBadge ?? this.settingsRowBadge,
      groupDetailMembersTitle:
          groupDetailMembersTitle ?? this.groupDetailMembersTitle,
      groupDetailSearchMembers:
          groupDetailSearchMembers ?? this.groupDetailSearchMembers,
      groupDetailNoMatchingMembers:
          groupDetailNoMatchingMembers ?? this.groupDetailNoMatchingMembers,
      profilePanelEditProfile:
          profilePanelEditProfile ?? this.profilePanelEditProfile,
      profilePanelMenuIncomplete:
          profilePanelMenuIncomplete ?? this.profilePanelMenuIncomplete,
      momentReplyTo: momentReplyTo ?? this.momentReplyTo,
      momentReplyToComment: momentReplyToComment ?? this.momentReplyToComment,
      momentCommentsTitle: momentCommentsTitle ?? this.momentCommentsTitle,
      momentNoComments: momentNoComments ?? this.momentNoComments,
      momentLocatedComment: momentLocatedComment ?? this.momentLocatedComment,
      momentDetailTitle: momentDetailTitle ?? this.momentDetailTitle,
      favorites: favorites ?? this.favorites,
      moments: moments ?? this.moments,
      settings: settings ?? this.settings,
      themeSystem: themeSystem ?? this.themeSystem,
      themeLight: themeLight ?? this.themeLight,
      themeDark: themeDark ?? this.themeDark,
      inputReveal: inputReveal ?? this.inputReveal,
      inputHide: inputHide ?? this.inputHide,
      navigationChats: navigationChats ?? this.navigationChats,
      navigationContacts: navigationContacts ?? this.navigationContacts,
      navigationProfile: navigationProfile ?? this.navigationProfile,
      navigationFriends: navigationFriends ?? this.navigationFriends,
      navigationGroups: navigationGroups ?? this.navigationGroups,
      navigationNewFriends: navigationNewFriends ?? this.navigationNewFriends,
      callDevicePickerPlaceholder:
          callDevicePickerPlaceholder ?? this.callDevicePickerPlaceholder,
      profileEditorNickname:
          profileEditorNickname ?? this.profileEditorNickname,
      profileEditorBio: profileEditorBio ?? this.profileEditorBio,
      profileEditorBioPlaceholder:
          profileEditorBioPlaceholder ?? this.profileEditorBioPlaceholder,
      profileEditorCancel: profileEditorCancel ?? this.profileEditorCancel,
      profileEditorSave: profileEditorSave ?? this.profileEditorSave,
      emojiPickerEmoji: emojiPickerEmoji ?? this.emojiPickerEmoji,
    );
  }

  /// 当前生效的组件文案。无 [FlareStringsScope] 祖先时返回默认值，不抛异常。
  static FlareStrings of(BuildContext context) => FlareStringsScope.of(context);

  static String _readTab(int count) => '已读 ($count)';
  static String _unreadTab(int count) => '未读 ($count)';
  static String _viewAll(int total) => '查看全部 $total';
  static String _typingOne(String name) => '$name 正在输入…';
  static String _typingMany(int count) => '$count 人正在输入…';
  static String _newMessages(int count) => count > 0 ? '$count 条新消息' : '新消息';
  static String _joinedCount(int count, String status) =>
      '$count 人已加入 · $status';
  static String _selfSuffix(String name) => '$name（我）';
  static String _selectedCount(int count) => '已选 $count';
  static String _packetFromSender(String name) => '$name的红包';
  static String _translatedBy(String provider) => '由 $provider 翻译';
  static String _pollOptionHint(int index) => '选项 $index';
  static String _yearMonth(int year, int month) => '${year}年${month}月';
  static String _ratingStars(int count) => '$count 星';
  static String _confirmCount(int count) => '确定 ($count)';
  static String _memberCount(int count) => '$count 名成员';
  static String _wordCharCount(int words, int chars) => '$words 个词 · $chars 字符';
  static String _permissionTitle(String noun) => '需要$noun权限';
  static String _permissionUndeterminedDescription(
    String feature,
    String verb,
  ) => '$feature需要$verb，请允许后继续。';
  static String _permissionDeniedDescription(String feature, String verb) =>
      '$verb的权限已被拒绝，$feature无法使用。请前往系统设置开启。';
  static String _permissionRestrictedDescription(String feature, String verb) =>
      '$verb的权限受设备或组织策略限制，$feature暂不可用。';
  static String _permissionUnavailableDescription(
    String feature,
    String verb,
  ) => '当前设备或运行环境不支持$verb，$feature暂不可用。';
  static String _messageRecalledGroupOther(String name) => '$name 撤回了一条消息';
  static String _quotedMessage(String name, String summary) =>
      name.isEmpty ? '引用：$summary' : '引用 $name：$summary';
  static String _jumpedToMessage(String name, String summary) =>
      '已跳转到 $name 的消息：$summary';
  static String _previewImageNamed(String label) => '[图片] $label';
  static String _previewFileNamed(String name) => '[文件] $name';
  static String _previewLocationNamed(String label) => '[位置] $label';
  static String _previewCardNamed(String label) => '[名片] $label';
  static String _previewForwardCount(int count) => '[转发] $count 条消息';
  static String _previewImageGroupCount(int count) => '[多图] $count 张';
  static String _inAppNotificationCount(int count) => '[$count条]';
  static String _quietHoursNextDay(String time) => '次日 $time';
  static String _systemEventGroupProfileUpdatedNamed(String name) =>
      '群名称已改为「$name」';
  static String _displayNameUser(String idTail) => '用户 $idTail';
  static String _displayNameMembersMore(String names, int total, int others) =>
      '$names等 $total 人';
  static String _messageImageGroupLabel(int count) => '$count 张图片';
  static String _imagePreviewPosition(int index, int count) =>
      '第 $index 张，共 $count 张';
  static String _messageImageGroupItem(int index, int count) =>
      '第 $index 张图片，共 $count 张';
  static String _messageImageGroupItemMore(int index, int count, int more) =>
      '第 $index 张图片，共 $count 张，另有 $more 张未显示';
  static String _announcementReadBarReadCount(int read, int total) =>
      '$read/$total 人已读';
  static String _groupDetailMemberCount(int count) => '$count 位成员';
  static String _groupDetailInviteConfirm(int count) => '邀请 ($count)';
  static String _groupDetailTransferConfirm(String name) =>
      '确定把群主转让给「$name」？转让后你将成为普通成员，此操作不可撤销。';
  static String _conversationBatchToolbarSucceededSummary(int count) =>
      '成功 $count 项';
  static String _conversationBatchToolbarFailedSummary(int count) =>
      '$count 项失败';
  static String _conversationBatchToolbarMaxSelection(int max) => '最多可选 $max 项';
  static String _storageUsageFileCount(int count) => '$count 个文件';
  static String _momentAudienceSheetSelected(int count) => '已选 $count 人';
  static String _conversationHeaderMemberCount(int count) => '$count 位成员';
  static String _connectionRetryIn(int seconds) => '$seconds 秒后重试';
  static String _groupDetailMembersTitle(int count) => '群成员（$count）';
  static String _profilePanelEditProfile(String name) => '$name，编辑资料';
  static String _momentReplyToComment(String name, String text) =>
      '回复 $name：$text';
}

/// 在组件树根部提供一套 [FlareStrings]。
///
/// 不提供时组件取 `const FlareStrings()` 的中文默认值，因此这是可选的——宿主只有
/// 需要换语言或改措辞时才需要包一层。
class FlareStringsScope extends InheritedWidget {
  const FlareStringsScope({
    super.key,
    required this.strings,
    required super.child,
  });

  final FlareStrings strings;

  /// 取最近祖先提供的文案；没有祖先时返回默认值（不抛异常）。
  static FlareStrings of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FlareStringsScope>()
          ?.strings ??
      const FlareStrings();

  @override
  bool updateShouldNotify(FlareStringsScope oldWidget) =>
      !identical(strings, oldWidget.strings);
}
