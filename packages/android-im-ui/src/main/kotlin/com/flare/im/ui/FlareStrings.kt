package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf

/**
 * 组件内联文案（无障碍标签、状态提示、空态等）。
 *
 * 这些串原先直接写死在组件调用里，宿主无法覆盖——对一个跨端组件库而言等于把界面语言
 * 焊死。改为环境值后默认仍是中文，需要其他语言的宿主在根部覆盖即可：
 *
 * ```kotlin
 * CompositionLocalProvider(LocalFlareStrings provides FlareStrings { send = "Send" }) {
 *     App()
 * }
 * ```
 *
 * 取值方式与 [flareColors] 一致（composable 访问器），故组件里无需逐层传参。
 * 已有 `FlareXxxLabels` 参数的组件不受影响，两者可共存。
 */
@Suppress("UNCHECKED_CAST")
class FlareStrings private constructor(private val overrides: Map<String, Any>) {
    constructor() : this(emptyMap())

    constructor(configure: FlareStringsBuilder.() -> Unit) : this(
        FlareStringsBuilder().apply(configure).values.toMap(),
    )

    /**
     * 从已有词表派生：[configure] 没设置的键取 [base]，设置了的取新值，[base] 本身不变。
     * [configure] 里读到的也是 [base] 的值。
     *
     * ```kotlin
     * FlareStrings(flareStringsEnglish()) { send = "Send it" }
     * ```
     */
    constructor(base: FlareStrings, configure: FlareStringsBuilder.() -> Unit) : this(
        FlareStringsBuilder().apply {
            values.putAll(base.overrides)
            configure()
        }.values.toMap(),
    )

    // 通话
    val microphone: String
        get() = (overrides["microphone"] as? (String)) ?: "麦克风"
    val camera: String
        get() = (overrides["camera"] as? (String)) ?: "摄像头"
    val flipCamera: String
        get() = (overrides["flipCamera"] as? (String)) ?: "翻转"
    val speaker: String
        get() = (overrides["speaker"] as? (String)) ?: "扬声器"
    val hangUp: String
        get() = (overrides["hangUp"] as? (String)) ?: "挂断"
    // 通话窗口的图标按钮；en: "Minimize call" / "Return to call"
    val callMinimize: String
        get() = (overrides["callMinimize"] as? (String)) ?: "最小化"
    val callExpand: String
        get() = (overrides["callExpand"] as? (String)) ?: "展开"
    val callCollapse: String
        get() = (overrides["callCollapse"] as? (String)) ?: "收起"
    // The peer's mic-off badge on CallView, read by TalkBack.
    val callPeerMuted: String
        get() = (overrides["callPeerMuted"] as? (String)) ?: "对方已静音"
    // The call controls' key that asks the host to turn an audio call into a video call.
    val callSwitchToVideo: String
        get() = (overrides["callSwitchToVideo"] as? (String)) ?: "切换到视频"
    val callReturn: String
        get() = (overrides["callReturn"] as? (String)) ?: "返回通话"
    val callWaitingAnswer: String
        get() = (overrides["callWaitingAnswer"] as? (String)) ?: "等待对方接受邀请…"
    val callDockWaiting: String
        get() = (overrides["callDockWaiting"] as? (String)) ?: "等待接听"
    val callEnded: String
        get() = (overrides["callEnded"] as? String) ?: "通话已结束 · {duration}"
    val callAnswerAudio: String
        get() = (overrides["callAnswerAudio"] as? String) ?: "语音接听"
    val callDecline: String
        get() = (overrides["callDecline"] as? String) ?: "拒接"
    val callEncrypted: String
        get() = (overrides["callEncrypted"] as? String) ?: "端到端加密"
    val callYou: String
        get() = (overrides["callYou"] as? String) ?: "我"
    val callRedial: String
        get() = (overrides["callRedial"] as? String) ?: "重拨"
    val callMaxParticipants: String
        get() = (overrides["callMaxParticipants"] as? String) ?: "最多 {count} 人同时通话"
    val callInterrupted: String
        get() = (overrides["callInterrupted"] as? String) ?: "通话中断"
    val callCalling: String
        get() = (overrides["callCalling"] as? (String)) ?: "正在呼叫…"
    val callSwapVideo: String
        get() = (overrides["callSwapVideo"] as? (String)) ?: "互换画面"
    val callRinging: String
        get() = (overrides["callRinging"] as? (String)) ?: "对方响铃中…"
    val callConnected: String
        get() = (overrides["callConnected"] as? (String)) ?: "已接通"
    val callReconnecting: String
        get() = (overrides["callReconnecting"] as? (String)) ?: "网络不稳定，正在重连…"
    val callReconnectingShort: String
        get() = (overrides["callReconnectingShort"] as? (String)) ?: "正在重连"
    val callFailed: String
        get() = (overrides["callFailed"] as? (String)) ?: "通话连接失败"

    // 输入区
    val send: String
        get() = (overrides["send"] as? (String)) ?: "发送"
    val cancelReply: String
        get() = (overrides["cancelReply"] as? (String)) ?: "取消回复"

    // 空态
    val noContacts: String
        get() = (overrides["noContacts"] as? (String)) ?: "暂无联系人"
    val noResults: String
        get() = (overrides["noResults"] as? (String)) ?: "未找到结果"

    // 通用动作
    val close: String
        get() = (overrides["close"] as? (String)) ?: "关闭"
    val delete: String
        get() = (overrides["delete"] as? (String)) ?: "删除"
    /** 举报这一条（他人的动态/消息/资料）。与 [delete] 同层：都是「对这一条动作」，二者互斥。 */
    val report: String
        get() = (overrides["report"] as? (String)) ?: "举报"
    val manage: String
        get() = (overrides["manage"] as? (String)) ?: "管理"
    val selectAll: String
        get() = (overrides["selectAll"] as? (String)) ?: "全选"

    // 底部面板（BottomSheet 无标题时的面板名；en: "Bottom sheet"）
    val bottomSheetLabel: String
        get() = (overrides["bottomSheetLabel"] as? (String)) ?: "底部面板"

    // 侧边抽屉 / 模态框无标题也无 label 时的面板名（en: "Side panel" / "Dialog"）
    val drawerLabel: String
        get() = (overrides["drawerLabel"] as? (String)) ?: "侧边面板"
    val modalLabel: String
        get() = (overrides["modalLabel"] as? (String)) ?: "对话框"

    // 消息操作
    val addReaction: String
        get() = (overrides["addReaction"] as? (String)) ?: "添加表情回复"
    val readReceipt: String
        get() = (overrides["readReceipt"] as? (String)) ?: "已读回执"
    val readTab: (Int) -> String
        get() = (overrides["readTab"] as? ((Int) -> String)) ?: { "已读 ($it)" }
    val unreadTab: (Int) -> String
        get() = (overrides["unreadTab"] as? ((Int) -> String)) ?: { "未读 ($it)" }
    val noReadersYet: String
        get() = (overrides["noReadersYet"] as? (String)) ?: "还没有人读过"
    val everyoneHasRead: String
        get() = (overrides["everyoneHasRead"] as? (String)) ?: "所有人都已读"
    val selectedSuffix: String
        get() = (overrides["selectedSuffix"] as? (String)) ?: "已选"
    val forwardEach: String
        get() = (overrides["forwardEach"] as? (String)) ?: "逐条转发"
    val forwardMerged: String
        get() = (overrides["forwardMerged"] as? (String)) ?: "合并转发"
    val messageBatchPin: String
        get() = (overrides["messageBatchPin"] as? (String)) ?: "置顶"
    val messageBatchPinSelf: String
        get() = (overrides["messageBatchPinSelf"] as? (String)) ?: "仅自己置顶"
    val messageBatchClear: String
        get() = (overrides["messageBatchClear"] as? (String)) ?: "清除选择"
    // 多选工具条里转发键略过的条数（{count}）；en: "{count} messages can't be forwarded"
    val messageBatchUnforwardable: String
        get() = (overrides["messageBatchUnforwardable"] as? (String)) ?: "{count} 条不支持转发"
    val messageBatchUnforwardableOne: String
        get() = (overrides["messageBatchUnforwardableOne"] as? (String)) ?: "{count} 条不支持转发"
    // 多选工具条的退出按钮；en: "Exit multi-select"
    val exitMultiSelect: String
        get() = (overrides["exitMultiSelect"] as? (String)) ?: "退出多选"

    // 提及
    val searchMembers: String
        get() = (overrides["searchMembers"] as? (String)) ?: "搜索成员"
    // 提及全体：选中后写进正文的就是这个词，核心只把 all / everyone / 全员 / 所有人 解析为 @全体；en: "everyone"
    val everyone: String
        get() = (overrides["everyone"] as? (String)) ?: "所有人"
    val notifyEveryone: String
        get() = (overrides["notifyEveryone"] as? (String)) ?: "通知所有成员"
    val noMatchingMembers: String
        get() = (overrides["noMatchingMembers"] as? (String)) ?: "没有匹配的成员"

    // 快捷短语
    val quickPhrases: String
        get() = (overrides["quickPhrases"] as? (String)) ?: "快捷短语"
    val viewAll: (Int) -> String
        get() = (overrides["viewAll"] as? ((Int) -> String)) ?: { "查看全部 $it" }

    // 正在输入 / 新消息
    val typing: String
        get() = (overrides["typing"] as? (String)) ?: "正在输入…"
    val typingOne: (String) -> String
        get() = (overrides["typingOne"] as? ((String) -> String)) ?: { "$it 正在输入…" }
    val typingMany: (Int) -> String
        get() = (overrides["typingMany"] as? ((Int) -> String)) ?: { "$it 人正在输入…" }
    val newMessages: (Int) -> String
        get() = (overrides["newMessages"] as? ((Int) -> String)) ?: { if (it > 0) "$it 条新消息" else "新消息" }

    // 名片 / 群通话
    val sendMessage: String
        get() = (overrides["sendMessage"] as? (String)) ?: "发消息"
    val groupCall: String
        get() = (overrides["groupCall"] as? (String)) ?: "群通话"
    val joinedCount: (Int, String) -> String
        get() = (overrides["joinedCount"] as? ((Int, String) -> String)) ?: { n, status -> "$n 人已加入 · $status" }
    val selfSuffix: (String) -> String
        get() = (overrides["selfSuffix"] as? ((String) -> String)) ?: { "$it（我）" }

    // 转发选择
    val forwardTo: String
        get() = (overrides["forwardTo"] as? (String)) ?: "转发给"
    val searchConversations: String
        get() = (overrides["searchConversations"] as? (String)) ?: "搜索会话"
    val noMatchingConversations: String
        get() = (overrides["noMatchingConversations"] as? (String)) ?: "没有匹配的会话"
    val selectedCount: (Int) -> String
        get() = (overrides["selectedCount"] as? ((Int) -> String)) ?: { "已选 $it" }

    // 群公告
    val groupAnnouncement: String
        get() = (overrides["groupAnnouncement"] as? (String)) ?: "群公告"
    val collapse: String
        get() = (overrides["collapse"] as? (String)) ?: "收起"
    val expand: String
        get() = (overrides["expand"] as? (String)) ?: "展开"

    // 红包
    val packetFinished: String
        get() = (overrides["packetFinished"] as? (String)) ?: "已被领完"
    val packetTapToClaim: String
        get() = (overrides["packetTapToClaim"] as? (String)) ?: "领取红包"
    val packetBrand: String
        get() = (overrides["packetBrand"] as? (String)) ?: "Flare 红包"
    val packetBusy: String
        get() = (overrides["packetBusy"] as? String) ?: "处理中…"
    val packetUnavailable: String
        get() = (overrides["packetUnavailable"] as? String) ?: "暂不可用"
    val packetStateClaimed: String
        get() = (overrides["packetStateClaimed"] as? String) ?: "已领取"
    val packetStateExpired: String
        get() = (overrides["packetStateExpired"] as? String) ?: "已过期"
    val packetKindLucky: String
        get() = (overrides["packetKindLucky"] as? String) ?: "拼手气红包"
    val packetKindNormal: String
        get() = (overrides["packetKindNormal"] as? String) ?: "普通红包"
    val packetKindExclusive: String
        get() = (overrides["packetKindExclusive"] as? String) ?: "专属红包"
    val packetKindPicker: String
        get() = (overrides["packetKindPicker"] as? String) ?: "红包类型"
    val packetClaims: String
        get() = (overrides["packetClaims"] as? String) ?: "领取记录"
    val packetFromSender: (String) -> String
        get() = (overrides["packetFromSender"] as? ((String) -> String)) ?: { "${it}的红包" }
    val packetOpenAction: String
        get() = (overrides["packetOpenAction"] as? String) ?: "開"
    val packetMissed: String
        get() = (overrides["packetMissed"] as? String) ?: "手慢了，红包派完了"
    val packetExpiredNotice: String
        get() = (overrides["packetExpiredNotice"] as? String) ?: "红包已过期"
    val packetNotEligible: String
        get() = (overrides["packetNotEligible"] as? String) ?: "你不能领取这个红包"
    val packetOpenFailed: String
        get() = (overrides["packetOpenFailed"] as? String) ?: "没有领到，请重试"
    val packetViewDetails: String
        get() = (overrides["packetViewDetails"] as? String) ?: "查看领取详情"
    val packetViewResult: String
        get() = (overrides["packetViewResult"] as? String) ?: "查看结果"
    val packetRefundNotice: String
        get() = (overrides["packetRefundNotice"] as? String) ?: "未领取的红包将于 24 小时后退回"
    val packetGroupMembers: String
        get() = (overrides["packetGroupMembers"] as? String) ?: "本群共 {count} 人"
    val packetCountLimit: String
        get() = (overrides["packetCountLimit"] as? String) ?: "最多可发 {n} 个红包"
    val packetClaimPendingReview: String
        get() = (overrides["packetClaimPendingReview"] as? String) ?: "红包已存入钱包；原操作仍待确认，可在下方查看。"
    val packetCountUnit: String
        get() = (overrides["packetCountUnit"] as? String) ?: "个"
    val packetChooseRecipient: String
        get() = (overrides["packetChooseRecipient"] as? String) ?: "请选择发给谁"
    val packetSend: String
        get() = (overrides["packetSend"] as? String) ?: "发红包"
    val packetBestLuck: String
        get() = (overrides["packetBestLuck"] as? String) ?: "手气最佳"
    val packetNoClaims: String
        get() = (overrides["packetNoClaims"] as? String) ?: "暂无人领取"
    val packetDetailTitle: String
        get() = (overrides["packetDetailTitle"] as? String) ?: "红包详情"
    val packetFieldTotal: String
        get() = (overrides["packetFieldTotal"] as? String) ?: "总金额"
    val packetFieldEach: String
        get() = (overrides["packetFieldEach"] as? String) ?: "单个金额"
    val packetFieldAmount: String
        get() = (overrides["packetFieldAmount"] as? String) ?: "金额"
    val packetFieldCount: String
        get() = (overrides["packetFieldCount"] as? String) ?: "红包个数"
    val packetCountPlaceholder: String
        get() = (overrides["packetCountPlaceholder"] as? String) ?: "填写个数"
    val packetFieldRecipient: String
        get() = (overrides["packetFieldRecipient"] as? String) ?: "发给谁"
    val packetGreetingLabel: String
        get() = (overrides["packetGreetingLabel"] as? String) ?: "祝福语"
    val packetDefaultGreeting: String
        get() = (overrides["packetDefaultGreeting"] as? String) ?: "恭喜发财，大吉大利"
    val packetSubmit: String
        get() = (overrides["packetSubmit"] as? String) ?: "塞钱进红包"
    val packetPayTitle: String
        get() = (overrides["packetPayTitle"] as? String) ?: "确认付款"
    val packetPayMethod: String
        get() = (overrides["packetPayMethod"] as? String) ?: "支付方式"
    val packetPayConfirm: String
        get() = (overrides["packetPayConfirm"] as? String) ?: "确认支付"
    val packetInsufficient: String
        get() = (overrides["packetInsufficient"] as? String) ?: "余额不足"

    // 命令 / 翻译 / 名片码
    val commands: String
        get() = (overrides["commands"] as? (String)) ?: "命令"
    val noMatchingCommands: String
        get() = (overrides["noMatchingCommands"] as? (String)) ?: "没有匹配的命令"
    val translating: String
        get() = (overrides["translating"] as? (String)) ?: "翻译中…"
    val translatedBy: (String) -> String
        get() = (overrides["translatedBy"] as? ((String) -> String)) ?: { "由 $it 翻译" }
    val translated: String
        get() = (overrides["translated"] as? (String)) ?: "已翻译"
    val hideOriginal: String
        get() = (overrides["hideOriginal"] as? (String)) ?: "隐藏原文"
    val showOriginal: String
        get() = (overrides["showOriginal"] as? (String)) ?: "显示原文"
    val scanToAddMe: String
        get() = (overrides["scanToAddMe"] as? (String)) ?: "扫一扫加我"
    /** [QRCard] frame without a code (en: "QR code unavailable"). */
    val qrCardUnavailable: String
        get() = (overrides["qrCardUnavailable"] as? (String)) ?: "二维码暂不可用"

    // 录音 / 投票
    val cancel: String
        get() = (overrides["cancel"] as? (String)) ?: "取消"
    val releaseToCancel: String
        get() = (overrides["releaseToCancel"] as? (String)) ?: "松开取消"
    // 录音条的两个图标按钮；en: "Cancel recording" / "Send voice message"
    val voiceRecordingCancel: String
        get() = (overrides["voiceRecordingCancel"] as? (String)) ?: "取消录音"
    val voiceRecordingSend: String
        get() = (overrides["voiceRecordingSend"] as? (String)) ?: "发送语音"
    /** 会话行的草稿 / 被提及前缀（与 iOS conversationRowDraft / conversationRowMention 同名）。 */
    val conversationRowDraft: String
        get() = (overrides["conversationRowDraft"] as? (String)) ?: "[草稿] "
    val conversationRowMention: String
        get() = (overrides["conversationRowMention"] as? (String)) ?: "[@我] "
    val createPoll: String
        get() = (overrides["createPoll"] as? (String)) ?: "发起投票"
    val pollQuestionHint: String
        get() = (overrides["pollQuestionHint"] as? (String)) ?: "请输入问题"
    val pollOptionHint: (Int) -> String
        get() = (overrides["pollOptionHint"] as? ((Int) -> String)) ?: { "选项 $it" }
    val removeOption: String
        get() = (overrides["removeOption"] as? (String)) ?: "删除选项"
    val addOption: String
        get() = (overrides["addOption"] as? (String)) ?: "添加选项"
    val allowMultiple: String
        get() = (overrides["allowMultiple"] as? (String)) ?: "允许多选"
    val submitPoll: String
        get() = (overrides["submitPoll"] as? (String)) ?: "创建投票"
    val chatBackground: String
        get() = (overrides["chatBackground"] as? (String)) ?: "聊天背景"

    // 步进 / 日历
    val decrease: String
        get() = (overrides["decrease"] as? (String)) ?: "减少"
    val increase: String
        get() = (overrides["increase"] as? (String)) ?: "增加"
    val previousMonth: String
        get() = (overrides["previousMonth"] as? (String)) ?: "上个月"
    val nextMonth: String
        get() = (overrides["nextMonth"] as? (String)) ?: "下个月"
    val yearMonth: (Int, Int) -> String
        get() = (overrides["yearMonth"] as? ((Int, Int) -> String)) ?: { y, m -> "${y}年${m}月" }

    // 朋友圈
    val unlike: String
        get() = (overrides["unlike"] as? (String)) ?: "取消赞"
    val like: String
        get() = (overrides["like"] as? (String)) ?: "赞"
    val comment: String
        get() = (overrides["comment"] as? (String)) ?: "评论"
    val changeCover: String
        get() = (overrides["changeCover"] as? (String)) ?: "换封面"
    val post: String
        get() = (overrides["post"] as? (String)) ?: "发表"
    val momentTextHint: String
        get() = (overrides["momentTextHint"] as? (String)) ?: "这一刻的想法…"
    val addImage: String
        get() = (overrides["addImage"] as? (String)) ?: "添加图片"
    // 动态编辑器缩略图上的移除按钮；en: "Remove image"
    val removeImage: String
        get() = (overrides["removeImage"] as? (String)) ?: "移除图片"
    // 动态详情里评论区的小标题，后跟条数
    val momentCommentsTitle: String
        get() = (overrides["momentCommentsTitle"] as? (String)) ?: "评论"
    // 动态详情里没有评论时
    val momentNoComments: String
        get() = (overrides["momentNoComments"] as? (String)) ?: "还没有评论"
    // 从互动消息打开时被定位的那条评论（读屏状态）
    val momentLocatedComment: String
        get() = (overrides["momentLocatedComment"] as? (String)) ?: "已定位评论"
    // 互动消息打开的单条动态
    val momentDetailTitle: String
        get() = (overrides["momentDetailTitle"] as? (String)) ?: "动态详情"
    // 互动列表未读行的读屏后缀
    val activityUnreadSuffix: String
        get() = (overrides["activityUnreadSuffix"] as? (String)) ?: "，未读"
    val pickLocation: String
        get() = (overrides["pickLocation"] as? (String)) ?: "所在位置"
    val pickVisibility: String
        get() = (overrides["pickVisibility"] as? (String)) ?: "谁可以看"
    val more: String
        get() = (overrides["more"] as? (String)) ?: "更多"

    // 操作菜单（ActionMenu 未传 label 时的无障碍名称；en: "Actions"）
    val actionMenuLabel: String
        get() = (overrides["actionMenuLabel"] as? (String)) ?: "操作菜单"

    // 语音转文字 / 表情贴纸
    val hideTranscript: String
        get() = (overrides["hideTranscript"] as? (String)) ?: "隐藏文字"
    val showTranscript: String
        get() = (overrides["showTranscript"] as? (String)) ?: "转文字"
    val recent: String
        get() = (overrides["recent"] as? (String)) ?: "最近"
    val searchEmoji: String
        get() = (overrides["searchEmoji"] as? (String)) ?: "搜索表情"
    val noMatchingEmoji: String
        get() = (overrides["noMatchingEmoji"] as? (String)) ?: "没有匹配的表情"
    val emptyStickerPack: String
        get() = (overrides["emptyStickerPack"] as? (String)) ?: "该表情包暂无贴纸"
    val sticker: String
        get() = (overrides["sticker"] as? (String)) ?: "贴纸"

    // 加号面板
    val actionImage: String
        get() = (overrides["actionImage"] as? (String)) ?: "图片"
    val actionVideo: String
        get() = (overrides["actionVideo"] as? (String)) ?: "视频"
    val actionCamera: String
        get() = (overrides["actionCamera"] as? (String)) ?: "拍摄"
    val actionFile: String
        get() = (overrides["actionFile"] as? (String)) ?: "文件"
    val actionLocation: String
        get() = (overrides["actionLocation"] as? (String)) ?: "位置"
    val actionCard: String
        get() = (overrides["actionCard"] as? (String)) ?: "名片"
    val actionVote: String
        get() = (overrides["actionVote"] as? (String)) ?: "投票"
    val actionTask: String
        get() = (overrides["actionTask"] as? (String)) ?: "任务"
    val actionSchedule: String
        get() = (overrides["actionSchedule"] as? (String)) ?: "日程"

    // 位置选点与位置消息
    val locationTitle: String
        get() = (overrides["locationTitle"] as? (String)) ?: "位置"
    val locationSend: String
        get() = (overrides["locationSend"] as? (String)) ?: "发送"
    val locationLocateMe: String
        get() = (overrides["locationLocateMe"] as? (String)) ?: "定位到当前位置"
    val locationLocating: String
        get() = (overrides["locationLocating"] as? (String)) ?: "正在定位…"
    val locationDenied: String
        get() = (overrides["locationDenied"] as? (String)) ?: "无法获取定位，可以搜索地点"
    val locationSearchPlaceholder: String
        get() = (overrides["locationSearchPlaceholder"] as? (String)) ?: "搜索地点"
    val locationNoResults: String
        get() = (overrides["locationNoResults"] as? (String)) ?: "附近没有找到地点"
    val locationMapUnavailable: String
        get() = (overrides["locationMapUnavailable"] as? (String)) ?: "地图暂不可用"
    val locationOpenInMaps: String
        get() = (overrides["locationOpenInMaps"] as? (String)) ?: "在地图中打开"
    val locationCurrent: String
        get() = (overrides["locationCurrent"] as? (String)) ?: "当前位置"
    /** The first line of a location card with no title, no address and no coordinate (spec/location-vectors.json cardLines). */
    val locationCardPlace: String
        get() = (overrides["locationCardPlace"] as? (String)) ?: "位置"

    // 选择联系人
    val contactPickerTitle: String
        get() = (overrides["contactPickerTitle"] as? (String)) ?: "选择联系人"
    val contactPickerFriends: String
        get() = (overrides["contactPickerFriends"] as? (String)) ?: "好友"
    val contactPickerGroupMembers: String
        get() = (overrides["contactPickerGroupMembers"] as? (String)) ?: "群成员"
    val contactPickerSearch: String
        get() = (overrides["contactPickerSearch"] as? (String)) ?: "搜索"
    val contactPickerEmpty: String
        get() = (overrides["contactPickerEmpty"] as? (String)) ?: "没有联系人"
    val contactPickerSelfSuffix: String
        get() = (overrides["contactPickerSelfSuffix"] as? (String)) ?: "（我）"

    // 来电
    val incomingVideoCall: String
        get() = (overrides["incomingVideoCall"] as? (String)) ?: "邀请你视频通话"
    val incomingVoiceCall: String
        get() = (overrides["incomingVoiceCall"] as? (String)) ?: "邀请你语音通话"
    val reject: String
        get() = (overrides["reject"] as? (String)) ?: "拒绝"
    val accept: String
        get() = (overrides["accept"] as? (String)) ?: "接听"

    // 通用
    val back: String
        get() = (overrides["back"] as? (String)) ?: "返回"
    val confirm: String
        get() = (overrides["confirm"] as? (String)) ?: "确定"
    val confirmCount: (Int) -> String
        get() = (overrides["confirmCount"] as? ((Int) -> String)) ?: { "确定 ($it)" }
    val memberCount: (Int) -> String
        get() = (overrides["memberCount"] as? ((Int) -> String)) ?: { "$it 名成员" }
    val clear: String
        get() = (overrides["clear"] as? (String)) ?: "清除"
    val retry: String
        get() = (overrides["retry"] as? (String)) ?: "重试"
    val save: String
        get() = (overrides["save"] as? (String)) ?: "保存"
    val loadMore: String
        get() = (overrides["loadMore"] as? (String)) ?: "加载更多"
    val unread: String
        get() = (overrides["unread"] as? (String)) ?: "未读"
    val messagePending: String
        get() = (overrides["messagePending"] as? String) ?: "等待发送"
    val messageSending: String
        get() = (overrides["messageSending"] as? String) ?: "发送中"
    val messageSent: String
        get() = (overrides["messageSent"] as? String) ?: "已发送"
    val messageRead: String
        get() = (overrides["messageRead"] as? String) ?: "已读"
    val messageFailed: String
        get() = (overrides["messageFailed"] as? String) ?: "发送失败"
    val messageEdited: String
        get() = (overrides["messageEdited"] as? String) ?: "已编辑"
    val messageReadOnce: String
        get() = (overrides["messageReadOnce"] as? String) ?: "仅可查看一次"
    val messageBurnAfterRead: String
        get() = (overrides["messageBurnAfterRead"] as? String) ?: "阅后即焚"
    val messageExpired: String
        get() = (overrides["messageExpired"] as? String) ?: "已过期"
    val select: String
        get() = (overrides["select"] as? (String)) ?: "选择"
    val wordCharCount: (Int, Int) -> String
        get() = (overrides["wordCharCount"] as? ((Int, Int) -> String)) ?: { w, c -> "$w 个词 · $c 字符" }
    val changeAvatar: String
        get() = (overrides["changeAvatar"] as? (String)) ?: "更换头像"
    val qrCode: String
        get() = (overrides["qrCode"] as? (String)) ?: "二维码"
    val play: String
        get() = (overrides["play"] as? (String)) ?: "播放"
    // 媒体控件；en: "Pause" / "Download" / "Close preview"
    val pause: String
        get() = (overrides["pause"] as? (String)) ?: "暂停"
    val download: String
        get() = (overrides["download"] as? (String)) ?: "下载"
    /** A saved file's key: shows it in its folder, or where it was saved (en: "Show in folder"). */
    val showInFolder: String
        get() = (overrides["showInFolder"] as? (String)) ?: "在文件夹中显示"
    val downloading: String
        get() = (overrides["downloading"] as? (String)) ?: "下载中"
    val downloaded: String
        get() = (overrides["downloaded"] as? (String)) ?: "已下载"
    val imagePreviewClose: String
        get() = (overrides["imagePreviewClose"] as? (String)) ?: "关闭预览"
    /** A gallery preview's paging keys and where it is (en: "Previous image", "Next image", "{index} of {count}"). */
    val imagePreviewPrevious: String
        get() = (overrides["imagePreviewPrevious"] as? (String)) ?: "上一张"
    val imagePreviewNext: String
        get() = (overrides["imagePreviewNext"] as? (String)) ?: "下一张"
    val imagePreviewPosition: (Int, Int) -> String
        get() = (overrides["imagePreviewPosition"] as? ((Int, Int) -> String)) ?: { index, count -> "第 $index 张，共 $count 张" }
    // 媒体默认呈现（预览、播放器、气泡内语音）；en: "View image" / "Voice message" / "{n} seconds" /
    // "Playback failed" / "This video can't be played" / "Image failed to load"
    val imagePreviewOpen: String
        get() = (overrides["imagePreviewOpen"] as? (String)) ?: "查看图片"
    val voiceMessage: String
        get() = (overrides["voiceMessage"] as? (String)) ?: "语音"
    val voiceDuration: (Int) -> String
        get() = (overrides["voiceDuration"] as? ((Int) -> String)) ?: { "$it 秒" }
    val voicePlaybackFailed: String
        get() = (overrides["voicePlaybackFailed"] as? (String)) ?: "播放失败"
    val videoLoadFailed: String
        get() = (overrides["videoLoadFailed"] as? (String)) ?: "视频无法播放"
    val mediaUnavailableImage: String
        get() = (overrides["mediaUnavailableImage"] as? (String)) ?: "图片暂时无法加载"
    val mediaUnavailableVideo: String
        get() = (overrides["mediaUnavailableVideo"] as? (String)) ?: "视频暂时无法加载"
    val mediaUnavailableAudio: String
        get() = (overrides["mediaUnavailableAudio"] as? (String)) ?: "语音暂时无法加载"
    val imageLoadFailed: String
        get() = (overrides["imageLoadFailed"] as? (String)) ?: "图片加载失败"

    // 通用（与 iOS FlareStrings 同名）
    val search: String
        get() = (overrides["search"] as? (String)) ?: "搜索"
    val reload: String
        get() = (overrides["reload"] as? (String)) ?: "重新加载"
    val today: String
        get() = (overrides["today"] as? (String)) ?: "今天"
    // FlareTimeFormat.conversationTime 的前一天；en: "Yesterday"
    val yesterday: String
        get() = (overrides["yesterday"] as? (String)) ?: "昨天"
    val timeRange: String
        get() = (overrides["timeRange"] as? (String)) ?: "时间范围"
    val searchIdleHint: String
        get() = (overrides["searchIdleHint"] as? (String)) ?: "输入关键词或选择类型"
    val selectDevice: String
        get() = (overrides["selectDevice"] as? (String)) ?: "选择设备"
    val confirmAction: String
        get() = (overrides["confirmAction"] as? (String)) ?: "确认"
    val noContent: String
        get() = (overrides["noContent"] as? (String)) ?: "暂无内容"
    val noConversations: String
        get() = (overrides["noConversations"] as? (String)) ?: "暂无会话"
    val noGroups: String
        get() = (overrides["noGroups"] as? (String)) ?: "暂无群组"
    val groupMembers: String
        get() = (overrides["groupMembers"] as? (String)) ?: "群成员"
    val groupOwner: String
        get() = (overrides["groupOwner"] as? (String)) ?: "群主"
    val groupAdmin: String
        get() = (overrides["groupAdmin"] as? (String)) ?: "管理员"
    val addMember: String
        get() = (overrides["addMember"] as? (String)) ?: "加成员"
    val loginDevices: String
        get() = (overrides["loginDevices"] as? (String)) ?: "登录设备"
    val currentDevice: String
        get() = (overrides["currentDevice"] as? (String)) ?: "当前设备"
    val filesAndMedia: String
        get() = (overrides["filesAndMedia"] as? (String)) ?: "文件与媒体"
    val notificationSettings: String
        get() = (overrides["notificationSettings"] as? (String)) ?: "通知设置"
    // 通知送达设置（NotificationDeliverySettings）
    val notificationDeliveryTitle: String
        get() = (overrides["notificationDeliveryTitle"] as? (String)) ?: "通知"
    val notificationDeliveryNewMessages: String
        get() = (overrides["notificationDeliveryNewMessages"] as? (String)) ?: "新消息通知"
    val notificationStatusOn: String
        get() = (overrides["notificationStatusOn"] as? (String)) ?: "已开启"
    val notificationStatusOff: String
        get() = (overrides["notificationStatusOff"] as? (String)) ?: "已关闭"
    val notificationStatusNotTurnedOn: String
        get() = (overrides["notificationStatusNotTurnedOn"] as? (String)) ?: "未开启"
    val backgroundDeliveryLabel: String
        get() = (overrides["backgroundDeliveryLabel"] as? (String)) ?: "后台接收消息"
    val backgroundDeliveryUnrestricted: String
        get() = (overrides["backgroundDeliveryUnrestricted"] as? (String)) ?: "不受限制"
    val backgroundDeliveryOptimized: String
        get() = (overrides["backgroundDeliveryOptimized"] as? (String)) ?: "已优化"
    val backgroundDeliveryRestricted: String
        get() = (overrides["backgroundDeliveryRestricted"] as? (String)) ?: "受限制"
    val backgroundDeliveryExplanation: String
        get() = (overrides["backgroundDeliveryExplanation"] as? (String)) ?: "新消息到达时，应用需要在后台短暂运行，才能同步消息并提醒你。系统限制后台运行时，提醒可能延迟或收不到。"
    val backgroundDeliveryAutoStartHint: String
        get() = (overrides["backgroundDeliveryAutoStartHint"] as? (String)) ?: "这台手机还会管理哪些应用能在后台启动，请允许本应用自启动。"
    val backgroundDeliveryBattery: String
        get() = (overrides["backgroundDeliveryBattery"] as? (String)) ?: "电池使用"
    val backgroundDeliveryAutoStart: String
        get() = (overrides["backgroundDeliveryAutoStart"] as? (String)) ?: "自启动管理"
    // 常驻连接（NotificationDeliverySettings 的 Android 行）
    val residentConnectionLabel: String
        get() = (overrides["residentConnectionLabel"] as? (String)) ?: "后台保持连接"
    val residentConnectionDescription: String
        get() = (overrides["residentConnectionDescription"] as? (String)) ?: "没有推送服务时，用一条常驻通知让应用在后台保持连接，新消息及时送达。会多耗一些电。"
    val residentConnectionBattery: String
        get() = (overrides["residentConnectionBattery"] as? (String)) ?: "关闭电池优化"
    val residentConnectionBatteryDescription: String
        get() = (overrides["residentConnectionBatteryDescription"] as? (String)) ?: "电池优化开着时，系统可能断开后台连接。"
    // 应用内新消息横幅与个人通知偏好（InAppNotificationBanner / NotificationAlertSettings）
    val inAppNotificationLabel: String
        get() = (overrides["inAppNotificationLabel"] as? (String)) ?: "新消息"
    val inAppNotificationOpenHint: String
        get() = (overrides["inAppNotificationOpenHint"] as? (String)) ?: "打开会话"
    val inAppNotificationMention: String
        get() = (overrides["inAppNotificationMention"] as? (String)) ?: "[有人@我]"
    val inAppNotificationUrgent: String
        get() = (overrides["inAppNotificationUrgent"] as? (String)) ?: "[加急]"
    val quietHoursTitle: String
        get() = (overrides["quietHoursTitle"] as? (String)) ?: "勿扰"
    val quietHoursLabel: String
        get() = (overrides["quietHoursLabel"] as? (String)) ?: "勿扰时段"
    val quietHoursStart: String
        get() = (overrides["quietHoursStart"] as? (String)) ?: "开始时间"
    val quietHoursEnd: String
        get() = (overrides["quietHoursEnd"] as? (String)) ?: "结束时间"
    val quietHoursRepeat: String
        get() = (overrides["quietHoursRepeat"] as? (String)) ?: "重复"
    val quietHoursAllowMentions: String
        get() = (overrides["quietHoursAllowMentions"] as? (String)) ?: "@我的消息照常提醒"
    val quietHoursFooter: String
        get() = (overrides["quietHoursFooter"] as? (String)) ?: "勿扰时段内新消息静默送达，不响铃也不振动；加急消息仍会提醒。"
    val weekdayEveryDay: String
        get() = (overrides["weekdayEveryDay"] as? (String)) ?: "每天"
    val weekdayWeekdays: String
        get() = (overrides["weekdayWeekdays"] as? (String)) ?: "工作日"
    val weekdayWeekends: String
        get() = (overrides["weekdayWeekends"] as? (String)) ?: "周末"
    val weekdayMonday: String
        get() = (overrides["weekdayMonday"] as? (String)) ?: "周一"
    val weekdayTuesday: String
        get() = (overrides["weekdayTuesday"] as? (String)) ?: "周二"
    val weekdayWednesday: String
        get() = (overrides["weekdayWednesday"] as? (String)) ?: "周三"
    val weekdayThursday: String
        get() = (overrides["weekdayThursday"] as? (String)) ?: "周四"
    val weekdayFriday: String
        get() = (overrides["weekdayFriday"] as? (String)) ?: "周五"
    val weekdaySaturday: String
        get() = (overrides["weekdaySaturday"] as? (String)) ?: "周六"
    val weekdaySunday: String
        get() = (overrides["weekdaySunday"] as? (String)) ?: "周日"
    val notificationPreviewTitle: String
        get() = (overrides["notificationPreviewTitle"] as? (String)) ?: "通知内容"
    val notificationPreviewLabel: String
        get() = (overrides["notificationPreviewLabel"] as? (String)) ?: "通知预览"
    val notificationPreviewFull: String
        get() = (overrides["notificationPreviewFull"] as? (String)) ?: "发送者和内容"
    val notificationPreviewSenderOnly: String
        get() = (overrides["notificationPreviewSenderOnly"] as? (String)) ?: "仅发送者"
    val notificationPreviewHidden: String
        get() = (overrides["notificationPreviewHidden"] as? (String)) ?: "不显示"
    val notificationPreviewFooter: String
        get() = (overrides["notificationPreviewFooter"] as? (String)) ?: "锁屏和通知横幅里显示的内容。选择「不显示」时只提示有新消息。"
    val multiDeviceTitle: String
        get() = (overrides["multiDeviceTitle"] as? (String)) ?: "多设备"
    val multiDeviceLabel: String
        get() = (overrides["multiDeviceLabel"] as? (String)) ?: "其他设备活跃时"
    val multiDeviceDelay: String
        get() = (overrides["multiDeviceDelay"] as? (String)) ?: "稍后提醒"
    val multiDeviceImmediate: String
        get() = (overrides["multiDeviceImmediate"] as? (String)) ?: "立即提醒"
    val multiDeviceBadgeOnly: String
        get() = (overrides["multiDeviceBadgeOnly"] as? (String)) ?: "只更新角标"
    val multiDeviceFooter: String
        get() = (overrides["multiDeviceFooter"] as? (String)) ?: "你在电脑等其他设备上使用时，手机怎样提醒。稍后提醒会等待片刻，这期间在其他设备上看过就不再提醒。"
    val inAppNotificationCount: (Int) -> String
        get() = (overrides["inAppNotificationCount"] as? ((Int) -> String)) ?: { "[${it}条]" }
    val quietHoursNextDay: (String) -> String
        get() = (overrides["quietHoursNextDay"] as? ((String) -> String)) ?: { "次日 $it" }
    val transferQueue: String
        get() = (overrides["transferQueue"] as? (String)) ?: "传输队列"
    val noTransfers: String
        get() = (overrides["noTransfers"] as? (String)) ?: "暂无传输任务"
    val retryFailedTransfers: String
        get() = (overrides["retryFailedTransfers"] as? (String)) ?: "重试失败任务"

    // 权限提示（PermissionPrompt；与 iOS 同名，按 kind/state 取词）
    val permissionNoun: (FlarePermissionKind) -> String
        get() = (overrides["permissionNoun"] as? ((FlarePermissionKind) -> String)) ?: {
            when (it) {
            FlarePermissionKind.Microphone -> "麦克风"
            FlarePermissionKind.Camera -> "摄像头"
            FlarePermissionKind.Notifications -> "通知"
            FlarePermissionKind.Storage -> "存储空间"
            FlarePermissionKind.Photos -> "相册"
            FlarePermissionKind.Contacts -> "通讯录"
            FlarePermissionKind.Location -> "位置信息"
            FlarePermissionKind.Screen -> "屏幕录制"
            }
            }
    val permissionVerb: (FlarePermissionKind) -> String
        get() = (overrides["permissionVerb"] as? ((FlarePermissionKind) -> String)) ?: {
            when (it) {
            FlarePermissionKind.Microphone -> "使用麦克风"
            FlarePermissionKind.Camera -> "使用摄像头"
            FlarePermissionKind.Notifications -> "发送通知"
            FlarePermissionKind.Storage -> "访问存储空间"
            FlarePermissionKind.Photos -> "访问相册"
            FlarePermissionKind.Contacts -> "访问通讯录"
            FlarePermissionKind.Location -> "获取位置信息"
            FlarePermissionKind.Screen -> "录制屏幕内容"
            }
            }
    val permissionTitle: (String) -> String
        get() = (overrides["permissionTitle"] as? ((String) -> String)) ?: { "需要${it}权限" }
    val permissionFeatureFallback: String
        get() = (overrides["permissionFeatureFallback"] as? (String)) ?: "此功能"
    val permissionUndeterminedBody: (String, String) -> String
        get() = (overrides["permissionUndeterminedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${feature}需要${verb}，请允许后继续。" }
    val permissionDeniedBody: (String, String) -> String
        get() = (overrides["permissionDeniedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${verb}的权限已被拒绝，${feature}无法使用。请前往系统设置开启。" }
    val permissionRestrictedBody: (String, String) -> String
        get() = (overrides["permissionRestrictedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${verb}的权限受设备或组织策略限制，${feature}暂不可用。" }
    val permissionUnavailableBody: (String, String) -> String
        get() = (overrides["permissionUnavailableBody"] as? ((String, String) -> String)) ?: { feature, verb -> "当前设备或运行环境不支持${verb}，${feature}暂不可用。" }
    val permissionAllow: String
        get() = (overrides["permissionAllow"] as? (String)) ?: "允许"
    val permissionOpenSettings: String
        get() = (overrides["permissionOpenSettings"] as? (String)) ?: "前往设置"
    val permissionStateLabel: (FlarePermissionState) -> String
        get() = (overrides["permissionStateLabel"] as? ((FlarePermissionState) -> String)) ?: {
            when (it) {
            FlarePermissionState.Undetermined -> "未授权"
            FlarePermissionState.Denied -> "已拒绝"
            FlarePermissionState.Restricted -> "受限制"
            FlarePermissionState.Unavailable -> "不可用"
            FlarePermissionState.Granted -> "已允许"
            }
            }
    val permissionDismiss: String
        get() = (overrides["permissionDismiss"] as? (String)) ?: "知道了"
    // 权限提示的轻询问（PermissionPrompt(softAsk = true)）
    val permissionNotNow: String
        get() = (overrides["permissionNotNow"] as? (String)) ?: "以后再说"
    val permissionSoftAskNotificationsTitle: String
        get() = (overrides["permissionSoftAskNotificationsTitle"] as? (String)) ?: "及时收到新消息"
    val permissionSoftAskNotificationsBody: String
        get() = (overrides["permissionSoftAskNotificationsBody"] as? (String)) ?: "开启通知后，应用不在前台时也能收到新消息提醒。"
    val permissionSoftAskNotificationsDeniedBody: String
        get() = (overrides["permissionSoftAskNotificationsDeniedBody"] as? (String)) ?: "通知已关闭。前往系统设置，在本应用的通知里打开「允许通知」，就能收到新消息提醒。"
    val permissionSoftAskNotificationsAction: String
        get() = (overrides["permissionSoftAskNotificationsAction"] as? (String)) ?: "开启通知"

    // 输入区（Composer / VoiceHoldButton / ComposerReplyStrip / InlineVoiceComposer）
    val composerPlaceholder: String
        get() = (overrides["composerPlaceholder"] as? (String)) ?: "消息"
    val composerReply: String
        get() = (overrides["composerReply"] as? (String)) ?: "回复"
    val composerEmoji: String
        get() = (overrides["composerEmoji"] as? (String)) ?: "表情"
    val composerMention: String
        get() = (overrides["composerMention"] as? (String)) ?: "提及"
    val composerVoice: String
        get() = (overrides["composerVoice"] as? (String)) ?: "语音"
    val composerImage: String
        get() = (overrides["composerImage"] as? (String)) ?: "图片"
    val composerRichText: String
        get() = (overrides["composerRichText"] as? (String)) ?: "富文本"
    val composerMore: String
        get() = (overrides["composerMore"] as? (String)) ?: "更多"
    val composerExpandInput: String
        get() = (overrides["composerExpandInput"] as? (String)) ?: "展开输入框"
    val composerCollapseInput: String
        get() = (overrides["composerCollapseInput"] as? (String)) ?: "收起输入框"
    val composerFormatBold: String
        get() = (overrides["composerFormatBold"] as? (String)) ?: "加粗"
    val composerFormatItalic: String
        get() = (overrides["composerFormatItalic"] as? (String)) ?: "斜体"
    val composerFormatStrike: String
        get() = (overrides["composerFormatStrike"] as? (String)) ?: "删除线"
    val composerFormatCode: String
        get() = (overrides["composerFormatCode"] as? (String)) ?: "代码"
    val composerFormatLink: String
        get() = (overrides["composerFormatLink"] as? (String)) ?: "链接"
    val composerFormatHeading: String
        get() = (overrides["composerFormatHeading"] as? (String)) ?: "标题"
    val composerFormatQuote: String
        get() = (overrides["composerFormatQuote"] as? (String)) ?: "引用"
    val composerFormatBullet: String
        get() = (overrides["composerFormatBullet"] as? (String)) ?: "无序列表"
    val composerFormatOrdered: String
        get() = (overrides["composerFormatOrdered"] as? (String)) ?: "有序列表"
    val composerFormatUnderline: String
        get() = (overrides["composerFormatUnderline"] as? (String)) ?: "下划线"
    val composerFormatImage: String
        get() = (overrides["composerFormatImage"] as? (String)) ?: "图片"
    val composerFormatInlineCode: String
        get() = (overrides["composerFormatInlineCode"] as? (String)) ?: "行内代码"
    val composerFormatCodeBlock: String
        get() = (overrides["composerFormatCodeBlock"] as? (String)) ?: "代码块"
    val composerFormatDivider: String
        get() = (overrides["composerFormatDivider"] as? (String)) ?: "分割线"
    val composerFormatParagraph: String
        get() = (overrides["composerFormatParagraph"] as? (String)) ?: "正文"
    val composerFormatHeadingNumbered: String
        get() = (overrides["composerFormatHeadingNumbered"] as? (String)) ?: "标题 {level}"
    val composerFormatTextStyle: String
        get() = (overrides["composerFormatTextStyle"] as? (String)) ?: "文本样式"
    val composerFormatToolbar: String
        get() = (overrides["composerFormatToolbar"] as? (String)) ?: "文本格式"
    val composerSampleBold: String
        get() = (overrides["composerSampleBold"] as? (String)) ?: "粗体"
    val composerSampleStrike: String
        get() = (overrides["composerSampleStrike"] as? (String)) ?: "删除线"
    val composerSampleItalic: String
        get() = (overrides["composerSampleItalic"] as? (String)) ?: "斜体"
    val composerSampleUnderline: String
        get() = (overrides["composerSampleUnderline"] as? (String)) ?: "下划线"
    val composerSampleLink: String
        get() = (overrides["composerSampleLink"] as? (String)) ?: "链接"
    val composerSampleImage: String
        get() = (overrides["composerSampleImage"] as? (String)) ?: "图片描述"
    val composerSampleCode: String
        get() = (overrides["composerSampleCode"] as? (String)) ?: "代码"
    val voiceHoldButtonLabel: String
        get() = (overrides["voiceHoldButtonLabel"] as? (String)) ?: "按住 说话"
    val voiceHoldButtonRecording: String
        get() = (overrides["voiceHoldButtonRecording"] as? (String)) ?: "松开发送 · 上滑取消"
    val voiceHoldButtonCancel: String
        get() = (overrides["voiceHoldButtonCancel"] as? (String)) ?: "松开取消"
    val composerReplyStripLabel: String
        get() = (overrides["composerReplyStripLabel"] as? (String)) ?: "回复"
    val inlineVoiceComposerAllowMicrophone: String
        get() = (overrides["inlineVoiceComposerAllowMicrophone"] as? (String)) ?: "请允许麦克风权限"
    val inlineVoiceComposerKeyboard: String
        get() = (overrides["inlineVoiceComposerKeyboard"] as? (String)) ?: "返回键盘并删除录音"
    val inlineVoiceComposerPause: String
        get() = (overrides["inlineVoiceComposerPause"] as? (String)) ?: "暂停录音"
    val inlineVoiceComposerStart: String
        get() = (overrides["inlineVoiceComposerStart"] as? (String)) ?: "开始录音"
    val inlineVoiceComposerPreview: String
        get() = (overrides["inlineVoiceComposerPreview"] as? (String)) ?: "试听 / 暂停"
    val inlineVoiceComposerResume: String
        get() = (overrides["inlineVoiceComposerResume"] as? (String)) ?: "继续录音"
    val inlineVoiceComposerDiscard: String
        get() = (overrides["inlineVoiceComposerDiscard"] as? (String)) ?: "删除录音"
    val inlineVoiceComposerSendFailed: String
        get() = (overrides["inlineVoiceComposerSendFailed"] as? (String)) ?: "发送失败，可重试"
    val emojiStickerPickerEmoji: String
        get() = (overrides["emojiStickerPickerEmoji"] as? (String)) ?: "表情"
    // 表情网格的小标题（Vue `emoji.all`）；en: "All emoji"
    val emojiStickerPickerAll: String
        get() = (overrides["emojiStickerPickerAll"] as? (String)) ?: "所有表情"
    // 表情目录尚未载入时的进度名；en: "Loading emoji"
    val emojiStickerPickerLoading: String
        get() = (overrides["emojiStickerPickerLoading"] as? (String)) ?: "正在加载表情"

    // 群设置矩阵（GroupPermissionMatrix）
    val groupPermissionMatrixTitle: String
        get() = (overrides["groupPermissionMatrixTitle"] as? (String)) ?: "群设置"
    val groupPermissionMatrixReadOnlyHint: String
        get() = (overrides["groupPermissionMatrixReadOnlyHint"] as? (String)) ?: "仅群主和管理员可修改"
    val groupPermissionMatrixJoinPolicy: String
        get() = (overrides["groupPermissionMatrixJoinPolicy"] as? (String)) ?: "加群方式"
    val groupPermissionMatrixJoinPolicyDescription: String
        get() = (overrides["groupPermissionMatrixJoinPolicyDescription"] as? (String)) ?: "决定他人如何加入本群"
    val groupPermissionMatrixJoinInvite: String
        get() = (overrides["groupPermissionMatrixJoinInvite"] as? (String)) ?: "仅邀请"
    val groupPermissionMatrixJoinApproval: String
        get() = (overrides["groupPermissionMatrixJoinApproval"] as? (String)) ?: "需管理员审批"
    val groupPermissionMatrixJoinOpen: String
        get() = (overrides["groupPermissionMatrixJoinOpen"] as? (String)) ?: "允许直接加入"
    val groupPermissionMatrixUnknownJoinPolicy: String
        get() = (overrides["groupPermissionMatrixUnknownJoinPolicy"] as? (String)) ?: "当前加群方式未知，请重新选择"
    val groupPermissionMatrixMuteAll: String
        get() = (overrides["groupPermissionMatrixMuteAll"] as? (String)) ?: "全员禁言"
    val groupPermissionMatrixMuteAllDescription: String
        get() = (overrides["groupPermissionMatrixMuteAllDescription"] as? (String)) ?: "开启后仅群主和管理员可发言"
    val groupPermissionMatrixOnlyAdminCanAtAll: String
        get() = (overrides["groupPermissionMatrixOnlyAdminCanAtAll"] as? (String)) ?: "仅管理员可 @所有人"
    val groupPermissionMatrixOnlyAdminCanAtAllDescription: String
        get() = (overrides["groupPermissionMatrixOnlyAdminCanAtAllDescription"] as? (String)) ?: "限制 @所有人 的使用范围"
    val groupPermissionMatrixOnlyAdminCanPin: String
        get() = (overrides["groupPermissionMatrixOnlyAdminCanPin"] as? (String)) ?: "仅管理员可置顶消息"
    val groupPermissionMatrixOnlyAdminCanPinDescription: String
        get() = (overrides["groupPermissionMatrixOnlyAdminCanPinDescription"] as? (String)) ?: "限制群内置顶消息的权限"
    val groupPermissionMatrixShareCardPermission: String
        get() = (overrides["groupPermissionMatrixShareCardPermission"] as? (String)) ?: "允许分享群名片"
    val groupPermissionMatrixShareCardPermissionDescription: String
        get() = (overrides["groupPermissionMatrixShareCardPermissionDescription"] as? (String)) ?: "关闭后成员不能把本群分享给他人"
    val groupPermissionMatrixOn: String
        get() = (overrides["groupPermissionMatrixOn"] as? (String)) ?: "已开启"
    val groupPermissionMatrixOff: String
        get() = (overrides["groupPermissionMatrixOff"] as? (String)) ?: "已关闭"
    val groupPermissionMatrixBusy: String
        get() = (overrides["groupPermissionMatrixBusy"] as? (String)) ?: "提交中"
    val groupPermissionMatrixDismissError: String
        get() = (overrides["groupPermissionMatrixDismissError"] as? (String)) ?: "忽略此错误"

    // 会话批量工具栏（ConversationBatchToolbar；{n} 由组件替换）
    val conversationBatchToolbarEmpty: String
        get() = (overrides["conversationBatchToolbarEmpty"] as? (String)) ?: "请选择会话"
    val conversationBatchToolbarMarkRead: String
        get() = (overrides["conversationBatchToolbarMarkRead"] as? (String)) ?: "标为已读"
    val conversationBatchToolbarMute: String
        get() = (overrides["conversationBatchToolbarMute"] as? (String)) ?: "免打扰"
    val conversationBatchToolbarArchive: String
        get() = (overrides["conversationBatchToolbarArchive"] as? (String)) ?: "归档"
    val conversationBatchToolbarCancel: String
        get() = (overrides["conversationBatchToolbarCancel"] as? (String)) ?: "取消选择"
    val conversationBatchToolbarBusy: String
        get() = (overrides["conversationBatchToolbarBusy"] as? (String)) ?: "处理中"
    val conversationBatchToolbarSucceededSummary: String
        get() = (overrides["conversationBatchToolbarSucceededSummary"] as? (String)) ?: "成功 {n} 项"
    val conversationBatchToolbarFailedSummary: String
        get() = (overrides["conversationBatchToolbarFailedSummary"] as? (String)) ?: "{n} 项失败"
    val conversationBatchToolbarRetryFailed: String
        get() = (overrides["conversationBatchToolbarRetryFailed"] as? (String)) ?: "重试失败项"
    val conversationBatchToolbarDismiss: String
        get() = (overrides["conversationBatchToolbarDismiss"] as? (String)) ?: "关闭结果"
    val conversationBatchToolbarExpand: String
        get() = (overrides["conversationBatchToolbarExpand"] as? (String)) ?: "查看详情"
    val conversationBatchToolbarMaxSelection: String
        get() = (overrides["conversationBatchToolbarMaxSelection"] as? (String)) ?: "最多可选 {n} 项"

    // 成员角色面板（MemberRoleSheet）
    val memberRoleSheetMemberRole: String
        get() = (overrides["memberRoleSheetMemberRole"] as? (String)) ?: "成员"
    val memberRoleSheetMuted: String
        get() = (overrides["memberRoleSheetMuted"] as? (String)) ?: "已禁言"
    val memberRoleSheetPromote: String
        get() = (overrides["memberRoleSheetPromote"] as? (String)) ?: "设为管理员"
    val memberRoleSheetDemote: String
        get() = (overrides["memberRoleSheetDemote"] as? (String)) ?: "取消管理员"
    val memberRoleSheetMute: String
        get() = (overrides["memberRoleSheetMute"] as? (String)) ?: "禁言"
    val memberRoleSheetUnmute: String
        get() = (overrides["memberRoleSheetUnmute"] as? (String)) ?: "解除禁言"
    val memberRoleSheetRemove: String
        get() = (overrides["memberRoleSheetRemove"] as? (String)) ?: "移出群聊"
    val memberRoleSheetTransferOwner: String
        get() = (overrides["memberRoleSheetTransferOwner"] as? (String)) ?: "转让群主"
    val memberRoleSheetDangerGroup: String
        get() = (overrides["memberRoleSheetDangerGroup"] as? (String)) ?: "危险操作"
    val memberRoleSheetEmpty: String
        get() = (overrides["memberRoleSheetEmpty"] as? (String)) ?: "你没有管理权限"
    val memberRoleSheetOwnerProtected: String
        get() = (overrides["memberRoleSheetOwnerProtected"] as? (String)) ?: "群主不可被管理"

    // 存储空间（StorageUsage；{count} 由组件替换）
    // 邀请（InviteCodeField / MyInvitePanel）
    val inviteCodeLabel: String
        get() = (overrides["inviteCodeLabel"] as? (String)) ?: "邀请码"
    val inviteCodePlaceholder: String
        get() = (overrides["inviteCodePlaceholder"] as? (String)) ?: "请输入邀请码"
    val inviteCodeOptional: String
        get() = (overrides["inviteCodeOptional"] as? (String)) ?: "选填"
    val inviteCodeChecking: String
        get() = (overrides["inviteCodeChecking"] as? (String)) ?: "正在校验邀请码…"
    val inviteCodeValid: String
        get() = (overrides["inviteCodeValid"] as? (String)) ?: "邀请码可用"
    val inviteCodeInviter: String
        get() = (overrides["inviteCodeInviter"] as? (String)) ?: "邀请人：{name}"
    val inviteCodeInvalid: String
        get() = (overrides["inviteCodeInvalid"] as? (String)) ?: "邀请码无效"
    val inviteCodeScan: String
        get() = (overrides["inviteCodeScan"] as? (String)) ?: "扫码填入邀请码"
    val myInviteTitle: String
        get() = (overrides["myInviteTitle"] as? (String)) ?: "我的邀请"
    val myInviteCodeLabel: String
        get() = (overrides["myInviteCodeLabel"] as? (String)) ?: "我的邀请码"
    val myInviteCodeUnavailable: String
        get() = (overrides["myInviteCodeUnavailable"] as? (String)) ?: "邀请码暂不可用"
    val myInviteCopy: String
        get() = (overrides["myInviteCopy"] as? (String)) ?: "复制"
    val myInviteQrHint: String
        get() = (overrides["myInviteQrHint"] as? (String)) ?: "扫码注册"
    val myInviteShare: String
        get() = (overrides["myInviteShare"] as? (String)) ?: "分享"
    val myInviteRegenerate: String
        get() = (overrides["myInviteRegenerate"] as? (String)) ?: "重新生成"
    val myInviteRegenerating: String
        get() = (overrides["myInviteRegenerating"] as? (String)) ?: "生成中…"
    val myInviteCooldown: String
        get() = (overrides["myInviteCooldown"] as? (String)) ?: "{time} 后可重新生成"
    val myInviteUnitMinutes: String
        get() = (overrides["myInviteUnitMinutes"] as? (String)) ?: "{n} 分钟"
    val myInviteUnitHours: String
        get() = (overrides["myInviteUnitHours"] as? (String)) ?: "{n} 小时"
    val myInviteUnitDays: String
        get() = (overrides["myInviteUnitDays"] as? (String)) ?: "{n} 天"
    val myInviteStatsTitle: String
        get() = (overrides["myInviteStatsTitle"] as? (String)) ?: "我的团队"
    val myInviteDirect: String
        get() = (overrides["myInviteDirect"] as? (String)) ?: "直接邀请"
    val myInviteLevel2: String
        get() = (overrides["myInviteLevel2"] as? (String)) ?: "二级"
    val myInviteLevel3: String
        get() = (overrides["myInviteLevel3"] as? (String)) ?: "三级"
    val myInviteTotal: String
        get() = (overrides["myInviteTotal"] as? (String)) ?: "团队总数"
    val myInviteInviteesTitle: String
        get() = (overrides["myInviteInviteesTitle"] as? (String)) ?: "直接邀请的人"
    val myInviteInviterTitle: String
        get() = (overrides["myInviteInviterTitle"] as? (String)) ?: "邀请人"
    val myInviteNoInviter: String
        get() = (overrides["myInviteNoInviter"] as? (String)) ?: "暂无邀请人"
    val myInviteRelationships: String
        get() = (overrides["myInviteRelationships"] as? (String)) ?: "邀请关系"
    val myInviteInviterUnavailable: String
        get() = (overrides["myInviteInviterUnavailable"] as? (String)) ?: "暂无法读取邀请人"
    val myInviteCurrentUser: String
        get() = (overrides["myInviteCurrentUser"] as? (String)) ?: "当前用户"
    val myInviteEmpty: String
        get() = (overrides["myInviteEmpty"] as? (String)) ?: "还没有人通过你的邀请码加入"
    val myInviteLoadMore: String
        get() = (overrides["myInviteLoadMore"] as? (String)) ?: "加载更多"
    val myInviteLoading: String
        get() = (overrides["myInviteLoading"] as? (String)) ?: "正在加载邀请信息"
    val myInviteJoined: String
        get() = (overrides["myInviteJoined"] as? (String)) ?: "{date} 加入"
    val myInviteCountOnly: String
        get() = (overrides["myInviteCountOnly"] as? (String)) ?: "{count} 人"
    val storageUsageTitle: String
        get() = (overrides["storageUsageTitle"] as? (String)) ?: "存储空间"
    val storageUsageUnknown: String
        get() = (overrides["storageUsageUnknown"] as? (String)) ?: "未知"
    val storageUsageAtLeast: String
        get() = (overrides["storageUsageAtLeast"] as? (String)) ?: "至少"
    val storageUsageClear: String
        get() = (overrides["storageUsageClear"] as? (String)) ?: "清理"
    val storageUsageClearing: String
        get() = (overrides["storageUsageClearing"] as? (String)) ?: "清理中"
    val storageUsageTotal: String
        get() = (overrides["storageUsageTotal"] as? (String)) ?: "总计"
    val storageUsageDeviceFree: String
        get() = (overrides["storageUsageDeviceFree"] as? (String)) ?: "可用空间"
    val storageUsageReload: String
        get() = (overrides["storageUsageReload"] as? (String)) ?: "重新统计"
    val storageUsageRetry: String
        get() = (overrides["storageUsageRetry"] as? (String)) ?: "失败重试"
    val storageUsageDismissError: String
        get() = (overrides["storageUsageDismissError"] as? (String)) ?: "忽略此错误"
    val storageUsageLoading: String
        get() = (overrides["storageUsageLoading"] as? (String)) ?: "正在统计存储占用"
    val storageUsageEmpty: String
        get() = (overrides["storageUsageEmpty"] as? (String)) ?: "没有可统计的存储分类"
    val storageUsageFileCount: String
        get() = (overrides["storageUsageFileCount"] as? (String)) ?: "{count} 个文件"

    val myInviteExpand: String
        get() = (overrides["myInviteExpand"] as? (String)) ?: "展开 {name}"

    val myInviteCollapse: String
        get() = (overrides["myInviteCollapse"] as? (String)) ?: "收起 {name}"

    val myInviteNoChildren: String
        get() = (overrides["myInviteNoChildren"] as? (String)) ?: "暂无下级"

    // 好友关系操作栏（RelationActionBar）
    val relationActionBarAdd: String
        get() = (overrides["relationActionBarAdd"] as? (String)) ?: "添加好友"
    val relationActionBarAccept: String
        get() = (overrides["relationActionBarAccept"] as? (String)) ?: "接受"
    val relationActionBarRemove: String
        get() = (overrides["relationActionBarRemove"] as? (String)) ?: "删除好友"
    val relationActionBarBlock: String
        get() = (overrides["relationActionBarBlock"] as? (String)) ?: "加入黑名单"
    val relationActionBarUnblock: String
        get() = (overrides["relationActionBarUnblock"] as? (String)) ?: "移出黑名单"
    val relationActionBarPending: String
        get() = (overrides["relationActionBarPending"] as? (String)) ?: "等待对方验证"
    val relationActionBarBusy: String
        get() = (overrides["relationActionBarBusy"] as? (String)) ?: "处理中"
    val relationActionBarDismissError: String
        get() = (overrides["relationActionBarDismissError"] as? (String)) ?: "关闭错误提示"
    val relationActionBarEmpty: String
        get() = (overrides["relationActionBarEmpty"] as? (String)) ?: "暂无可用操作"

    // 屏幕共享（ScreenShare）
    val screenShareTitle: String
        get() = (overrides["screenShareTitle"] as? (String)) ?: "屏幕共享"
    val screenShareIdle: String
        get() = (overrides["screenShareIdle"] as? (String)) ?: "未在共享"
    val screenShareRequesting: String
        get() = (overrides["screenShareRequesting"] as? (String)) ?: "正在请求共享"
    val screenShareSharing: String
        get() = (overrides["screenShareSharing"] as? (String)) ?: "正在共享屏幕"
    val screenShareViewing: String
        get() = (overrides["screenShareViewing"] as? (String)) ?: "正在观看共享"
    val screenShareUnavailable: String
        get() = (overrides["screenShareUnavailable"] as? (String)) ?: "当前环境不支持屏幕共享"
    val screenShareSourceRow: String
        get() = (overrides["screenShareSourceRow"] as? (String)) ?: "共享内容"
    val screenSharePresenterRow: String
        get() = (overrides["screenSharePresenterRow"] as? (String)) ?: "共享者"
    val screenShareStart: String
        get() = (overrides["screenShareStart"] as? (String)) ?: "共享屏幕"
    val screenShareStop: String
        get() = (overrides["screenShareStop"] as? (String)) ?: "停止共享"
    val screenShareCancel: String
        get() = (overrides["screenShareCancel"] as? (String)) ?: "取消请求"

    // 会话操作面板（ConversationActionSheet）
    val conversationActionSheetPin: String
        get() = (overrides["conversationActionSheetPin"] as? (String)) ?: "置顶"
    val conversationActionSheetUnpin: String
        get() = (overrides["conversationActionSheetUnpin"] as? (String)) ?: "取消置顶"
    val conversationActionSheetMute: String
        get() = (overrides["conversationActionSheetMute"] as? (String)) ?: "免打扰"
    val conversationActionSheetUnmute: String
        get() = (overrides["conversationActionSheetUnmute"] as? (String)) ?: "取消免打扰"
    val conversationActionSheetMarkRead: String
        get() = (overrides["conversationActionSheetMarkRead"] as? (String)) ?: "标为已读"
    // 没有未读时才提供；en: "Mark as unread"
    val conversationActionSheetMarkUnread: String
        get() = (overrides["conversationActionSheetMarkUnread"] as? (String)) ?: "标为未读"
    val conversationActionSheetArchive: String
        get() = (overrides["conversationActionSheetArchive"] as? (String)) ?: "归档"
    val conversationActionSheetUnarchive: String
        get() = (overrides["conversationActionSheetUnarchive"] as? (String)) ?: "取消归档"
    val conversationActionSheetHide: String
        get() = (overrides["conversationActionSheetHide"] as? (String)) ?: "隐藏"
    // 危险分组，排在删除之前；en: "Clear local history"
    val conversationActionSheetClearHistory: String
        get() = (overrides["conversationActionSheetClearHistory"] as? (String)) ?: "清空聊天记录"
    val conversationActionSheetEmpty: String
        get() = (overrides["conversationActionSheetEmpty"] as? (String)) ?: "暂无可用操作"
    val messageActionSheetLabel: String
        get() = (overrides["messageActionSheetLabel"] as? (String)) ?: "消息操作"
    val messageActionSheetEmpty: String
        get() = (overrides["messageActionSheetEmpty"] as? (String)) ?: "暂无可用操作"
    /** A covered spoiler in a rich-text body, as TalkBack names it (en: "Spoiler, select to reveal"). */
    val messageSpoilerReveal: String
        get() = (overrides["messageSpoilerReveal"] as? (String)) ?: "剧透内容，点按显示"
    /** An album body and its tiles, as TalkBack names them (en: "{count} images", "Image {index} of {count}", "…, {more} more not shown"). */
    val messageImageGroupLabel: (Int) -> String
        get() = (overrides["messageImageGroupLabel"] as? ((Int) -> String)) ?: { "$it 张图片" }
    val messageImageGroupItem: (Int, Int) -> String
        get() = (overrides["messageImageGroupItem"] as? ((Int, Int) -> String)) ?: { index, count -> "第 $index 张图片，共 $count 张" }
    val messageImageGroupItemMore: (Int, Int, Int) -> String
        get() = (overrides["messageImageGroupItemMore"] as? ((Int, Int, Int) -> String))
            ?: { index, count, more -> "第 $index 张图片，共 $count 张，另有 $more 张未显示" }
    val messageActionReply: String
        get() = (overrides["messageActionReply"] as? (String)) ?: "回复"
    val messageActionForward: String
        get() = (overrides["messageActionForward"] as? (String)) ?: "转发"
    val messageActionRecall: String
        get() = (overrides["messageActionRecall"] as? (String)) ?: "撤回"
    val messageActionResend: String
        get() = (overrides["messageActionResend"] as? (String)) ?: "重新发送"
    val messageActionMultiSelect: String
        get() = (overrides["messageActionMultiSelect"] as? (String)) ?: "多选"
    val messageActionMark: String
        get() = (overrides["messageActionMark"] as? (String)) ?: "标记"
    val messageActionPin: String
        get() = (overrides["messageActionPin"] as? (String)) ?: "置顶消息"
    val messageActionPinSelf: String
        get() = (overrides["messageActionPinSelf"] as? (String)) ?: "仅自己置顶"
    val messageActionUnpin: String
        get() = (overrides["messageActionUnpin"] as? (String)) ?: "取消置顶"
    val messageActionCopy: String
        get() = (overrides["messageActionCopy"] as? (String)) ?: "复制"
    val messageActionPreview: String
        get() = (overrides["messageActionPreview"] as? (String)) ?: "预览"
    val messageActionSave: String
        get() = (overrides["messageActionSave"] as? (String)) ?: "保存"
    val messageActionEdit: String
        get() = (overrides["messageActionEdit"] as? (String)) ?: "编辑"
    val messageActionDelete: String
        get() = (overrides["messageActionDelete"] as? (String)) ?: "删除"

    // 工作区外壳（WorkspaceFrame）——通用兜底，不能提"会话"
    val workspaceFrameLoading: String
        get() = (overrides["workspaceFrameLoading"] as? (String)) ?: "正在加载"
    val workspaceFrameEmpty: String
        get() = (overrides["workspaceFrameEmpty"] as? (String)) ?: "暂无内容"
    val workspaceFrameFailure: String
        get() = (overrides["workspaceFrameFailure"] as? (String)) ?: "加载失败"
    val workspaceFrameRetry: String
        get() = (overrides["workspaceFrameRetry"] as? (String)) ?: "重试"

    // 会话工作区（ConversationWorkspace）
    val conversationWorkspaceListEmpty: String
        get() = (overrides["conversationWorkspaceListEmpty"] as? (String)) ?: "暂无会话"
    val conversationWorkspaceChatEmpty: String
        get() = (overrides["conversationWorkspaceChatEmpty"] as? (String)) ?: "选择一个会话开始聊天"
    val conversationWorkspaceDetailEmpty: String
        get() = (overrides["conversationWorkspaceDetailEmpty"] as? (String)) ?: "暂无详情"
    val conversationWorkspaceListFailure: String
        get() = (overrides["conversationWorkspaceListFailure"] as? (String)) ?: "会话列表加载失败"
    val conversationWorkspaceChatFailure: String
        get() = (overrides["conversationWorkspaceChatFailure"] as? (String)) ?: "消息加载失败"
    val conversationWorkspaceDetailFailure: String
        get() = (overrides["conversationWorkspaceDetailFailure"] as? (String)) ?: "详情加载失败"
    val conversationWorkspaceListLoading: String
        get() = (overrides["conversationWorkspaceListLoading"] as? (String)) ?: "正在加载会话列表"
    val conversationWorkspaceChatLoading: String
        get() = (overrides["conversationWorkspaceChatLoading"] as? (String)) ?: "正在加载消息"
    val conversationWorkspaceDetailLoading: String
        get() = (overrides["conversationWorkspaceDetailLoading"] as? (String)) ?: "正在加载详情"

    // 搜索时间范围（SearchDateRangeFilter）
    val searchDateRangeFilterCustom: String
        get() = (overrides["searchDateRangeFilterCustom"] as? (String)) ?: "自定义"
    val searchDateRangeFilterFrom: String
        get() = (overrides["searchDateRangeFilterFrom"] as? (String)) ?: "起始日期"
    val searchDateRangeFilterTo: String
        get() = (overrides["searchDateRangeFilterTo"] as? (String)) ?: "结束日期"
    val searchDateRangeFilterUnlimited: String
        get() = (overrides["searchDateRangeFilterUnlimited"] as? (String)) ?: "不限时间"
    val searchDateRangeFilterInvalid: String
        get() = (overrides["searchDateRangeFilterInvalid"] as? (String)) ?: "起始日期不能晚于结束日期"

    // 未知用户 / 未知消息 / 好友申请 / 列表空态
    val unknownUserPlaceholderUnknown: String
        get() = (overrides["unknownUserPlaceholderUnknown"] as? (String)) ?: "未知用户"
    val unknownUserPlaceholderDeactivated: String
        get() = (overrides["unknownUserPlaceholderDeactivated"] as? (String)) ?: "该账号已注销"
    val unknownUserPlaceholderBlocked: String
        get() = (overrides["unknownUserPlaceholderBlocked"] as? (String)) ?: "该账号已被屏蔽"
    val unknownUserPlaceholderUnreachable: String
        get() = (overrides["unknownUserPlaceholderUnreachable"] as? (String)) ?: "暂时无法联系该账号"
    val unknownUserPlaceholderId: String
        get() = (overrides["unknownUserPlaceholderId"] as? (String)) ?: "ID"
    val unknownMessageHint: String
        get() = (overrides["unknownMessageHint"] as? (String)) ?: "当前版本无法显示这条消息"
    val unknownMessageUnsupported: String
        get() = (overrides["unknownMessageUnsupported"] as? (String)) ?: "不支持的消息类型"
    val unknownMessageDiagnostic: String
        get() = (overrides["unknownMessageDiagnostic"] as? (String)) ?: "消息类型"
    val newFriendRequestsEmpty: String
        get() = (overrides["newFriendRequestsEmpty"] as? (String)) ?: "暂无新的好友申请"
    val newFriendRequestsAccept: String
        get() = (overrides["newFriendRequestsAccept"] as? (String)) ?: "接受"
    val newFriendRequestsDecline: String
        get() = (overrides["newFriendRequestsDecline"] as? (String)) ?: "拒绝"
    // 我发出的申请（FriendRequestDirection.Outgoing）；en: "Pending" / "Withdraw"
    val newFriendRequestsPending: String
        get() = (overrides["newFriendRequestsPending"] as? (String)) ?: "等待验证"
    val newFriendRequestsWithdraw: String
        get() = (overrides["newFriendRequestsWithdraw"] as? (String)) ?: "撤回"
    val messageListEmpty: String
        get() = (overrides["messageListEmpty"] as? (String)) ?: "暂无消息"
    val messageListLoadOlder: String
        get() = (overrides["messageListLoadOlder"] as? (String)) ?: "加载更早消息"
    /** The load button below a window detached from the latest (spec/message-list-paging-vectors.json). */
    val messageListLoadNewer: String
        get() = (overrides["messageListLoadNewer"] as? (String)) ?: "加载更新的消息"
    val messageRecalledSelf: String
        get() = (overrides["messageRecalledSelf"] as? (String)) ?: "你撤回了一条消息"
    val messageRecalledPeer: String
        get() = (overrides["messageRecalledPeer"] as? (String)) ?: "对方撤回了一条消息"
    val messageRecalledGroupOther: (String) -> String
        get() = (overrides["messageRecalledGroupOther"] as? ((String) -> String)) ?: { "$it 撤回了一条消息" }
    // 气泡引用条作为按钮时的名字（名字为空时省略）；en: "Quoted {name}: {summary}" / "Quoted: {summary}"
    val messageQuoteLabel: (String, String) -> String
        get() = (overrides["messageQuoteLabel"] as? ((String, String) -> String))
            ?: { name, summary -> if (name.isEmpty()) "引用：$summary" else "引用 $name：$summary" }
    // 跳转落地后读屏听到的那句话：看得见的人由高亮得知落在哪一行，看不见的人由这句话得知。
    // en: "Jumped to {name}'s message: {summary}"
    val jumpedToMessage: (String, String) -> String
        get() = (overrides["jumpedToMessage"] as? ((String, String) -> String))
            ?: { name, summary -> "已跳转到 $name 的消息：$summary" }
    // 一条消息的一句话摘要（会话行、回复条、气泡引用块）。同一套词汇四端共用，
    // 规则表在 spec/message-preview-vectors.json，摘要函数是 [flareMessagePreviewText]。
    // 没有可读内容时用 previewMessage，回复条与引用块因此永远不是空行。
    val previewMessage: String
        get() = (overrides["previewMessage"] as? (String)) ?: "[消息]"
    val previewRichText: String
        get() = (overrides["previewRichText"] as? (String)) ?: "[富文本]"
    val previewGif: String
        get() = (overrides["previewGif"] as? (String)) ?: "[动图]"
    val previewImage: String
        get() = (overrides["previewImage"] as? (String)) ?: "[图片]"
    // markdown 行里带 alt 的图片（[flareMarkdownToPlainText]）；en: "[Image] {label}"
    val previewImageNamed: (String) -> String
        get() = (overrides["previewImageNamed"] as? ((String) -> String)) ?: { "[图片] $it" }
    val previewVideo: String
        get() = (overrides["previewVideo"] as? (String)) ?: "[视频]"
    val previewAudio: String
        get() = (overrides["previewAudio"] as? (String)) ?: "[语音]"
    val previewFile: String
        get() = (overrides["previewFile"] as? (String)) ?: "[文件]"
    // en: "[File] {name}"
    val previewFileNamed: (String) -> String
        get() = (overrides["previewFileNamed"] as? ((String) -> String)) ?: { "[文件] $it" }
    val previewLocation: String
        get() = (overrides["previewLocation"] as? (String)) ?: "[位置]"
    // en: "[Location] {label}"
    val previewLocationNamed: (String) -> String
        get() = (overrides["previewLocationNamed"] as? ((String) -> String)) ?: { "[位置] $it" }
    val previewCard: String
        get() = (overrides["previewCard"] as? (String)) ?: "[名片]"
    // en: "[Contact] {label}"
    val previewCardNamed: (String) -> String
        get() = (overrides["previewCardNamed"] as? ((String) -> String)) ?: { "[名片] $it" }
    val previewSticker: String
        get() = (overrides["previewSticker"] as? (String)) ?: "[贴纸]"
    val previewEmoji: String
        get() = (overrides["previewEmoji"] as? (String)) ?: "[表情]"
    val previewQuote: String
        get() = (overrides["previewQuote"] as? (String)) ?: "[引用]"
    val previewLink: String
        get() = (overrides["previewLink"] as? (String)) ?: "[链接]"
    val previewForward: String
        get() = (overrides["previewForward"] as? (String)) ?: "[转发]"
    // en: "[Forward] {count} messages"
    val previewForwardCount: (Int) -> String
        get() = (overrides["previewForwardCount"] as? ((Int) -> String)) ?: { "[转发] $it 条消息" }
    val previewThread: String
        get() = (overrides["previewThread"] as? (String)) ?: "[话题]"
    val previewMiniProgram: String
        get() = (overrides["previewMiniProgram"] as? (String)) ?: "[小程序]"
    val previewImageGroup: String
        get() = (overrides["previewImageGroup"] as? (String)) ?: "[多图]"
    // en: "[Album] {count}"
    val previewImageGroupCount: (Int) -> String
        get() = (overrides["previewImageGroupCount"] as? ((Int) -> String)) ?: { "[多图] $it 张" }
    val previewSystem: String
        get() = (overrides["previewSystem"] as? (String)) ?: "[系统消息]"
    val previewNotification: String
        get() = (overrides["previewNotification"] as? (String)) ?: "[通知]"
    val previewVote: String
        get() = (overrides["previewVote"] as? (String)) ?: "[投票]"
    val previewTask: String
        get() = (overrides["previewTask"] as? (String)) ?: "[任务]"
    val previewSchedule: String
        get() = (overrides["previewSchedule"] as? (String)) ?: "[日程]"
    val previewAnnouncement: String
        get() = (overrides["previewAnnouncement"] as? (String)) ?: "[公告]"
    val previewCustom: String
        get() = (overrides["previewCustom"] as? (String)) ?: "[自定义]"
    val previewPlaceholder: String
        get() = (overrides["previewPlaceholder"] as? (String)) ?: "[占位]"
    val previewUnknown: String
        get() = (overrides["previewUnknown"] as? (String)) ?: "[未知]"
    val systemEventGroupCreated: String
        get() = (overrides["systemEventGroupCreated"] as? (String)) ?: "群聊已创建"
    val systemEventGroupMemberJoined: String
        get() = (overrides["systemEventGroupMemberJoined"] as? (String)) ?: "新成员加入了群聊"
    val systemEventGroupMemberRemoved: String
        get() = (overrides["systemEventGroupMemberRemoved"] as? (String)) ?: "有成员被移出群聊"
    val systemEventGroupMemberLeft: String
        get() = (overrides["systemEventGroupMemberLeft"] as? (String)) ?: "有成员退出了群聊"
    val systemEventGroupMemberMuted: String
        get() = (overrides["systemEventGroupMemberMuted"] as? (String)) ?: "有成员被禁言"
    val systemEventGroupMemberUnmuted: String
        get() = (overrides["systemEventGroupMemberUnmuted"] as? (String)) ?: "有成员被解除禁言"
    val systemEventGroupOwnerTransferred: String
        get() = (overrides["systemEventGroupOwnerTransferred"] as? (String)) ?: "群主已转让"
    val systemEventGroupDissolved: String
        get() = (overrides["systemEventGroupDissolved"] as? (String)) ?: "群聊已解散"
    val systemEventGroupAnnouncementUpdated: String
        get() = (overrides["systemEventGroupAnnouncementUpdated"] as? (String)) ?: "群公告已更新"
    val systemEventFriendshipEstablished: String
        get() = (overrides["systemEventFriendshipEstablished"] as? (String)) ?: "你们已成为好友，可以开始聊天了"
    val systemEventGroupProfileUpdated: String
        get() = (overrides["systemEventGroupProfileUpdated"] as? (String)) ?: "群名称已更新"
    // en: "Group renamed to {name}"
    val systemEventGroupProfileUpdatedNamed: (String) -> String
        get() = (overrides["systemEventGroupProfileUpdatedNamed"] as? ((String) -> String)) ?: { "群名称已改为「$it」" }
    val systemEventGroupMemberRolesChanged: String
        get() = (overrides["systemEventGroupMemberRolesChanged"] as? (String)) ?: "有成员的群角色已变更"
    val systemEventGroupMuted: String
        get() = (overrides["systemEventGroupMuted"] as? (String)) ?: "已开启全员禁言"
    val systemEventGroupUnmuted: String
        get() = (overrides["systemEventGroupUnmuted"] as? (String)) ?: "已解除全员禁言"
    // 名字（spec/display-name-vectors.json，flareDisplayNameText）：没有名字的人、群与各类会话，与成员拼接
    val displayNameUser: (String) -> String
        get() = (overrides["displayNameUser"] as? ((String) -> String)) ?: { "用户 $it" }
    val displayNameUnknownUser: String
        get() = (overrides["displayNameUnknownUser"] as? (String)) ?: "未知用户"
    val displayNameGroup: String
        get() = (overrides["displayNameGroup"] as? (String)) ?: "群聊"
    val displayNameSystem: String
        get() = (overrides["displayNameSystem"] as? (String)) ?: "系统通知"
    val displayNameAi: String
        get() = (overrides["displayNameAi"] as? (String)) ?: "AI 助手"
    val displayNameCustomer: String
        get() = (overrides["displayNameCustomer"] as? (String)) ?: "客服"
    val displayNameChannel: String
        get() = (overrides["displayNameChannel"] as? (String)) ?: "频道"
    val displayNameBroadcast: String
        get() = (overrides["displayNameBroadcast"] as? (String)) ?: "广播"
    val displayNameTemp: String
        get() = (overrides["displayNameTemp"] as? (String)) ?: "临时会话"
    val displayNameSeparator: String
        get() = (overrides["displayNameSeparator"] as? (String)) ?: "、"
    /** names, total (the group's size, the reader included), others (total - names - 1): Chinese counts the group. */
    val displayNameMembersMore: (String, Int, Int) -> String
        get() = (overrides["displayNameMembersMore"] as? ((String, Int, Int) -> String)) ?: { names, total, _ -> "${names}等 $total 人" }

    // 会话头身份区作为按钮时的名字（标题 + 动作）；en: "{title}, {action}"
    val conversationHeaderIdentityLabel: (String, String) -> String
        get() = (overrides["conversationHeaderIdentityLabel"] as? ((String, String) -> String)) ?: { title, action -> "$title，$action" }
    val startConversationDialogSearchPlaceholder: String
        get() = (overrides["startConversationDialogSearchPlaceholder"] as? (String)) ?: "搜索联系人"

    // 群详情（GroupDetail Labels）
    val groupDetailFallbackTitle: String
        get() = (overrides["groupDetailFallbackTitle"] as? (String)) ?: "群聊"
    val groupDetailUnavailable: String
        get() = (overrides["groupDetailUnavailable"] as? (String)) ?: "群信息不可用"
    val groupDetailUnavailableHint: String
        get() = (overrides["groupDetailUnavailableHint"] as? (String)) ?: "未连接服务时无法加载群详情。"
    val groupDetailNotSet: String
        get() = (overrides["groupDetailNotSet"] as? (String)) ?: "未设置"
    // 读不到的「我在本群」设置（免打扰 / 置顶）：不谎称关着，行改为只读说明; en: "Unavailable right now"
    val groupDetailSettingUnavailable: String
        get() = (overrides["groupDetailSettingUnavailable"] as? (String)) ?: "暂时无法读取"
    val groupDetailAnnouncement: String
        get() = (overrides["groupDetailAnnouncement"] as? (String)) ?: "群公告"
    val groupDetailMembers: String
        get() = (overrides["groupDetailMembers"] as? (String)) ?: "群成员"
    val groupDetailInfoSection: String
        get() = (overrides["groupDetailInfoSection"] as? (String)) ?: "群信息"
    val groupDetailMyInGroupSection: String
        get() = (overrides["groupDetailMyInGroupSection"] as? (String)) ?: "我在本群"
    val groupDetailManageSection: String
        get() = (overrides["groupDetailManageSection"] as? (String)) ?: "群管理"
    val groupDetailPermsSection: String
        get() = (overrides["groupDetailPermsSection"] as? (String)) ?: "群权限"
    val groupDetailName: String
        get() = (overrides["groupDetailName"] as? (String)) ?: "群聊名称"
    val groupDetailMyNickname: String
        get() = (overrides["groupDetailMyNickname"] as? (String)) ?: "我的群昵称"
    val groupDetailMuteNotif: String
        get() = (overrides["groupDetailMuteNotif"] as? (String)) ?: "消息免打扰"
    val groupDetailPinGroup: String
        get() = (overrides["groupDetailPinGroup"] as? (String)) ?: "置顶该群"
    val groupDetailDiscoverable: String
        get() = (overrides["groupDetailDiscoverable"] as? (String)) ?: "允许搜索到本群"
    val groupDetailJoinMode: String
        get() = (overrides["groupDetailJoinMode"] as? (String)) ?: "进群方式"
    val groupDetailJoinRequests: String
        get() = (overrides["groupDetailJoinRequests"] as? (String)) ?: "入群申请"
    val groupDetailMuteAll: String
        get() = (overrides["groupDetailMuteAll"] as? (String)) ?: "全员禁言"
    val groupDetailInviteLink: String
        get() = (overrides["groupDetailInviteLink"] as? (String)) ?: "群邀请链接"
    val groupDetailOnlyAdminAtAll: String
        get() = (overrides["groupDetailOnlyAdminAtAll"] as? (String)) ?: "仅管理员可@全体成员"
    val groupDetailOnlyAdminPin: String
        get() = (overrides["groupDetailOnlyAdminPin"] as? (String)) ?: "仅管理员可置顶消息"
    val groupDetailForbidGroupFriendRequests: String
        get() = (overrides["groupDetailForbidGroupFriendRequests"] as? String) ?: "禁止群内加好友"
    val groupDetailShareCard: String
        get() = (overrides["groupDetailShareCard"] as? (String)) ?: "允许分享群名片"
    val groupDetailJoinOpen: String
        get() = (overrides["groupDetailJoinOpen"] as? (String)) ?: "允许任何人加入"
    val groupDetailJoinApproval: String
        get() = (overrides["groupDetailJoinApproval"] as? (String)) ?: "需管理员审批"
    val groupDetailJoinInvite: String
        get() = (overrides["groupDetailJoinInvite"] as? (String)) ?: "仅邀请加入"
    val groupDetailLeave: String
        get() = (overrides["groupDetailLeave"] as? (String)) ?: "退出群聊"
    val groupDetailDissolve: String
        get() = (overrides["groupDetailDissolve"] as? (String)) ?: "解散群聊"
    val groupDetailEditName: String
        get() = (overrides["groupDetailEditName"] as? (String)) ?: "群聊名称"
    val groupDetailEditAnnouncement: String
        get() = (overrides["groupDetailEditAnnouncement"] as? (String)) ?: "群公告"
    val groupDetailNicknamePlaceholder: String
        get() = (overrides["groupDetailNicknamePlaceholder"] as? (String)) ?: "输入群昵称"
    val groupDetailSave: String
        get() = (overrides["groupDetailSave"] as? (String)) ?: "保存"
    val groupDetailMemberManage: String
        get() = (overrides["groupDetailMemberManage"] as? (String)) ?: "成员管理"
    val groupDetailSetAdmin: String
        get() = (overrides["groupDetailSetAdmin"] as? (String)) ?: "设为管理员"
    val groupDetailUnsetAdmin: String
        get() = (overrides["groupDetailUnsetAdmin"] as? (String)) ?: "取消管理员"
    val groupDetailMute: String
        get() = (overrides["groupDetailMute"] as? (String)) ?: "禁言 1 天"
    val groupDetailUnmute: String
        get() = (overrides["groupDetailUnmute"] as? (String)) ?: "取消禁言"
    val groupDetailTransferOwner: String
        get() = (overrides["groupDetailTransferOwner"] as? (String)) ?: "转让群主"
    val groupDetailRequestFriend: String
        get() = (overrides["groupDetailRequestFriend"] as? (String)) ?: "加好友"
    val groupDetailRemoveMember: String
        get() = (overrides["groupDetailRemoveMember"] as? (String)) ?: "移出群聊"
    val groupDetailTransferConfirmPrefix: String
        get() = (overrides["groupDetailTransferConfirmPrefix"] as? (String)) ?: "确定把群主转让给「"
    val groupDetailTransferConfirmSuffix: String
        get() = (overrides["groupDetailTransferConfirmSuffix"] as? (String)) ?: "」吗？转让后你将变为普通成员，此操作不可撤销。"
    val groupDetailConfirmTransfer: String
        get() = (overrides["groupDetailConfirmTransfer"] as? (String)) ?: "确认转让"
    val groupDetailInvite: String
        get() = (overrides["groupDetailInvite"] as? (String)) ?: "邀请"
    val groupDetailInviteSearchPlaceholder: String
        get() = (overrides["groupDetailInviteSearchPlaceholder"] as? (String)) ?: "选择要邀请的联系人"
    val groupDetailLoading: String
        get() = (overrides["groupDetailLoading"] as? (String)) ?: "加载中…"
    val groupDetailNoRequests: String
        get() = (overrides["groupDetailNoRequests"] as? (String)) ?: "暂无待处理的入群申请"
    val groupDetailApprove: String
        get() = (overrides["groupDetailApprove"] as? (String)) ?: "通过"
    val groupDetailInviteLinkHint: String
        get() = (overrides["groupDetailInviteLinkHint"] as? (String)) ?: "分享邀请码，好友可凭码加入本群。"
    val groupDetailGenerating: String
        get() = (overrides["groupDetailGenerating"] as? (String)) ?: "生成中…"
    val groupDetailInviteCodeLabel: String
        get() = (overrides["groupDetailInviteCodeLabel"] as? (String)) ?: "邀请码"
    val groupDetailCopyCode: String
        get() = (overrides["groupDetailCopyCode"] as? (String)) ?: "复制"
    val groupDetailCannotGenerate: String
        get() = (overrides["groupDetailCannotGenerate"] as? (String)) ?: "暂时无法获取邀请链接。"
    val groupDetailLeaveConfirmText: String
        get() = (overrides["groupDetailLeaveConfirmText"] as? (String)) ?: "退出后将不再接收该群消息。"
    val groupDetailDissolveConfirmText: String
        get() = (overrides["groupDetailDissolveConfirmText"] as? (String)) ?: "解散后所有成员将被移出，且不可恢复。"

    // 动态可见范围（MomentAudienceSheet Labels）
    val momentAudienceSheetPublic: String
        get() = (overrides["momentAudienceSheetPublic"] as? (String)) ?: "公开"
    val momentAudienceSheetPublicHint: String
        get() = (overrides["momentAudienceSheetPublicHint"] as? (String)) ?: "所有人可见"
    val momentAudienceSheetFriends: String
        get() = (overrides["momentAudienceSheetFriends"] as? (String)) ?: "朋友可见"
    val momentAudienceSheetFriendsHint: String
        get() = (overrides["momentAudienceSheetFriendsHint"] as? (String)) ?: "你的好友可见"
    val momentAudienceSheetPrivate: String
        get() = (overrides["momentAudienceSheetPrivate"] as? (String)) ?: "私密"
    val momentAudienceSheetPrivateHint: String
        get() = (overrides["momentAudienceSheetPrivateHint"] as? (String)) ?: "仅自己可见"
    val momentAudienceSheetInclude: String
        get() = (overrides["momentAudienceSheetInclude"] as? (String)) ?: "部分可见"
    val momentAudienceSheetIncludeHint: String
        get() = (overrides["momentAudienceSheetIncludeHint"] as? (String)) ?: "仅选中的朋友可见"
    val momentAudienceSheetExclude: String
        get() = (overrides["momentAudienceSheetExclude"] as? (String)) ?: "不给谁看"
    val momentAudienceSheetExcludeHint: String
        get() = (overrides["momentAudienceSheetExcludeHint"] as? (String)) ?: "选中的朋友看不到"
    val momentAudienceSheetPick: String
        get() = (overrides["momentAudienceSheetPick"] as? (String)) ?: "选择朋友"
    val momentAudienceSheetDone: String
        get() = (overrides["momentAudienceSheetDone"] as? (String)) ?: "完成"
    val momentAudienceSheetSelected: (Int) -> String
        get() = (overrides["momentAudienceSheetSelected"] as? ((Int) -> String)) ?: { "已选 $it 人" }

    // 朋友圈可见规则 / 通讯录匹配 / 公告已读（Labels）
    val momentsVisibilityRuleListHideFromTitle: String
        get() = (overrides["momentsVisibilityRuleListHideFromTitle"] as? (String)) ?: "不让他看我的朋友圈"
    val momentsVisibilityRuleListHideFromHint: String
        get() = (overrides["momentsVisibilityRuleListHideFromHint"] as? (String)) ?: "名单中的人看不到你发的内容"
    val momentsVisibilityRuleListMuteTitle: String
        get() = (overrides["momentsVisibilityRuleListMuteTitle"] as? (String)) ?: "不看他的朋友圈"
    val momentsVisibilityRuleListMuteHint: String
        get() = (overrides["momentsVisibilityRuleListMuteHint"] as? (String)) ?: "你不会看到名单中的人发的内容"
    val momentsVisibilityRuleListEmpty: String
        get() = (overrides["momentsVisibilityRuleListEmpty"] as? (String)) ?: "名单为空"
    val momentsVisibilityRuleListRemove: String
        get() = (overrides["momentsVisibilityRuleListRemove"] as? (String)) ?: "移出"
    // 名单标题行的添加按钮；en: "Add people"
    val momentsVisibilityRuleListAdd: String
        get() = (overrides["momentsVisibilityRuleListAdd"] as? (String)) ?: "添加成员"
    val contactMatchListAdd: String
        get() = (overrides["contactMatchListAdd"] as? (String)) ?: "添加"
    val contactMatchListEmpty: String
        get() = (overrides["contactMatchListEmpty"] as? (String)) ?: "通讯录里还没有已注册的联系人"
    val announcementReadBarConfirmRead: String
        get() = (overrides["announcementReadBarConfirmRead"] as? (String)) ?: "已读"
    val announcementReadBarViewUnread: String
        get() = (overrides["announcementReadBarViewUnread"] as? (String)) ?: "查看未读"
    val announcementReadBarReadCount: (Int, Int) -> String
        get() = (overrides["announcementReadBarReadCount"] as? ((Int, Int) -> String)) ?: { read, total -> "$read/$total 人已读" }

    // 联系人详情 / 会话详情 / 资料编辑（Labels）
    val contactDetailVoice: String
        get() = (overrides["contactDetailVoice"] as? (String)) ?: "语音通话"
    val contactDetailVideo: String
        get() = (overrides["contactDetailVideo"] as? (String)) ?: "视频通话"
    val contactDetailInfoSection: String
        get() = (overrides["contactDetailInfoSection"] as? (String)) ?: "资料"
    val contactDetailFlareId: String
        get() = (overrides["contactDetailFlareId"] as? (String)) ?: "Flare ID"
    val contactDetailRemark: String
        get() = (overrides["contactDetailRemark"] as? (String)) ?: "备注"
    val contactDetailDescription: String
        get() = (overrides["contactDetailDescription"] as? (String)) ?: "描述"
    val contactDetailStar: String
        get() = (overrides["contactDetailStar"] as? (String)) ?: "星标好友"
    val contactDetailNotSet: String
        get() = (overrides["contactDetailNotSet"] as? (String)) ?: "未设置"
    val contactDetailBlock: String
        get() = (overrides["contactDetailBlock"] as? (String)) ?: "加入黑名单"
    val contactDetailRemove: String
        get() = (overrides["contactDetailRemove"] as? (String)) ?: "删除好友"
    val conversationDetailsMessages: String
        get() = (overrides["conversationDetailsMessages"] as? (String)) ?: "消息"
    val conversationDetailsMute: String
        get() = (overrides["conversationDetailsMute"] as? (String)) ?: "免打扰"
    val conversationDetailsPin: String
        get() = (overrides["conversationDetailsPin"] as? (String)) ?: "置顶会话"
    val conversationDetailsMarkRead: String
        get() = (overrides["conversationDetailsMarkRead"] as? (String)) ?: "标为已读"
    val conversationDetailsMarkUnread: String
        get() = (overrides["conversationDetailsMarkUnread"] as? (String)) ?: "标为未读"
    val conversationDetailsSync: String
        get() = (overrides["conversationDetailsSync"] as? (String)) ?: "同步会话"
    val conversationDetailsArchive: String
        get() = (overrides["conversationDetailsArchive"] as? (String)) ?: "归档会话"
    val conversationDetailsUnarchive: String
        get() = (overrides["conversationDetailsUnarchive"] as? (String)) ?: "取消归档"
    val conversationDetailsClearHistory: String
        get() = (overrides["conversationDetailsClearHistory"] as? (String)) ?: "清空聊天记录"
    val conversationDetailsDelete: String
        get() = (overrides["conversationDetailsDelete"] as? (String)) ?: "删除会话"
    val profileEditorNickname: String
        get() = (overrides["profileEditorNickname"] as? (String)) ?: "昵称"
    val profileEditorNicknamePlaceholder: String
        get() = (overrides["profileEditorNicknamePlaceholder"] as? (String)) ?: "昵称"
    val profileEditorBio: String
        get() = (overrides["profileEditorBio"] as? (String)) ?: "个性签名"
    val profileEditorBioPlaceholder: String
        get() = (overrides["profileEditorBioPlaceholder"] as? (String)) ?: "介绍一下自己吧"
    val profileEditorSave: String
        get() = (overrides["profileEditorSave"] as? (String)) ?: "保存"
    // ProfileEditor：有改动没保存时的提示；ProfilePanel 宿主：「我」菜单没读全时的横幅
    val profileEditorUnsaved: String
        get() = (overrides["profileEditorUnsaved"] as? (String)) ?: "未保存修改"
    // DeviceSessions：有设备时的说明行与空态
    val deviceSessionsHint: String
        get() = (overrides["deviceSessionsHint"] as? (String)) ?: "管理已登录的设备。不认识的设备可以下线。"
    val deviceSessionsEmpty: String
        get() = (overrides["deviceSessionsEmpty"] as? (String)) ?: "暂无其他设备"
    val profilePanelMenuIncomplete: String
        get() = (overrides["profilePanelMenuIncomplete"] as? (String)) ?: "部分入口暂时未能加载，请重试。"
    // 下拉刷新（Web `listRefresh.*`）、群备注（Web `group.myRemarkName` / `remarkNamePlaceholder`）
    val listRefreshPull: String
        get() = (overrides["listRefreshPull"] as? (String)) ?: "下拉刷新"
    val listRefreshRelease: String
        get() = (overrides["listRefreshRelease"] as? (String)) ?: "松开刷新"
    val listRefreshRefreshing: String
        get() = (overrides["listRefreshRefreshing"] as? (String)) ?: "正在刷新"
    val groupDetailMyRemarkName: String
        get() = (overrides["groupDetailMyRemarkName"] as? (String)) ?: "群备注"
    val groupDetailRemarkPlaceholder: String
        get() = (overrides["groupDetailRemarkPlaceholder"] as? (String)) ?: "仅自己可见，留空清除"
    // 全局搜索页（Web `searchPanel` / `recentSearches` / `search.*`）
    val recentSearchesTitle: String
        get() = (overrides["recentSearchesTitle"] as? (String)) ?: "最近搜索"
    val recentSearchesClear: String
        get() = (overrides["recentSearchesClear"] as? (String)) ?: "清除"
    val recentSearchesClearLabel: String
        get() = (overrides["recentSearchesClearLabel"] as? (String)) ?: "清除最近搜索"
    val searchEmpty: String
        get() = (overrides["searchEmpty"] as? (String)) ?: "没有找到相关结果"
    val searchEmptyHint: String
        get() = (overrides["searchEmptyHint"] as? (String)) ?: "换个关键词试试"
    val searchSearching: String
        get() = (overrides["searchSearching"] as? (String)) ?: "正在搜索…"
    val searchViewMore: String
        get() = (overrides["searchViewMore"] as? (String)) ?: "查看更多"

    // 连接提示（ConnectionNotice）; en: "Connecting…" / "Syncing messages…" / "Switching connection…" / "Connection lost. Reconnecting…" / "No network. Reconnects when it is back." / "Service temporarily unavailable. Recovering…" / "Signed in on another device" / "Your sign-in has expired" / "Update the app to keep using it" / "Service suspended" / "Retrying in {n}s" / "Retry now" / "Sign in again" / "Update" / "Diagnose" / "Development mode"
    val connectionConnecting: String
        get() = (overrides["connectionConnecting"] as? (String)) ?: "正在连接…"
    val connectionSyncing: String
        get() = (overrides["connectionSyncing"] as? (String)) ?: "正在同步消息…"
    val connectionSwitching: String
        get() = (overrides["connectionSwitching"] as? (String)) ?: "正在切换线路…"
    val connectionReconnecting: String
        get() = (overrides["connectionReconnecting"] as? (String)) ?: "连接已断开，正在重连…"
    val connectionWaitingForNetwork: String
        get() = (overrides["connectionWaitingForNetwork"] as? (String)) ?: "网络不可用，恢复后会自动重连"
    val connectionServiceUnavailable: String
        get() = (overrides["connectionServiceUnavailable"] as? (String)) ?: "服务暂时不可用，正在自动恢复…"
    val connectionKicked: String
        get() = (overrides["connectionKicked"] as? (String)) ?: "已在其他设备登录"
    val connectionExpired: String
        get() = (overrides["connectionExpired"] as? (String)) ?: "登录已过期"
    val connectionUpgradeRequired: String
        get() = (overrides["connectionUpgradeRequired"] as? (String)) ?: "需要更新后才能继续使用"
    val connectionTenantUnavailable: String
        get() = (overrides["connectionTenantUnavailable"] as? (String)) ?: "服务已暂停"
    val connectionRetryIn: (Int) -> String
        get() = (overrides["connectionRetryIn"] as? ((Int) -> String)) ?: { "$it 秒后重试" }
    val connectionRetry: String
        get() = (overrides["connectionRetry"] as? (String)) ?: "立即重试"
    val connectionSignIn: String
        get() = (overrides["connectionSignIn"] as? (String)) ?: "重新登录"
    val connectionUpdate: String
        get() = (overrides["connectionUpdate"] as? (String)) ?: "立即更新"
    val connectionDiagnose: String
        get() = (overrides["connectionDiagnose"] as? (String)) ?: "诊断"
    val connectionDevelopmentMode: String
        get() = (overrides["connectionDevelopmentMode"] as? (String)) ?: "开发模式"

    // 线路诊断（AccessDiagnostics）
    val accessDiagnosticsTitle: String
        get() = (overrides["accessDiagnosticsTitle"] as? (String)) ?: "网络与线路"
    val accessDiagnosticsCurrent: String
        get() = (overrides["accessDiagnosticsCurrent"] as? (String)) ?: "当前线路"
    val accessDiagnosticsLines: String
        get() = (overrides["accessDiagnosticsLines"] as? (String)) ?: "全部线路"
    val accessDiagnosticsRecovery: String
        get() = (overrides["accessDiagnosticsRecovery"] as? (String)) ?: "恢复工具"
    val accessDiagnosticsAccessPoint: String
        get() = (overrides["accessDiagnosticsAccessPoint"] as? (String)) ?: "接入点"
    val accessDiagnosticsRegion: String
        get() = (overrides["accessDiagnosticsRegion"] as? (String)) ?: "区域"
    val accessDiagnosticsProtocol: String
        get() = (overrides["accessDiagnosticsProtocol"] as? (String)) ?: "协议"
    val accessDiagnosticsRtt: String
        get() = (overrides["accessDiagnosticsRtt"] as? (String)) ?: "延迟"
    val accessDiagnosticsSerial: String
        get() = (overrides["accessDiagnosticsSerial"] as? (String)) ?: "清单版本"
    val accessDiagnosticsSource: String
        get() = (overrides["accessDiagnosticsSource"] as? (String)) ?: "清单来源"
    val accessDiagnosticsManifest: String
        get() = (overrides["accessDiagnosticsManifest"] as? (String)) ?: "清单状态"
    val accessDiagnosticsReportedAccessPoint: String
        get() = (overrides["accessDiagnosticsReportedAccessPoint"] as? (String)) ?: "服务端报告的接入点"
    val accessDiagnosticsRecoveryRounds: String
        get() = (overrides["accessDiagnosticsRecoveryRounds"] as? (String)) ?: "已尝试恢复轮数"
    val accessDiagnosticsManifestValid: String
        get() = (overrides["accessDiagnosticsManifestValid"] as? (String)) ?: "有效"
    val accessDiagnosticsManifestStale: String
        get() = (overrides["accessDiagnosticsManifestStale"] as? (String)) ?: "已过期"
    val accessDiagnosticsManifestNone: String
        get() = (overrides["accessDiagnosticsManifestNone"] as? (String)) ?: "暂无清单"
    val accessDiagnosticsOn: String
        get() = (overrides["accessDiagnosticsOn"] as? (String)) ?: "开启"
    val accessDiagnosticsOff: String
        get() = (overrides["accessDiagnosticsOff"] as? (String)) ?: "关闭"
    val accessDiagnosticsRttGood: String
        get() = (overrides["accessDiagnosticsRttGood"] as? (String)) ?: "良好"
    val accessDiagnosticsRttFair: String
        get() = (overrides["accessDiagnosticsRttFair"] as? (String)) ?: "一般"
    val accessDiagnosticsRttPoor: String
        get() = (overrides["accessDiagnosticsRttPoor"] as? (String)) ?: "较差"
    val accessDiagnosticsSourceSeed: String
        get() = (overrides["accessDiagnosticsSourceSeed"] as? (String)) ?: "内置种子"
    val accessDiagnosticsSourceMirror: String
        get() = (overrides["accessDiagnosticsSourceMirror"] as? (String)) ?: "镜像"
    val accessDiagnosticsSourceRecovery: String
        get() = (overrides["accessDiagnosticsSourceRecovery"] as? (String)) ?: "恢复链接"
    val accessDiagnosticsSourceDevelopment: String
        get() = (overrides["accessDiagnosticsSourceDevelopment"] as? (String)) ?: "开发配置"
    val accessDiagnosticsSourceNone: String
        get() = (overrides["accessDiagnosticsSourceNone"] as? (String)) ?: "无"
    val accessDiagnosticsStatusActive: String
        get() = (overrides["accessDiagnosticsStatusActive"] as? (String)) ?: "可用"
    val accessDiagnosticsStatusDraining: String
        get() = (overrides["accessDiagnosticsStatusDraining"] as? (String)) ?: "即将下线"
    val accessDiagnosticsStatusDisabled: String
        get() = (overrides["accessDiagnosticsStatusDisabled"] as? (String)) ?: "已停用"
    val accessDiagnosticsStatusUnknown: String
        get() = (overrides["accessDiagnosticsStatusUnknown"] as? (String)) ?: "未知"
    val accessDiagnosticsBreakerOpen: String
        get() = (overrides["accessDiagnosticsBreakerOpen"] as? (String)) ?: "已熔断"
    val accessDiagnosticsBreakerHalfOpen: String
        get() = (overrides["accessDiagnosticsBreakerHalfOpen"] as? (String)) ?: "试探中"
    val accessDiagnosticsCurrentTag: String
        get() = (overrides["accessDiagnosticsCurrentTag"] as? (String)) ?: "当前"
    val accessDiagnosticsPinnedTag: String
        get() = (overrides["accessDiagnosticsPinnedTag"] as? (String)) ?: "已固定"
    val accessDiagnosticsPin: String
        get() = (overrides["accessDiagnosticsPin"] as? (String)) ?: "固定"
    val accessDiagnosticsUnpin: String
        get() = (overrides["accessDiagnosticsUnpin"] as? (String)) ?: "取消固定"
    val accessDiagnosticsNoLines: String
        get() = (overrides["accessDiagnosticsNoLines"] as? (String)) ?: "暂无可用线路"
    val accessDiagnosticsRefresh: String
        get() = (overrides["accessDiagnosticsRefresh"] as? (String)) ?: "立即刷新"
    val accessDiagnosticsExport: String
        get() = (overrides["accessDiagnosticsExport"] as? (String)) ?: "复制诊断"
    val accessDiagnosticsImport: String
        get() = (overrides["accessDiagnosticsImport"] as? (String)) ?: "导入"
    val accessDiagnosticsImportLabel: String
        get() = (overrides["accessDiagnosticsImportLabel"] as? (String)) ?: "导入恢复链接"
    val accessDiagnosticsImportPlaceholder: String
        get() = (overrides["accessDiagnosticsImportPlaceholder"] as? (String)) ?: "粘贴 flare-recover:// 链接"
    val accessDiagnosticsImportHint: String
        get() = (overrides["accessDiagnosticsImportHint"] as? (String)) ?: "线路一直无法恢复时，可向客服索取恢复链接。"
    val accessDiagnosticsHealthy: String
        get() = (overrides["accessDiagnosticsHealthy"] as? (String)) ?: "线路正常"
    val accessDiagnosticsNotConnected: String
        get() = (overrides["accessDiagnosticsNotConnected"] as? (String)) ?: "当前没有连接"
    val accessDiagnosticsAccessPointMismatch: String
        get() = (overrides["accessDiagnosticsAccessPointMismatch"] as? (String)) ?: "服务端报告的接入点与当前线路不一致，连接不受影响"
    val accessDiagnosticsManifestStaleNotice: String
        get() = (overrides["accessDiagnosticsManifestStaleNotice"] as? (String)) ?: "线路清单已过期，仍可连接，正在更新"
    val accessDiagnosticsRefreshAdopted: String
        get() = (overrides["accessDiagnosticsRefreshAdopted"] as? (String)) ?: "线路已更新"
    val accessDiagnosticsRefreshUpToDate: String
        get() = (overrides["accessDiagnosticsRefreshUpToDate"] as? (String)) ?: "线路已是最新"
    val accessDiagnosticsRefreshFailed: String
        get() = (overrides["accessDiagnosticsRefreshFailed"] as? (String)) ?: "暂时无法更新线路，稍后会自动重试"
    val accessDiagnosticsRefreshSkipped: String
        get() = (overrides["accessDiagnosticsRefreshSkipped"] as? (String)) ?: "开发模式下线路由配置决定"
    val accessDiagnosticsImportAdopted: String
        get() = (overrides["accessDiagnosticsImportAdopted"] as? (String)) ?: "恢复链接已导入，正在切换线路"
    val accessDiagnosticsImportUnchanged: String
        get() = (overrides["accessDiagnosticsImportUnchanged"] as? (String)) ?: "这条链接已经导入过"
    val accessDiagnosticsImportRollback: String
        get() = (overrides["accessDiagnosticsImportRollback"] as? (String)) ?: "这条链接比本机线路旧，不需要导入"
    val accessDiagnosticsImportExpired: String
        get() = (overrides["accessDiagnosticsImportExpired"] as? (String)) ?: "这条链接已过期，请重新获取"
    val accessDiagnosticsImportWrongApp: String
        get() = (overrides["accessDiagnosticsImportWrongApp"] as? (String)) ?: "这条链接不属于当前应用"
    val accessDiagnosticsImportDevelopmentMode: String
        get() = (overrides["accessDiagnosticsImportDevelopmentMode"] as? (String)) ?: "开发模式不使用恢复链接"
    val accessDiagnosticsImportUntrusted: String
        get() = (overrides["accessDiagnosticsImportUntrusted"] as? (String)) ?: "链接校验失败，请确认它来自官方渠道"
    val accessDiagnosticsImportMalformed: String
        get() = (overrides["accessDiagnosticsImportMalformed"] as? (String)) ?: "链接格式不正确，请完整复制后重试"
    val accessDiagnosticsImportRejected: String
        get() = (overrides["accessDiagnosticsImportRejected"] as? (String)) ?: "无法导入这条链接"
    val accessDiagnosticsExportCopied: String
        get() = (overrides["accessDiagnosticsExportCopied"] as? (String)) ?: "诊断信息已复制"
    val accessDiagnosticsExportFailed: String
        get() = (overrides["accessDiagnosticsExportFailed"] as? (String)) ?: "复制失败，请重试"
    val updatePromptTitleAvailable: String
        get() = (overrides["updatePromptTitleAvailable"] as? (String)) ?: "发现新版本"
    val updatePromptTitleRequired: String
        get() = (overrides["updatePromptTitleRequired"] as? (String)) ?: "需要更新"
    val updatePromptTitleMetered: String
        get() = (overrides["updatePromptTitleMetered"] as? (String)) ?: "使用计费网络下载？"
    val updatePromptTitleDownloading: String
        get() = (overrides["updatePromptTitleDownloading"] as? (String)) ?: "正在下载更新"
    val updatePromptTitleVerifying: String
        get() = (overrides["updatePromptTitleVerifying"] as? (String)) ?: "正在校验更新"
    val updatePromptTitleReady: String
        get() = (overrides["updatePromptTitleReady"] as? (String)) ?: "更新已就绪"
    val updatePromptTitleInstalling: String
        get() = (overrides["updatePromptTitleInstalling"] as? (String)) ?: "正在安装更新"
    val updatePromptTitleFailed: String
        get() = (overrides["updatePromptTitleFailed"] as? (String)) ?: "更新失败"
    val updatePromptVersion: String
        get() = (overrides["updatePromptVersion"] as? (String)) ?: "版本"
    val updatePromptNotes: String
        get() = (overrides["updatePromptNotes"] as? (String)) ?: "更新内容"
    val updatePromptMessageRequired: String
        get() = (overrides["updatePromptMessageRequired"] as? (String)) ?: "当前版本已停止支持，更新后才能继续使用。"
    val updatePromptMessageRequiredReadOnly: String
        get() = (overrides["updatePromptMessageRequiredReadOnly"] as? (String)) ?: "更新后才能发送消息，现在可以继续浏览本地内容。"
    val composerReadOnlyUpdate: String
        get() = (overrides["composerReadOnlyUpdate"] as? (String)) ?: "更新后才能发送消息"
    val composerEditingMessage: String
        get() = (overrides["composerEditingMessage"] as? (String)) ?: "编辑消息"
    val composerEditingPlaceholder: String
        get() = (overrides["composerEditingPlaceholder"] as? (String)) ?: "编辑这条消息"
    val composerCancelEdit: String
        get() = (overrides["composerCancelEdit"] as? (String)) ?: "取消编辑"
    val composerSaveEdit: String
        get() = (overrides["composerSaveEdit"] as? (String)) ?: "保存编辑"
    val composerAttachmentPreview: String
        get() = (overrides["composerAttachmentPreview"] as? (String)) ?: "发送附件"
    val updatePromptMessageMetered: String
        get() = (overrides["updatePromptMessageMetered"] as? (String)) ?: "当前是计费网络，这次下载约"
    val updatePromptMessageMeteredUnknown: String
        get() = (overrides["updatePromptMessageMeteredUnknown"] as? (String)) ?: "当前是计费网络，下载会消耗流量。"
    val updatePromptMessageReady: String
        get() = (overrides["updatePromptMessageReady"] as? (String)) ?: "重启后新版本生效，应用不会自动重启。"
    val updatePromptFailManifestUnavailable: String
        get() = (overrides["updatePromptFailManifestUnavailable"] as? (String)) ?: "暂时获取不到更新信息，请检查网络后重试。"
    val updatePromptFailManifestRejected: String
        get() = (overrides["updatePromptFailManifestRejected"] as? (String)) ?: "更新信息未通过校验。"
    val updatePromptFailNoArtifact: String
        get() = (overrides["updatePromptFailNoArtifact"] as? (String)) ?: "这个版本暂时没有适合本设备的安装包。"
    val updatePromptFailInsufficientSpace: String
        get() = (overrides["updatePromptFailInsufficientSpace"] as? (String)) ?: "存储空间不足，清理后重试。"
    val updatePromptFailDownload: String
        get() = (overrides["updatePromptFailDownload"] as? (String)) ?: "下载失败，请检查网络后重试。"
    val updatePromptFailHashMismatch: String
        get() = (overrides["updatePromptFailHashMismatch"] as? (String)) ?: "下载的文件未通过校验，请重试。"
    val updatePromptFailInstall: String
        get() = (overrides["updatePromptFailInstall"] as? (String)) ?: "安装失败，请重试。"
    val updatePromptFailSignatureMismatch: String
        get() = (overrides["updatePromptFailSignatureMismatch"] as? (String)) ?: "安装包签名不匹配，已停止安装。"
    val updatePromptFailDowngrade: String
        get() = (overrides["updatePromptFailDowngrade"] as? (String)) ?: "不能安装比当前更旧的版本。"
    val updatePromptFailNotSkippable: String
        get() = (overrides["updatePromptFailNotSkippable"] as? (String)) ?: "这个版本不能跳过。"
    val updatePromptFailUnknown: String
        get() = (overrides["updatePromptFailUnknown"] as? (String)) ?: "更新没有完成，请稍后重试。"
    val updatePromptContinueDownload: String
        get() = (overrides["updatePromptContinueDownload"] as? (String)) ?: "继续下载"
    val updatePromptRestart: String
        get() = (overrides["updatePromptRestart"] as? (String)) ?: "重启以完成更新"
    val updatePromptRetry: String
        get() = (overrides["updatePromptRetry"] as? (String)) ?: "重试"
    val updatePromptFallbackWebsite: String
        get() = (overrides["updatePromptFallbackWebsite"] as? (String)) ?: "前往官网下载"
    val updatePromptFallbackStore: String
        get() = (overrides["updatePromptFallbackStore"] as? (String)) ?: "前往应用商店"
    val updatePromptLater: String
        get() = (overrides["updatePromptLater"] as? (String)) ?: "稍后"
    val updatePromptBackground: String
        get() = (overrides["updatePromptBackground"] as? (String)) ?: "后台下载"
    val updatePromptSkip: String
        get() = (overrides["updatePromptSkip"] as? (String)) ?: "跳过此版本"
    val updatePromptContinueReadOnly: String
        get() = (overrides["updatePromptContinueReadOnly"] as? (String)) ?: "继续浏览"
    val progressBarLabel: String
        get() = (overrides["progressBarLabel"] as? (String)) ?: "进度"
    val progressBarLoading: String
        get() = (overrides["progressBarLoading"] as? (String)) ?: "进行中"
    val versionPanelTitle: String
        get() = (overrides["versionPanelTitle"] as? (String)) ?: "版本信息"
    val versionPanelVersion: String
        get() = (overrides["versionPanelVersion"] as? (String)) ?: "版本"
    val versionPanelBuild: String
        get() = (overrides["versionPanelBuild"] as? (String)) ?: "构建号"
    val versionPanelChannel: String
        get() = (overrides["versionPanelChannel"] as? (String)) ?: "渠道"
    val versionPanelChannelStable: String
        get() = (overrides["versionPanelChannelStable"] as? (String)) ?: "正式版"
    val versionPanelChannelBeta: String
        get() = (overrides["versionPanelChannelBeta"] as? (String)) ?: "测试版"
    val versionPanelChannelInternal: String
        get() = (overrides["versionPanelChannelInternal"] as? (String)) ?: "内部版"
    val versionPanelCheck: String
        get() = (overrides["versionPanelCheck"] as? (String)) ?: "检查更新"
    val versionPanelChecking: String
        get() = (overrides["versionPanelChecking"] as? (String)) ?: "正在检查…"
    val versionPanelUpToDate: String
        get() = (overrides["versionPanelUpToDate"] as? (String)) ?: "已是最新版本"
    val settingsRowBadge: String
        get() = (overrides["settingsRowBadge"] as? (String)) ?: "有新内容"

    // 会话头栏的添加 / 更多菜单按钮; en: "Add conversation actions" / "More conversation actions"
    val conversationHeaderAddActions: String
        get() = (overrides["conversationHeaderAddActions"] as? (String)) ?: "添加会话操作"
    val conversationHeaderMoreActions: String
        get() = (overrides["conversationHeaderMoreActions"] as? (String)) ?: "更多会话操作"

    // 群详情的全部成员面板; en: "Members ({count})" / "Search members" / "No matching members"
    val groupDetailMembersTitle: (Int) -> String
        get() = (overrides["groupDetailMembersTitle"] as? ((Int) -> String)) ?: { "群成员（$it）" }
    val groupDetailSearchMembers: String
        get() = (overrides["groupDetailSearchMembers"] as? (String)) ?: "搜索群成员"
    val groupDetailNoMatchingMembers: String
        get() = (overrides["groupDetailNoMatchingMembers"] as? (String)) ?: "没有匹配的群成员"

    // 会话头栏默认操作、成员数与在线状态（仍是该会话类型的英文默认标签时才替换）; en: "Search messages" / "Start audio call" / "Start video call" / "Add member" / "Share conversation" / "Conversation details" / "{count} members" / "Online" / "Offline" / "Busy" / "Away"
    val conversationHeaderSearch: String
        get() = (overrides["conversationHeaderSearch"] as? (String)) ?: "搜索消息"
    val conversationHeaderAudioCall: String
        get() = (overrides["conversationHeaderAudioCall"] as? (String)) ?: "发起语音通话"
    val conversationHeaderVideoCall: String
        get() = (overrides["conversationHeaderVideoCall"] as? (String)) ?: "发起视频通话"
    val conversationHeaderAddMember: String
        get() = (overrides["conversationHeaderAddMember"] as? (String)) ?: "添加成员"
    val conversationHeaderShare: String
        get() = (overrides["conversationHeaderShare"] as? (String)) ?: "分享会话"
    val conversationHeaderDetails: String
        get() = (overrides["conversationHeaderDetails"] as? (String)) ?: "会话详情"
    val conversationHeaderMemberCount: (Int) -> String
        get() = (overrides["conversationHeaderMemberCount"] as? ((Int) -> String)) ?: { "$it 位成员" }
    val presenceOnline: String
        get() = (overrides["presenceOnline"] as? (String)) ?: "在线"
    val presenceOffline: String
        get() = (overrides["presenceOffline"] as? (String)) ?: "离线"
    val presenceBusy: String
        get() = (overrides["presenceBusy"] as? (String)) ?: "忙碌"
    val presenceAway: String
        get() = (overrides["presenceAway"] as? (String)) ?: "离开"

    // 个人资料卡与圈子（资料卡的编辑入口、我的二维码、评论回复）; en: "{name}, edit profile" / "My QR code" / "replying to" / "Reply to {name}: {text}"
    val profilePanelEditProfile: (String) -> String
        get() = (overrides["profilePanelEditProfile"] as? ((String) -> String)) ?: { "$it，编辑资料" }
    val myQrCode: String
        get() = (overrides["myQrCode"] as? (String)) ?: "我的二维码"
    val momentReplyTo: String
        get() = (overrides["momentReplyTo"] as? (String)) ?: "回复"
    val momentReplyToComment: (String, String) -> String
        get() = (overrides["momentReplyToComment"] as? ((String, String) -> String)) ?: { name, text -> "回复 $name：$text" }

    // 个人中心默认入口（收藏、圈子、设置）; en: "Favorites" / "Moments" / "Settings"
    val favorites: String
        get() = (overrides["favorites"] as? (String)) ?: "收藏"
    val moments: String
        get() = (overrides["moments"] as? (String)) ?: "圈子"
    val settings: String
        get() = (overrides["settings"] as? (String)) ?: "设置"

    // 主题模式的三个选项，宿主的设置页画（`spec/theme-mode-vectors.json`）; en: "System" / "Light" / "Dark"
    val themeSystem: String
        get() = (overrides["themeSystem"] as? (String)) ?: "跟随系统"
    val themeLight: String
        get() = (overrides["themeLight"] as? (String)) ?: "浅色"
    val themeDark: String
        get() = (overrides["themeDark"] as? (String)) ?: "深色"

    // 密码框的显隐键（`Input(revealable = true)`）; en: "Show password" / "Hide password"
    val inputReveal: String
        get() = (overrides["inputReveal"] as? (String)) ?: "显示密码"
    val inputHide: String
        get() = (overrides["inputHide"] as? (String)) ?: "隐藏密码"

    // 回到最新消息的按钮（下方没有新消息时的读屏名；有新消息时读 newMessages）; en: "Back to latest"
    val scrollToLatest: String
        get() = (overrides["scrollToLatest"] as? (String)) ?: "回到最新"

    // 应用壳默认导航（flareDefaultIMNavigation / flareDefaultContactNavigation）；
    // en: "Chats" / "Contacts" / "Profile" / "Friends" / "Groups" / "New Friends"（收藏用 favorites）
    val navigationChats: String
        get() = (overrides["navigationChats"] as? (String)) ?: "消息"
    val navigationContacts: String
        get() = (overrides["navigationContacts"] as? (String)) ?: "通讯录"
    val navigationProfile: String
        get() = (overrides["navigationProfile"] as? (String)) ?: "我"
    val navigationFriends: String
        get() = (overrides["navigationFriends"] as? (String)) ?: "好友"
    val navigationGroups: String
        get() = (overrides["navigationGroups"] as? (String)) ?: "群聊"
    val navigationNewFriends: String
        get() = (overrides["navigationNewFriends"] as? (String)) ?: "新的朋友"

    // 插件视图、表单与详情面板（PluginView / PluginForm / PluginDetailSheet）。{count}、{time}、{n} 由组件替换；
    // 时间格式的令牌：y 年、M 月、MMM 英文月份缩写、d 日、HH 时、mm 分，其余原样输出，Year 版用于非今年的时间。
    // locationOsmAttribution 是静态地图上 OpenStreetMap 的署名（ODbL），各语言相同。loading 是转圈的读屏名。
    val pluginViewSubmit: String
        get() = (overrides["pluginViewSubmit"] as? (String)) ?: "提交"
    val pluginViewCopyReference: String
        get() = (overrides["pluginViewCopyReference"] as? (String)) ?: "复制{label}"
    val pluginViewEnded: String
        get() = (overrides["pluginViewEnded"] as? (String)) ?: "已结束"
    val pluginViewDeadlinePassed: String
        get() = (overrides["pluginViewDeadlinePassed"] as? (String)) ?: "已截止"
    val pluginViewSeeAll: String
        get() = (overrides["pluginViewSeeAll"] as? (String)) ?: "查看全部（{count}）"
    val pluginViewDetail: String
        get() = (overrides["pluginViewDetail"] as? (String)) ?: "查看详情"
    val pluginViewVotes: String
        get() = (overrides["pluginViewVotes"] as? (String)) ?: "{count} 票"
    val pluginViewRemaining: String
        get() = (overrides["pluginViewRemaining"] as? (String)) ?: "剩余 {time}"
    val pluginViewDateTimeFormat: String
        get() = (overrides["pluginViewDateTimeFormat"] as? (String)) ?: "M月d日 HH:mm"
    val pluginViewDateTimeYearFormat: String
        get() = (overrides["pluginViewDateTimeYearFormat"] as? (String)) ?: "y年M月d日 HH:mm"
    val pluginFormRequired: String
        get() = (overrides["pluginFormRequired"] as? (String)) ?: "必填"
    val pluginFormTooLong: String
        get() = (overrides["pluginFormTooLong"] as? (String)) ?: "超出长度"
    val pluginFormOutOfRange: String
        get() = (overrides["pluginFormOutOfRange"] as? (String)) ?: "超出范围"
    val pluginFormTooFewItems: String
        get() = (overrides["pluginFormTooFewItems"] as? (String)) ?: "至少 {n} 项"
    val pluginFormTooManyItems: String
        get() = (overrides["pluginFormTooManyItems"] as? (String)) ?: "最多 {n} 项"
    val pluginFormDuplicateItem: String
        get() = (overrides["pluginFormDuplicateItem"] as? (String)) ?: "不能重复"
    val pluginFileChoose: String
        get() = (overrides["pluginFileChoose"] as? (String)) ?: "选择文件"
    val pluginFileSelected: String
        get() = (overrides["pluginFileSelected"] as? (String)) ?: "等待上传完成"
    val pluginFileUploading: String
        get() = (overrides["pluginFileUploading"] as? (String)) ?: "上传中"
    val pluginFileUploaded: String
        get() = (overrides["pluginFileUploaded"] as? (String)) ?: "上传完成"
    val pluginFileRejected: String
        get() = (overrides["pluginFileRejected"] as? (String)) ?: "请选择符合格式与大小限制的文件"
    val pluginFileFailed: String
        get() = (overrides["pluginFileFailed"] as? (String)) ?: "上传未完成，请重试或重新选择"
    val pluginFileReplace: String
        get() = (overrides["pluginFileReplace"] as? (String)) ?: "更换文件"
    val pluginFileRemove: String
        get() = (overrides["pluginFileRemove"] as? (String)) ?: "移除文件"
    val pluginFilePreview: String
        get() = (overrides["pluginFilePreview"] as? (String)) ?: "查看文件"
    val pluginFormInvalid: String
        get() = (overrides["pluginFormInvalid"] as? (String)) ?: "格式不正确"
    val locationOsmAttribution: String
        get() = (overrides["locationOsmAttribution"] as? (String)) ?: "© OpenStreetMap contributors"
    val loading: String
        get() = (overrides["loading"] as? (String)) ?: "加载中"
    val selectDate: String
        get() = (overrides["selectDate"] as? (String)) ?: "选择日期"
    val selectTime: String
        get() = (overrides["selectTime"] as? (String)) ?: "选择时间"

    // 消息表面、元信息、回执；插件视图 v2；红包第五版（2026-10-22）
    // 群聊本人消息的已读摘要：{count} 为未读人数（spec/message-receipt-vectors.json）
    val messageReadSummaryUnread: String
        get() = (overrides["messageReadSummaryUnread"] as? String) ?: "{count} 人未读"
    val messageReadSummaryAllRead: String
        get() = (overrides["messageReadSummaryAllRead"] as? String) ?: "全部已读"
    // 卡片与裸媒体下方的失败重试键（spec/message-meta-placement-vectors.json）
    val messageSendFailedRetry: String
        get() = (overrides["messageSendFailedRetry"] as? String) ?: "发送失败，重试"
    // 已删除消息的居中提示行
    val messageDeleted: String
        get() = (overrides["messageDeleted"] as? String) ?: "消息已删除"
    // 文件大小；{n} 按 Kit locale 格式化
    val fileSizeBytes: String
        get() = (overrides["fileSizeBytes"] as? String) ?: "{n} B"
    val fileSizeKilobytes: String
        get() = (overrides["fileSizeKilobytes"] as? String) ?: "{n} KB"
    val fileSizeMegabytes: String
        get() = (overrides["fileSizeMegabytes"] as? String) ?: "{n} MB"
    val fileSizeGigabytes: String
        get() = (overrides["fileSizeGigabytes"] as? String) ?: "{n} GB"
    // 插件卡片 ⋯ 菜单键的读屏名
    val pluginViewMore: String
        get() = (overrides["pluginViewMore"] as? String) ?: "更多操作"
    val pluginViewUnknownStatus: String
        get() = (overrides["pluginViewUnknownStatus"] as? String) ?: "未知状态"
    val pluginViewOffline: String
        get() = (overrides["pluginViewOffline"] as? String) ?: "网络不可用，显示的是上次读取的内容"
    val pluginViewAvailableOnline: String
        get() = (overrides["pluginViewAvailableOnline"] as? String) ?: "联网后可用"
    val pluginViewLoadFailedTitle: String
        get() = (overrides["pluginViewLoadFailedTitle"] as? String) ?: "没有读到内容"
    val pluginViewNoOptions: String
        get() = (overrides["pluginViewNoOptions"] as? String) ?: "暂无可选项"
    val pluginViewNoOptionsHelp: String
        get() = (overrides["pluginViewNoOptionsHelp"] as? String) ?: "暂时无法选择，请稍后再试"
    val pluginViewUploading: String
        get() = (overrides["pluginViewUploading"] as? String) ?: "正在上传 {done}/{total}"
    val pluginViewGroupCommon: String
        get() = (overrides["pluginViewGroupCommon"] as? String) ?: "常用"
    val pluginViewGroupRecords: String
        get() = (overrides["pluginViewGroupRecords"] as? String) ?: "记录与设置"
    val pluginViewDone: String
        get() = (overrides["pluginViewDone"] as? String) ?: "完成"
    val pluginViewEndOfList: String
        get() = (overrides["pluginViewEndOfList"] as? String) ?: "没有更多了"
    val pluginViewReferences: String
        get() = (overrides["pluginViewReferences"] as? String) ?: "单号与凭据"
    val pluginViewFilterEmpty: String
        get() = (overrides["pluginViewFilterEmpty"] as? String) ?: "这个筛选下没有记录"
    val pluginViewClearFilter: String
        get() = (overrides["pluginViewClearFilter"] as? String) ?: "清除筛选"
    // 插件页面宿主（FlarePluginPage）页头的刷新键，指针设备上代替下拉刷新
    val pluginPageRefresh: String
        get() = (overrides["pluginPageRefresh"] as? String) ?: "刷新"
    // 分组名单里当前用户的标识
    val pluginViewMe: String
        get() = (overrides["pluginViewMe"] as? String) ?: "我"
    // 多选上限提示，排在 choices 页脚最前；{n} 为上限（spec/plugin-view-vectors.json rules.maxSelections）
    val pluginViewMaxSelections: String
        get() = (overrides["pluginViewMaxSelections"] as? String) ?: "最多选 {n} 项"
    // 插件页面筛选标签的第一项（rules.pageFilters）
    val pluginViewAll: String
        get() = (overrides["pluginViewAll"] as? String) ?: "全部"
    // 插件页面行列表的空态、没有原因的不可用页面（rules.pageRows、rules.page）
    val accountTransactions: String
        get() = (overrides["accountTransactions"] as? String) ?: "交易记录"
    val accountEmpty: String
        get() = (overrides["accountEmpty"] as? String) ?: "暂无交易记录"
    val accountEmptyDescription: String
        get() = (overrides["accountEmptyDescription"] as? String) ?: "收支明细会显示在这里"
    val accountInformation: String
        get() = (overrides["accountInformation"] as? String) ?: "账户说明与规则"
    val accountOtherWallets: String
        get() = (overrides["accountOtherWallets"] as? String) ?: "其他钱包"
    val accountEntryDetails: String
        get() = (overrides["accountEntryDetails"] as? String) ?: "交易详情"
    val accountEntryId: String
        get() = (overrides["accountEntryId"] as? String) ?: "记录编号"
    val accountType: String
        get() = (overrides["accountType"] as? String) ?: "类型"
    val accountToday: String
        get() = (overrides["accountToday"] as? String) ?: "今天"
    val accountYesterday: String
        get() = (overrides["accountYesterday"] as? String) ?: "昨天"
    val walletSetupTitle: String
        get() = (overrides["walletSetupTitle"] as? String) ?: "开通钱包"
    val walletSetupBody: String
        get() = (overrides["walletSetupBody"] as? String) ?: "开通后可充值、提现、收付款和查看账单"
    val realnamePhotosNeeded: String
        get() = (overrides["realnamePhotosNeeded"] as? String) ?: "还差 {count} 张照片"
    val realnamePhotosNeededOne: String
        get() = (overrides["realnamePhotosNeededOne"] as? String) ?: "还差 {count} 张照片"
    val accountOtherEntries: String
        get() = (overrides["accountOtherEntries"] as? String) ?: "其他记录"
    val accountShowBalance: String
        get() = (overrides["accountShowBalance"] as? String) ?: "显示余额"
    val accountHideBalance: String
        get() = (overrides["accountHideBalance"] as? String) ?: "隐藏余额"
    val accountBalanceHidden: String
        get() = (overrides["accountBalanceHidden"] as? String) ?: "余额已隐藏"
    val accountDayFormat: String
        get() = (overrides["accountDayFormat"] as? String) ?: "M月d日"
    val accountDayYearFormat: String
        get() = (overrides["accountDayYearFormat"] as? String) ?: "y年M月d日"
    val pluginViewEmpty: String
        get() = (overrides["pluginViewEmpty"] as? String) ?: "暂无记录"
    val pluginViewLoading: String
        get() = (overrides["pluginViewLoading"] as? String) ?: "正在加载"
    val pluginViewLoadMore: String
        get() = (overrides["pluginViewLoadMore"] as? String) ?: "加载更多"
    val pluginFormMoneyRange: String
        get() = (overrides["pluginFormMoneyRange"] as? String) ?: "金额范围：{min}–{max} {currency}"
    val pluginViewStepPosition: String
        get() = (overrides["pluginViewStepPosition"] as? String) ?: "第 {index} 步，共 {count} 步"
    // ResolvedPluginView.unavailableReason 的文案（spec/plugin-view-vectors.json unavailableReasons）
    val pluginViewUnavailableDisabled: String
        get() = (overrides["pluginViewUnavailableDisabled"] as? String) ?: "插件已停用"
    val pluginViewUnavailableNotInstalled: String
        get() = (overrides["pluginViewUnavailableNotInstalled"] as? String) ?: "插件未安装"
    val pluginViewUnavailableNoPermission: String
        get() = (overrides["pluginViewUnavailableNoPermission"] as? String) ?: "没有使用该插件的权限"
    val pluginViewUnavailableUnsupportedPlatform: String
        get() = (overrides["pluginViewUnavailableUnsupportedPlatform"] as? String) ?: "该插件不支持此设备"
    val pluginViewUnavailableIncompatibleVersion: String
        get() = (overrides["pluginViewUnavailableIncompatibleVersion"] as? String) ?: "请更新应用后查看"
    val pluginViewUnavailableCatalogUnreachable: String
        get() = (overrides["pluginViewUnavailableCatalogUnreachable"] as? String) ?: "暂时无法加载，请稍后再试"
    val pluginViewUnavailableUnboundCopy: String
        get() = (overrides["pluginViewUnavailableUnboundCopy"] as? String) ?: "副本，仅供查看"
    // Vocabulary 2: the upgrade notice, the new blocks' copy, the count and duration formats, image and document inputs.
    val pluginViewUnavailableUpgradeRequired: String
        get() = (overrides["pluginViewUnavailableUpgradeRequired"] as? String) ?: "更新应用后查看"
    val pluginUpgradeAction: String
        get() = (overrides["pluginUpgradeAction"] as? String) ?: "去更新"
    val pluginUpgradeNotAvailable: String
        get() = (overrides["pluginUpgradeNotAvailable"] as? String) ?: "当前版本暂不支持，新版本发布后可用"
    val pluginUpgradeBadge: String
        get() = (overrides["pluginUpgradeBadge"] as? String) ?: "需更新"
    val pluginUpgradeTitle: String
        get() = (overrides["pluginUpgradeTitle"] as? String) ?: "需要更新应用"
    val pluginUpgradeDescription: String
        get() = (overrides["pluginUpgradeDescription"] as? String) ?: "此内容需要更新到新版本后才能使用"
    val pluginViewQrExpired: String
        get() = (overrides["pluginViewQrExpired"] as? String) ?: "二维码已失效"
    val pluginViewQrRefresh: String
        get() = (overrides["pluginViewQrRefresh"] as? String) ?: "刷新二维码"
    val pluginViewStepPending: String
        get() = (overrides["pluginViewStepPending"] as? String) ?: "未开始"
    val pluginViewStepCurrent: String
        get() = (overrides["pluginViewStepCurrent"] as? String) ?: "进行中"
    val pluginViewStepDone: String
        get() = (overrides["pluginViewStepDone"] as? String) ?: "已完成"
    val pluginViewStepFailed: String
        get() = (overrides["pluginViewStepFailed"] as? String) ?: "未通过"
    val pluginViewTrendUp: String
        get() = (overrides["pluginViewTrendUp"] as? String) ?: "上升"
    val pluginViewTrendDown: String
        get() = (overrides["pluginViewTrendDown"] as? String) ?: "下降"
    val pluginViewTrendFlat: String
        get() = (overrides["pluginViewTrendFlat"] as? String) ?: "持平"
    val pluginViewImageUnavailable: String
        get() = (overrides["pluginViewImageUnavailable"] as? String) ?: "图片无法显示"
    val pluginFormatSeconds: String
        get() = (overrides["pluginFormatSeconds"] as? String) ?: "{n} 秒"
    val pluginFormatCountUnits: String
        get() = (overrides["pluginFormatCountUnits"] as? String) ?: "4:万|8:亿"
    val pluginFormChooseImage: String
        get() = (overrides["pluginFormChooseImage"] as? String) ?: "选择图片"
    val pluginFormCaptureDocument: String
        get() = (overrides["pluginFormCaptureDocument"] as? String) ?: "拍摄证件"
    val pluginFormDocumentFront: String
        get() = (overrides["pluginFormDocumentFront"] as? String) ?: "证件正面"
    val pluginFormDocumentBack: String
        get() = (overrides["pluginFormDocumentBack"] as? String) ?: "证件反面"
    val pluginFormDocumentHolding: String
        get() = (overrides["pluginFormDocumentHolding"] as? String) ?: "手持证件"
    val capabilityConsentTitle: String
        get() = (overrides["capabilityConsentTitle"] as? String) ?: "「{plugin}」想要使用"
    val capabilityConsentPurpose: String
        get() = (overrides["capabilityConsentPurpose"] as? String) ?: "用途"
    val capabilityConsentAllowOnce: String
        get() = (overrides["capabilityConsentAllowOnce"] as? String) ?: "仅本次允许"
    val capabilityConsentAllowAlways: String
        get() = (overrides["capabilityConsentAllowAlways"] as? String) ?: "始终允许"
    val capabilityConsentDeny: String
        get() = (overrides["capabilityConsentDeny"] as? String) ?: "不允许"
    val capabilityConsentNote: String
        get() = (overrides["capabilityConsentNote"] as? String) ?: "可以随时在设置里撤销授权"
    val capabilityDocumentCapture: String
        get() = (overrides["capabilityDocumentCapture"] as? String) ?: "相机，用于拍摄证件"
    val capabilityPaymentConfirmation: String
        get() = (overrides["capabilityPaymentConfirmation"] as? String) ?: "付款，每次付款都需你确认"
    val capabilityLocationCoarse: String
        get() = (overrides["capabilityLocationCoarse"] as? String) ?: "你的大致位置（仅本次）"
    val capabilityLocationFine: String
        get() = (overrides["capabilityLocationFine"] as? String) ?: "你的精确位置（仅本次）"
    // 插件 Web 包宿主（设计 8.4）与桥错误码（8.6）
    val pluginBundleOpening: String
        get() = (overrides["pluginBundleOpening"] as? String) ?: "正在打开…"
    val pluginBundleUnavailable: String
        get() = (overrides["pluginBundleUnavailable"] as? String) ?: "页面暂时无法打开"
    val pluginBundleCrashed: String
        get() = (overrides["pluginBundleCrashed"] as? String) ?: "页面意外停止"
    val pluginBundleCrashedHint: String
        get() = (overrides["pluginBundleCrashedHint"] as? String) ?: "重新加载后可以继续使用"
    val pluginBundleReload: String
        get() = (overrides["pluginBundleReload"] as? String) ?: "重新加载"
    val pluginBundleClosed: String
        get() = (overrides["pluginBundleClosed"] as? String) ?: "页面已关闭"
    val pluginBundleExternalTitle: String
        get() = (overrides["pluginBundleExternalTitle"] as? String) ?: "打开外部链接"
    val pluginBundleExternalMessage: String
        get() = (overrides["pluginBundleExternalMessage"] as? String) ?: "将在浏览器中打开以下地址，请确认来源可信。"
    val pluginBundleExternalOpen: String
        get() = (overrides["pluginBundleExternalOpen"] as? String) ?: "打开"
    val pluginBundleCopied: String
        get() = (overrides["pluginBundleCopied"] as? String) ?: "已复制"
    val pluginBridgeErrorInvalidEnvelope: String
        get() = (overrides["pluginBridgeErrorInvalidEnvelope"] as? String) ?: "请求格式不正确"
    val pluginBridgeErrorUnsupportedBridge: String
        get() = (overrides["pluginBridgeErrorUnsupportedBridge"] as? String) ?: "当前版本不支持该页面"
    val pluginBridgeErrorNotReady: String
        get() = (overrides["pluginBridgeErrorNotReady"] as? String) ?: "页面还没准备好"
    val pluginBridgeErrorMethodNotFound: String
        get() = (overrides["pluginBridgeErrorMethodNotFound"] as? String) ?: "不支持该操作"
    val pluginBridgeErrorInvalidParams: String
        get() = (overrides["pluginBridgeErrorInvalidParams"] as? String) ?: "请求参数不正确"
    val pluginBridgeErrorPayloadTooLarge: String
        get() = (overrides["pluginBridgeErrorPayloadTooLarge"] as? String) ?: "请求内容过大"
    val pluginBridgeErrorPermissionDenied: String
        get() = (overrides["pluginBridgeErrorPermissionDenied"] as? String) ?: "没有权限执行该操作"
    val pluginBridgeErrorRateLimited: String
        get() = (overrides["pluginBridgeErrorRateLimited"] as? String) ?: "操作太频繁，请稍后再试"
    val pluginBridgeErrorCancelled: String
        get() = (overrides["pluginBridgeErrorCancelled"] as? String) ?: "已取消"
    val pluginBridgeErrorGestureRequired: String
        get() = (overrides["pluginBridgeErrorGestureRequired"] as? String) ?: "请先点按页面再试"
    val pluginBridgeErrorQuotaExceeded: String
        get() = (overrides["pluginBridgeErrorQuotaExceeded"] as? String) ?: "存储空间已满"
    val pluginBridgeErrorNotFound: String
        get() = (overrides["pluginBridgeErrorNotFound"] as? String) ?: "找不到要打开的内容"
    val pluginBridgeErrorUnavailable: String
        get() = (overrides["pluginBridgeErrorUnavailable"] as? String) ?: "暂时不可用，请稍后再试"
    val pluginBridgeErrorTimeout: String
        get() = (overrides["pluginBridgeErrorTimeout"] as? String) ?: "请求超时，请重试"
    val pluginBridgeErrorOperationFailed: String
        get() = (overrides["pluginBridgeErrorOperationFailed"] as? String) ?: "操作失败"
    val pluginBridgeErrorRevoked: String
        get() = (overrides["pluginBridgeErrorRevoked"] as? String) ?: "页面已被停用"
    val pluginBridgeErrorInternal: String
        get() = (overrides["pluginBridgeErrorInternal"] as? String) ?: "出现问题，请稍后再试"
    val capabilityCamera: String
        get() = (overrides["capabilityCamera"] as? String) ?: "相机"
    val capabilityMicrophone: String
        get() = (overrides["capabilityMicrophone"] as? String) ?: "麦克风"
    val capabilityRtcSession: String
        get() = (overrides["capabilityRtcSession"] as? String) ?: "语音和视频通话"
    val capabilityGeneric: String
        get() = (overrides["capabilityGeneric"] as? String) ?: "设备上的一项能力"
    val documentCaptureHintFront: String
        get() = (overrides["documentCaptureHintFront"] as? String) ?: "将证件人像面放入框内"
    val documentCaptureHintBack: String
        get() = (overrides["documentCaptureHintBack"] as? String) ?: "将证件国徽面放入框内"
    val documentCaptureHintHolding: String
        get() = (overrides["documentCaptureHintHolding"] as? String) ?: "手持证件，人脸与证件都要清晰"
    val documentCaptureShoot: String
        get() = (overrides["documentCaptureShoot"] as? String) ?: "拍摄"
    val documentCaptureRetake: String
        get() = (overrides["documentCaptureRetake"] as? String) ?: "重拍"
    val documentCaptureUse: String
        get() = (overrides["documentCaptureUse"] as? String) ?: "使用照片"
    val documentCaptureHintGlare: String
        get() = (overrides["documentCaptureHintGlare"] as? String) ?: "避免反光和遮挡"
    val documentSlotTapToCapture: String
        get() = (overrides["documentSlotTapToCapture"] as? String) ?: "点击拍摄"
    val documentSlotUploadFailed: String
        get() = (overrides["documentSlotUploadFailed"] as? String) ?: "上传失败，点按重试"
    val documentSlotUploading: String
        get() = (overrides["documentSlotUploading"] as? String) ?: "正在上传 {percent}%"
    val documentSlotCaptured: String
        get() = (overrides["documentSlotCaptured"] as? String) ?: "已拍摄"
    val documentSlotCapturedRetake: String
        get() = (overrides["documentSlotCapturedRetake"] as? String) ?: "已拍摄，点按重拍"
    val documentCaptureFromAlbum: String
        get() = (overrides["documentCaptureFromAlbum"] as? String) ?: "相册"
    val documentCaptureProcessing: String
        get() = (overrides["documentCaptureProcessing"] as? String) ?: "正在处理"
    val documentCaptureCameraUnavailable: String
        get() = (overrides["documentCaptureCameraUnavailable"] as? String) ?: "无法使用相机，可从相册选择"
    val documentCaptureTooLarge: String
        get() = (overrides["documentCaptureTooLarge"] as? String) ?: "照片超过 5 MB，请换一张"
    val documentCaptureFailed: String
        get() = (overrides["documentCaptureFailed"] as? String) ?: "没有处理成功，请重拍"
    val documentCaptureFormat: String
        get() = (overrides["documentCaptureFormat"] as? String) ?: "只支持 JPG 和 PNG"
    val documentCaptureNotAccepted: String
        get() = (overrides["documentCaptureNotAccepted"] as? String) ?: "这里不接受照片，请联系服务提供方"
    val paymentConfirmationTitle: String
        get() = (overrides["paymentConfirmationTitle"] as? String) ?: "确认付款"
    val paymentConfirmationPayee: String
        get() = (overrides["paymentConfirmationPayee"] as? String) ?: "收款方"
    val paymentConfirmationItem: String
        get() = (overrides["paymentConfirmationItem"] as? String) ?: "付款说明"
    val paymentConfirmationOrder: String
        get() = (overrides["paymentConfirmationOrder"] as? String) ?: "订单号"
    val paymentConfirmationRequestedBy: String
        get() = (overrides["paymentConfirmationRequestedBy"] as? String) ?: "由「{plugin}」发起"
    val paymentConfirmationExpiresIn: String
        get() = (overrides["paymentConfirmationExpiresIn"] as? String) ?: "{time} 内有效"
    val paymentConfirmationExpired: String
        get() = (overrides["paymentConfirmationExpired"] as? String) ?: "付款已过期"
    val paymentConfirmationInvalid: String
        get() = (overrides["paymentConfirmationInvalid"] as? String) ?: "订单金额无法识别，不能付款"
    val paymentConfirmationConfirm: String
        get() = (overrides["paymentConfirmationConfirm"] as? String) ?: "确认付款"
    val paymentConfirmationVerifying: String
        get() = (overrides["paymentConfirmationVerifying"] as? String) ?: "正在验证身份…"
    val paymentConfirmationInsufficient: String
        get() = (overrides["paymentConfirmationInsufficient"] as? String) ?: "余额不足，还差 {amount}"
    val paymentConfirmationTopUp: String
        get() = (overrides["paymentConfirmationTopUp"] as? String) ?: "去充值"
    val paymentConfirmationStartAgain: String
        get() = (overrides["paymentConfirmationStartAgain"] as? String) ?: "重新发起"
    val pinInputProgress: String
        get() = (overrides["pinInputProgress"] as? String) ?: "{label}，已输入 {count} 位"
    val pluginProtectedMediaReason: String
        get() = (overrides["pluginProtectedMediaReason"] as? String) ?: "查看原因"
    val pluginProtectedMediaNotice: String
        get() = (overrides["pluginProtectedMediaNotice"] as? String) ?: "查看受保护材料需要说明原因，操作会留下审计记录。"
    val pluginProtectedMediaOwnNotice: String
        get() = (overrides["pluginProtectedMediaOwnNotice"] as? String) ?: "仅你本人可查看，图片不会保存到设备。"
    val pluginProtectedMediaView: String
        get() = (overrides["pluginProtectedMediaView"] as? String) ?: "查看"
    val pluginProtectedMediaTapToView: String
        get() = (overrides["pluginProtectedMediaTapToView"] as? String) ?: "{label}，点按查看"
    val pluginProtectedMediaHide: String
        get() = (overrides["pluginProtectedMediaHide"] as? String) ?: "隐藏"
    val pluginProtectedMediaUnavailable: String
        get() = (overrides["pluginProtectedMediaUnavailable"] as? String) ?: "无法显示，请重试"
    val pluginProtectedMediaNotPreviewable: String
        get() = (overrides["pluginProtectedMediaNotPreviewable"] as? String) ?: "此类文件不能在这里预览"
    val pluginLocationLocate: String
        get() = (overrides["pluginLocationLocate"] as? String) ?: "获取位置"
    val pluginLocationRelocate: String
        get() = (overrides["pluginLocationRelocate"] as? String) ?: "重新获取"
    val pluginLocationClear: String
        get() = (overrides["pluginLocationClear"] as? String) ?: "清除"
    val pluginLocationLocating: String
        get() = (overrides["pluginLocationLocating"] as? String) ?: "正在获取位置"
    val pluginLocationEmpty: String
        get() = (overrides["pluginLocationEmpty"] as? String) ?: "尚未获取位置"
    val pluginLocationCoarse: String
        get() = (overrides["pluginLocationCoarse"] as? String) ?: "大致位置"
    val pluginLocationFine: String
        get() = (overrides["pluginLocationFine"] as? String) ?: "精确位置"
    val pluginLocationAccuracy: String
        get() = (overrides["pluginLocationAccuracy"] as? String) ?: "精度约 {m} 米"
    // 红包第五版卡片与详情（spec/red-packet-vectors.json）
    val packetView: String
        get() = (overrides["packetView"] as? String) ?: "查看红包"
    val packetRefunded: String
        get() = (overrides["packetRefunded"] as? String) ?: "已退回"
    val packetBadgeLucky: String
        get() = (overrides["packetBadgeLucky"] as? String) ?: "拼手气"
    val packetBadgeLuckyShort: String
        get() = (overrides["packetBadgeLuckyShort"] as? String) ?: "拼"
    val packetBadgeExclusive: String
        get() = (overrides["packetBadgeExclusive"] as? String) ?: "专属"
    val packetForRecipient: String
        get() = (overrides["packetForRecipient"] as? String) ?: "给 {name}"
    val packetNotEligibleName: String
        get() = (overrides["packetNotEligibleName"] as? String) ?: "仅 {name} 可领取"
    val packetDeposited: String
        get() = (overrides["packetDeposited"] as? String) ?: "已存入钱包"
    val packetSummarySender: String
        get() = (overrides["packetSummarySender"] as? String) ?: "已领取 {claimed}/{shares} 个，共 {claimedMoney}/{totalMoney}"
    val packetSummaryCompleted: String
        get() = (overrides["packetSummaryCompleted"] as? String) ?: "{shares} 个红包共 {totalMoney}，{duration}被抢光"
    val packetSummaryCount: String
        get() = (overrides["packetSummaryCount"] as? String) ?: "已领取 {claimed}/{shares} 个"
    val packetRefundAt: String
        get() = (overrides["packetRefundAt"] as? String) ?: "未领取部分将于 {time} 退回"
    val packetRefundedNote: String
        get() = (overrides["packetRefundedNote"] as? String) ?: "已退回 {money} · {time}"
    val packetDurationSeconds: String
        get() = (overrides["packetDurationSeconds"] as? String) ?: "{n} 秒"
    val packetDurationMinutes: String
        get() = (overrides["packetDurationMinutes"] as? String) ?: "{n} 分钟"
    val packetDurationHours: String
        get() = (overrides["packetDurationHours"] as? String) ?: "{n} 小时"
    val packetDurationDays: String
        get() = (overrides["packetDurationDays"] as? String) ?: "{n} 天"
    // Call record card (CallRecordCard)
    val callRecordVoice: String
        get() = (overrides["callRecordVoice"] as? String) ?: "语音通话"
    val callRecordVideo: String
        get() = (overrides["callRecordVideo"] as? String) ?: "视频通话"
    val callRecordWaitingAnswer: String
        get() = (overrides["callRecordWaitingAnswer"] as? String) ?: "等待对方接听"
    val callRecordIncoming: String
        get() = (overrides["callRecordIncoming"] as? String) ?: "邀请你通话"
    val callRecordGroupRinging: String
        get() = (overrides["callRecordGroupRinging"] as? String) ?: "群通话呼叫中"
    val callRecordInCall: String
        get() = (overrides["callRecordInCall"] as? String) ?: "通话中"
    val callRecordGroupOngoing: String
        get() = (overrides["callRecordGroupOngoing"] as? String) ?: "群通话进行中 · {n} 人"
    val callRecordGroupInProgress: String
        get() = (overrides["callRecordGroupInProgress"] as? String) ?: "群通话进行中"
    val callRecordDuration: String
        get() = (overrides["callRecordDuration"] as? String) ?: "通话时长 {duration}"
    val callRecordGroupEndedDuration: String
        get() = (overrides["callRecordGroupEndedDuration"] as? String) ?: "群通话已结束 · 时长 {duration}"
    val callRecordGroupEnded: String
        get() = (overrides["callRecordGroupEnded"] as? String) ?: "群通话已结束"
    val callRecordCancelledByYou: String
        get() = (overrides["callRecordCancelledByYou"] as? String) ?: "已取消"
    val callRecordCancelledByCaller: String
        get() = (overrides["callRecordCancelledByCaller"] as? String) ?: "对方已取消"
    val callRecordDeclinedByPeer: String
        get() = (overrides["callRecordDeclinedByPeer"] as? String) ?: "对方已拒绝"
    val callRecordDeclinedByYou: String
        get() = (overrides["callRecordDeclinedByYou"] as? String) ?: "已拒绝"
    val callRecordNoAnswer: String
        get() = (overrides["callRecordNoAnswer"] as? String) ?: "对方未接听"
    val callRecordMissed: String
        get() = (overrides["callRecordMissed"] as? String) ?: "未接听"
    val callRecordPeerBusy: String
        get() = (overrides["callRecordPeerBusy"] as? String) ?: "对方忙线中"
    val callRecordMissedBusy: String
        get() = (overrides["callRecordMissedBusy"] as? String) ?: "忙线未接听"
    val callRecordUnavailable: String
        get() = (overrides["callRecordUnavailable"] as? String) ?: "通话不可用"
    val callRecordFailed: String
        get() = (overrides["callRecordFailed"] as? String) ?: "通话失败"
    val callRecordJoin: String
        get() = (overrides["callRecordJoin"] as? String) ?: "加入"
    val callRecordCallBack: String
        get() = (overrides["callRecordCallBack"] as? String) ?: "回拨"
    val callRecordConfirmCallBack: String
        get() = (overrides["callRecordConfirmCallBack"] as? String) ?: "确认回拨此通话？"
    // 已读名单（ReadReceiptSheet，spec/read-receipt-vectors.json）：读取失败、不可用、分页末尾键、没有摘要数字时的标签
    val readReceiptLoadFailed: String
        get() = (overrides["readReceiptLoadFailed"] as? String) ?: "名单读取失败"
    val readReceiptUnavailable: String
        get() = (overrides["readReceiptUnavailable"] as? String) ?: "这条消息的已读名单不可查看"
    val readReceiptLoadMore: String
        get() = (overrides["readReceiptLoadMore"] as? String) ?: "加载更多"
    val readReceiptLoadMoreFailed: String
        get() = (overrides["readReceiptLoadMoreFailed"] as? String) ?: "加载失败，点按重试"
    val readReceiptRead: String
        get() = (overrides["readReceiptRead"] as? String) ?: "已读"
    val readReceiptUnread: String
        get() = (overrides["readReceiptUnread"] as? String) ?: "未读"
    // 红包浮层的「已退回」（RedPacketOpenSheet refunded）
    val packetRefundedNotice: String
        get() = (overrides["packetRefundedNotice"] as? String) ?: "红包已退回"
    // 「我」页菜单的内置项与插件项回落标题（flareMeMenuSections）
    val meMenuMoments: String
        get() = (overrides["meMenuMoments"] as? String) ?: "圈子"
    val meMenuReports: String
        get() = (overrides["meMenuReports"] as? String) ?: "我的举报"
    val meMenuInvite: String
        get() = (overrides["meMenuInvite"] as? String) ?: "我的邀请"
    val meMenuSettings: String
        get() = (overrides["meMenuSettings"] as? String) ?: "设置"
    val meMenuPluginFallback: String
        get() = (overrides["meMenuPluginFallback"] as? String) ?: "插件"
    // 合并转发记录（ForwardRecordMessage，spec/message-forward-vectors.json）；*One 是英文等语言的单数形态
    val forwardRecordTitle: String
        get() = (overrides["forwardRecordTitle"] as? String) ?: "合并转发"
    val forwardRecordTotal: String
        get() = (overrides["forwardRecordTotal"] as? String) ?: "共 {count} 条消息"
    val forwardRecordTotalOne: String
        get() = (overrides["forwardRecordTotalOne"] as? String) ?: "共 {count} 条消息"
    val forwardRecordMore: String
        get() = (overrides["forwardRecordMore"] as? String) ?: "还有 {count} 条消息…"
    val forwardRecordMoreOne: String
        get() = (overrides["forwardRecordMoreOne"] as? String) ?: "还有 {count} 条消息…"
    val forwardRecordViewDetails: String
        get() = (overrides["forwardRecordViewDetails"] as? String) ?: "点击查看详情"
    val forwardRecordUnknownSender: String
        get() = (overrides["forwardRecordUnknownSender"] as? String) ?: "未知发送者"
    val forwardRecordEmpty: String
        get() = (overrides["forwardRecordEmpty"] as? String) ?: "暂无转发内容"
    val forwardRecordCountSuffix: String
        get() = (overrides["forwardRecordCountSuffix"] as? String) ?: "（{count} 条）"
    val forwardRecordCardLabel: String
        get() = (overrides["forwardRecordCardLabel"] as? String) ?: "{title}，{subtitle}"
    // 计数文案的单数形态（flarePlural，spec/plural-vectors.json）：count 落在 one 类别时用它，中文与复数形态相同
    val pluginViewVotesOne: String
        get() = (overrides["pluginViewVotesOne"] as? String) ?: "{count} 票"
    val storageUsageFileCountOne: String
        get() = (overrides["storageUsageFileCountOne"] as? String) ?: "{count} 个文件"
    val myInviteCountOnlyOne: String
        get() = (overrides["myInviteCountOnlyOne"] as? String) ?: "{count} 人"
    val scanTitle: String
        get() = (overrides["scanTitle"] as? String) ?: "扫一扫"

    val scanAlbum: String
        get() = (overrides["scanAlbum"] as? String) ?: "从图片识别"

    val scanPaste: String
        get() = (overrides["scanPaste"] as? String) ?: "粘贴"

    val scanTorchOn: String
        get() = (overrides["scanTorchOn"] as? String) ?: "打开手电筒"

    val scanTorchOff: String
        get() = (overrides["scanTorchOff"] as? String) ?: "关闭手电筒"

    val scanChooseCode: String
        get() = (overrides["scanChooseCode"] as? String) ?: "选择二维码"

    val scanPreparing: String
        get() = (overrides["scanPreparing"] as? String) ?: "正在准备相机…"

    val scanLive: String
        get() = (overrides["scanLive"] as? String) ?: "将二维码放入画面"

    val scanLowLight: String
        get() = (overrides["scanLowLight"] as? String) ?: "光线较暗，可打开手电筒"

    val scanLocked: String
        get() = (overrides["scanLocked"] as? String) ?: "已识别"

    val scanChoosing: String
        get() = (overrides["scanChoosing"] as? String) ?: "发现多个二维码，请点选要识别的码"

    val scanPaused: String
        get() = (overrides["scanPaused"] as? String) ?: "扫描已暂停"

    val scanImageDecoding: String
        get() = (overrides["scanImageDecoding"] as? String) ?: "正在识别图片…"

    val scanImageError: String
        get() = (overrides["scanImageError"] as? String) ?: "图片识别失败，请重试或选择其他图片"

    val scanNoCodeInImage: String
        get() = (overrides["scanNoCodeInImage"] as? String) ?: "图片中没有二维码"

    val scanRescan: String
        get() = (overrides["scanRescan"] as? String) ?: "重新扫描"

    val scanNoCamera: String
        get() = (overrides["scanNoCamera"] as? String) ?: "此设备没有可用相机"

    val scanInsecureContext: String
        get() = (overrides["scanInsecureContext"] as? String) ?: "相机需要安全连接，请选择图片"

    val scanCameraBusy: String
        get() = (overrides["scanCameraBusy"] as? String) ?: "视频通话正在使用相机"

    val scanCameraError: String
        get() = (overrides["scanCameraError"] as? String) ?: "相机暂不可用，请重试或选择图片"

    val scanNotInviteCode: String
        get() = (overrides["scanNotInviteCode"] as? String) ?: "这不是邀请码，请扫描邀请二维码"

    val scanResult: String
        get() = (overrides["scanResult"] as? String) ?: "识别结果"

    val scanUpgradeRequired: String
        get() = (overrides["scanUpgradeRequired"] as? String) ?: "请更新应用后使用此操作"

    val scanSaveCode: String
        get() = (overrides["scanSaveCode"] as? String) ?: "保存二维码"

    val scanShareCode: String
        get() = (overrides["scanShareCode"] as? String) ?: "分享二维码"

    val scanCodeExpired: String
        get() = (overrides["scanCodeExpired"] as? String) ?: "二维码已过期，请刷新"

    val scanLoginRequired: String
        get() = (overrides["scanLoginRequired"] as? String) ?: "登录后继续处理扫码结果"

    val scanForeignCode: String
        get() = (overrides["scanForeignCode"] as? String) ?: "这是其他应用或环境的二维码"

    val scanText: String
        get() = (overrides["scanText"] as? String) ?: "二维码内容"

    val scanExternalLink: String
        get() = (overrides["scanExternalLink"] as? String) ?: "外部链接"

    val scanPending: String
        get() = (overrides["scanPending"] as? String) ?: "申请已提交"

    val scanUnknown: String
        get() = (overrides["scanUnknown"] as? String) ?: "操作结果待确认"

    val scanAllowAddByQr: String
        get() = (overrides["scanAllowAddByQr"] as? String) ?: "扫码添加我"

    val scanOpenExternal: String
        get() = (overrides["scanOpenExternal"] as? String) ?: "使用浏览器打开"

    val scanRetryable: String
        get() = (overrides["scanRetryable"] as? String) ?: "暂时无法获取扫码信息，请重试"

    val scanContinueLogin: String
        get() = (overrides["scanContinueLogin"] as? String) ?: "登录后继续"

    val reauthFailed: String
        get() = (overrides["reauthFailed"] as? String) ?: "验证未完成，请重试"
    val reauthTitle: String
        get() = (overrides["reauthTitle"] as? String) ?: "验证身份"
    val reauthDestination: String
        get() = (overrides["reauthDestination"] as? String) ?: "验证方式"
    val reauthCode: String
        get() = (overrides["reauthCode"] as? String) ?: "验证码"
    val reauthSendCode: String
        get() = (overrides["reauthSendCode"] as? String) ?: "发送验证码"
    val reauthResendIn: String
        get() = (overrides["reauthResendIn"] as? String) ?: "重新发送（{seconds}秒）"
    val reauthUnavailable: String
        get() = (overrides["reauthUnavailable"] as? String) ?: "没有可用的验证方式"
    val scanProvidedBy: String
        get() = (overrides["scanProvidedBy"] as? String) ?: "由 {name} 提供"

}

@Suppress("UNCHECKED_CAST")
class FlareStringsBuilder internal constructor() {
    internal val values = mutableMapOf<String, Any>()
    var scanAllowAddByQr: String
        get() = (values["scanAllowAddByQr"] as? String) ?: "扫码添加我"
        set(value) { values["scanAllowAddByQr"] = value }

    var scanOpenExternal: String
        get() = (values["scanOpenExternal"] as? String) ?: "使用浏览器打开"
        set(value) { values["scanOpenExternal"] = value }

    var scanRetryable: String
        get() = (values["scanRetryable"] as? String) ?: "暂时无法获取扫码信息，请重试"
        set(value) { values["scanRetryable"] = value }

    var scanContinueLogin: String
        get() = (values["scanContinueLogin"] as? String) ?: "登录后继续"
        set(value) { values["scanContinueLogin"] = value }

    var reauthFailed: String
        get() = (values["reauthFailed"] as? String) ?: "验证未完成，请重试"
        set(value) { values["reauthFailed"] = value }
    var reauthTitle: String
        get() = (values["reauthTitle"] as? String) ?: "验证身份"
        set(value) { values["reauthTitle"] = value }
    var reauthDestination: String
        get() = (values["reauthDestination"] as? String) ?: "验证方式"
        set(value) { values["reauthDestination"] = value }
    var reauthCode: String
        get() = (values["reauthCode"] as? String) ?: "验证码"
        set(value) { values["reauthCode"] = value }
    var reauthSendCode: String
        get() = (values["reauthSendCode"] as? String) ?: "发送验证码"
        set(value) { values["reauthSendCode"] = value }
    var reauthResendIn: String
        get() = (values["reauthResendIn"] as? String) ?: "重新发送（{seconds}秒）"
        set(value) { values["reauthResendIn"] = value }
    var reauthUnavailable: String
        get() = (values["reauthUnavailable"] as? String) ?: "没有可用的验证方式"
        set(value) { values["reauthUnavailable"] = value }
    var scanProvidedBy: String
        get() = (values["scanProvidedBy"] as? String) ?: "由 {name} 提供"
        set(value) { values["scanProvidedBy"] = value }

    var scanLoginRequired: String
        get() = (values["scanLoginRequired"] as? String) ?: "登录后继续处理扫码结果"
        set(value) { values["scanLoginRequired"] = value }

    var scanForeignCode: String
        get() = (values["scanForeignCode"] as? String) ?: "这是其他应用或环境的二维码"
        set(value) { values["scanForeignCode"] = value }

    var scanText: String
        get() = (values["scanText"] as? String) ?: "二维码内容"
        set(value) { values["scanText"] = value }

    var scanExternalLink: String
        get() = (values["scanExternalLink"] as? String) ?: "外部链接"
        set(value) { values["scanExternalLink"] = value }

    var scanPending: String
        get() = (values["scanPending"] as? String) ?: "申请已提交"
        set(value) { values["scanPending"] = value }

    var scanUnknown: String
        get() = (values["scanUnknown"] as? String) ?: "操作结果待确认"
        set(value) { values["scanUnknown"] = value }

    var scanTitle: String
        get() = (values["scanTitle"] as? String) ?: "扫一扫"
        set(value) { values["scanTitle"] = value }

    var scanAlbum: String
        get() = (values["scanAlbum"] as? String) ?: "从图片识别"
        set(value) { values["scanAlbum"] = value }

    var scanPaste: String
        get() = (values["scanPaste"] as? String) ?: "粘贴"
        set(value) { values["scanPaste"] = value }

    var scanTorchOn: String
        get() = (values["scanTorchOn"] as? String) ?: "打开手电筒"
        set(value) { values["scanTorchOn"] = value }

    var scanTorchOff: String
        get() = (values["scanTorchOff"] as? String) ?: "关闭手电筒"
        set(value) { values["scanTorchOff"] = value }

    var scanChooseCode: String
        get() = (values["scanChooseCode"] as? String) ?: "选择二维码"
        set(value) { values["scanChooseCode"] = value }

    var scanPreparing: String
        get() = (values["scanPreparing"] as? String) ?: "正在准备相机…"
        set(value) { values["scanPreparing"] = value }

    var scanLive: String
        get() = (values["scanLive"] as? String) ?: "将二维码放入画面"
        set(value) { values["scanLive"] = value }

    var scanLowLight: String
        get() = (values["scanLowLight"] as? String) ?: "光线较暗，可打开手电筒"
        set(value) { values["scanLowLight"] = value }

    var scanLocked: String
        get() = (values["scanLocked"] as? String) ?: "已识别"
        set(value) { values["scanLocked"] = value }

    var scanChoosing: String
        get() = (values["scanChoosing"] as? String) ?: "发现多个二维码，请点选要识别的码"
        set(value) { values["scanChoosing"] = value }

    var scanPaused: String
        get() = (values["scanPaused"] as? String) ?: "扫描已暂停"
        set(value) { values["scanPaused"] = value }

    var scanImageDecoding: String
        get() = (values["scanImageDecoding"] as? String) ?: "正在识别图片…"
        set(value) { values["scanImageDecoding"] = value }

    var scanImageError: String
        get() = (values["scanImageError"] as? String) ?: "图片识别失败，请重试或选择其他图片"
        set(value) { values["scanImageError"] = value }

    var scanNoCodeInImage: String
        get() = (values["scanNoCodeInImage"] as? String) ?: "图片中没有二维码"
        set(value) { values["scanNoCodeInImage"] = value }

    var scanRescan: String
        get() = (values["scanRescan"] as? String) ?: "重新扫描"
        set(value) { values["scanRescan"] = value }

    var scanNoCamera: String
        get() = (values["scanNoCamera"] as? String) ?: "此设备没有可用相机"
        set(value) { values["scanNoCamera"] = value }

    var scanInsecureContext: String
        get() = (values["scanInsecureContext"] as? String) ?: "相机需要安全连接，请选择图片"
        set(value) { values["scanInsecureContext"] = value }

    var scanCameraBusy: String
        get() = (values["scanCameraBusy"] as? String) ?: "视频通话正在使用相机"
        set(value) { values["scanCameraBusy"] = value }

    var scanCameraError: String
        get() = (values["scanCameraError"] as? String) ?: "相机暂不可用，请重试或选择图片"
        set(value) { values["scanCameraError"] = value }

    var scanNotInviteCode: String
        get() = (values["scanNotInviteCode"] as? String) ?: "这不是邀请码，请扫描邀请二维码"
        set(value) { values["scanNotInviteCode"] = value }

    var scanResult: String
        get() = (values["scanResult"] as? String) ?: "识别结果"
        set(value) { values["scanResult"] = value }

    var scanUpgradeRequired: String
        get() = (values["scanUpgradeRequired"] as? String) ?: "请更新应用后使用此操作"
        set(value) { values["scanUpgradeRequired"] = value }

    var scanSaveCode: String
        get() = (values["scanSaveCode"] as? String) ?: "保存二维码"
        set(value) { values["scanSaveCode"] = value }

    var scanShareCode: String
        get() = (values["scanShareCode"] as? String) ?: "分享二维码"
        set(value) { values["scanShareCode"] = value }

    var scanCodeExpired: String
        get() = (values["scanCodeExpired"] as? String) ?: "二维码已过期，请刷新"
        set(value) { values["scanCodeExpired"] = value }


    var microphone: String
        get() = (values["microphone"] as? (String)) ?: "麦克风"
        set(value) { values["microphone"] = value }

    var camera: String
        get() = (values["camera"] as? (String)) ?: "摄像头"
        set(value) { values["camera"] = value }

    var flipCamera: String
        get() = (values["flipCamera"] as? (String)) ?: "翻转"
        set(value) { values["flipCamera"] = value }

    var speaker: String
        get() = (values["speaker"] as? (String)) ?: "扬声器"
        set(value) { values["speaker"] = value }

    var hangUp: String
        get() = (values["hangUp"] as? (String)) ?: "挂断"
        set(value) { values["hangUp"] = value }

    var callMinimize: String
        get() = (values["callMinimize"] as? (String)) ?: "最小化"
        set(value) { values["callMinimize"] = value }
    var callExpand: String
        get() = (values["callExpand"] as? (String)) ?: "展开"
        set(value) { values["callExpand"] = value }
    var callCollapse: String
        get() = (values["callCollapse"] as? (String)) ?: "收起"
        set(value) { values["callCollapse"] = value }

    var callPeerMuted: String
        get() = (values["callPeerMuted"] as? (String)) ?: "对方已静音"
        set(value) { values["callPeerMuted"] = value }

    var callSwitchToVideo: String
        get() = (values["callSwitchToVideo"] as? (String)) ?: "切换到视频"
        set(value) { values["callSwitchToVideo"] = value }

    var callReturn: String
        get() = (values["callReturn"] as? (String)) ?: "返回通话"
        set(value) { values["callReturn"] = value }

    var callWaitingAnswer: String
        get() = (values["callWaitingAnswer"] as? (String)) ?: "等待对方接受邀请…"
        set(value) { values["callWaitingAnswer"] = value }
    var callDockWaiting: String
        get() = (values["callDockWaiting"] as? (String)) ?: "等待接听"
        set(value) { values["callDockWaiting"] = value }

    var callEnded: String
        get() = (values["callEnded"] as? String) ?: "通话已结束 · {duration}"
        set(value) { values["callEnded"] = value }

    var callAnswerAudio: String
        get() = (values["callAnswerAudio"] as? String) ?: "语音接听"
        set(value) { values["callAnswerAudio"] = value }
    var callDecline: String
        get() = (values["callDecline"] as? String) ?: "拒接"
        set(value) { values["callDecline"] = value }

    var callEncrypted: String
        get() = (values["callEncrypted"] as? String) ?: "端到端加密"
        set(value) { values["callEncrypted"] = value }
    var callYou: String
        get() = (values["callYou"] as? String) ?: "我"
        set(value) { values["callYou"] = value }

    var callRedial: String
        get() = (values["callRedial"] as? String) ?: "重拨"
        set(value) { values["callRedial"] = value }

    var callMaxParticipants: String
        get() = (values["callMaxParticipants"] as? String) ?: "最多 {count} 人同时通话"
        set(value) { values["callMaxParticipants"] = value }

    var callInterrupted: String
        get() = (values["callInterrupted"] as? String) ?: "通话中断"
        set(value) { values["callInterrupted"] = value }

    var callCalling: String
        get() = (values["callCalling"] as? (String)) ?: "正在呼叫…"
        set(value) { values["callCalling"] = value }
    var callSwapVideo: String
        get() = (values["callSwapVideo"] as? (String)) ?: "互换画面"
        set(value) { values["callSwapVideo"] = value }

    var callRinging: String
        get() = (values["callRinging"] as? (String)) ?: "对方响铃中…"
        set(value) { values["callRinging"] = value }

    var callConnected: String
        get() = (values["callConnected"] as? (String)) ?: "已接通"
        set(value) { values["callConnected"] = value }

    var callReconnecting: String
        get() = (values["callReconnecting"] as? (String)) ?: "网络不稳定，正在重连…"
        set(value) { values["callReconnecting"] = value }
    var callReconnectingShort: String
        get() = (values["callReconnectingShort"] as? (String)) ?: "正在重连"
        set(value) { values["callReconnectingShort"] = value }

    var callFailed: String
        get() = (values["callFailed"] as? (String)) ?: "通话连接失败"
        set(value) { values["callFailed"] = value }

    var send: String
        get() = (values["send"] as? (String)) ?: "发送"
        set(value) { values["send"] = value }

    var cancelReply: String
        get() = (values["cancelReply"] as? (String)) ?: "取消回复"
        set(value) { values["cancelReply"] = value }

    var noContacts: String
        get() = (values["noContacts"] as? (String)) ?: "暂无联系人"
        set(value) { values["noContacts"] = value }

    var noResults: String
        get() = (values["noResults"] as? (String)) ?: "未找到结果"
        set(value) { values["noResults"] = value }

    var close: String
        get() = (values["close"] as? (String)) ?: "关闭"
        set(value) { values["close"] = value }

    var delete: String
        get() = (values["delete"] as? (String)) ?: "删除"
        set(value) { values["delete"] = value }
    var report: String
        get() = (values["report"] as? (String)) ?: "举报"
        set(value) { values["report"] = value }

    var manage: String
        get() = (values["manage"] as? (String)) ?: "管理"
        set(value) { values["manage"] = value }

    var selectAll: String
        get() = (values["selectAll"] as? (String)) ?: "全选"
        set(value) { values["selectAll"] = value }

    var bottomSheetLabel: String
        get() = (values["bottomSheetLabel"] as? (String)) ?: "底部面板"
        set(value) { values["bottomSheetLabel"] = value }

    var drawerLabel: String
        get() = (values["drawerLabel"] as? (String)) ?: "侧边面板"
        set(value) { values["drawerLabel"] = value }

    var modalLabel: String
        get() = (values["modalLabel"] as? (String)) ?: "对话框"
        set(value) { values["modalLabel"] = value }

    var addReaction: String
        get() = (values["addReaction"] as? (String)) ?: "添加表情回复"
        set(value) { values["addReaction"] = value }

    var readReceipt: String
        get() = (values["readReceipt"] as? (String)) ?: "已读回执"
        set(value) { values["readReceipt"] = value }

    var readTab: (Int) -> String
        get() = (values["readTab"] as? ((Int) -> String)) ?: { "已读 ($it)" }
        set(value) { values["readTab"] = value }

    var unreadTab: (Int) -> String
        get() = (values["unreadTab"] as? ((Int) -> String)) ?: { "未读 ($it)" }
        set(value) { values["unreadTab"] = value }

    var noReadersYet: String
        get() = (values["noReadersYet"] as? (String)) ?: "还没有人读过"
        set(value) { values["noReadersYet"] = value }

    var everyoneHasRead: String
        get() = (values["everyoneHasRead"] as? (String)) ?: "所有人都已读"
        set(value) { values["everyoneHasRead"] = value }

    var selectedSuffix: String
        get() = (values["selectedSuffix"] as? (String)) ?: "已选"
        set(value) { values["selectedSuffix"] = value }

    var forwardEach: String
        get() = (values["forwardEach"] as? (String)) ?: "逐条转发"
        set(value) { values["forwardEach"] = value }

    var forwardMerged: String
        get() = (values["forwardMerged"] as? (String)) ?: "合并转发"
        set(value) { values["forwardMerged"] = value }

    var messageBatchPin: String
        get() = (values["messageBatchPin"] as? (String)) ?: "置顶"
        set(value) { values["messageBatchPin"] = value }

    var messageBatchPinSelf: String
        get() = (values["messageBatchPinSelf"] as? (String)) ?: "仅自己置顶"
        set(value) { values["messageBatchPinSelf"] = value }

    var messageBatchClear: String
        get() = (values["messageBatchClear"] as? (String)) ?: "清除选择"
        set(value) { values["messageBatchClear"] = value }

    var messageBatchUnforwardable: String
        get() = (values["messageBatchUnforwardable"] as? (String)) ?: "{count} 条不支持转发"
        set(value) { values["messageBatchUnforwardable"] = value }

    var messageBatchUnforwardableOne: String
        get() = (values["messageBatchUnforwardableOne"] as? (String)) ?: "{count} 条不支持转发"
        set(value) { values["messageBatchUnforwardableOne"] = value }

    var exitMultiSelect: String
        get() = (values["exitMultiSelect"] as? (String)) ?: "退出多选"
        set(value) { values["exitMultiSelect"] = value }

    var searchMembers: String
        get() = (values["searchMembers"] as? (String)) ?: "搜索成员"
        set(value) { values["searchMembers"] = value }

    var everyone: String
        get() = (values["everyone"] as? (String)) ?: "所有人"
        set(value) { values["everyone"] = value }

    var notifyEveryone: String
        get() = (values["notifyEveryone"] as? (String)) ?: "通知所有成员"
        set(value) { values["notifyEveryone"] = value }

    var noMatchingMembers: String
        get() = (values["noMatchingMembers"] as? (String)) ?: "没有匹配的成员"
        set(value) { values["noMatchingMembers"] = value }

    var quickPhrases: String
        get() = (values["quickPhrases"] as? (String)) ?: "快捷短语"
        set(value) { values["quickPhrases"] = value }

    var viewAll: (Int) -> String
        get() = (values["viewAll"] as? ((Int) -> String)) ?: { "查看全部 $it" }
        set(value) { values["viewAll"] = value }

    var typing: String
        get() = (values["typing"] as? (String)) ?: "正在输入…"
        set(value) { values["typing"] = value }

    var typingOne: (String) -> String
        get() = (values["typingOne"] as? ((String) -> String)) ?: { "$it 正在输入…" }
        set(value) { values["typingOne"] = value }

    var typingMany: (Int) -> String
        get() = (values["typingMany"] as? ((Int) -> String)) ?: { "$it 人正在输入…" }
        set(value) { values["typingMany"] = value }

    var newMessages: (Int) -> String
        get() = (values["newMessages"] as? ((Int) -> String)) ?: { if (it > 0) "$it 条新消息" else "新消息" }
        set(value) { values["newMessages"] = value }

    var sendMessage: String
        get() = (values["sendMessage"] as? (String)) ?: "发消息"
        set(value) { values["sendMessage"] = value }

    var groupCall: String
        get() = (values["groupCall"] as? (String)) ?: "群通话"
        set(value) { values["groupCall"] = value }

    var joinedCount: (Int, String) -> String
        get() = (values["joinedCount"] as? ((Int, String) -> String)) ?: { n, status -> "$n 人已加入 · $status" }
        set(value) { values["joinedCount"] = value }

    var selfSuffix: (String) -> String
        get() = (values["selfSuffix"] as? ((String) -> String)) ?: { "$it（我）" }
        set(value) { values["selfSuffix"] = value }

    var forwardTo: String
        get() = (values["forwardTo"] as? (String)) ?: "转发给"
        set(value) { values["forwardTo"] = value }

    var searchConversations: String
        get() = (values["searchConversations"] as? (String)) ?: "搜索会话"
        set(value) { values["searchConversations"] = value }

    var noMatchingConversations: String
        get() = (values["noMatchingConversations"] as? (String)) ?: "没有匹配的会话"
        set(value) { values["noMatchingConversations"] = value }

    var selectedCount: (Int) -> String
        get() = (values["selectedCount"] as? ((Int) -> String)) ?: { "已选 $it" }
        set(value) { values["selectedCount"] = value }

    var groupAnnouncement: String
        get() = (values["groupAnnouncement"] as? (String)) ?: "群公告"
        set(value) { values["groupAnnouncement"] = value }

    var collapse: String
        get() = (values["collapse"] as? (String)) ?: "收起"
        set(value) { values["collapse"] = value }

    var expand: String
        get() = (values["expand"] as? (String)) ?: "展开"
        set(value) { values["expand"] = value }


    var packetFinished: String
        get() = (values["packetFinished"] as? (String)) ?: "已被领完"
        set(value) { values["packetFinished"] = value }

    var packetTapToClaim: String
        get() = (values["packetTapToClaim"] as? (String)) ?: "领取红包"
        set(value) { values["packetTapToClaim"] = value }

    var packetBrand: String
        get() = (values["packetBrand"] as? (String)) ?: "Flare 红包"
        set(value) { values["packetBrand"] = value }
    var packetBusy: String
        get() = (values["packetBusy"] as? String) ?: "处理中…"
        set(value) { values["packetBusy"] = value }
    var packetUnavailable: String
        get() = (values["packetUnavailable"] as? String) ?: "暂不可用"
        set(value) { values["packetUnavailable"] = value }
    var packetStateClaimed: String
        get() = (values["packetStateClaimed"] as? String) ?: "已领取"
        set(value) { values["packetStateClaimed"] = value }
    var packetStateExpired: String
        get() = (values["packetStateExpired"] as? String) ?: "已过期"
        set(value) { values["packetStateExpired"] = value }
    var packetKindLucky: String
        get() = (values["packetKindLucky"] as? String) ?: "拼手气红包"
        set(value) { values["packetKindLucky"] = value }
    var packetKindNormal: String
        get() = (values["packetKindNormal"] as? String) ?: "普通红包"
        set(value) { values["packetKindNormal"] = value }
    var packetKindExclusive: String
        get() = (values["packetKindExclusive"] as? String) ?: "专属红包"
        set(value) { values["packetKindExclusive"] = value }
    var packetKindPicker: String
        get() = (values["packetKindPicker"] as? String) ?: "红包类型"
        set(value) { values["packetKindPicker"] = value }
    var packetClaims: String
        get() = (values["packetClaims"] as? String) ?: "领取记录"
        set(value) { values["packetClaims"] = value }
    var packetFromSender: (String) -> String
        get() = (values["packetFromSender"] as? ((String) -> String)) ?: { "${it}的红包" }
        set(value) { values["packetFromSender"] = value }
    var packetOpenAction: String
        get() = (values["packetOpenAction"] as? String) ?: "開"
        set(value) { values["packetOpenAction"] = value }
    var packetMissed: String
        get() = (values["packetMissed"] as? String) ?: "手慢了，红包派完了"
        set(value) { values["packetMissed"] = value }
    var packetExpiredNotice: String
        get() = (values["packetExpiredNotice"] as? String) ?: "红包已过期"
        set(value) { values["packetExpiredNotice"] = value }
    var packetNotEligible: String
        get() = (values["packetNotEligible"] as? String) ?: "你不能领取这个红包"
        set(value) { values["packetNotEligible"] = value }
    var packetOpenFailed: String
        get() = (values["packetOpenFailed"] as? String) ?: "没有领到，请重试"
        set(value) { values["packetOpenFailed"] = value }
    var packetViewDetails: String
        get() = (values["packetViewDetails"] as? String) ?: "查看领取详情"
        set(value) { values["packetViewDetails"] = value }
    var packetViewResult: String
        get() = (values["packetViewResult"] as? String) ?: "查看结果"
        set(value) { values["packetViewResult"] = value }

    var packetRefundNotice: String
        get() = (values["packetRefundNotice"] as? String) ?: "未领取的红包将于 24 小时后退回"
        set(value) { values["packetRefundNotice"] = value }
    var packetGroupMembers: String
        get() = (values["packetGroupMembers"] as? String) ?: "本群共 {count} 人"
        set(value) { values["packetGroupMembers"] = value }
    var packetCountLimit: String
        get() = (values["packetCountLimit"] as? String) ?: "最多可发 {n} 个红包"
        set(value) { values["packetCountLimit"] = value }
    var packetClaimPendingReview: String
        get() = (values["packetClaimPendingReview"] as? String) ?: "红包已存入钱包；原操作仍待确认，可在下方查看。"
        set(value) { values["packetClaimPendingReview"] = value }
    var packetCountUnit: String
        get() = (values["packetCountUnit"] as? String) ?: "个"
        set(value) { values["packetCountUnit"] = value }

    var packetChooseRecipient: String
        get() = (values["packetChooseRecipient"] as? String) ?: "请选择发给谁"
        set(value) { values["packetChooseRecipient"] = value }

    var packetSend: String
        get() = (values["packetSend"] as? String) ?: "发红包"
        set(value) { values["packetSend"] = value }
    var packetBestLuck: String
        get() = (values["packetBestLuck"] as? String) ?: "手气最佳"
        set(value) { values["packetBestLuck"] = value }
    var packetNoClaims: String
        get() = (values["packetNoClaims"] as? String) ?: "暂无人领取"
        set(value) { values["packetNoClaims"] = value }
    var packetDetailTitle: String
        get() = (values["packetDetailTitle"] as? String) ?: "红包详情"
        set(value) { values["packetDetailTitle"] = value }
    var packetFieldTotal: String
        get() = (values["packetFieldTotal"] as? String) ?: "总金额"
        set(value) { values["packetFieldTotal"] = value }
    var packetFieldEach: String
        get() = (values["packetFieldEach"] as? String) ?: "单个金额"
        set(value) { values["packetFieldEach"] = value }
    var packetFieldAmount: String
        get() = (values["packetFieldAmount"] as? String) ?: "金额"
        set(value) { values["packetFieldAmount"] = value }
    var packetFieldCount: String
        get() = (values["packetFieldCount"] as? String) ?: "红包个数"
        set(value) { values["packetFieldCount"] = value }
    var packetCountPlaceholder: String
        get() = (values["packetCountPlaceholder"] as? String) ?: "填写个数"
        set(value) { values["packetCountPlaceholder"] = value }
    var packetFieldRecipient: String
        get() = (values["packetFieldRecipient"] as? String) ?: "发给谁"
        set(value) { values["packetFieldRecipient"] = value }
    var packetGreetingLabel: String
        get() = (values["packetGreetingLabel"] as? String) ?: "祝福语"
        set(value) { values["packetGreetingLabel"] = value }
    var packetDefaultGreeting: String
        get() = (values["packetDefaultGreeting"] as? String) ?: "恭喜发财，大吉大利"
        set(value) { values["packetDefaultGreeting"] = value }
    var packetSubmit: String
        get() = (values["packetSubmit"] as? String) ?: "塞钱进红包"
        set(value) { values["packetSubmit"] = value }
    var packetPayTitle: String
        get() = (values["packetPayTitle"] as? String) ?: "确认付款"
        set(value) { values["packetPayTitle"] = value }
    var packetPayMethod: String
        get() = (values["packetPayMethod"] as? String) ?: "支付方式"
        set(value) { values["packetPayMethod"] = value }
    var packetPayConfirm: String
        get() = (values["packetPayConfirm"] as? String) ?: "确认支付"
        set(value) { values["packetPayConfirm"] = value }
    var packetInsufficient: String
        get() = (values["packetInsufficient"] as? String) ?: "余额不足"
        set(value) { values["packetInsufficient"] = value }

    var commands: String
        get() = (values["commands"] as? (String)) ?: "命令"
        set(value) { values["commands"] = value }

    var noMatchingCommands: String
        get() = (values["noMatchingCommands"] as? (String)) ?: "没有匹配的命令"
        set(value) { values["noMatchingCommands"] = value }

    var translating: String
        get() = (values["translating"] as? (String)) ?: "翻译中…"
        set(value) { values["translating"] = value }

    var translatedBy: (String) -> String
        get() = (values["translatedBy"] as? ((String) -> String)) ?: { "由 $it 翻译" }
        set(value) { values["translatedBy"] = value }

    var translated: String
        get() = (values["translated"] as? (String)) ?: "已翻译"
        set(value) { values["translated"] = value }

    var hideOriginal: String
        get() = (values["hideOriginal"] as? (String)) ?: "隐藏原文"
        set(value) { values["hideOriginal"] = value }

    var showOriginal: String
        get() = (values["showOriginal"] as? (String)) ?: "显示原文"
        set(value) { values["showOriginal"] = value }

    var scanToAddMe: String
        get() = (values["scanToAddMe"] as? (String)) ?: "扫一扫加我"
        set(value) { values["scanToAddMe"] = value }

    var qrCardUnavailable: String
        get() = (values["qrCardUnavailable"] as? (String)) ?: "二维码暂不可用"
        set(value) { values["qrCardUnavailable"] = value }

    var cancel: String
        get() = (values["cancel"] as? (String)) ?: "取消"
        set(value) { values["cancel"] = value }

    var releaseToCancel: String
        get() = (values["releaseToCancel"] as? (String)) ?: "松开取消"
        set(value) { values["releaseToCancel"] = value }

    var voiceRecordingCancel: String
        get() = (values["voiceRecordingCancel"] as? (String)) ?: "取消录音"
        set(value) { values["voiceRecordingCancel"] = value }

    var voiceRecordingSend: String
        get() = (values["voiceRecordingSend"] as? (String)) ?: "发送语音"
        set(value) { values["voiceRecordingSend"] = value }
    var conversationRowDraft: String
        get() = (values["conversationRowDraft"] as? (String)) ?: "[草稿] "
        set(value) { values["conversationRowDraft"] = value }
    var conversationRowMention: String
        get() = (values["conversationRowMention"] as? (String)) ?: "[@我] "
        set(value) { values["conversationRowMention"] = value }

    var createPoll: String
        get() = (values["createPoll"] as? (String)) ?: "发起投票"
        set(value) { values["createPoll"] = value }

    var pollQuestionHint: String
        get() = (values["pollQuestionHint"] as? (String)) ?: "请输入问题"
        set(value) { values["pollQuestionHint"] = value }

    var pollOptionHint: (Int) -> String
        get() = (values["pollOptionHint"] as? ((Int) -> String)) ?: { "选项 $it" }
        set(value) { values["pollOptionHint"] = value }

    var removeOption: String
        get() = (values["removeOption"] as? (String)) ?: "删除选项"
        set(value) { values["removeOption"] = value }

    var addOption: String
        get() = (values["addOption"] as? (String)) ?: "添加选项"
        set(value) { values["addOption"] = value }

    var allowMultiple: String
        get() = (values["allowMultiple"] as? (String)) ?: "允许多选"
        set(value) { values["allowMultiple"] = value }

    var submitPoll: String
        get() = (values["submitPoll"] as? (String)) ?: "创建投票"
        set(value) { values["submitPoll"] = value }

    var chatBackground: String
        get() = (values["chatBackground"] as? (String)) ?: "聊天背景"
        set(value) { values["chatBackground"] = value }

    var decrease: String
        get() = (values["decrease"] as? (String)) ?: "减少"
        set(value) { values["decrease"] = value }

    var increase: String
        get() = (values["increase"] as? (String)) ?: "增加"
        set(value) { values["increase"] = value }

    var previousMonth: String
        get() = (values["previousMonth"] as? (String)) ?: "上个月"
        set(value) { values["previousMonth"] = value }

    var nextMonth: String
        get() = (values["nextMonth"] as? (String)) ?: "下个月"
        set(value) { values["nextMonth"] = value }

    var yearMonth: (Int, Int) -> String
        get() = (values["yearMonth"] as? ((Int, Int) -> String)) ?: { y, m -> "${y}年${m}月" }
        set(value) { values["yearMonth"] = value }

    var unlike: String
        get() = (values["unlike"] as? (String)) ?: "取消赞"
        set(value) { values["unlike"] = value }

    var like: String
        get() = (values["like"] as? (String)) ?: "赞"
        set(value) { values["like"] = value }

    var comment: String
        get() = (values["comment"] as? (String)) ?: "评论"
        set(value) { values["comment"] = value }

    var changeCover: String
        get() = (values["changeCover"] as? (String)) ?: "换封面"
        set(value) { values["changeCover"] = value }

    var post: String
        get() = (values["post"] as? (String)) ?: "发表"
        set(value) { values["post"] = value }

    var momentTextHint: String
        get() = (values["momentTextHint"] as? (String)) ?: "这一刻的想法…"
        set(value) { values["momentTextHint"] = value }

    var addImage: String
        get() = (values["addImage"] as? (String)) ?: "添加图片"
        set(value) { values["addImage"] = value }

    var removeImage: String
        get() = (values["removeImage"] as? (String)) ?: "移除图片"
        set(value) { values["removeImage"] = value }

    var momentCommentsTitle: String
        get() = (values["momentCommentsTitle"] as? (String)) ?: "评论"
        set(value) { values["momentCommentsTitle"] = value }

    var momentNoComments: String
        get() = (values["momentNoComments"] as? (String)) ?: "还没有评论"
        set(value) { values["momentNoComments"] = value }

    var momentLocatedComment: String
        get() = (values["momentLocatedComment"] as? (String)) ?: "已定位评论"
        set(value) { values["momentLocatedComment"] = value }

    var momentDetailTitle: String
        get() = (values["momentDetailTitle"] as? (String)) ?: "动态详情"
        set(value) { values["momentDetailTitle"] = value }

    var activityUnreadSuffix: String
        get() = (values["activityUnreadSuffix"] as? (String)) ?: "，未读"
        set(value) { values["activityUnreadSuffix"] = value }

    var pickLocation: String
        get() = (values["pickLocation"] as? (String)) ?: "所在位置"
        set(value) { values["pickLocation"] = value }

    var pickVisibility: String
        get() = (values["pickVisibility"] as? (String)) ?: "谁可以看"
        set(value) { values["pickVisibility"] = value }

    var more: String
        get() = (values["more"] as? (String)) ?: "更多"
        set(value) { values["more"] = value }

    var actionMenuLabel: String
        get() = (values["actionMenuLabel"] as? (String)) ?: "操作菜单"
        set(value) { values["actionMenuLabel"] = value }

    var hideTranscript: String
        get() = (values["hideTranscript"] as? (String)) ?: "隐藏文字"
        set(value) { values["hideTranscript"] = value }

    var showTranscript: String
        get() = (values["showTranscript"] as? (String)) ?: "转文字"
        set(value) { values["showTranscript"] = value }

    var recent: String
        get() = (values["recent"] as? (String)) ?: "最近"
        set(value) { values["recent"] = value }

    var searchEmoji: String
        get() = (values["searchEmoji"] as? (String)) ?: "搜索表情"
        set(value) { values["searchEmoji"] = value }

    var noMatchingEmoji: String
        get() = (values["noMatchingEmoji"] as? (String)) ?: "没有匹配的表情"
        set(value) { values["noMatchingEmoji"] = value }

    var emptyStickerPack: String
        get() = (values["emptyStickerPack"] as? (String)) ?: "该表情包暂无贴纸"
        set(value) { values["emptyStickerPack"] = value }

    var sticker: String
        get() = (values["sticker"] as? (String)) ?: "贴纸"
        set(value) { values["sticker"] = value }

    var actionImage: String
        get() = (values["actionImage"] as? (String)) ?: "图片"
        set(value) { values["actionImage"] = value }

    var actionVideo: String
        get() = (values["actionVideo"] as? (String)) ?: "视频"
        set(value) { values["actionVideo"] = value }

    var actionCamera: String
        get() = (values["actionCamera"] as? (String)) ?: "拍摄"
        set(value) { values["actionCamera"] = value }

    var actionFile: String
        get() = (values["actionFile"] as? (String)) ?: "文件"
        set(value) { values["actionFile"] = value }

    var actionLocation: String
        get() = (values["actionLocation"] as? (String)) ?: "位置"
        set(value) { values["actionLocation"] = value }

    var actionCard: String
        get() = (values["actionCard"] as? (String)) ?: "名片"
        set(value) { values["actionCard"] = value }

    var actionVote: String
        get() = (values["actionVote"] as? (String)) ?: "投票"
        set(value) { values["actionVote"] = value }

    var actionTask: String
        get() = (values["actionTask"] as? (String)) ?: "任务"
        set(value) { values["actionTask"] = value }

    var actionSchedule: String
        get() = (values["actionSchedule"] as? (String)) ?: "日程"
        set(value) { values["actionSchedule"] = value }

    var locationTitle: String
        get() = (values["locationTitle"] as? (String)) ?: "位置"
        set(value) { values["locationTitle"] = value }

    var locationSend: String
        get() = (values["locationSend"] as? (String)) ?: "发送"
        set(value) { values["locationSend"] = value }

    var locationLocateMe: String
        get() = (values["locationLocateMe"] as? (String)) ?: "定位到当前位置"
        set(value) { values["locationLocateMe"] = value }

    var locationLocating: String
        get() = (values["locationLocating"] as? (String)) ?: "正在定位…"
        set(value) { values["locationLocating"] = value }

    var locationDenied: String
        get() = (values["locationDenied"] as? (String)) ?: "无法获取定位，可以搜索地点"
        set(value) { values["locationDenied"] = value }

    var locationSearchPlaceholder: String
        get() = (values["locationSearchPlaceholder"] as? (String)) ?: "搜索地点"
        set(value) { values["locationSearchPlaceholder"] = value }

    var locationNoResults: String
        get() = (values["locationNoResults"] as? (String)) ?: "附近没有找到地点"
        set(value) { values["locationNoResults"] = value }

    var locationMapUnavailable: String
        get() = (values["locationMapUnavailable"] as? (String)) ?: "地图暂不可用"
        set(value) { values["locationMapUnavailable"] = value }

    var locationOpenInMaps: String
        get() = (values["locationOpenInMaps"] as? (String)) ?: "在地图中打开"
        set(value) { values["locationOpenInMaps"] = value }

    var locationCurrent: String
        get() = (values["locationCurrent"] as? (String)) ?: "当前位置"
        set(value) { values["locationCurrent"] = value }
    var locationCardPlace: String
        get() = (values["locationCardPlace"] as? (String)) ?: "位置"
        set(value) { values["locationCardPlace"] = value }

    var contactPickerTitle: String
        get() = (values["contactPickerTitle"] as? (String)) ?: "选择联系人"
        set(value) { values["contactPickerTitle"] = value }

    var contactPickerFriends: String
        get() = (values["contactPickerFriends"] as? (String)) ?: "好友"
        set(value) { values["contactPickerFriends"] = value }

    var contactPickerGroupMembers: String
        get() = (values["contactPickerGroupMembers"] as? (String)) ?: "群成员"
        set(value) { values["contactPickerGroupMembers"] = value }

    var contactPickerSearch: String
        get() = (values["contactPickerSearch"] as? (String)) ?: "搜索"
        set(value) { values["contactPickerSearch"] = value }

    var contactPickerEmpty: String
        get() = (values["contactPickerEmpty"] as? (String)) ?: "没有联系人"
        set(value) { values["contactPickerEmpty"] = value }

    var contactPickerSelfSuffix: String
        get() = (values["contactPickerSelfSuffix"] as? (String)) ?: "（我）"
        set(value) { values["contactPickerSelfSuffix"] = value }

    var incomingVideoCall: String
        get() = (values["incomingVideoCall"] as? (String)) ?: "邀请你视频通话"
        set(value) { values["incomingVideoCall"] = value }

    var incomingVoiceCall: String
        get() = (values["incomingVoiceCall"] as? (String)) ?: "邀请你语音通话"
        set(value) { values["incomingVoiceCall"] = value }

    var reject: String
        get() = (values["reject"] as? (String)) ?: "拒绝"
        set(value) { values["reject"] = value }

    var accept: String
        get() = (values["accept"] as? (String)) ?: "接听"
        set(value) { values["accept"] = value }

    var back: String
        get() = (values["back"] as? (String)) ?: "返回"
        set(value) { values["back"] = value }

    var confirm: String
        get() = (values["confirm"] as? (String)) ?: "确定"
        set(value) { values["confirm"] = value }

    var confirmCount: (Int) -> String
        get() = (values["confirmCount"] as? ((Int) -> String)) ?: { "确定 ($it)" }
        set(value) { values["confirmCount"] = value }

    var memberCount: (Int) -> String
        get() = (values["memberCount"] as? ((Int) -> String)) ?: { "$it 名成员" }
        set(value) { values["memberCount"] = value }

    var clear: String
        get() = (values["clear"] as? (String)) ?: "清除"
        set(value) { values["clear"] = value }

    var retry: String
        get() = (values["retry"] as? (String)) ?: "重试"
        set(value) { values["retry"] = value }

    var save: String
        get() = (values["save"] as? (String)) ?: "保存"
        set(value) { values["save"] = value }

    var loadMore: String
        get() = (values["loadMore"] as? (String)) ?: "加载更多"
        set(value) { values["loadMore"] = value }

    var unread: String
        get() = (values["unread"] as? (String)) ?: "未读"
        set(value) { values["unread"] = value }

    var messagePending: String
        get() = (values["messagePending"] as? String) ?: "等待发送"
        set(value) { values["messagePending"] = value }
    var messageSending: String
        get() = (values["messageSending"] as? String) ?: "发送中"
        set(value) { values["messageSending"] = value }
    var messageSent: String
        get() = (values["messageSent"] as? String) ?: "已发送"
        set(value) { values["messageSent"] = value }
    var messageRead: String
        get() = (values["messageRead"] as? String) ?: "已读"
        set(value) { values["messageRead"] = value }
    var messageFailed: String
        get() = (values["messageFailed"] as? String) ?: "发送失败"
        set(value) { values["messageFailed"] = value }
    var messageEdited: String
        get() = (values["messageEdited"] as? String) ?: "已编辑"
        set(value) { values["messageEdited"] = value }
    var messageReadOnce: String
        get() = (values["messageReadOnce"] as? String) ?: "仅可查看一次"
        set(value) { values["messageReadOnce"] = value }
    var messageBurnAfterRead: String
        get() = (values["messageBurnAfterRead"] as? String) ?: "阅后即焚"
        set(value) { values["messageBurnAfterRead"] = value }
    var messageExpired: String
        get() = (values["messageExpired"] as? String) ?: "已过期"
        set(value) { values["messageExpired"] = value }

    var select: String
        get() = (values["select"] as? (String)) ?: "选择"
        set(value) { values["select"] = value }

    var wordCharCount: (Int, Int) -> String
        get() = (values["wordCharCount"] as? ((Int, Int) -> String)) ?: { w, c -> "$w 个词 · $c 字符" }
        set(value) { values["wordCharCount"] = value }

    var changeAvatar: String
        get() = (values["changeAvatar"] as? (String)) ?: "更换头像"
        set(value) { values["changeAvatar"] = value }

    var qrCode: String
        get() = (values["qrCode"] as? (String)) ?: "二维码"
        set(value) { values["qrCode"] = value }

    var play: String
        get() = (values["play"] as? (String)) ?: "播放"
        set(value) { values["play"] = value }

    var pause: String
        get() = (values["pause"] as? (String)) ?: "暂停"
        set(value) { values["pause"] = value }

    var download: String
        get() = (values["download"] as? (String)) ?: "下载"
        set(value) { values["download"] = value }

    var showInFolder: String
        get() = (values["showInFolder"] as? (String)) ?: "在文件夹中显示"
        set(value) { values["showInFolder"] = value }

    var downloading: String
        get() = (values["downloading"] as? (String)) ?: "下载中"
        set(value) { values["downloading"] = value }

    var downloaded: String
        get() = (values["downloaded"] as? (String)) ?: "已下载"
        set(value) { values["downloaded"] = value }

    var imagePreviewClose: String
        get() = (values["imagePreviewClose"] as? (String)) ?: "关闭预览"
        set(value) { values["imagePreviewClose"] = value }
    var imagePreviewPrevious: String
        get() = (values["imagePreviewPrevious"] as? (String)) ?: "上一张"
        set(value) { values["imagePreviewPrevious"] = value }
    var imagePreviewNext: String
        get() = (values["imagePreviewNext"] as? (String)) ?: "下一张"
        set(value) { values["imagePreviewNext"] = value }
    var imagePreviewPosition: (Int, Int) -> String
        get() = (values["imagePreviewPosition"] as? ((Int, Int) -> String)) ?: { index, count -> "第 $index 张，共 $count 张" }
        set(value) { values["imagePreviewPosition"] = value }

    var imagePreviewOpen: String
        get() = (values["imagePreviewOpen"] as? (String)) ?: "查看图片"
        set(value) { values["imagePreviewOpen"] = value }

    var voiceMessage: String
        get() = (values["voiceMessage"] as? (String)) ?: "语音"
        set(value) { values["voiceMessage"] = value }

    var voiceDuration: (Int) -> String
        get() = (values["voiceDuration"] as? ((Int) -> String)) ?: { "$it 秒" }
        set(value) { values["voiceDuration"] = value }

    var voicePlaybackFailed: String
        get() = (values["voicePlaybackFailed"] as? (String)) ?: "播放失败"
        set(value) { values["voicePlaybackFailed"] = value }

    var videoLoadFailed: String
        get() = (values["videoLoadFailed"] as? (String)) ?: "视频无法播放"
        set(value) { values["videoLoadFailed"] = value }

    var mediaUnavailableImage: String
        get() = (values["mediaUnavailableImage"] as? (String)) ?: "图片暂时无法加载"
        set(value) { values["mediaUnavailableImage"] = value }

    var mediaUnavailableVideo: String
        get() = (values["mediaUnavailableVideo"] as? (String)) ?: "视频暂时无法加载"
        set(value) { values["mediaUnavailableVideo"] = value }

    var mediaUnavailableAudio: String
        get() = (values["mediaUnavailableAudio"] as? (String)) ?: "语音暂时无法加载"
        set(value) { values["mediaUnavailableAudio"] = value }

    var imageLoadFailed: String
        get() = (values["imageLoadFailed"] as? (String)) ?: "图片加载失败"
        set(value) { values["imageLoadFailed"] = value }

    var search: String
        get() = (values["search"] as? (String)) ?: "搜索"
        set(value) { values["search"] = value }

    var reload: String
        get() = (values["reload"] as? (String)) ?: "重新加载"
        set(value) { values["reload"] = value }

    var today: String
        get() = (values["today"] as? (String)) ?: "今天"
        set(value) { values["today"] = value }

    var yesterday: String
        get() = (values["yesterday"] as? (String)) ?: "昨天"
        set(value) { values["yesterday"] = value }

    var timeRange: String
        get() = (values["timeRange"] as? (String)) ?: "时间范围"
        set(value) { values["timeRange"] = value }

    var searchIdleHint: String
        get() = (values["searchIdleHint"] as? (String)) ?: "输入关键词或选择类型"
        set(value) { values["searchIdleHint"] = value }

    var selectDevice: String
        get() = (values["selectDevice"] as? (String)) ?: "选择设备"
        set(value) { values["selectDevice"] = value }

    var confirmAction: String
        get() = (values["confirmAction"] as? (String)) ?: "确认"
        set(value) { values["confirmAction"] = value }

    var noContent: String
        get() = (values["noContent"] as? (String)) ?: "暂无内容"
        set(value) { values["noContent"] = value }

    var noConversations: String
        get() = (values["noConversations"] as? (String)) ?: "暂无会话"
        set(value) { values["noConversations"] = value }

    var noGroups: String
        get() = (values["noGroups"] as? (String)) ?: "暂无群组"
        set(value) { values["noGroups"] = value }

    var groupMembers: String
        get() = (values["groupMembers"] as? (String)) ?: "群成员"
        set(value) { values["groupMembers"] = value }

    var groupOwner: String
        get() = (values["groupOwner"] as? (String)) ?: "群主"
        set(value) { values["groupOwner"] = value }

    var groupAdmin: String
        get() = (values["groupAdmin"] as? (String)) ?: "管理员"
        set(value) { values["groupAdmin"] = value }

    var addMember: String
        get() = (values["addMember"] as? (String)) ?: "加成员"
        set(value) { values["addMember"] = value }

    var loginDevices: String
        get() = (values["loginDevices"] as? (String)) ?: "登录设备"
        set(value) { values["loginDevices"] = value }

    var currentDevice: String
        get() = (values["currentDevice"] as? (String)) ?: "当前设备"
        set(value) { values["currentDevice"] = value }

    var filesAndMedia: String
        get() = (values["filesAndMedia"] as? (String)) ?: "文件与媒体"
        set(value) { values["filesAndMedia"] = value }

    var notificationSettings: String
        get() = (values["notificationSettings"] as? (String)) ?: "通知设置"
        set(value) { values["notificationSettings"] = value }

    var notificationDeliveryTitle: String
        get() = (values["notificationDeliveryTitle"] as? (String)) ?: "通知"
        set(value) { values["notificationDeliveryTitle"] = value }

    var notificationDeliveryNewMessages: String
        get() = (values["notificationDeliveryNewMessages"] as? (String)) ?: "新消息通知"
        set(value) { values["notificationDeliveryNewMessages"] = value }

    var notificationStatusOn: String
        get() = (values["notificationStatusOn"] as? (String)) ?: "已开启"
        set(value) { values["notificationStatusOn"] = value }

    var notificationStatusOff: String
        get() = (values["notificationStatusOff"] as? (String)) ?: "已关闭"
        set(value) { values["notificationStatusOff"] = value }

    var notificationStatusNotTurnedOn: String
        get() = (values["notificationStatusNotTurnedOn"] as? (String)) ?: "未开启"
        set(value) { values["notificationStatusNotTurnedOn"] = value }

    var backgroundDeliveryLabel: String
        get() = (values["backgroundDeliveryLabel"] as? (String)) ?: "后台接收消息"
        set(value) { values["backgroundDeliveryLabel"] = value }

    var backgroundDeliveryUnrestricted: String
        get() = (values["backgroundDeliveryUnrestricted"] as? (String)) ?: "不受限制"
        set(value) { values["backgroundDeliveryUnrestricted"] = value }

    var backgroundDeliveryOptimized: String
        get() = (values["backgroundDeliveryOptimized"] as? (String)) ?: "已优化"
        set(value) { values["backgroundDeliveryOptimized"] = value }

    var backgroundDeliveryRestricted: String
        get() = (values["backgroundDeliveryRestricted"] as? (String)) ?: "受限制"
        set(value) { values["backgroundDeliveryRestricted"] = value }

    var backgroundDeliveryExplanation: String
        get() = (values["backgroundDeliveryExplanation"] as? (String)) ?: "新消息到达时，应用需要在后台短暂运行，才能同步消息并提醒你。系统限制后台运行时，提醒可能延迟或收不到。"
        set(value) { values["backgroundDeliveryExplanation"] = value }

    var backgroundDeliveryAutoStartHint: String
        get() = (values["backgroundDeliveryAutoStartHint"] as? (String)) ?: "这台手机还会管理哪些应用能在后台启动，请允许本应用自启动。"
        set(value) { values["backgroundDeliveryAutoStartHint"] = value }

    var backgroundDeliveryBattery: String
        get() = (values["backgroundDeliveryBattery"] as? (String)) ?: "电池使用"
        set(value) { values["backgroundDeliveryBattery"] = value }

    var backgroundDeliveryAutoStart: String
        get() = (values["backgroundDeliveryAutoStart"] as? (String)) ?: "自启动管理"
        set(value) { values["backgroundDeliveryAutoStart"] = value }

    var residentConnectionLabel: String
        get() = (values["residentConnectionLabel"] as? (String)) ?: "后台保持连接"
        set(value) { values["residentConnectionLabel"] = value }

    var residentConnectionDescription: String
        get() = (values["residentConnectionDescription"] as? (String)) ?: "没有推送服务时，用一条常驻通知让应用在后台保持连接，新消息及时送达。会多耗一些电。"
        set(value) { values["residentConnectionDescription"] = value }

    var residentConnectionBattery: String
        get() = (values["residentConnectionBattery"] as? (String)) ?: "关闭电池优化"
        set(value) { values["residentConnectionBattery"] = value }

    var residentConnectionBatteryDescription: String
        get() = (values["residentConnectionBatteryDescription"] as? (String)) ?: "电池优化开着时，系统可能断开后台连接。"
        set(value) { values["residentConnectionBatteryDescription"] = value }

    var inAppNotificationLabel: String
        get() = (values["inAppNotificationLabel"] as? (String)) ?: "新消息"
        set(value) { values["inAppNotificationLabel"] = value }

    var inAppNotificationOpenHint: String
        get() = (values["inAppNotificationOpenHint"] as? (String)) ?: "打开会话"
        set(value) { values["inAppNotificationOpenHint"] = value }

    var inAppNotificationMention: String
        get() = (values["inAppNotificationMention"] as? (String)) ?: "[有人@我]"
        set(value) { values["inAppNotificationMention"] = value }

    var inAppNotificationUrgent: String
        get() = (values["inAppNotificationUrgent"] as? (String)) ?: "[加急]"
        set(value) { values["inAppNotificationUrgent"] = value }

    var quietHoursTitle: String
        get() = (values["quietHoursTitle"] as? (String)) ?: "勿扰"
        set(value) { values["quietHoursTitle"] = value }

    var quietHoursLabel: String
        get() = (values["quietHoursLabel"] as? (String)) ?: "勿扰时段"
        set(value) { values["quietHoursLabel"] = value }

    var quietHoursStart: String
        get() = (values["quietHoursStart"] as? (String)) ?: "开始时间"
        set(value) { values["quietHoursStart"] = value }

    var quietHoursEnd: String
        get() = (values["quietHoursEnd"] as? (String)) ?: "结束时间"
        set(value) { values["quietHoursEnd"] = value }

    var quietHoursRepeat: String
        get() = (values["quietHoursRepeat"] as? (String)) ?: "重复"
        set(value) { values["quietHoursRepeat"] = value }

    var quietHoursAllowMentions: String
        get() = (values["quietHoursAllowMentions"] as? (String)) ?: "@我的消息照常提醒"
        set(value) { values["quietHoursAllowMentions"] = value }

    var quietHoursFooter: String
        get() = (values["quietHoursFooter"] as? (String)) ?: "勿扰时段内新消息静默送达，不响铃也不振动；加急消息仍会提醒。"
        set(value) { values["quietHoursFooter"] = value }

    var weekdayEveryDay: String
        get() = (values["weekdayEveryDay"] as? (String)) ?: "每天"
        set(value) { values["weekdayEveryDay"] = value }

    var weekdayWeekdays: String
        get() = (values["weekdayWeekdays"] as? (String)) ?: "工作日"
        set(value) { values["weekdayWeekdays"] = value }

    var weekdayWeekends: String
        get() = (values["weekdayWeekends"] as? (String)) ?: "周末"
        set(value) { values["weekdayWeekends"] = value }

    var weekdayMonday: String
        get() = (values["weekdayMonday"] as? (String)) ?: "周一"
        set(value) { values["weekdayMonday"] = value }

    var weekdayTuesday: String
        get() = (values["weekdayTuesday"] as? (String)) ?: "周二"
        set(value) { values["weekdayTuesday"] = value }

    var weekdayWednesday: String
        get() = (values["weekdayWednesday"] as? (String)) ?: "周三"
        set(value) { values["weekdayWednesday"] = value }

    var weekdayThursday: String
        get() = (values["weekdayThursday"] as? (String)) ?: "周四"
        set(value) { values["weekdayThursday"] = value }

    var weekdayFriday: String
        get() = (values["weekdayFriday"] as? (String)) ?: "周五"
        set(value) { values["weekdayFriday"] = value }

    var weekdaySaturday: String
        get() = (values["weekdaySaturday"] as? (String)) ?: "周六"
        set(value) { values["weekdaySaturday"] = value }

    var weekdaySunday: String
        get() = (values["weekdaySunday"] as? (String)) ?: "周日"
        set(value) { values["weekdaySunday"] = value }

    var notificationPreviewTitle: String
        get() = (values["notificationPreviewTitle"] as? (String)) ?: "通知内容"
        set(value) { values["notificationPreviewTitle"] = value }

    var notificationPreviewLabel: String
        get() = (values["notificationPreviewLabel"] as? (String)) ?: "通知预览"
        set(value) { values["notificationPreviewLabel"] = value }

    var notificationPreviewFull: String
        get() = (values["notificationPreviewFull"] as? (String)) ?: "发送者和内容"
        set(value) { values["notificationPreviewFull"] = value }

    var notificationPreviewSenderOnly: String
        get() = (values["notificationPreviewSenderOnly"] as? (String)) ?: "仅发送者"
        set(value) { values["notificationPreviewSenderOnly"] = value }

    var notificationPreviewHidden: String
        get() = (values["notificationPreviewHidden"] as? (String)) ?: "不显示"
        set(value) { values["notificationPreviewHidden"] = value }

    var notificationPreviewFooter: String
        get() = (values["notificationPreviewFooter"] as? (String)) ?: "锁屏和通知横幅里显示的内容。选择「不显示」时只提示有新消息。"
        set(value) { values["notificationPreviewFooter"] = value }

    var multiDeviceTitle: String
        get() = (values["multiDeviceTitle"] as? (String)) ?: "多设备"
        set(value) { values["multiDeviceTitle"] = value }

    var multiDeviceLabel: String
        get() = (values["multiDeviceLabel"] as? (String)) ?: "其他设备活跃时"
        set(value) { values["multiDeviceLabel"] = value }

    var multiDeviceDelay: String
        get() = (values["multiDeviceDelay"] as? (String)) ?: "稍后提醒"
        set(value) { values["multiDeviceDelay"] = value }

    var multiDeviceImmediate: String
        get() = (values["multiDeviceImmediate"] as? (String)) ?: "立即提醒"
        set(value) { values["multiDeviceImmediate"] = value }

    var multiDeviceBadgeOnly: String
        get() = (values["multiDeviceBadgeOnly"] as? (String)) ?: "只更新角标"
        set(value) { values["multiDeviceBadgeOnly"] = value }

    var multiDeviceFooter: String
        get() = (values["multiDeviceFooter"] as? (String)) ?: "你在电脑等其他设备上使用时，手机怎样提醒。稍后提醒会等待片刻，这期间在其他设备上看过就不再提醒。"
        set(value) { values["multiDeviceFooter"] = value }

    var inAppNotificationCount: (Int) -> String
        get() = (values["inAppNotificationCount"] as? ((Int) -> String)) ?: { "[${it}条]" }
        set(value) { values["inAppNotificationCount"] = value }

    var quietHoursNextDay: (String) -> String
        get() = (values["quietHoursNextDay"] as? ((String) -> String)) ?: { "次日 $it" }
        set(value) { values["quietHoursNextDay"] = value }

    var transferQueue: String
        get() = (values["transferQueue"] as? (String)) ?: "传输队列"
        set(value) { values["transferQueue"] = value }

    var noTransfers: String
        get() = (values["noTransfers"] as? (String)) ?: "暂无传输任务"
        set(value) { values["noTransfers"] = value }

    var retryFailedTransfers: String
        get() = (values["retryFailedTransfers"] as? (String)) ?: "重试失败任务"
        set(value) { values["retryFailedTransfers"] = value }

    var permissionNoun: (FlarePermissionKind) -> String
        get() = (values["permissionNoun"] as? ((FlarePermissionKind) -> String)) ?: {
            when (it) {
            FlarePermissionKind.Microphone -> "麦克风"
            FlarePermissionKind.Camera -> "摄像头"
            FlarePermissionKind.Notifications -> "通知"
            FlarePermissionKind.Storage -> "存储空间"
            FlarePermissionKind.Photos -> "相册"
            FlarePermissionKind.Contacts -> "通讯录"
            FlarePermissionKind.Location -> "位置信息"
            FlarePermissionKind.Screen -> "屏幕录制"
            }
            }
        set(value) { values["permissionNoun"] = value }

    var permissionVerb: (FlarePermissionKind) -> String
        get() = (values["permissionVerb"] as? ((FlarePermissionKind) -> String)) ?: {
            when (it) {
            FlarePermissionKind.Microphone -> "使用麦克风"
            FlarePermissionKind.Camera -> "使用摄像头"
            FlarePermissionKind.Notifications -> "发送通知"
            FlarePermissionKind.Storage -> "访问存储空间"
            FlarePermissionKind.Photos -> "访问相册"
            FlarePermissionKind.Contacts -> "访问通讯录"
            FlarePermissionKind.Location -> "获取位置信息"
            FlarePermissionKind.Screen -> "录制屏幕内容"
            }
            }
        set(value) { values["permissionVerb"] = value }

    var permissionTitle: (String) -> String
        get() = (values["permissionTitle"] as? ((String) -> String)) ?: { "需要${it}权限" }
        set(value) { values["permissionTitle"] = value }

    var permissionFeatureFallback: String
        get() = (values["permissionFeatureFallback"] as? (String)) ?: "此功能"
        set(value) { values["permissionFeatureFallback"] = value }

    var permissionUndeterminedBody: (String, String) -> String
        get() = (values["permissionUndeterminedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${feature}需要${verb}，请允许后继续。" }
        set(value) { values["permissionUndeterminedBody"] = value }

    var permissionDeniedBody: (String, String) -> String
        get() = (values["permissionDeniedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${verb}的权限已被拒绝，${feature}无法使用。请前往系统设置开启。" }
        set(value) { values["permissionDeniedBody"] = value }

    var permissionRestrictedBody: (String, String) -> String
        get() = (values["permissionRestrictedBody"] as? ((String, String) -> String)) ?: { feature, verb -> "${verb}的权限受设备或组织策略限制，${feature}暂不可用。" }
        set(value) { values["permissionRestrictedBody"] = value }

    var permissionUnavailableBody: (String, String) -> String
        get() = (values["permissionUnavailableBody"] as? ((String, String) -> String)) ?: { feature, verb -> "当前设备或运行环境不支持${verb}，${feature}暂不可用。" }
        set(value) { values["permissionUnavailableBody"] = value }

    var permissionAllow: String
        get() = (values["permissionAllow"] as? (String)) ?: "允许"
        set(value) { values["permissionAllow"] = value }

    var permissionOpenSettings: String
        get() = (values["permissionOpenSettings"] as? (String)) ?: "前往设置"
        set(value) { values["permissionOpenSettings"] = value }

    var permissionStateLabel: (FlarePermissionState) -> String
        get() = (values["permissionStateLabel"] as? ((FlarePermissionState) -> String)) ?: {
            when (it) {
            FlarePermissionState.Undetermined -> "未授权"
            FlarePermissionState.Denied -> "已拒绝"
            FlarePermissionState.Restricted -> "受限制"
            FlarePermissionState.Unavailable -> "不可用"
            FlarePermissionState.Granted -> "已允许"
            }
            }
        set(value) { values["permissionStateLabel"] = value }

    var permissionDismiss: String
        get() = (values["permissionDismiss"] as? (String)) ?: "知道了"
        set(value) { values["permissionDismiss"] = value }

    var permissionNotNow: String
        get() = (values["permissionNotNow"] as? (String)) ?: "以后再说"
        set(value) { values["permissionNotNow"] = value }

    var permissionSoftAskNotificationsTitle: String
        get() = (values["permissionSoftAskNotificationsTitle"] as? (String)) ?: "及时收到新消息"
        set(value) { values["permissionSoftAskNotificationsTitle"] = value }

    var permissionSoftAskNotificationsBody: String
        get() = (values["permissionSoftAskNotificationsBody"] as? (String)) ?: "开启通知后，应用不在前台时也能收到新消息提醒。"
        set(value) { values["permissionSoftAskNotificationsBody"] = value }

    var permissionSoftAskNotificationsDeniedBody: String
        get() = (values["permissionSoftAskNotificationsDeniedBody"] as? (String)) ?: "通知已关闭。前往系统设置，在本应用的通知里打开「允许通知」，就能收到新消息提醒。"
        set(value) { values["permissionSoftAskNotificationsDeniedBody"] = value }

    var permissionSoftAskNotificationsAction: String
        get() = (values["permissionSoftAskNotificationsAction"] as? (String)) ?: "开启通知"
        set(value) { values["permissionSoftAskNotificationsAction"] = value }

    var composerPlaceholder: String
        get() = (values["composerPlaceholder"] as? (String)) ?: "消息"
        set(value) { values["composerPlaceholder"] = value }

    var composerReply: String
        get() = (values["composerReply"] as? (String)) ?: "回复"
        set(value) { values["composerReply"] = value }

    var composerEmoji: String
        get() = (values["composerEmoji"] as? (String)) ?: "表情"
        set(value) { values["composerEmoji"] = value }

    var composerMention: String
        get() = (values["composerMention"] as? (String)) ?: "提及"
        set(value) { values["composerMention"] = value }

    var composerVoice: String
        get() = (values["composerVoice"] as? (String)) ?: "语音"
        set(value) { values["composerVoice"] = value }

    var composerImage: String
        get() = (values["composerImage"] as? (String)) ?: "图片"
        set(value) { values["composerImage"] = value }

    var composerRichText: String
        get() = (values["composerRichText"] as? (String)) ?: "富文本"
        set(value) { values["composerRichText"] = value }

    var composerMore: String
        get() = (values["composerMore"] as? (String)) ?: "更多"
        set(value) { values["composerMore"] = value }

    var composerExpandInput: String
        get() = (values["composerExpandInput"] as? (String)) ?: "展开输入框"
        set(value) { values["composerExpandInput"] = value }

    var composerCollapseInput: String
        get() = (values["composerCollapseInput"] as? (String)) ?: "收起输入框"
        set(value) { values["composerCollapseInput"] = value }

    var composerFormatBold: String
        get() = (values["composerFormatBold"] as? (String)) ?: "加粗"
        set(value) { values["composerFormatBold"] = value }

    var composerFormatItalic: String
        get() = (values["composerFormatItalic"] as? (String)) ?: "斜体"
        set(value) { values["composerFormatItalic"] = value }

    var composerFormatStrike: String
        get() = (values["composerFormatStrike"] as? (String)) ?: "删除线"
        set(value) { values["composerFormatStrike"] = value }

    var composerFormatCode: String
        get() = (values["composerFormatCode"] as? (String)) ?: "代码"
        set(value) { values["composerFormatCode"] = value }

    var composerFormatLink: String
        get() = (values["composerFormatLink"] as? (String)) ?: "链接"
        set(value) { values["composerFormatLink"] = value }

    var composerFormatHeading: String
        get() = (values["composerFormatHeading"] as? (String)) ?: "标题"
        set(value) { values["composerFormatHeading"] = value }

    var composerFormatQuote: String
        get() = (values["composerFormatQuote"] as? (String)) ?: "引用"
        set(value) { values["composerFormatQuote"] = value }

    var composerFormatBullet: String
        get() = (values["composerFormatBullet"] as? (String)) ?: "无序列表"
        set(value) { values["composerFormatBullet"] = value }

    var composerFormatOrdered: String
        get() = (values["composerFormatOrdered"] as? (String)) ?: "有序列表"
        set(value) { values["composerFormatOrdered"] = value }

    var composerFormatUnderline: String
        get() = (values["composerFormatUnderline"] as? (String)) ?: "下划线"
        set(value) { values["composerFormatUnderline"] = value }

    var composerFormatImage: String
        get() = (values["composerFormatImage"] as? (String)) ?: "图片"
        set(value) { values["composerFormatImage"] = value }

    var composerFormatInlineCode: String
        get() = (values["composerFormatInlineCode"] as? (String)) ?: "行内代码"
        set(value) { values["composerFormatInlineCode"] = value }

    var composerFormatCodeBlock: String
        get() = (values["composerFormatCodeBlock"] as? (String)) ?: "代码块"
        set(value) { values["composerFormatCodeBlock"] = value }

    var composerFormatDivider: String
        get() = (values["composerFormatDivider"] as? (String)) ?: "分割线"
        set(value) { values["composerFormatDivider"] = value }

    var composerFormatParagraph: String
        get() = (values["composerFormatParagraph"] as? (String)) ?: "正文"
        set(value) { values["composerFormatParagraph"] = value }

    var composerFormatHeadingNumbered: String
        get() = (values["composerFormatHeadingNumbered"] as? (String)) ?: "标题 {level}"
        set(value) { values["composerFormatHeadingNumbered"] = value }

    var composerFormatTextStyle: String
        get() = (values["composerFormatTextStyle"] as? (String)) ?: "文本样式"
        set(value) { values["composerFormatTextStyle"] = value }

    var composerFormatToolbar: String
        get() = (values["composerFormatToolbar"] as? (String)) ?: "文本格式"
        set(value) { values["composerFormatToolbar"] = value }

    var composerSampleBold: String
        get() = (values["composerSampleBold"] as? (String)) ?: "粗体"
        set(value) { values["composerSampleBold"] = value }

    var composerSampleStrike: String
        get() = (values["composerSampleStrike"] as? (String)) ?: "删除线"
        set(value) { values["composerSampleStrike"] = value }

    var composerSampleItalic: String
        get() = (values["composerSampleItalic"] as? (String)) ?: "斜体"
        set(value) { values["composerSampleItalic"] = value }

    var composerSampleUnderline: String
        get() = (values["composerSampleUnderline"] as? (String)) ?: "下划线"
        set(value) { values["composerSampleUnderline"] = value }

    var composerSampleLink: String
        get() = (values["composerSampleLink"] as? (String)) ?: "链接"
        set(value) { values["composerSampleLink"] = value }

    var composerSampleImage: String
        get() = (values["composerSampleImage"] as? (String)) ?: "图片描述"
        set(value) { values["composerSampleImage"] = value }

    var composerSampleCode: String
        get() = (values["composerSampleCode"] as? (String)) ?: "代码"
        set(value) { values["composerSampleCode"] = value }

    var voiceHoldButtonLabel: String
        get() = (values["voiceHoldButtonLabel"] as? (String)) ?: "按住 说话"
        set(value) { values["voiceHoldButtonLabel"] = value }

    var voiceHoldButtonRecording: String
        get() = (values["voiceHoldButtonRecording"] as? (String)) ?: "松开发送 · 上滑取消"
        set(value) { values["voiceHoldButtonRecording"] = value }

    var voiceHoldButtonCancel: String
        get() = (values["voiceHoldButtonCancel"] as? (String)) ?: "松开取消"
        set(value) { values["voiceHoldButtonCancel"] = value }

    var composerReplyStripLabel: String
        get() = (values["composerReplyStripLabel"] as? (String)) ?: "回复"
        set(value) { values["composerReplyStripLabel"] = value }

    var inlineVoiceComposerAllowMicrophone: String
        get() = (values["inlineVoiceComposerAllowMicrophone"] as? (String)) ?: "请允许麦克风权限"
        set(value) { values["inlineVoiceComposerAllowMicrophone"] = value }

    var inlineVoiceComposerKeyboard: String
        get() = (values["inlineVoiceComposerKeyboard"] as? (String)) ?: "返回键盘并删除录音"
        set(value) { values["inlineVoiceComposerKeyboard"] = value }

    var inlineVoiceComposerPause: String
        get() = (values["inlineVoiceComposerPause"] as? (String)) ?: "暂停录音"
        set(value) { values["inlineVoiceComposerPause"] = value }

    var inlineVoiceComposerStart: String
        get() = (values["inlineVoiceComposerStart"] as? (String)) ?: "开始录音"
        set(value) { values["inlineVoiceComposerStart"] = value }

    var inlineVoiceComposerPreview: String
        get() = (values["inlineVoiceComposerPreview"] as? (String)) ?: "试听 / 暂停"
        set(value) { values["inlineVoiceComposerPreview"] = value }

    var inlineVoiceComposerResume: String
        get() = (values["inlineVoiceComposerResume"] as? (String)) ?: "继续录音"
        set(value) { values["inlineVoiceComposerResume"] = value }

    var inlineVoiceComposerDiscard: String
        get() = (values["inlineVoiceComposerDiscard"] as? (String)) ?: "删除录音"
        set(value) { values["inlineVoiceComposerDiscard"] = value }

    var inlineVoiceComposerSendFailed: String
        get() = (values["inlineVoiceComposerSendFailed"] as? (String)) ?: "发送失败，可重试"
        set(value) { values["inlineVoiceComposerSendFailed"] = value }

    var emojiStickerPickerEmoji: String
        get() = (values["emojiStickerPickerEmoji"] as? (String)) ?: "表情"
        set(value) { values["emojiStickerPickerEmoji"] = value }

    var emojiStickerPickerAll: String
        get() = (values["emojiStickerPickerAll"] as? (String)) ?: "所有表情"
        set(value) { values["emojiStickerPickerAll"] = value }

    var emojiStickerPickerLoading: String
        get() = (values["emojiStickerPickerLoading"] as? (String)) ?: "正在加载表情"
        set(value) { values["emojiStickerPickerLoading"] = value }

    var groupPermissionMatrixTitle: String
        get() = (values["groupPermissionMatrixTitle"] as? (String)) ?: "群设置"
        set(value) { values["groupPermissionMatrixTitle"] = value }

    var groupPermissionMatrixReadOnlyHint: String
        get() = (values["groupPermissionMatrixReadOnlyHint"] as? (String)) ?: "仅群主和管理员可修改"
        set(value) { values["groupPermissionMatrixReadOnlyHint"] = value }

    var groupPermissionMatrixJoinPolicy: String
        get() = (values["groupPermissionMatrixJoinPolicy"] as? (String)) ?: "加群方式"
        set(value) { values["groupPermissionMatrixJoinPolicy"] = value }

    var groupPermissionMatrixJoinPolicyDescription: String
        get() = (values["groupPermissionMatrixJoinPolicyDescription"] as? (String)) ?: "决定他人如何加入本群"
        set(value) { values["groupPermissionMatrixJoinPolicyDescription"] = value }

    var groupPermissionMatrixJoinInvite: String
        get() = (values["groupPermissionMatrixJoinInvite"] as? (String)) ?: "仅邀请"
        set(value) { values["groupPermissionMatrixJoinInvite"] = value }

    var groupPermissionMatrixJoinApproval: String
        get() = (values["groupPermissionMatrixJoinApproval"] as? (String)) ?: "需管理员审批"
        set(value) { values["groupPermissionMatrixJoinApproval"] = value }

    var groupPermissionMatrixJoinOpen: String
        get() = (values["groupPermissionMatrixJoinOpen"] as? (String)) ?: "允许直接加入"
        set(value) { values["groupPermissionMatrixJoinOpen"] = value }

    var groupPermissionMatrixUnknownJoinPolicy: String
        get() = (values["groupPermissionMatrixUnknownJoinPolicy"] as? (String)) ?: "当前加群方式未知，请重新选择"
        set(value) { values["groupPermissionMatrixUnknownJoinPolicy"] = value }

    var groupPermissionMatrixMuteAll: String
        get() = (values["groupPermissionMatrixMuteAll"] as? (String)) ?: "全员禁言"
        set(value) { values["groupPermissionMatrixMuteAll"] = value }

    var groupPermissionMatrixMuteAllDescription: String
        get() = (values["groupPermissionMatrixMuteAllDescription"] as? (String)) ?: "开启后仅群主和管理员可发言"
        set(value) { values["groupPermissionMatrixMuteAllDescription"] = value }

    var groupPermissionMatrixOnlyAdminCanAtAll: String
        get() = (values["groupPermissionMatrixOnlyAdminCanAtAll"] as? (String)) ?: "仅管理员可 @所有人"
        set(value) { values["groupPermissionMatrixOnlyAdminCanAtAll"] = value }

    var groupPermissionMatrixOnlyAdminCanAtAllDescription: String
        get() = (values["groupPermissionMatrixOnlyAdminCanAtAllDescription"] as? (String)) ?: "限制 @所有人 的使用范围"
        set(value) { values["groupPermissionMatrixOnlyAdminCanAtAllDescription"] = value }

    var groupPermissionMatrixOnlyAdminCanPin: String
        get() = (values["groupPermissionMatrixOnlyAdminCanPin"] as? (String)) ?: "仅管理员可置顶消息"
        set(value) { values["groupPermissionMatrixOnlyAdminCanPin"] = value }

    var groupPermissionMatrixOnlyAdminCanPinDescription: String
        get() = (values["groupPermissionMatrixOnlyAdminCanPinDescription"] as? (String)) ?: "限制群内置顶消息的权限"
        set(value) { values["groupPermissionMatrixOnlyAdminCanPinDescription"] = value }

    var groupPermissionMatrixShareCardPermission: String
        get() = (values["groupPermissionMatrixShareCardPermission"] as? (String)) ?: "允许分享群名片"
        set(value) { values["groupPermissionMatrixShareCardPermission"] = value }

    var groupPermissionMatrixShareCardPermissionDescription: String
        get() = (values["groupPermissionMatrixShareCardPermissionDescription"] as? (String)) ?: "关闭后成员不能把本群分享给他人"
        set(value) { values["groupPermissionMatrixShareCardPermissionDescription"] = value }

    var groupPermissionMatrixOn: String
        get() = (values["groupPermissionMatrixOn"] as? (String)) ?: "已开启"
        set(value) { values["groupPermissionMatrixOn"] = value }

    var groupPermissionMatrixOff: String
        get() = (values["groupPermissionMatrixOff"] as? (String)) ?: "已关闭"
        set(value) { values["groupPermissionMatrixOff"] = value }

    var groupPermissionMatrixBusy: String
        get() = (values["groupPermissionMatrixBusy"] as? (String)) ?: "提交中"
        set(value) { values["groupPermissionMatrixBusy"] = value }

    var groupPermissionMatrixDismissError: String
        get() = (values["groupPermissionMatrixDismissError"] as? (String)) ?: "忽略此错误"
        set(value) { values["groupPermissionMatrixDismissError"] = value }

    var conversationBatchToolbarEmpty: String
        get() = (values["conversationBatchToolbarEmpty"] as? (String)) ?: "请选择会话"
        set(value) { values["conversationBatchToolbarEmpty"] = value }

    var conversationBatchToolbarMarkRead: String
        get() = (values["conversationBatchToolbarMarkRead"] as? (String)) ?: "标为已读"
        set(value) { values["conversationBatchToolbarMarkRead"] = value }

    var conversationBatchToolbarMute: String
        get() = (values["conversationBatchToolbarMute"] as? (String)) ?: "免打扰"
        set(value) { values["conversationBatchToolbarMute"] = value }

    var conversationBatchToolbarArchive: String
        get() = (values["conversationBatchToolbarArchive"] as? (String)) ?: "归档"
        set(value) { values["conversationBatchToolbarArchive"] = value }

    var conversationBatchToolbarCancel: String
        get() = (values["conversationBatchToolbarCancel"] as? (String)) ?: "取消选择"
        set(value) { values["conversationBatchToolbarCancel"] = value }

    var conversationBatchToolbarBusy: String
        get() = (values["conversationBatchToolbarBusy"] as? (String)) ?: "处理中"
        set(value) { values["conversationBatchToolbarBusy"] = value }

    var conversationBatchToolbarSucceededSummary: String
        get() = (values["conversationBatchToolbarSucceededSummary"] as? (String)) ?: "成功 {n} 项"
        set(value) { values["conversationBatchToolbarSucceededSummary"] = value }

    var conversationBatchToolbarFailedSummary: String
        get() = (values["conversationBatchToolbarFailedSummary"] as? (String)) ?: "{n} 项失败"
        set(value) { values["conversationBatchToolbarFailedSummary"] = value }

    var conversationBatchToolbarRetryFailed: String
        get() = (values["conversationBatchToolbarRetryFailed"] as? (String)) ?: "重试失败项"
        set(value) { values["conversationBatchToolbarRetryFailed"] = value }

    var conversationBatchToolbarDismiss: String
        get() = (values["conversationBatchToolbarDismiss"] as? (String)) ?: "关闭结果"
        set(value) { values["conversationBatchToolbarDismiss"] = value }

    var conversationBatchToolbarExpand: String
        get() = (values["conversationBatchToolbarExpand"] as? (String)) ?: "查看详情"
        set(value) { values["conversationBatchToolbarExpand"] = value }

    var conversationBatchToolbarMaxSelection: String
        get() = (values["conversationBatchToolbarMaxSelection"] as? (String)) ?: "最多可选 {n} 项"
        set(value) { values["conversationBatchToolbarMaxSelection"] = value }

    var memberRoleSheetMemberRole: String
        get() = (values["memberRoleSheetMemberRole"] as? (String)) ?: "成员"
        set(value) { values["memberRoleSheetMemberRole"] = value }

    var memberRoleSheetMuted: String
        get() = (values["memberRoleSheetMuted"] as? (String)) ?: "已禁言"
        set(value) { values["memberRoleSheetMuted"] = value }

    var memberRoleSheetPromote: String
        get() = (values["memberRoleSheetPromote"] as? (String)) ?: "设为管理员"
        set(value) { values["memberRoleSheetPromote"] = value }

    var memberRoleSheetDemote: String
        get() = (values["memberRoleSheetDemote"] as? (String)) ?: "取消管理员"
        set(value) { values["memberRoleSheetDemote"] = value }

    var memberRoleSheetMute: String
        get() = (values["memberRoleSheetMute"] as? (String)) ?: "禁言"
        set(value) { values["memberRoleSheetMute"] = value }

    var memberRoleSheetUnmute: String
        get() = (values["memberRoleSheetUnmute"] as? (String)) ?: "解除禁言"
        set(value) { values["memberRoleSheetUnmute"] = value }

    var memberRoleSheetRemove: String
        get() = (values["memberRoleSheetRemove"] as? (String)) ?: "移出群聊"
        set(value) { values["memberRoleSheetRemove"] = value }

    var memberRoleSheetTransferOwner: String
        get() = (values["memberRoleSheetTransferOwner"] as? (String)) ?: "转让群主"
        set(value) { values["memberRoleSheetTransferOwner"] = value }

    var memberRoleSheetDangerGroup: String
        get() = (values["memberRoleSheetDangerGroup"] as? (String)) ?: "危险操作"
        set(value) { values["memberRoleSheetDangerGroup"] = value }

    var memberRoleSheetEmpty: String
        get() = (values["memberRoleSheetEmpty"] as? (String)) ?: "你没有管理权限"
        set(value) { values["memberRoleSheetEmpty"] = value }

    var memberRoleSheetOwnerProtected: String
        get() = (values["memberRoleSheetOwnerProtected"] as? (String)) ?: "群主不可被管理"
        set(value) { values["memberRoleSheetOwnerProtected"] = value }

    var inviteCodeLabel: String
        get() = (values["inviteCodeLabel"] as? (String)) ?: "邀请码"
        set(value) { values["inviteCodeLabel"] = value }

    var inviteCodePlaceholder: String
        get() = (values["inviteCodePlaceholder"] as? (String)) ?: "请输入邀请码"
        set(value) { values["inviteCodePlaceholder"] = value }

    var inviteCodeOptional: String
        get() = (values["inviteCodeOptional"] as? (String)) ?: "选填"
        set(value) { values["inviteCodeOptional"] = value }

    var inviteCodeChecking: String
        get() = (values["inviteCodeChecking"] as? (String)) ?: "正在校验邀请码…"
        set(value) { values["inviteCodeChecking"] = value }

    var inviteCodeValid: String
        get() = (values["inviteCodeValid"] as? (String)) ?: "邀请码可用"
        set(value) { values["inviteCodeValid"] = value }

    var inviteCodeInviter: String
        get() = (values["inviteCodeInviter"] as? (String)) ?: "邀请人：{name}"
        set(value) { values["inviteCodeInviter"] = value }

    var inviteCodeInvalid: String
        get() = (values["inviteCodeInvalid"] as? (String)) ?: "邀请码无效"
        set(value) { values["inviteCodeInvalid"] = value }

    var inviteCodeScan: String
        get() = (values["inviteCodeScan"] as? (String)) ?: "扫码填入邀请码"
        set(value) { values["inviteCodeScan"] = value }

    var myInviteTitle: String
        get() = (values["myInviteTitle"] as? (String)) ?: "我的邀请"
        set(value) { values["myInviteTitle"] = value }

    var myInviteCodeLabel: String
        get() = (values["myInviteCodeLabel"] as? (String)) ?: "我的邀请码"
        set(value) { values["myInviteCodeLabel"] = value }

    var myInviteCodeUnavailable: String
        get() = (values["myInviteCodeUnavailable"] as? (String)) ?: "邀请码暂不可用"
        set(value) { values["myInviteCodeUnavailable"] = value }

    var myInviteCopy: String
        get() = (values["myInviteCopy"] as? (String)) ?: "复制"
        set(value) { values["myInviteCopy"] = value }

    var myInviteQrHint: String
        get() = (values["myInviteQrHint"] as? (String)) ?: "扫码注册"
        set(value) { values["myInviteQrHint"] = value }

    var myInviteShare: String
        get() = (values["myInviteShare"] as? (String)) ?: "分享"
        set(value) { values["myInviteShare"] = value }

    var myInviteRegenerate: String
        get() = (values["myInviteRegenerate"] as? (String)) ?: "重新生成"
        set(value) { values["myInviteRegenerate"] = value }

    var myInviteRegenerating: String
        get() = (values["myInviteRegenerating"] as? (String)) ?: "生成中…"
        set(value) { values["myInviteRegenerating"] = value }

    var myInviteCooldown: String
        get() = (values["myInviteCooldown"] as? (String)) ?: "{time} 后可重新生成"
        set(value) { values["myInviteCooldown"] = value }

    var myInviteUnitMinutes: String
        get() = (values["myInviteUnitMinutes"] as? (String)) ?: "{n} 分钟"
        set(value) { values["myInviteUnitMinutes"] = value }

    var myInviteUnitHours: String
        get() = (values["myInviteUnitHours"] as? (String)) ?: "{n} 小时"
        set(value) { values["myInviteUnitHours"] = value }

    var myInviteUnitDays: String
        get() = (values["myInviteUnitDays"] as? (String)) ?: "{n} 天"
        set(value) { values["myInviteUnitDays"] = value }

    var myInviteStatsTitle: String
        get() = (values["myInviteStatsTitle"] as? (String)) ?: "我的团队"
        set(value) { values["myInviteStatsTitle"] = value }

    var myInviteDirect: String
        get() = (values["myInviteDirect"] as? (String)) ?: "直接邀请"
        set(value) { values["myInviteDirect"] = value }

    var myInviteLevel2: String
        get() = (values["myInviteLevel2"] as? (String)) ?: "二级"
        set(value) { values["myInviteLevel2"] = value }

    var myInviteLevel3: String
        get() = (values["myInviteLevel3"] as? (String)) ?: "三级"
        set(value) { values["myInviteLevel3"] = value }

    var myInviteTotal: String
        get() = (values["myInviteTotal"] as? (String)) ?: "团队总数"
        set(value) { values["myInviteTotal"] = value }

    var myInviteInviteesTitle: String
        get() = (values["myInviteInviteesTitle"] as? (String)) ?: "直接邀请的人"
        set(value) { values["myInviteInviteesTitle"] = value }

    var myInviteInviterTitle: String
        get() = (values["myInviteInviterTitle"] as? (String)) ?: "邀请人"
        set(value) { values["myInviteInviterTitle"] = value }

    var myInviteNoInviter: String
        get() = (values["myInviteNoInviter"] as? (String)) ?: "暂无邀请人"
        set(value) { values["myInviteNoInviter"] = value }

    var myInviteRelationships: String
        get() = (values["myInviteRelationships"] as? (String)) ?: "邀请关系"
        set(value) { values["myInviteRelationships"] = value }

    var myInviteExpand: String
        get() = (values["myInviteExpand"] as? (String)) ?: "展开 {name}"
        set(value) { values["myInviteExpand"] = value }

    var myInviteCollapse: String
        get() = (values["myInviteCollapse"] as? (String)) ?: "收起 {name}"
        set(value) { values["myInviteCollapse"] = value }

    var myInviteNoChildren: String
        get() = (values["myInviteNoChildren"] as? (String)) ?: "暂无下级"
        set(value) { values["myInviteNoChildren"] = value }

    var myInviteInviterUnavailable: String
        get() = (values["myInviteInviterUnavailable"] as? (String)) ?: "暂无法读取邀请人"
        set(value) { values["myInviteInviterUnavailable"] = value }

    var myInviteCurrentUser: String
        get() = (values["myInviteCurrentUser"] as? (String)) ?: "当前用户"
        set(value) { values["myInviteCurrentUser"] = value }

    var myInviteEmpty: String
        get() = (values["myInviteEmpty"] as? (String)) ?: "还没有人通过你的邀请码加入"
        set(value) { values["myInviteEmpty"] = value }

    var myInviteLoadMore: String
        get() = (values["myInviteLoadMore"] as? (String)) ?: "加载更多"
        set(value) { values["myInviteLoadMore"] = value }

    var myInviteLoading: String
        get() = (values["myInviteLoading"] as? (String)) ?: "正在加载邀请信息"
        set(value) { values["myInviteLoading"] = value }

    var myInviteJoined: String
        get() = (values["myInviteJoined"] as? (String)) ?: "{date} 加入"
        set(value) { values["myInviteJoined"] = value }

    var myInviteCountOnly: String
        get() = (values["myInviteCountOnly"] as? (String)) ?: "{count} 人"
        set(value) { values["myInviteCountOnly"] = value }

    var storageUsageTitle: String
        get() = (values["storageUsageTitle"] as? (String)) ?: "存储空间"
        set(value) { values["storageUsageTitle"] = value }

    var storageUsageUnknown: String
        get() = (values["storageUsageUnknown"] as? (String)) ?: "未知"
        set(value) { values["storageUsageUnknown"] = value }

    var storageUsageAtLeast: String
        get() = (values["storageUsageAtLeast"] as? (String)) ?: "至少"
        set(value) { values["storageUsageAtLeast"] = value }

    var storageUsageClear: String
        get() = (values["storageUsageClear"] as? (String)) ?: "清理"
        set(value) { values["storageUsageClear"] = value }

    var storageUsageClearing: String
        get() = (values["storageUsageClearing"] as? (String)) ?: "清理中"
        set(value) { values["storageUsageClearing"] = value }

    var storageUsageTotal: String
        get() = (values["storageUsageTotal"] as? (String)) ?: "总计"
        set(value) { values["storageUsageTotal"] = value }

    var storageUsageDeviceFree: String
        get() = (values["storageUsageDeviceFree"] as? (String)) ?: "可用空间"
        set(value) { values["storageUsageDeviceFree"] = value }

    var storageUsageReload: String
        get() = (values["storageUsageReload"] as? (String)) ?: "重新统计"
        set(value) { values["storageUsageReload"] = value }

    var storageUsageRetry: String
        get() = (values["storageUsageRetry"] as? (String)) ?: "失败重试"
        set(value) { values["storageUsageRetry"] = value }

    var storageUsageDismissError: String
        get() = (values["storageUsageDismissError"] as? (String)) ?: "忽略此错误"
        set(value) { values["storageUsageDismissError"] = value }

    var storageUsageLoading: String
        get() = (values["storageUsageLoading"] as? (String)) ?: "正在统计存储占用"
        set(value) { values["storageUsageLoading"] = value }

    var storageUsageEmpty: String
        get() = (values["storageUsageEmpty"] as? (String)) ?: "没有可统计的存储分类"
        set(value) { values["storageUsageEmpty"] = value }

    var storageUsageFileCount: String
        get() = (values["storageUsageFileCount"] as? (String)) ?: "{count} 个文件"
        set(value) { values["storageUsageFileCount"] = value }

    var relationActionBarAdd: String
        get() = (values["relationActionBarAdd"] as? (String)) ?: "添加好友"
        set(value) { values["relationActionBarAdd"] = value }

    var relationActionBarAccept: String
        get() = (values["relationActionBarAccept"] as? (String)) ?: "接受"
        set(value) { values["relationActionBarAccept"] = value }

    var relationActionBarRemove: String
        get() = (values["relationActionBarRemove"] as? (String)) ?: "删除好友"
        set(value) { values["relationActionBarRemove"] = value }

    var relationActionBarBlock: String
        get() = (values["relationActionBarBlock"] as? (String)) ?: "加入黑名单"
        set(value) { values["relationActionBarBlock"] = value }

    var relationActionBarUnblock: String
        get() = (values["relationActionBarUnblock"] as? (String)) ?: "移出黑名单"
        set(value) { values["relationActionBarUnblock"] = value }

    var relationActionBarPending: String
        get() = (values["relationActionBarPending"] as? (String)) ?: "等待对方验证"
        set(value) { values["relationActionBarPending"] = value }

    var relationActionBarBusy: String
        get() = (values["relationActionBarBusy"] as? (String)) ?: "处理中"
        set(value) { values["relationActionBarBusy"] = value }

    var relationActionBarDismissError: String
        get() = (values["relationActionBarDismissError"] as? (String)) ?: "关闭错误提示"
        set(value) { values["relationActionBarDismissError"] = value }

    var relationActionBarEmpty: String
        get() = (values["relationActionBarEmpty"] as? (String)) ?: "暂无可用操作"
        set(value) { values["relationActionBarEmpty"] = value }

    var screenShareTitle: String
        get() = (values["screenShareTitle"] as? (String)) ?: "屏幕共享"
        set(value) { values["screenShareTitle"] = value }

    var screenShareIdle: String
        get() = (values["screenShareIdle"] as? (String)) ?: "未在共享"
        set(value) { values["screenShareIdle"] = value }

    var screenShareRequesting: String
        get() = (values["screenShareRequesting"] as? (String)) ?: "正在请求共享"
        set(value) { values["screenShareRequesting"] = value }

    var screenShareSharing: String
        get() = (values["screenShareSharing"] as? (String)) ?: "正在共享屏幕"
        set(value) { values["screenShareSharing"] = value }

    var screenShareViewing: String
        get() = (values["screenShareViewing"] as? (String)) ?: "正在观看共享"
        set(value) { values["screenShareViewing"] = value }

    var screenShareUnavailable: String
        get() = (values["screenShareUnavailable"] as? (String)) ?: "当前环境不支持屏幕共享"
        set(value) { values["screenShareUnavailable"] = value }

    var screenShareSourceRow: String
        get() = (values["screenShareSourceRow"] as? (String)) ?: "共享内容"
        set(value) { values["screenShareSourceRow"] = value }

    var screenSharePresenterRow: String
        get() = (values["screenSharePresenterRow"] as? (String)) ?: "共享者"
        set(value) { values["screenSharePresenterRow"] = value }

    var screenShareStart: String
        get() = (values["screenShareStart"] as? (String)) ?: "共享屏幕"
        set(value) { values["screenShareStart"] = value }

    var screenShareStop: String
        get() = (values["screenShareStop"] as? (String)) ?: "停止共享"
        set(value) { values["screenShareStop"] = value }

    var screenShareCancel: String
        get() = (values["screenShareCancel"] as? (String)) ?: "取消请求"
        set(value) { values["screenShareCancel"] = value }

    var conversationActionSheetPin: String
        get() = (values["conversationActionSheetPin"] as? (String)) ?: "置顶"
        set(value) { values["conversationActionSheetPin"] = value }

    var conversationActionSheetUnpin: String
        get() = (values["conversationActionSheetUnpin"] as? (String)) ?: "取消置顶"
        set(value) { values["conversationActionSheetUnpin"] = value }

    var conversationActionSheetMute: String
        get() = (values["conversationActionSheetMute"] as? (String)) ?: "免打扰"
        set(value) { values["conversationActionSheetMute"] = value }

    var conversationActionSheetUnmute: String
        get() = (values["conversationActionSheetUnmute"] as? (String)) ?: "取消免打扰"
        set(value) { values["conversationActionSheetUnmute"] = value }

    var conversationActionSheetMarkRead: String
        get() = (values["conversationActionSheetMarkRead"] as? (String)) ?: "标为已读"
        set(value) { values["conversationActionSheetMarkRead"] = value }

    var conversationActionSheetMarkUnread: String
        get() = (values["conversationActionSheetMarkUnread"] as? (String)) ?: "标为未读"
        set(value) { values["conversationActionSheetMarkUnread"] = value }

    var conversationActionSheetArchive: String
        get() = (values["conversationActionSheetArchive"] as? (String)) ?: "归档"
        set(value) { values["conversationActionSheetArchive"] = value }

    var conversationActionSheetUnarchive: String
        get() = (values["conversationActionSheetUnarchive"] as? (String)) ?: "取消归档"
        set(value) { values["conversationActionSheetUnarchive"] = value }

    var conversationActionSheetHide: String
        get() = (values["conversationActionSheetHide"] as? (String)) ?: "隐藏"
        set(value) { values["conversationActionSheetHide"] = value }

    var conversationActionSheetClearHistory: String
        get() = (values["conversationActionSheetClearHistory"] as? (String)) ?: "清空聊天记录"
        set(value) { values["conversationActionSheetClearHistory"] = value }

    var conversationActionSheetEmpty: String
        get() = (values["conversationActionSheetEmpty"] as? (String)) ?: "暂无可用操作"
        set(value) { values["conversationActionSheetEmpty"] = value }
    var messageActionSheetLabel: String
        get() = (values["messageActionSheetLabel"] as? (String)) ?: "消息操作"
        set(value) { values["messageActionSheetLabel"] = value }
    var messageActionSheetEmpty: String
        get() = (values["messageActionSheetEmpty"] as? (String)) ?: "暂无可用操作"
        set(value) { values["messageActionSheetEmpty"] = value }
    var messageSpoilerReveal: String
        get() = (values["messageSpoilerReveal"] as? (String)) ?: "剧透内容，点按显示"
        set(value) { values["messageSpoilerReveal"] = value }
    var messageImageGroupLabel: (Int) -> String
        get() = (values["messageImageGroupLabel"] as? ((Int) -> String)) ?: { "$it 张图片" }
        set(value) { values["messageImageGroupLabel"] = value }
    var messageImageGroupItem: (Int, Int) -> String
        get() = (values["messageImageGroupItem"] as? ((Int, Int) -> String)) ?: { index, count -> "第 $index 张图片，共 $count 张" }
        set(value) { values["messageImageGroupItem"] = value }
    var messageImageGroupItemMore: (Int, Int, Int) -> String
        get() = (values["messageImageGroupItemMore"] as? ((Int, Int, Int) -> String))
            ?: { index, count, more -> "第 $index 张图片，共 $count 张，另有 $more 张未显示" }
        set(value) { values["messageImageGroupItemMore"] = value }
    var messageActionReply: String
        get() = (values["messageActionReply"] as? (String)) ?: "回复"
        set(value) { values["messageActionReply"] = value }
    var messageActionForward: String
        get() = (values["messageActionForward"] as? (String)) ?: "转发"
        set(value) { values["messageActionForward"] = value }
    var messageActionRecall: String
        get() = (values["messageActionRecall"] as? (String)) ?: "撤回"
        set(value) { values["messageActionRecall"] = value }
    var messageActionResend: String
        get() = (values["messageActionResend"] as? (String)) ?: "重新发送"
        set(value) { values["messageActionResend"] = value }
    var messageActionMultiSelect: String
        get() = (values["messageActionMultiSelect"] as? (String)) ?: "多选"
        set(value) { values["messageActionMultiSelect"] = value }
    var messageActionMark: String
        get() = (values["messageActionMark"] as? (String)) ?: "标记"
        set(value) { values["messageActionMark"] = value }
    var messageActionPin: String
        get() = (values["messageActionPin"] as? (String)) ?: "置顶消息"
        set(value) { values["messageActionPin"] = value }
    var messageActionPinSelf: String
        get() = (values["messageActionPinSelf"] as? (String)) ?: "仅自己置顶"
        set(value) { values["messageActionPinSelf"] = value }
    var messageActionUnpin: String
        get() = (values["messageActionUnpin"] as? (String)) ?: "取消置顶"
        set(value) { values["messageActionUnpin"] = value }
    var messageActionCopy: String
        get() = (values["messageActionCopy"] as? (String)) ?: "复制"
        set(value) { values["messageActionCopy"] = value }
    var messageActionPreview: String
        get() = (values["messageActionPreview"] as? (String)) ?: "预览"
        set(value) { values["messageActionPreview"] = value }
    var messageActionSave: String
        get() = (values["messageActionSave"] as? (String)) ?: "保存"
        set(value) { values["messageActionSave"] = value }
    var messageActionEdit: String
        get() = (values["messageActionEdit"] as? (String)) ?: "编辑"
        set(value) { values["messageActionEdit"] = value }
    var messageActionDelete: String
        get() = (values["messageActionDelete"] as? (String)) ?: "删除"
        set(value) { values["messageActionDelete"] = value }

    var workspaceFrameLoading: String
        get() = (values["workspaceFrameLoading"] as? (String)) ?: "正在加载"
        set(value) { values["workspaceFrameLoading"] = value }

    var workspaceFrameEmpty: String
        get() = (values["workspaceFrameEmpty"] as? (String)) ?: "暂无内容"
        set(value) { values["workspaceFrameEmpty"] = value }

    var workspaceFrameFailure: String
        get() = (values["workspaceFrameFailure"] as? (String)) ?: "加载失败"
        set(value) { values["workspaceFrameFailure"] = value }

    var workspaceFrameRetry: String
        get() = (values["workspaceFrameRetry"] as? (String)) ?: "重试"
        set(value) { values["workspaceFrameRetry"] = value }

    var conversationWorkspaceListEmpty: String
        get() = (values["conversationWorkspaceListEmpty"] as? (String)) ?: "暂无会话"
        set(value) { values["conversationWorkspaceListEmpty"] = value }

    var conversationWorkspaceChatEmpty: String
        get() = (values["conversationWorkspaceChatEmpty"] as? (String)) ?: "选择一个会话开始聊天"
        set(value) { values["conversationWorkspaceChatEmpty"] = value }

    var conversationWorkspaceDetailEmpty: String
        get() = (values["conversationWorkspaceDetailEmpty"] as? (String)) ?: "暂无详情"
        set(value) { values["conversationWorkspaceDetailEmpty"] = value }

    var conversationWorkspaceListFailure: String
        get() = (values["conversationWorkspaceListFailure"] as? (String)) ?: "会话列表加载失败"
        set(value) { values["conversationWorkspaceListFailure"] = value }

    var conversationWorkspaceChatFailure: String
        get() = (values["conversationWorkspaceChatFailure"] as? (String)) ?: "消息加载失败"
        set(value) { values["conversationWorkspaceChatFailure"] = value }

    var conversationWorkspaceDetailFailure: String
        get() = (values["conversationWorkspaceDetailFailure"] as? (String)) ?: "详情加载失败"
        set(value) { values["conversationWorkspaceDetailFailure"] = value }

    var conversationWorkspaceListLoading: String
        get() = (values["conversationWorkspaceListLoading"] as? (String)) ?: "正在加载会话列表"
        set(value) { values["conversationWorkspaceListLoading"] = value }

    var conversationWorkspaceChatLoading: String
        get() = (values["conversationWorkspaceChatLoading"] as? (String)) ?: "正在加载消息"
        set(value) { values["conversationWorkspaceChatLoading"] = value }

    var conversationWorkspaceDetailLoading: String
        get() = (values["conversationWorkspaceDetailLoading"] as? (String)) ?: "正在加载详情"
        set(value) { values["conversationWorkspaceDetailLoading"] = value }

    var searchDateRangeFilterCustom: String
        get() = (values["searchDateRangeFilterCustom"] as? (String)) ?: "自定义"
        set(value) { values["searchDateRangeFilterCustom"] = value }

    var searchDateRangeFilterFrom: String
        get() = (values["searchDateRangeFilterFrom"] as? (String)) ?: "起始日期"
        set(value) { values["searchDateRangeFilterFrom"] = value }

    var searchDateRangeFilterTo: String
        get() = (values["searchDateRangeFilterTo"] as? (String)) ?: "结束日期"
        set(value) { values["searchDateRangeFilterTo"] = value }

    var searchDateRangeFilterUnlimited: String
        get() = (values["searchDateRangeFilterUnlimited"] as? (String)) ?: "不限时间"
        set(value) { values["searchDateRangeFilterUnlimited"] = value }

    var searchDateRangeFilterInvalid: String
        get() = (values["searchDateRangeFilterInvalid"] as? (String)) ?: "起始日期不能晚于结束日期"
        set(value) { values["searchDateRangeFilterInvalid"] = value }

    var unknownUserPlaceholderUnknown: String
        get() = (values["unknownUserPlaceholderUnknown"] as? (String)) ?: "未知用户"
        set(value) { values["unknownUserPlaceholderUnknown"] = value }

    var unknownUserPlaceholderDeactivated: String
        get() = (values["unknownUserPlaceholderDeactivated"] as? (String)) ?: "该账号已注销"
        set(value) { values["unknownUserPlaceholderDeactivated"] = value }

    var unknownUserPlaceholderBlocked: String
        get() = (values["unknownUserPlaceholderBlocked"] as? (String)) ?: "该账号已被屏蔽"
        set(value) { values["unknownUserPlaceholderBlocked"] = value }

    var unknownUserPlaceholderUnreachable: String
        get() = (values["unknownUserPlaceholderUnreachable"] as? (String)) ?: "暂时无法联系该账号"
        set(value) { values["unknownUserPlaceholderUnreachable"] = value }

    var unknownUserPlaceholderId: String
        get() = (values["unknownUserPlaceholderId"] as? (String)) ?: "ID"
        set(value) { values["unknownUserPlaceholderId"] = value }

    var unknownMessageHint: String
        get() = (values["unknownMessageHint"] as? (String)) ?: "当前版本无法显示这条消息"
        set(value) { values["unknownMessageHint"] = value }

    var unknownMessageUnsupported: String
        get() = (values["unknownMessageUnsupported"] as? (String)) ?: "不支持的消息类型"
        set(value) { values["unknownMessageUnsupported"] = value }

    var unknownMessageDiagnostic: String
        get() = (values["unknownMessageDiagnostic"] as? (String)) ?: "消息类型"
        set(value) { values["unknownMessageDiagnostic"] = value }

    var newFriendRequestsEmpty: String
        get() = (values["newFriendRequestsEmpty"] as? (String)) ?: "暂无新的好友申请"
        set(value) { values["newFriendRequestsEmpty"] = value }

    var newFriendRequestsAccept: String
        get() = (values["newFriendRequestsAccept"] as? (String)) ?: "接受"
        set(value) { values["newFriendRequestsAccept"] = value }

    var newFriendRequestsDecline: String
        get() = (values["newFriendRequestsDecline"] as? (String)) ?: "拒绝"
        set(value) { values["newFriendRequestsDecline"] = value }

    var newFriendRequestsPending: String
        get() = (values["newFriendRequestsPending"] as? (String)) ?: "等待验证"
        set(value) { values["newFriendRequestsPending"] = value }

    var newFriendRequestsWithdraw: String
        get() = (values["newFriendRequestsWithdraw"] as? (String)) ?: "撤回"
        set(value) { values["newFriendRequestsWithdraw"] = value }

    var messageListEmpty: String
        get() = (values["messageListEmpty"] as? (String)) ?: "暂无消息"
        set(value) { values["messageListEmpty"] = value }

    var messageListLoadOlder: String
        get() = (values["messageListLoadOlder"] as? (String)) ?: "加载更早消息"
        set(value) { values["messageListLoadOlder"] = value }
    var messageListLoadNewer: String
        get() = (values["messageListLoadNewer"] as? (String)) ?: "加载更新的消息"
        set(value) { values["messageListLoadNewer"] = value }

    var messageRecalledSelf: String
        get() = (values["messageRecalledSelf"] as? (String)) ?: "你撤回了一条消息"
        set(value) { values["messageRecalledSelf"] = value }

    var messageRecalledPeer: String
        get() = (values["messageRecalledPeer"] as? (String)) ?: "对方撤回了一条消息"
        set(value) { values["messageRecalledPeer"] = value }

    var messageRecalledGroupOther: (String) -> String
        get() = (values["messageRecalledGroupOther"] as? ((String) -> String)) ?: { "$it 撤回了一条消息" }
        set(value) { values["messageRecalledGroupOther"] = value }

    var messageQuoteLabel: (String, String) -> String
        get() = (values["messageQuoteLabel"] as? ((String, String) -> String))
            ?: { name, summary -> if (name.isEmpty()) "引用：$summary" else "引用 $name：$summary" }
        set(value) { values["messageQuoteLabel"] = value }

    var jumpedToMessage: (String, String) -> String
        get() = (values["jumpedToMessage"] as? ((String, String) -> String))
            ?: { name, summary -> "已跳转到 $name 的消息：$summary" }
        set(value) { values["jumpedToMessage"] = value }

    var previewMessage: String
        get() = (values["previewMessage"] as? (String)) ?: "[消息]"
        set(value) { values["previewMessage"] = value }

    var previewRichText: String
        get() = (values["previewRichText"] as? (String)) ?: "[富文本]"
        set(value) { values["previewRichText"] = value }

    var previewGif: String
        get() = (values["previewGif"] as? (String)) ?: "[动图]"
        set(value) { values["previewGif"] = value }

    var previewImage: String
        get() = (values["previewImage"] as? (String)) ?: "[图片]"
        set(value) { values["previewImage"] = value }

    var previewImageNamed: (String) -> String
        get() = (values["previewImageNamed"] as? ((String) -> String)) ?: { "[图片] $it" }
        set(value) { values["previewImageNamed"] = value }

    var previewVideo: String
        get() = (values["previewVideo"] as? (String)) ?: "[视频]"
        set(value) { values["previewVideo"] = value }

    var previewAudio: String
        get() = (values["previewAudio"] as? (String)) ?: "[语音]"
        set(value) { values["previewAudio"] = value }

    var previewFile: String
        get() = (values["previewFile"] as? (String)) ?: "[文件]"
        set(value) { values["previewFile"] = value }

    var previewFileNamed: (String) -> String
        get() = (values["previewFileNamed"] as? ((String) -> String)) ?: { "[文件] $it" }
        set(value) { values["previewFileNamed"] = value }

    var previewLocation: String
        get() = (values["previewLocation"] as? (String)) ?: "[位置]"
        set(value) { values["previewLocation"] = value }

    var previewLocationNamed: (String) -> String
        get() = (values["previewLocationNamed"] as? ((String) -> String)) ?: { "[位置] $it" }
        set(value) { values["previewLocationNamed"] = value }

    var previewCard: String
        get() = (values["previewCard"] as? (String)) ?: "[名片]"
        set(value) { values["previewCard"] = value }

    var previewCardNamed: (String) -> String
        get() = (values["previewCardNamed"] as? ((String) -> String)) ?: { "[名片] $it" }
        set(value) { values["previewCardNamed"] = value }

    var previewSticker: String
        get() = (values["previewSticker"] as? (String)) ?: "[贴纸]"
        set(value) { values["previewSticker"] = value }

    var previewEmoji: String
        get() = (values["previewEmoji"] as? (String)) ?: "[表情]"
        set(value) { values["previewEmoji"] = value }

    var previewQuote: String
        get() = (values["previewQuote"] as? (String)) ?: "[引用]"
        set(value) { values["previewQuote"] = value }

    var previewLink: String
        get() = (values["previewLink"] as? (String)) ?: "[链接]"
        set(value) { values["previewLink"] = value }

    var previewForward: String
        get() = (values["previewForward"] as? (String)) ?: "[转发]"
        set(value) { values["previewForward"] = value }

    var previewForwardCount: (Int) -> String
        get() = (values["previewForwardCount"] as? ((Int) -> String)) ?: { "[转发] $it 条消息" }
        set(value) { values["previewForwardCount"] = value }

    var previewThread: String
        get() = (values["previewThread"] as? (String)) ?: "[话题]"
        set(value) { values["previewThread"] = value }

    var previewMiniProgram: String
        get() = (values["previewMiniProgram"] as? (String)) ?: "[小程序]"
        set(value) { values["previewMiniProgram"] = value }

    var previewImageGroup: String
        get() = (values["previewImageGroup"] as? (String)) ?: "[多图]"
        set(value) { values["previewImageGroup"] = value }

    var previewImageGroupCount: (Int) -> String
        get() = (values["previewImageGroupCount"] as? ((Int) -> String)) ?: { "[多图] $it 张" }
        set(value) { values["previewImageGroupCount"] = value }

    var previewSystem: String
        get() = (values["previewSystem"] as? (String)) ?: "[系统消息]"
        set(value) { values["previewSystem"] = value }

    var previewNotification: String
        get() = (values["previewNotification"] as? (String)) ?: "[通知]"
        set(value) { values["previewNotification"] = value }

    var previewVote: String
        get() = (values["previewVote"] as? (String)) ?: "[投票]"
        set(value) { values["previewVote"] = value }

    var previewTask: String
        get() = (values["previewTask"] as? (String)) ?: "[任务]"
        set(value) { values["previewTask"] = value }

    var previewSchedule: String
        get() = (values["previewSchedule"] as? (String)) ?: "[日程]"
        set(value) { values["previewSchedule"] = value }

    var previewAnnouncement: String
        get() = (values["previewAnnouncement"] as? (String)) ?: "[公告]"
        set(value) { values["previewAnnouncement"] = value }

    var previewCustom: String
        get() = (values["previewCustom"] as? (String)) ?: "[自定义]"
        set(value) { values["previewCustom"] = value }

    var previewPlaceholder: String
        get() = (values["previewPlaceholder"] as? (String)) ?: "[占位]"
        set(value) { values["previewPlaceholder"] = value }

    var previewUnknown: String
        get() = (values["previewUnknown"] as? (String)) ?: "[未知]"
        set(value) { values["previewUnknown"] = value }

    var systemEventGroupCreated: String
        get() = (values["systemEventGroupCreated"] as? (String)) ?: "群聊已创建"
        set(value) { values["systemEventGroupCreated"] = value }

    var systemEventGroupMemberJoined: String
        get() = (values["systemEventGroupMemberJoined"] as? (String)) ?: "新成员加入了群聊"
        set(value) { values["systemEventGroupMemberJoined"] = value }

    var systemEventGroupMemberRemoved: String
        get() = (values["systemEventGroupMemberRemoved"] as? (String)) ?: "有成员被移出群聊"
        set(value) { values["systemEventGroupMemberRemoved"] = value }

    var systemEventGroupMemberLeft: String
        get() = (values["systemEventGroupMemberLeft"] as? (String)) ?: "有成员退出了群聊"
        set(value) { values["systemEventGroupMemberLeft"] = value }

    var systemEventGroupMemberMuted: String
        get() = (values["systemEventGroupMemberMuted"] as? (String)) ?: "有成员被禁言"
        set(value) { values["systemEventGroupMemberMuted"] = value }

    var systemEventGroupMemberUnmuted: String
        get() = (values["systemEventGroupMemberUnmuted"] as? (String)) ?: "有成员被解除禁言"
        set(value) { values["systemEventGroupMemberUnmuted"] = value }

    var systemEventGroupOwnerTransferred: String
        get() = (values["systemEventGroupOwnerTransferred"] as? (String)) ?: "群主已转让"
        set(value) { values["systemEventGroupOwnerTransferred"] = value }

    var systemEventGroupDissolved: String
        get() = (values["systemEventGroupDissolved"] as? (String)) ?: "群聊已解散"
        set(value) { values["systemEventGroupDissolved"] = value }

    var systemEventGroupAnnouncementUpdated: String
        get() = (values["systemEventGroupAnnouncementUpdated"] as? (String)) ?: "群公告已更新"
        set(value) { values["systemEventGroupAnnouncementUpdated"] = value }

    var systemEventFriendshipEstablished: String
        get() = (values["systemEventFriendshipEstablished"] as? (String)) ?: "你们已成为好友，可以开始聊天了"
        set(value) { values["systemEventFriendshipEstablished"] = value }

    var systemEventGroupProfileUpdated: String
        get() = (values["systemEventGroupProfileUpdated"] as? (String)) ?: "群名称已更新"
        set(value) { values["systemEventGroupProfileUpdated"] = value }

    var systemEventGroupProfileUpdatedNamed: (String) -> String
        get() = (values["systemEventGroupProfileUpdatedNamed"] as? ((String) -> String)) ?: { "群名称已改为「$it」" }
        set(value) { values["systemEventGroupProfileUpdatedNamed"] = value }

    var systemEventGroupMemberRolesChanged: String
        get() = (values["systemEventGroupMemberRolesChanged"] as? (String)) ?: "有成员的群角色已变更"
        set(value) { values["systemEventGroupMemberRolesChanged"] = value }

    var systemEventGroupMuted: String
        get() = (values["systemEventGroupMuted"] as? (String)) ?: "已开启全员禁言"
        set(value) { values["systemEventGroupMuted"] = value }

    var systemEventGroupUnmuted: String
        get() = (values["systemEventGroupUnmuted"] as? (String)) ?: "已解除全员禁言"
        set(value) { values["systemEventGroupUnmuted"] = value }
    // 名字（spec/display-name-vectors.json，flareDisplayNameText）
    var displayNameUser: (String) -> String
        get() = (values["displayNameUser"] as? ((String) -> String)) ?: { "用户 $it" }
        set(value) { values["displayNameUser"] = value }
    var displayNameUnknownUser: String
        get() = (values["displayNameUnknownUser"] as? (String)) ?: "未知用户"
        set(value) { values["displayNameUnknownUser"] = value }
    var displayNameGroup: String
        get() = (values["displayNameGroup"] as? (String)) ?: "群聊"
        set(value) { values["displayNameGroup"] = value }
    var displayNameSystem: String
        get() = (values["displayNameSystem"] as? (String)) ?: "系统通知"
        set(value) { values["displayNameSystem"] = value }
    var displayNameAi: String
        get() = (values["displayNameAi"] as? (String)) ?: "AI 助手"
        set(value) { values["displayNameAi"] = value }
    var displayNameCustomer: String
        get() = (values["displayNameCustomer"] as? (String)) ?: "客服"
        set(value) { values["displayNameCustomer"] = value }
    var displayNameChannel: String
        get() = (values["displayNameChannel"] as? (String)) ?: "频道"
        set(value) { values["displayNameChannel"] = value }
    var displayNameBroadcast: String
        get() = (values["displayNameBroadcast"] as? (String)) ?: "广播"
        set(value) { values["displayNameBroadcast"] = value }
    var displayNameTemp: String
        get() = (values["displayNameTemp"] as? (String)) ?: "临时会话"
        set(value) { values["displayNameTemp"] = value }
    var displayNameSeparator: String
        get() = (values["displayNameSeparator"] as? (String)) ?: "、"
        set(value) { values["displayNameSeparator"] = value }
    var displayNameMembersMore: (String, Int, Int) -> String
        get() = (values["displayNameMembersMore"] as? ((String, Int, Int) -> String)) ?: { names, total, _ -> "${names}等 $total 人" }
        set(value) { values["displayNameMembersMore"] = value }

    var conversationHeaderIdentityLabel: (String, String) -> String
        get() = (values["conversationHeaderIdentityLabel"] as? ((String, String) -> String)) ?: { title, action -> "$title，$action" }
        set(value) { values["conversationHeaderIdentityLabel"] = value }

    var startConversationDialogSearchPlaceholder: String
        get() = (values["startConversationDialogSearchPlaceholder"] as? (String)) ?: "搜索联系人"
        set(value) { values["startConversationDialogSearchPlaceholder"] = value }

    var groupDetailFallbackTitle: String
        get() = (values["groupDetailFallbackTitle"] as? (String)) ?: "群聊"
        set(value) { values["groupDetailFallbackTitle"] = value }

    var groupDetailUnavailable: String
        get() = (values["groupDetailUnavailable"] as? (String)) ?: "群信息不可用"
        set(value) { values["groupDetailUnavailable"] = value }

    var groupDetailUnavailableHint: String
        get() = (values["groupDetailUnavailableHint"] as? (String)) ?: "未连接服务时无法加载群详情。"
        set(value) { values["groupDetailUnavailableHint"] = value }

    var groupDetailNotSet: String
        get() = (values["groupDetailNotSet"] as? (String)) ?: "未设置"
        set(value) { values["groupDetailNotSet"] = value }

    var groupDetailSettingUnavailable: String
        get() = (values["groupDetailSettingUnavailable"] as? (String)) ?: "暂时无法读取"
        set(value) { values["groupDetailSettingUnavailable"] = value }

    var groupDetailAnnouncement: String
        get() = (values["groupDetailAnnouncement"] as? (String)) ?: "群公告"
        set(value) { values["groupDetailAnnouncement"] = value }

    var groupDetailMembers: String
        get() = (values["groupDetailMembers"] as? (String)) ?: "群成员"
        set(value) { values["groupDetailMembers"] = value }

    var groupDetailInfoSection: String
        get() = (values["groupDetailInfoSection"] as? (String)) ?: "群信息"
        set(value) { values["groupDetailInfoSection"] = value }

    var groupDetailMyInGroupSection: String
        get() = (values["groupDetailMyInGroupSection"] as? (String)) ?: "我在本群"
        set(value) { values["groupDetailMyInGroupSection"] = value }

    var groupDetailManageSection: String
        get() = (values["groupDetailManageSection"] as? (String)) ?: "群管理"
        set(value) { values["groupDetailManageSection"] = value }

    var groupDetailPermsSection: String
        get() = (values["groupDetailPermsSection"] as? (String)) ?: "群权限"
        set(value) { values["groupDetailPermsSection"] = value }

    var groupDetailName: String
        get() = (values["groupDetailName"] as? (String)) ?: "群聊名称"
        set(value) { values["groupDetailName"] = value }

    var groupDetailMyNickname: String
        get() = (values["groupDetailMyNickname"] as? (String)) ?: "我的群昵称"
        set(value) { values["groupDetailMyNickname"] = value }

    var groupDetailMuteNotif: String
        get() = (values["groupDetailMuteNotif"] as? (String)) ?: "消息免打扰"
        set(value) { values["groupDetailMuteNotif"] = value }

    var groupDetailPinGroup: String
        get() = (values["groupDetailPinGroup"] as? (String)) ?: "置顶该群"
        set(value) { values["groupDetailPinGroup"] = value }

    var groupDetailDiscoverable: String
        get() = (values["groupDetailDiscoverable"] as? (String)) ?: "允许搜索到本群"
        set(value) { values["groupDetailDiscoverable"] = value }

    var groupDetailJoinMode: String
        get() = (values["groupDetailJoinMode"] as? (String)) ?: "进群方式"
        set(value) { values["groupDetailJoinMode"] = value }

    var groupDetailJoinRequests: String
        get() = (values["groupDetailJoinRequests"] as? (String)) ?: "入群申请"
        set(value) { values["groupDetailJoinRequests"] = value }

    var groupDetailMuteAll: String
        get() = (values["groupDetailMuteAll"] as? (String)) ?: "全员禁言"
        set(value) { values["groupDetailMuteAll"] = value }

    var groupDetailInviteLink: String
        get() = (values["groupDetailInviteLink"] as? (String)) ?: "群邀请链接"
        set(value) { values["groupDetailInviteLink"] = value }

    var groupDetailOnlyAdminAtAll: String
        get() = (values["groupDetailOnlyAdminAtAll"] as? (String)) ?: "仅管理员可@全体成员"
        set(value) { values["groupDetailOnlyAdminAtAll"] = value }

    var groupDetailOnlyAdminPin: String
        get() = (values["groupDetailOnlyAdminPin"] as? (String)) ?: "仅管理员可置顶消息"
        set(value) { values["groupDetailOnlyAdminPin"] = value }

    var groupDetailForbidGroupFriendRequests: String
        get() = (values["groupDetailForbidGroupFriendRequests"] as? String) ?: "禁止群内加好友"
        set(value) { values["groupDetailForbidGroupFriendRequests"] = value }

    var groupDetailShareCard: String
        get() = (values["groupDetailShareCard"] as? (String)) ?: "允许分享群名片"
        set(value) { values["groupDetailShareCard"] = value }

    var groupDetailJoinOpen: String
        get() = (values["groupDetailJoinOpen"] as? (String)) ?: "允许任何人加入"
        set(value) { values["groupDetailJoinOpen"] = value }

    var groupDetailJoinApproval: String
        get() = (values["groupDetailJoinApproval"] as? (String)) ?: "需管理员审批"
        set(value) { values["groupDetailJoinApproval"] = value }

    var groupDetailJoinInvite: String
        get() = (values["groupDetailJoinInvite"] as? (String)) ?: "仅邀请加入"
        set(value) { values["groupDetailJoinInvite"] = value }

    var groupDetailLeave: String
        get() = (values["groupDetailLeave"] as? (String)) ?: "退出群聊"
        set(value) { values["groupDetailLeave"] = value }

    var groupDetailDissolve: String
        get() = (values["groupDetailDissolve"] as? (String)) ?: "解散群聊"
        set(value) { values["groupDetailDissolve"] = value }

    var groupDetailEditName: String
        get() = (values["groupDetailEditName"] as? (String)) ?: "群聊名称"
        set(value) { values["groupDetailEditName"] = value }

    var groupDetailEditAnnouncement: String
        get() = (values["groupDetailEditAnnouncement"] as? (String)) ?: "群公告"
        set(value) { values["groupDetailEditAnnouncement"] = value }

    var groupDetailNicknamePlaceholder: String
        get() = (values["groupDetailNicknamePlaceholder"] as? (String)) ?: "输入群昵称"
        set(value) { values["groupDetailNicknamePlaceholder"] = value }

    var groupDetailSave: String
        get() = (values["groupDetailSave"] as? (String)) ?: "保存"
        set(value) { values["groupDetailSave"] = value }

    var groupDetailMemberManage: String
        get() = (values["groupDetailMemberManage"] as? (String)) ?: "成员管理"
        set(value) { values["groupDetailMemberManage"] = value }

    var groupDetailSetAdmin: String
        get() = (values["groupDetailSetAdmin"] as? (String)) ?: "设为管理员"
        set(value) { values["groupDetailSetAdmin"] = value }

    var groupDetailUnsetAdmin: String
        get() = (values["groupDetailUnsetAdmin"] as? (String)) ?: "取消管理员"
        set(value) { values["groupDetailUnsetAdmin"] = value }

    var groupDetailMute: String
        get() = (values["groupDetailMute"] as? (String)) ?: "禁言 1 天"
        set(value) { values["groupDetailMute"] = value }

    var groupDetailUnmute: String
        get() = (values["groupDetailUnmute"] as? (String)) ?: "取消禁言"
        set(value) { values["groupDetailUnmute"] = value }

    var groupDetailTransferOwner: String
        get() = (values["groupDetailTransferOwner"] as? (String)) ?: "转让群主"
        set(value) { values["groupDetailTransferOwner"] = value }

    var groupDetailRequestFriend: String
        get() = (values["groupDetailRequestFriend"] as? (String)) ?: "加好友"
        set(value) { values["groupDetailRequestFriend"] = value }
    var groupDetailRemoveMember: String
        get() = (values["groupDetailRemoveMember"] as? (String)) ?: "移出群聊"
        set(value) { values["groupDetailRemoveMember"] = value }

    var groupDetailTransferConfirmPrefix: String
        get() = (values["groupDetailTransferConfirmPrefix"] as? (String)) ?: "确定把群主转让给「"
        set(value) { values["groupDetailTransferConfirmPrefix"] = value }

    var groupDetailTransferConfirmSuffix: String
        get() = (values["groupDetailTransferConfirmSuffix"] as? (String)) ?: "」吗？转让后你将变为普通成员，此操作不可撤销。"
        set(value) { values["groupDetailTransferConfirmSuffix"] = value }

    var groupDetailConfirmTransfer: String
        get() = (values["groupDetailConfirmTransfer"] as? (String)) ?: "确认转让"
        set(value) { values["groupDetailConfirmTransfer"] = value }

    var groupDetailInvite: String
        get() = (values["groupDetailInvite"] as? (String)) ?: "邀请"
        set(value) { values["groupDetailInvite"] = value }

    var groupDetailInviteSearchPlaceholder: String
        get() = (values["groupDetailInviteSearchPlaceholder"] as? (String)) ?: "选择要邀请的联系人"
        set(value) { values["groupDetailInviteSearchPlaceholder"] = value }

    var groupDetailLoading: String
        get() = (values["groupDetailLoading"] as? (String)) ?: "加载中…"
        set(value) { values["groupDetailLoading"] = value }

    var groupDetailNoRequests: String
        get() = (values["groupDetailNoRequests"] as? (String)) ?: "暂无待处理的入群申请"
        set(value) { values["groupDetailNoRequests"] = value }

    var groupDetailApprove: String
        get() = (values["groupDetailApprove"] as? (String)) ?: "通过"
        set(value) { values["groupDetailApprove"] = value }

    var groupDetailInviteLinkHint: String
        get() = (values["groupDetailInviteLinkHint"] as? (String)) ?: "分享邀请码，好友可凭码加入本群。"
        set(value) { values["groupDetailInviteLinkHint"] = value }

    var groupDetailGenerating: String
        get() = (values["groupDetailGenerating"] as? (String)) ?: "生成中…"
        set(value) { values["groupDetailGenerating"] = value }

    var groupDetailInviteCodeLabel: String
        get() = (values["groupDetailInviteCodeLabel"] as? (String)) ?: "邀请码"
        set(value) { values["groupDetailInviteCodeLabel"] = value }

    var groupDetailCopyCode: String
        get() = (values["groupDetailCopyCode"] as? (String)) ?: "复制"
        set(value) { values["groupDetailCopyCode"] = value }

    var groupDetailCannotGenerate: String
        get() = (values["groupDetailCannotGenerate"] as? (String)) ?: "暂时无法获取邀请链接。"
        set(value) { values["groupDetailCannotGenerate"] = value }

    var groupDetailLeaveConfirmText: String
        get() = (values["groupDetailLeaveConfirmText"] as? (String)) ?: "退出后将不再接收该群消息。"
        set(value) { values["groupDetailLeaveConfirmText"] = value }

    var groupDetailDissolveConfirmText: String
        get() = (values["groupDetailDissolveConfirmText"] as? (String)) ?: "解散后所有成员将被移出，且不可恢复。"
        set(value) { values["groupDetailDissolveConfirmText"] = value }

    var momentAudienceSheetPublic: String
        get() = (values["momentAudienceSheetPublic"] as? (String)) ?: "公开"
        set(value) { values["momentAudienceSheetPublic"] = value }

    var momentAudienceSheetPublicHint: String
        get() = (values["momentAudienceSheetPublicHint"] as? (String)) ?: "所有人可见"
        set(value) { values["momentAudienceSheetPublicHint"] = value }

    var momentAudienceSheetFriends: String
        get() = (values["momentAudienceSheetFriends"] as? (String)) ?: "朋友可见"
        set(value) { values["momentAudienceSheetFriends"] = value }

    var momentAudienceSheetFriendsHint: String
        get() = (values["momentAudienceSheetFriendsHint"] as? (String)) ?: "你的好友可见"
        set(value) { values["momentAudienceSheetFriendsHint"] = value }

    var momentAudienceSheetPrivate: String
        get() = (values["momentAudienceSheetPrivate"] as? (String)) ?: "私密"
        set(value) { values["momentAudienceSheetPrivate"] = value }

    var momentAudienceSheetPrivateHint: String
        get() = (values["momentAudienceSheetPrivateHint"] as? (String)) ?: "仅自己可见"
        set(value) { values["momentAudienceSheetPrivateHint"] = value }

    var momentAudienceSheetInclude: String
        get() = (values["momentAudienceSheetInclude"] as? (String)) ?: "部分可见"
        set(value) { values["momentAudienceSheetInclude"] = value }

    var momentAudienceSheetIncludeHint: String
        get() = (values["momentAudienceSheetIncludeHint"] as? (String)) ?: "仅选中的朋友可见"
        set(value) { values["momentAudienceSheetIncludeHint"] = value }

    var momentAudienceSheetExclude: String
        get() = (values["momentAudienceSheetExclude"] as? (String)) ?: "不给谁看"
        set(value) { values["momentAudienceSheetExclude"] = value }

    var momentAudienceSheetExcludeHint: String
        get() = (values["momentAudienceSheetExcludeHint"] as? (String)) ?: "选中的朋友看不到"
        set(value) { values["momentAudienceSheetExcludeHint"] = value }

    var momentAudienceSheetPick: String
        get() = (values["momentAudienceSheetPick"] as? (String)) ?: "选择朋友"
        set(value) { values["momentAudienceSheetPick"] = value }

    var momentAudienceSheetDone: String
        get() = (values["momentAudienceSheetDone"] as? (String)) ?: "完成"
        set(value) { values["momentAudienceSheetDone"] = value }

    var momentAudienceSheetSelected: (Int) -> String
        get() = (values["momentAudienceSheetSelected"] as? ((Int) -> String)) ?: { "已选 $it 人" }
        set(value) { values["momentAudienceSheetSelected"] = value }

    var momentsVisibilityRuleListHideFromTitle: String
        get() = (values["momentsVisibilityRuleListHideFromTitle"] as? (String)) ?: "不让他看我的朋友圈"
        set(value) { values["momentsVisibilityRuleListHideFromTitle"] = value }

    var momentsVisibilityRuleListHideFromHint: String
        get() = (values["momentsVisibilityRuleListHideFromHint"] as? (String)) ?: "名单中的人看不到你发的内容"
        set(value) { values["momentsVisibilityRuleListHideFromHint"] = value }

    var momentsVisibilityRuleListMuteTitle: String
        get() = (values["momentsVisibilityRuleListMuteTitle"] as? (String)) ?: "不看他的朋友圈"
        set(value) { values["momentsVisibilityRuleListMuteTitle"] = value }

    var momentsVisibilityRuleListMuteHint: String
        get() = (values["momentsVisibilityRuleListMuteHint"] as? (String)) ?: "你不会看到名单中的人发的内容"
        set(value) { values["momentsVisibilityRuleListMuteHint"] = value }

    var momentsVisibilityRuleListEmpty: String
        get() = (values["momentsVisibilityRuleListEmpty"] as? (String)) ?: "名单为空"
        set(value) { values["momentsVisibilityRuleListEmpty"] = value }

    var momentsVisibilityRuleListRemove: String
        get() = (values["momentsVisibilityRuleListRemove"] as? (String)) ?: "移出"
        set(value) { values["momentsVisibilityRuleListRemove"] = value }

    var momentsVisibilityRuleListAdd: String
        get() = (values["momentsVisibilityRuleListAdd"] as? (String)) ?: "添加成员"
        set(value) { values["momentsVisibilityRuleListAdd"] = value }

    var contactMatchListAdd: String
        get() = (values["contactMatchListAdd"] as? (String)) ?: "添加"
        set(value) { values["contactMatchListAdd"] = value }

    var contactMatchListEmpty: String
        get() = (values["contactMatchListEmpty"] as? (String)) ?: "通讯录里还没有已注册的联系人"
        set(value) { values["contactMatchListEmpty"] = value }

    var announcementReadBarConfirmRead: String
        get() = (values["announcementReadBarConfirmRead"] as? (String)) ?: "已读"
        set(value) { values["announcementReadBarConfirmRead"] = value }

    var announcementReadBarViewUnread: String
        get() = (values["announcementReadBarViewUnread"] as? (String)) ?: "查看未读"
        set(value) { values["announcementReadBarViewUnread"] = value }

    var announcementReadBarReadCount: (Int, Int) -> String
        get() = (values["announcementReadBarReadCount"] as? ((Int, Int) -> String)) ?: { read, total -> "$read/$total 人已读" }
        set(value) { values["announcementReadBarReadCount"] = value }

    var contactDetailVoice: String
        get() = (values["contactDetailVoice"] as? (String)) ?: "语音通话"
        set(value) { values["contactDetailVoice"] = value }

    var contactDetailVideo: String
        get() = (values["contactDetailVideo"] as? (String)) ?: "视频通话"
        set(value) { values["contactDetailVideo"] = value }

    var contactDetailInfoSection: String
        get() = (values["contactDetailInfoSection"] as? (String)) ?: "资料"
        set(value) { values["contactDetailInfoSection"] = value }

    var contactDetailFlareId: String
        get() = (values["contactDetailFlareId"] as? (String)) ?: "Flare ID"
        set(value) { values["contactDetailFlareId"] = value }

    var contactDetailRemark: String
        get() = (values["contactDetailRemark"] as? (String)) ?: "备注"
        set(value) { values["contactDetailRemark"] = value }

    var contactDetailDescription: String
        get() = (values["contactDetailDescription"] as? (String)) ?: "描述"
        set(value) { values["contactDetailDescription"] = value }

    var contactDetailStar: String
        get() = (values["contactDetailStar"] as? (String)) ?: "星标好友"
        set(value) { values["contactDetailStar"] = value }

    var contactDetailNotSet: String
        get() = (values["contactDetailNotSet"] as? (String)) ?: "未设置"
        set(value) { values["contactDetailNotSet"] = value }

    var contactDetailBlock: String
        get() = (values["contactDetailBlock"] as? (String)) ?: "加入黑名单"
        set(value) { values["contactDetailBlock"] = value }

    var contactDetailRemove: String
        get() = (values["contactDetailRemove"] as? (String)) ?: "删除好友"
        set(value) { values["contactDetailRemove"] = value }

    var conversationDetailsMessages: String
        get() = (values["conversationDetailsMessages"] as? (String)) ?: "消息"
        set(value) { values["conversationDetailsMessages"] = value }

    var conversationDetailsMute: String
        get() = (values["conversationDetailsMute"] as? (String)) ?: "免打扰"
        set(value) { values["conversationDetailsMute"] = value }

    var conversationDetailsPin: String
        get() = (values["conversationDetailsPin"] as? (String)) ?: "置顶会话"
        set(value) { values["conversationDetailsPin"] = value }

    var conversationDetailsMarkRead: String
        get() = (values["conversationDetailsMarkRead"] as? (String)) ?: "标为已读"
        set(value) { values["conversationDetailsMarkRead"] = value }

    var conversationDetailsMarkUnread: String
        get() = (values["conversationDetailsMarkUnread"] as? (String)) ?: "标为未读"
        set(value) { values["conversationDetailsMarkUnread"] = value }

    var conversationDetailsSync: String
        get() = (values["conversationDetailsSync"] as? (String)) ?: "同步会话"
        set(value) { values["conversationDetailsSync"] = value }

    var conversationDetailsArchive: String
        get() = (values["conversationDetailsArchive"] as? (String)) ?: "归档会话"
        set(value) { values["conversationDetailsArchive"] = value }

    var conversationDetailsUnarchive: String
        get() = (values["conversationDetailsUnarchive"] as? (String)) ?: "取消归档"
        set(value) { values["conversationDetailsUnarchive"] = value }

    var conversationDetailsClearHistory: String
        get() = (values["conversationDetailsClearHistory"] as? (String)) ?: "清空聊天记录"
        set(value) { values["conversationDetailsClearHistory"] = value }

    var conversationDetailsDelete: String
        get() = (values["conversationDetailsDelete"] as? (String)) ?: "删除会话"
        set(value) { values["conversationDetailsDelete"] = value }

    var profileEditorNickname: String
        get() = (values["profileEditorNickname"] as? (String)) ?: "昵称"
        set(value) { values["profileEditorNickname"] = value }

    var profileEditorNicknamePlaceholder: String
        get() = (values["profileEditorNicknamePlaceholder"] as? (String)) ?: "昵称"
        set(value) { values["profileEditorNicknamePlaceholder"] = value }

    var profileEditorBio: String
        get() = (values["profileEditorBio"] as? (String)) ?: "个性签名"
        set(value) { values["profileEditorBio"] = value }

    var profileEditorBioPlaceholder: String
        get() = (values["profileEditorBioPlaceholder"] as? (String)) ?: "介绍一下自己吧"
        set(value) { values["profileEditorBioPlaceholder"] = value }

    var profileEditorSave: String
        get() = (values["profileEditorSave"] as? (String)) ?: "保存"
        set(value) { values["profileEditorSave"] = value }

    var profileEditorUnsaved: String
        get() = (values["profileEditorUnsaved"] as? (String)) ?: "未保存修改"
        set(value) { values["profileEditorUnsaved"] = value }

    var deviceSessionsHint: String
        get() = (values["deviceSessionsHint"] as? (String)) ?: "管理已登录的设备。不认识的设备可以下线。"
        set(value) { values["deviceSessionsHint"] = value }

    var deviceSessionsEmpty: String
        get() = (values["deviceSessionsEmpty"] as? (String)) ?: "暂无其他设备"
        set(value) { values["deviceSessionsEmpty"] = value }

    var profilePanelMenuIncomplete: String
        get() = (values["profilePanelMenuIncomplete"] as? (String)) ?: "部分入口暂时未能加载，请重试。"
        set(value) { values["profilePanelMenuIncomplete"] = value }

    var listRefreshPull: String
        get() = (values["listRefreshPull"] as? (String)) ?: "下拉刷新"
        set(value) { values["listRefreshPull"] = value }

    var listRefreshRelease: String
        get() = (values["listRefreshRelease"] as? (String)) ?: "松开刷新"
        set(value) { values["listRefreshRelease"] = value }

    var listRefreshRefreshing: String
        get() = (values["listRefreshRefreshing"] as? (String)) ?: "正在刷新"
        set(value) { values["listRefreshRefreshing"] = value }

    var groupDetailMyRemarkName: String
        get() = (values["groupDetailMyRemarkName"] as? (String)) ?: "群备注"
        set(value) { values["groupDetailMyRemarkName"] = value }

    var groupDetailRemarkPlaceholder: String
        get() = (values["groupDetailRemarkPlaceholder"] as? (String)) ?: "仅自己可见，留空清除"
        set(value) { values["groupDetailRemarkPlaceholder"] = value }

    var recentSearchesTitle: String
        get() = (values["recentSearchesTitle"] as? (String)) ?: "最近搜索"
        set(value) { values["recentSearchesTitle"] = value }

    var recentSearchesClear: String
        get() = (values["recentSearchesClear"] as? (String)) ?: "清除"
        set(value) { values["recentSearchesClear"] = value }

    var recentSearchesClearLabel: String
        get() = (values["recentSearchesClearLabel"] as? (String)) ?: "清除最近搜索"
        set(value) { values["recentSearchesClearLabel"] = value }

    var searchEmpty: String
        get() = (values["searchEmpty"] as? (String)) ?: "没有找到相关结果"
        set(value) { values["searchEmpty"] = value }

    var searchEmptyHint: String
        get() = (values["searchEmptyHint"] as? (String)) ?: "换个关键词试试"
        set(value) { values["searchEmptyHint"] = value }

    var searchSearching: String
        get() = (values["searchSearching"] as? (String)) ?: "正在搜索…"
        set(value) { values["searchSearching"] = value }

    var searchViewMore: String
        get() = (values["searchViewMore"] as? (String)) ?: "查看更多"
        set(value) { values["searchViewMore"] = value }

    var connectionConnecting: String
        get() = (values["connectionConnecting"] as? (String)) ?: "正在连接…"
        set(value) { values["connectionConnecting"] = value }

    var connectionSyncing: String
        get() = (values["connectionSyncing"] as? (String)) ?: "正在同步消息…"
        set(value) { values["connectionSyncing"] = value }

    var connectionSwitching: String
        get() = (values["connectionSwitching"] as? (String)) ?: "正在切换线路…"
        set(value) { values["connectionSwitching"] = value }

    var connectionReconnecting: String
        get() = (values["connectionReconnecting"] as? (String)) ?: "连接已断开，正在重连…"
        set(value) { values["connectionReconnecting"] = value }

    var connectionWaitingForNetwork: String
        get() = (values["connectionWaitingForNetwork"] as? (String)) ?: "网络不可用，恢复后会自动重连"
        set(value) { values["connectionWaitingForNetwork"] = value }

    var connectionServiceUnavailable: String
        get() = (values["connectionServiceUnavailable"] as? (String)) ?: "服务暂时不可用，正在自动恢复…"
        set(value) { values["connectionServiceUnavailable"] = value }

    var connectionKicked: String
        get() = (values["connectionKicked"] as? (String)) ?: "已在其他设备登录"
        set(value) { values["connectionKicked"] = value }

    var connectionExpired: String
        get() = (values["connectionExpired"] as? (String)) ?: "登录已过期"
        set(value) { values["connectionExpired"] = value }

    var connectionUpgradeRequired: String
        get() = (values["connectionUpgradeRequired"] as? (String)) ?: "需要更新后才能继续使用"
        set(value) { values["connectionUpgradeRequired"] = value }

    var connectionTenantUnavailable: String
        get() = (values["connectionTenantUnavailable"] as? (String)) ?: "服务已暂停"
        set(value) { values["connectionTenantUnavailable"] = value }

    var connectionRetryIn: (Int) -> String
        get() = (values["connectionRetryIn"] as? ((Int) -> String)) ?: { "$it 秒后重试" }
        set(value) { values["connectionRetryIn"] = value }

    var connectionRetry: String
        get() = (values["connectionRetry"] as? (String)) ?: "立即重试"
        set(value) { values["connectionRetry"] = value }

    var connectionSignIn: String
        get() = (values["connectionSignIn"] as? (String)) ?: "重新登录"
        set(value) { values["connectionSignIn"] = value }

    var connectionUpdate: String
        get() = (values["connectionUpdate"] as? (String)) ?: "立即更新"
        set(value) { values["connectionUpdate"] = value }

    var connectionDiagnose: String
        get() = (values["connectionDiagnose"] as? (String)) ?: "诊断"
        set(value) { values["connectionDiagnose"] = value }

    var connectionDevelopmentMode: String
        get() = (values["connectionDevelopmentMode"] as? (String)) ?: "开发模式"
        set(value) { values["connectionDevelopmentMode"] = value }

    var accessDiagnosticsTitle: String
        get() = (values["accessDiagnosticsTitle"] as? (String)) ?: "网络与线路"
        set(value) { values["accessDiagnosticsTitle"] = value }

    var accessDiagnosticsCurrent: String
        get() = (values["accessDiagnosticsCurrent"] as? (String)) ?: "当前线路"
        set(value) { values["accessDiagnosticsCurrent"] = value }

    var accessDiagnosticsLines: String
        get() = (values["accessDiagnosticsLines"] as? (String)) ?: "全部线路"
        set(value) { values["accessDiagnosticsLines"] = value }

    var accessDiagnosticsRecovery: String
        get() = (values["accessDiagnosticsRecovery"] as? (String)) ?: "恢复工具"
        set(value) { values["accessDiagnosticsRecovery"] = value }

    var accessDiagnosticsAccessPoint: String
        get() = (values["accessDiagnosticsAccessPoint"] as? (String)) ?: "接入点"
        set(value) { values["accessDiagnosticsAccessPoint"] = value }

    var accessDiagnosticsRegion: String
        get() = (values["accessDiagnosticsRegion"] as? (String)) ?: "区域"
        set(value) { values["accessDiagnosticsRegion"] = value }

    var accessDiagnosticsProtocol: String
        get() = (values["accessDiagnosticsProtocol"] as? (String)) ?: "协议"
        set(value) { values["accessDiagnosticsProtocol"] = value }

    var accessDiagnosticsRtt: String
        get() = (values["accessDiagnosticsRtt"] as? (String)) ?: "延迟"
        set(value) { values["accessDiagnosticsRtt"] = value }

    var accessDiagnosticsSerial: String
        get() = (values["accessDiagnosticsSerial"] as? (String)) ?: "清单版本"
        set(value) { values["accessDiagnosticsSerial"] = value }

    var accessDiagnosticsSource: String
        get() = (values["accessDiagnosticsSource"] as? (String)) ?: "清单来源"
        set(value) { values["accessDiagnosticsSource"] = value }

    var accessDiagnosticsManifest: String
        get() = (values["accessDiagnosticsManifest"] as? (String)) ?: "清单状态"
        set(value) { values["accessDiagnosticsManifest"] = value }

    var accessDiagnosticsReportedAccessPoint: String
        get() = (values["accessDiagnosticsReportedAccessPoint"] as? (String)) ?: "服务端报告的接入点"
        set(value) { values["accessDiagnosticsReportedAccessPoint"] = value }

    var accessDiagnosticsRecoveryRounds: String
        get() = (values["accessDiagnosticsRecoveryRounds"] as? (String)) ?: "已尝试恢复轮数"
        set(value) { values["accessDiagnosticsRecoveryRounds"] = value }

    var accessDiagnosticsManifestValid: String
        get() = (values["accessDiagnosticsManifestValid"] as? (String)) ?: "有效"
        set(value) { values["accessDiagnosticsManifestValid"] = value }

    var accessDiagnosticsManifestStale: String
        get() = (values["accessDiagnosticsManifestStale"] as? (String)) ?: "已过期"
        set(value) { values["accessDiagnosticsManifestStale"] = value }

    var accessDiagnosticsManifestNone: String
        get() = (values["accessDiagnosticsManifestNone"] as? (String)) ?: "暂无清单"
        set(value) { values["accessDiagnosticsManifestNone"] = value }

    var accessDiagnosticsOn: String
        get() = (values["accessDiagnosticsOn"] as? (String)) ?: "开启"
        set(value) { values["accessDiagnosticsOn"] = value }

    var accessDiagnosticsOff: String
        get() = (values["accessDiagnosticsOff"] as? (String)) ?: "关闭"
        set(value) { values["accessDiagnosticsOff"] = value }

    var accessDiagnosticsRttGood: String
        get() = (values["accessDiagnosticsRttGood"] as? (String)) ?: "良好"
        set(value) { values["accessDiagnosticsRttGood"] = value }

    var accessDiagnosticsRttFair: String
        get() = (values["accessDiagnosticsRttFair"] as? (String)) ?: "一般"
        set(value) { values["accessDiagnosticsRttFair"] = value }

    var accessDiagnosticsRttPoor: String
        get() = (values["accessDiagnosticsRttPoor"] as? (String)) ?: "较差"
        set(value) { values["accessDiagnosticsRttPoor"] = value }

    var accessDiagnosticsSourceSeed: String
        get() = (values["accessDiagnosticsSourceSeed"] as? (String)) ?: "内置种子"
        set(value) { values["accessDiagnosticsSourceSeed"] = value }

    var accessDiagnosticsSourceMirror: String
        get() = (values["accessDiagnosticsSourceMirror"] as? (String)) ?: "镜像"
        set(value) { values["accessDiagnosticsSourceMirror"] = value }

    var accessDiagnosticsSourceRecovery: String
        get() = (values["accessDiagnosticsSourceRecovery"] as? (String)) ?: "恢复链接"
        set(value) { values["accessDiagnosticsSourceRecovery"] = value }

    var accessDiagnosticsSourceDevelopment: String
        get() = (values["accessDiagnosticsSourceDevelopment"] as? (String)) ?: "开发配置"
        set(value) { values["accessDiagnosticsSourceDevelopment"] = value }

    var accessDiagnosticsSourceNone: String
        get() = (values["accessDiagnosticsSourceNone"] as? (String)) ?: "无"
        set(value) { values["accessDiagnosticsSourceNone"] = value }

    var accessDiagnosticsStatusActive: String
        get() = (values["accessDiagnosticsStatusActive"] as? (String)) ?: "可用"
        set(value) { values["accessDiagnosticsStatusActive"] = value }

    var accessDiagnosticsStatusDraining: String
        get() = (values["accessDiagnosticsStatusDraining"] as? (String)) ?: "即将下线"
        set(value) { values["accessDiagnosticsStatusDraining"] = value }

    var accessDiagnosticsStatusDisabled: String
        get() = (values["accessDiagnosticsStatusDisabled"] as? (String)) ?: "已停用"
        set(value) { values["accessDiagnosticsStatusDisabled"] = value }

    var accessDiagnosticsStatusUnknown: String
        get() = (values["accessDiagnosticsStatusUnknown"] as? (String)) ?: "未知"
        set(value) { values["accessDiagnosticsStatusUnknown"] = value }

    var accessDiagnosticsBreakerOpen: String
        get() = (values["accessDiagnosticsBreakerOpen"] as? (String)) ?: "已熔断"
        set(value) { values["accessDiagnosticsBreakerOpen"] = value }

    var accessDiagnosticsBreakerHalfOpen: String
        get() = (values["accessDiagnosticsBreakerHalfOpen"] as? (String)) ?: "试探中"
        set(value) { values["accessDiagnosticsBreakerHalfOpen"] = value }

    var accessDiagnosticsCurrentTag: String
        get() = (values["accessDiagnosticsCurrentTag"] as? (String)) ?: "当前"
        set(value) { values["accessDiagnosticsCurrentTag"] = value }

    var accessDiagnosticsPinnedTag: String
        get() = (values["accessDiagnosticsPinnedTag"] as? (String)) ?: "已固定"
        set(value) { values["accessDiagnosticsPinnedTag"] = value }

    var accessDiagnosticsPin: String
        get() = (values["accessDiagnosticsPin"] as? (String)) ?: "固定"
        set(value) { values["accessDiagnosticsPin"] = value }

    var accessDiagnosticsUnpin: String
        get() = (values["accessDiagnosticsUnpin"] as? (String)) ?: "取消固定"
        set(value) { values["accessDiagnosticsUnpin"] = value }

    var accessDiagnosticsNoLines: String
        get() = (values["accessDiagnosticsNoLines"] as? (String)) ?: "暂无可用线路"
        set(value) { values["accessDiagnosticsNoLines"] = value }

    var accessDiagnosticsRefresh: String
        get() = (values["accessDiagnosticsRefresh"] as? (String)) ?: "立即刷新"
        set(value) { values["accessDiagnosticsRefresh"] = value }

    var accessDiagnosticsExport: String
        get() = (values["accessDiagnosticsExport"] as? (String)) ?: "复制诊断"
        set(value) { values["accessDiagnosticsExport"] = value }

    var accessDiagnosticsImport: String
        get() = (values["accessDiagnosticsImport"] as? (String)) ?: "导入"
        set(value) { values["accessDiagnosticsImport"] = value }

    var accessDiagnosticsImportLabel: String
        get() = (values["accessDiagnosticsImportLabel"] as? (String)) ?: "导入恢复链接"
        set(value) { values["accessDiagnosticsImportLabel"] = value }

    var accessDiagnosticsImportPlaceholder: String
        get() = (values["accessDiagnosticsImportPlaceholder"] as? (String)) ?: "粘贴 flare-recover:// 链接"
        set(value) { values["accessDiagnosticsImportPlaceholder"] = value }

    var accessDiagnosticsImportHint: String
        get() = (values["accessDiagnosticsImportHint"] as? (String)) ?: "线路一直无法恢复时，可向客服索取恢复链接。"
        set(value) { values["accessDiagnosticsImportHint"] = value }

    var accessDiagnosticsHealthy: String
        get() = (values["accessDiagnosticsHealthy"] as? (String)) ?: "线路正常"
        set(value) { values["accessDiagnosticsHealthy"] = value }

    var accessDiagnosticsNotConnected: String
        get() = (values["accessDiagnosticsNotConnected"] as? (String)) ?: "当前没有连接"
        set(value) { values["accessDiagnosticsNotConnected"] = value }

    var accessDiagnosticsAccessPointMismatch: String
        get() = (values["accessDiagnosticsAccessPointMismatch"] as? (String)) ?: "服务端报告的接入点与当前线路不一致，连接不受影响"
        set(value) { values["accessDiagnosticsAccessPointMismatch"] = value }

    var accessDiagnosticsManifestStaleNotice: String
        get() = (values["accessDiagnosticsManifestStaleNotice"] as? (String)) ?: "线路清单已过期，仍可连接，正在更新"
        set(value) { values["accessDiagnosticsManifestStaleNotice"] = value }

    var accessDiagnosticsRefreshAdopted: String
        get() = (values["accessDiagnosticsRefreshAdopted"] as? (String)) ?: "线路已更新"
        set(value) { values["accessDiagnosticsRefreshAdopted"] = value }

    var accessDiagnosticsRefreshUpToDate: String
        get() = (values["accessDiagnosticsRefreshUpToDate"] as? (String)) ?: "线路已是最新"
        set(value) { values["accessDiagnosticsRefreshUpToDate"] = value }

    var accessDiagnosticsRefreshFailed: String
        get() = (values["accessDiagnosticsRefreshFailed"] as? (String)) ?: "暂时无法更新线路，稍后会自动重试"
        set(value) { values["accessDiagnosticsRefreshFailed"] = value }

    var accessDiagnosticsRefreshSkipped: String
        get() = (values["accessDiagnosticsRefreshSkipped"] as? (String)) ?: "开发模式下线路由配置决定"
        set(value) { values["accessDiagnosticsRefreshSkipped"] = value }

    var accessDiagnosticsImportAdopted: String
        get() = (values["accessDiagnosticsImportAdopted"] as? (String)) ?: "恢复链接已导入，正在切换线路"
        set(value) { values["accessDiagnosticsImportAdopted"] = value }

    var accessDiagnosticsImportUnchanged: String
        get() = (values["accessDiagnosticsImportUnchanged"] as? (String)) ?: "这条链接已经导入过"
        set(value) { values["accessDiagnosticsImportUnchanged"] = value }

    var accessDiagnosticsImportRollback: String
        get() = (values["accessDiagnosticsImportRollback"] as? (String)) ?: "这条链接比本机线路旧，不需要导入"
        set(value) { values["accessDiagnosticsImportRollback"] = value }

    var accessDiagnosticsImportExpired: String
        get() = (values["accessDiagnosticsImportExpired"] as? (String)) ?: "这条链接已过期，请重新获取"
        set(value) { values["accessDiagnosticsImportExpired"] = value }

    var accessDiagnosticsImportWrongApp: String
        get() = (values["accessDiagnosticsImportWrongApp"] as? (String)) ?: "这条链接不属于当前应用"
        set(value) { values["accessDiagnosticsImportWrongApp"] = value }

    var accessDiagnosticsImportDevelopmentMode: String
        get() = (values["accessDiagnosticsImportDevelopmentMode"] as? (String)) ?: "开发模式不使用恢复链接"
        set(value) { values["accessDiagnosticsImportDevelopmentMode"] = value }

    var accessDiagnosticsImportUntrusted: String
        get() = (values["accessDiagnosticsImportUntrusted"] as? (String)) ?: "链接校验失败，请确认它来自官方渠道"
        set(value) { values["accessDiagnosticsImportUntrusted"] = value }

    var accessDiagnosticsImportMalformed: String
        get() = (values["accessDiagnosticsImportMalformed"] as? (String)) ?: "链接格式不正确，请完整复制后重试"
        set(value) { values["accessDiagnosticsImportMalformed"] = value }

    var accessDiagnosticsImportRejected: String
        get() = (values["accessDiagnosticsImportRejected"] as? (String)) ?: "无法导入这条链接"
        set(value) { values["accessDiagnosticsImportRejected"] = value }

    var accessDiagnosticsExportCopied: String
        get() = (values["accessDiagnosticsExportCopied"] as? (String)) ?: "诊断信息已复制"
        set(value) { values["accessDiagnosticsExportCopied"] = value }

    var accessDiagnosticsExportFailed: String
        get() = (values["accessDiagnosticsExportFailed"] as? (String)) ?: "复制失败，请重试"
        set(value) { values["accessDiagnosticsExportFailed"] = value }
    var updatePromptTitleAvailable: String
        get() = (values["updatePromptTitleAvailable"] as? (String)) ?: "发现新版本"
        set(value) { values["updatePromptTitleAvailable"] = value }
    var updatePromptTitleRequired: String
        get() = (values["updatePromptTitleRequired"] as? (String)) ?: "需要更新"
        set(value) { values["updatePromptTitleRequired"] = value }
    var updatePromptTitleMetered: String
        get() = (values["updatePromptTitleMetered"] as? (String)) ?: "使用计费网络下载？"
        set(value) { values["updatePromptTitleMetered"] = value }
    var updatePromptTitleDownloading: String
        get() = (values["updatePromptTitleDownloading"] as? (String)) ?: "正在下载更新"
        set(value) { values["updatePromptTitleDownloading"] = value }
    var updatePromptTitleVerifying: String
        get() = (values["updatePromptTitleVerifying"] as? (String)) ?: "正在校验更新"
        set(value) { values["updatePromptTitleVerifying"] = value }
    var updatePromptTitleReady: String
        get() = (values["updatePromptTitleReady"] as? (String)) ?: "更新已就绪"
        set(value) { values["updatePromptTitleReady"] = value }
    var updatePromptTitleInstalling: String
        get() = (values["updatePromptTitleInstalling"] as? (String)) ?: "正在安装更新"
        set(value) { values["updatePromptTitleInstalling"] = value }
    var updatePromptTitleFailed: String
        get() = (values["updatePromptTitleFailed"] as? (String)) ?: "更新失败"
        set(value) { values["updatePromptTitleFailed"] = value }
    var updatePromptVersion: String
        get() = (values["updatePromptVersion"] as? (String)) ?: "版本"
        set(value) { values["updatePromptVersion"] = value }
    var updatePromptNotes: String
        get() = (values["updatePromptNotes"] as? (String)) ?: "更新内容"
        set(value) { values["updatePromptNotes"] = value }
    var updatePromptMessageRequired: String
        get() = (values["updatePromptMessageRequired"] as? (String)) ?: "当前版本已停止支持，更新后才能继续使用。"
        set(value) { values["updatePromptMessageRequired"] = value }
    var updatePromptMessageRequiredReadOnly: String
        get() = (values["updatePromptMessageRequiredReadOnly"] as? (String)) ?: "更新后才能发送消息，现在可以继续浏览本地内容。"
        set(value) { values["updatePromptMessageRequiredReadOnly"] = value }
    var composerReadOnlyUpdate: String
        get() = (values["composerReadOnlyUpdate"] as? (String)) ?: "更新后才能发送消息"
        set(value) { values["composerReadOnlyUpdate"] = value }
    var composerEditingMessage: String
        get() = (values["composerEditingMessage"] as? (String)) ?: "编辑消息"
        set(value) { values["composerEditingMessage"] = value }
    var composerEditingPlaceholder: String
        get() = (values["composerEditingPlaceholder"] as? (String)) ?: "编辑这条消息"
        set(value) { values["composerEditingPlaceholder"] = value }
    var composerCancelEdit: String
        get() = (values["composerCancelEdit"] as? (String)) ?: "取消编辑"
        set(value) { values["composerCancelEdit"] = value }
    var composerSaveEdit: String
        get() = (values["composerSaveEdit"] as? (String)) ?: "保存编辑"
        set(value) { values["composerSaveEdit"] = value }
    var composerAttachmentPreview: String
        get() = (values["composerAttachmentPreview"] as? (String)) ?: "发送附件"
        set(value) { values["composerAttachmentPreview"] = value }
    var updatePromptMessageMetered: String
        get() = (values["updatePromptMessageMetered"] as? (String)) ?: "当前是计费网络，这次下载约"
        set(value) { values["updatePromptMessageMetered"] = value }
    var updatePromptMessageMeteredUnknown: String
        get() = (values["updatePromptMessageMeteredUnknown"] as? (String)) ?: "当前是计费网络，下载会消耗流量。"
        set(value) { values["updatePromptMessageMeteredUnknown"] = value }
    var updatePromptMessageReady: String
        get() = (values["updatePromptMessageReady"] as? (String)) ?: "重启后新版本生效，应用不会自动重启。"
        set(value) { values["updatePromptMessageReady"] = value }
    var updatePromptFailManifestUnavailable: String
        get() = (values["updatePromptFailManifestUnavailable"] as? (String)) ?: "暂时获取不到更新信息，请检查网络后重试。"
        set(value) { values["updatePromptFailManifestUnavailable"] = value }
    var updatePromptFailManifestRejected: String
        get() = (values["updatePromptFailManifestRejected"] as? (String)) ?: "更新信息未通过校验。"
        set(value) { values["updatePromptFailManifestRejected"] = value }
    var updatePromptFailNoArtifact: String
        get() = (values["updatePromptFailNoArtifact"] as? (String)) ?: "这个版本暂时没有适合本设备的安装包。"
        set(value) { values["updatePromptFailNoArtifact"] = value }
    var updatePromptFailInsufficientSpace: String
        get() = (values["updatePromptFailInsufficientSpace"] as? (String)) ?: "存储空间不足，清理后重试。"
        set(value) { values["updatePromptFailInsufficientSpace"] = value }
    var updatePromptFailDownload: String
        get() = (values["updatePromptFailDownload"] as? (String)) ?: "下载失败，请检查网络后重试。"
        set(value) { values["updatePromptFailDownload"] = value }
    var updatePromptFailHashMismatch: String
        get() = (values["updatePromptFailHashMismatch"] as? (String)) ?: "下载的文件未通过校验，请重试。"
        set(value) { values["updatePromptFailHashMismatch"] = value }
    var updatePromptFailInstall: String
        get() = (values["updatePromptFailInstall"] as? (String)) ?: "安装失败，请重试。"
        set(value) { values["updatePromptFailInstall"] = value }
    var updatePromptFailSignatureMismatch: String
        get() = (values["updatePromptFailSignatureMismatch"] as? (String)) ?: "安装包签名不匹配，已停止安装。"
        set(value) { values["updatePromptFailSignatureMismatch"] = value }
    var updatePromptFailDowngrade: String
        get() = (values["updatePromptFailDowngrade"] as? (String)) ?: "不能安装比当前更旧的版本。"
        set(value) { values["updatePromptFailDowngrade"] = value }
    var updatePromptFailNotSkippable: String
        get() = (values["updatePromptFailNotSkippable"] as? (String)) ?: "这个版本不能跳过。"
        set(value) { values["updatePromptFailNotSkippable"] = value }
    var updatePromptFailUnknown: String
        get() = (values["updatePromptFailUnknown"] as? (String)) ?: "更新没有完成，请稍后重试。"
        set(value) { values["updatePromptFailUnknown"] = value }
    var updatePromptContinueDownload: String
        get() = (values["updatePromptContinueDownload"] as? (String)) ?: "继续下载"
        set(value) { values["updatePromptContinueDownload"] = value }
    var updatePromptRestart: String
        get() = (values["updatePromptRestart"] as? (String)) ?: "重启以完成更新"
        set(value) { values["updatePromptRestart"] = value }
    var updatePromptRetry: String
        get() = (values["updatePromptRetry"] as? (String)) ?: "重试"
        set(value) { values["updatePromptRetry"] = value }
    var updatePromptFallbackWebsite: String
        get() = (values["updatePromptFallbackWebsite"] as? (String)) ?: "前往官网下载"
        set(value) { values["updatePromptFallbackWebsite"] = value }
    var updatePromptFallbackStore: String
        get() = (values["updatePromptFallbackStore"] as? (String)) ?: "前往应用商店"
        set(value) { values["updatePromptFallbackStore"] = value }
    var updatePromptLater: String
        get() = (values["updatePromptLater"] as? (String)) ?: "稍后"
        set(value) { values["updatePromptLater"] = value }
    var updatePromptBackground: String
        get() = (values["updatePromptBackground"] as? (String)) ?: "后台下载"
        set(value) { values["updatePromptBackground"] = value }
    var updatePromptSkip: String
        get() = (values["updatePromptSkip"] as? (String)) ?: "跳过此版本"
        set(value) { values["updatePromptSkip"] = value }
    var updatePromptContinueReadOnly: String
        get() = (values["updatePromptContinueReadOnly"] as? (String)) ?: "继续浏览"
        set(value) { values["updatePromptContinueReadOnly"] = value }
    var progressBarLabel: String
        get() = (values["progressBarLabel"] as? (String)) ?: "进度"
        set(value) { values["progressBarLabel"] = value }
    var progressBarLoading: String
        get() = (values["progressBarLoading"] as? (String)) ?: "进行中"
        set(value) { values["progressBarLoading"] = value }
    var versionPanelTitle: String
        get() = (values["versionPanelTitle"] as? (String)) ?: "版本信息"
        set(value) { values["versionPanelTitle"] = value }
    var versionPanelVersion: String
        get() = (values["versionPanelVersion"] as? (String)) ?: "版本"
        set(value) { values["versionPanelVersion"] = value }
    var versionPanelBuild: String
        get() = (values["versionPanelBuild"] as? (String)) ?: "构建号"
        set(value) { values["versionPanelBuild"] = value }
    var versionPanelChannel: String
        get() = (values["versionPanelChannel"] as? (String)) ?: "渠道"
        set(value) { values["versionPanelChannel"] = value }
    var versionPanelChannelStable: String
        get() = (values["versionPanelChannelStable"] as? (String)) ?: "正式版"
        set(value) { values["versionPanelChannelStable"] = value }
    var versionPanelChannelBeta: String
        get() = (values["versionPanelChannelBeta"] as? (String)) ?: "测试版"
        set(value) { values["versionPanelChannelBeta"] = value }
    var versionPanelChannelInternal: String
        get() = (values["versionPanelChannelInternal"] as? (String)) ?: "内部版"
        set(value) { values["versionPanelChannelInternal"] = value }
    var versionPanelCheck: String
        get() = (values["versionPanelCheck"] as? (String)) ?: "检查更新"
        set(value) { values["versionPanelCheck"] = value }
    var versionPanelChecking: String
        get() = (values["versionPanelChecking"] as? (String)) ?: "正在检查…"
        set(value) { values["versionPanelChecking"] = value }
    var versionPanelUpToDate: String
        get() = (values["versionPanelUpToDate"] as? (String)) ?: "已是最新版本"
        set(value) { values["versionPanelUpToDate"] = value }
    var settingsRowBadge: String
        get() = (values["settingsRowBadge"] as? (String)) ?: "有新内容"
        set(value) { values["settingsRowBadge"] = value }

    var conversationHeaderAddActions: String
        get() = (values["conversationHeaderAddActions"] as? (String)) ?: "添加会话操作"
        set(value) { values["conversationHeaderAddActions"] = value }

    var conversationHeaderMoreActions: String
        get() = (values["conversationHeaderMoreActions"] as? (String)) ?: "更多会话操作"
        set(value) { values["conversationHeaderMoreActions"] = value }

    var groupDetailMembersTitle: (Int) -> String
        get() = (values["groupDetailMembersTitle"] as? ((Int) -> String)) ?: { "群成员（$it）" }
        set(value) { values["groupDetailMembersTitle"] = value }

    var groupDetailSearchMembers: String
        get() = (values["groupDetailSearchMembers"] as? (String)) ?: "搜索群成员"
        set(value) { values["groupDetailSearchMembers"] = value }

    var groupDetailNoMatchingMembers: String
        get() = (values["groupDetailNoMatchingMembers"] as? (String)) ?: "没有匹配的群成员"
        set(value) { values["groupDetailNoMatchingMembers"] = value }

    var conversationHeaderSearch: String
        get() = (values["conversationHeaderSearch"] as? (String)) ?: "搜索消息"
        set(value) { values["conversationHeaderSearch"] = value }

    var conversationHeaderAudioCall: String
        get() = (values["conversationHeaderAudioCall"] as? (String)) ?: "发起语音通话"
        set(value) { values["conversationHeaderAudioCall"] = value }

    var conversationHeaderVideoCall: String
        get() = (values["conversationHeaderVideoCall"] as? (String)) ?: "发起视频通话"
        set(value) { values["conversationHeaderVideoCall"] = value }

    var conversationHeaderAddMember: String
        get() = (values["conversationHeaderAddMember"] as? (String)) ?: "添加成员"
        set(value) { values["conversationHeaderAddMember"] = value }

    var conversationHeaderShare: String
        get() = (values["conversationHeaderShare"] as? (String)) ?: "分享会话"
        set(value) { values["conversationHeaderShare"] = value }

    var conversationHeaderDetails: String
        get() = (values["conversationHeaderDetails"] as? (String)) ?: "会话详情"
        set(value) { values["conversationHeaderDetails"] = value }

    var conversationHeaderMemberCount: (Int) -> String
        get() = (values["conversationHeaderMemberCount"] as? ((Int) -> String)) ?: { "$it 位成员" }
        set(value) { values["conversationHeaderMemberCount"] = value }

    var presenceOnline: String
        get() = (values["presenceOnline"] as? (String)) ?: "在线"
        set(value) { values["presenceOnline"] = value }

    var presenceOffline: String
        get() = (values["presenceOffline"] as? (String)) ?: "离线"
        set(value) { values["presenceOffline"] = value }

    var presenceBusy: String
        get() = (values["presenceBusy"] as? (String)) ?: "忙碌"
        set(value) { values["presenceBusy"] = value }

    var presenceAway: String
        get() = (values["presenceAway"] as? (String)) ?: "离开"
        set(value) { values["presenceAway"] = value }

    var profilePanelEditProfile: (String) -> String
        get() = (values["profilePanelEditProfile"] as? ((String) -> String)) ?: { "$it，编辑资料" }
        set(value) { values["profilePanelEditProfile"] = value }

    var myQrCode: String
        get() = (values["myQrCode"] as? (String)) ?: "我的二维码"
        set(value) { values["myQrCode"] = value }

    var momentReplyTo: String
        get() = (values["momentReplyTo"] as? (String)) ?: "回复"
        set(value) { values["momentReplyTo"] = value }

    var momentReplyToComment: (String, String) -> String
        get() = (values["momentReplyToComment"] as? ((String, String) -> String)) ?: { name, text -> "回复 $name：$text" }
        set(value) { values["momentReplyToComment"] = value }

    var favorites: String
        get() = (values["favorites"] as? (String)) ?: "收藏"
        set(value) { values["favorites"] = value }

    var moments: String
        get() = (values["moments"] as? (String)) ?: "圈子"
        set(value) { values["moments"] = value }

    var settings: String
        get() = (values["settings"] as? (String)) ?: "设置"
        set(value) { values["settings"] = value }

    var themeSystem: String
        get() = (values["themeSystem"] as? (String)) ?: "跟随系统"
        set(value) { values["themeSystem"] = value }

    var themeLight: String
        get() = (values["themeLight"] as? (String)) ?: "浅色"
        set(value) { values["themeLight"] = value }

    var themeDark: String
        get() = (values["themeDark"] as? (String)) ?: "深色"
        set(value) { values["themeDark"] = value }

    var inputReveal: String
        get() = (values["inputReveal"] as? (String)) ?: "显示密码"
        set(value) { values["inputReveal"] = value }

    var inputHide: String
        get() = (values["inputHide"] as? (String)) ?: "隐藏密码"
        set(value) { values["inputHide"] = value }

    var scrollToLatest: String
        get() = (values["scrollToLatest"] as? (String)) ?: "回到最新"
        set(value) { values["scrollToLatest"] = value }

    var navigationChats: String
        get() = (values["navigationChats"] as? (String)) ?: "消息"
        set(value) { values["navigationChats"] = value }

    var navigationContacts: String
        get() = (values["navigationContacts"] as? (String)) ?: "通讯录"
        set(value) { values["navigationContacts"] = value }

    var navigationProfile: String
        get() = (values["navigationProfile"] as? (String)) ?: "我"
        set(value) { values["navigationProfile"] = value }

    var navigationFriends: String
        get() = (values["navigationFriends"] as? (String)) ?: "好友"
        set(value) { values["navigationFriends"] = value }

    var navigationGroups: String
        get() = (values["navigationGroups"] as? (String)) ?: "群聊"
        set(value) { values["navigationGroups"] = value }

    var navigationNewFriends: String
        get() = (values["navigationNewFriends"] as? (String)) ?: "新的朋友"
        set(value) { values["navigationNewFriends"] = value }

    var pluginViewSubmit: String
        get() = (values["pluginViewSubmit"] as? (String)) ?: "提交"
        set(value) { values["pluginViewSubmit"] = value }
    var pluginViewCopyReference: String
        get() = (values["pluginViewCopyReference"] as? (String)) ?: "复制{label}"
        set(value) { values["pluginViewCopyReference"] = value }

    var pluginViewEnded: String
        get() = (values["pluginViewEnded"] as? (String)) ?: "已结束"
        set(value) { values["pluginViewEnded"] = value }

    var pluginViewDeadlinePassed: String
        get() = (values["pluginViewDeadlinePassed"] as? (String)) ?: "已截止"
        set(value) { values["pluginViewDeadlinePassed"] = value }

    var pluginViewSeeAll: String
        get() = (values["pluginViewSeeAll"] as? (String)) ?: "查看全部（{count}）"
        set(value) { values["pluginViewSeeAll"] = value }

    var pluginViewDetail: String
        get() = (values["pluginViewDetail"] as? (String)) ?: "查看详情"
        set(value) { values["pluginViewDetail"] = value }

    var pluginViewVotes: String
        get() = (values["pluginViewVotes"] as? (String)) ?: "{count} 票"
        set(value) { values["pluginViewVotes"] = value }

    var pluginViewRemaining: String
        get() = (values["pluginViewRemaining"] as? (String)) ?: "剩余 {time}"
        set(value) { values["pluginViewRemaining"] = value }

    var pluginViewDateTimeFormat: String
        get() = (values["pluginViewDateTimeFormat"] as? (String)) ?: "M月d日 HH:mm"
        set(value) { values["pluginViewDateTimeFormat"] = value }

    var pluginViewDateTimeYearFormat: String
        get() = (values["pluginViewDateTimeYearFormat"] as? (String)) ?: "y年M月d日 HH:mm"
        set(value) { values["pluginViewDateTimeYearFormat"] = value }

    var pluginFormRequired: String
        get() = (values["pluginFormRequired"] as? (String)) ?: "必填"
        set(value) { values["pluginFormRequired"] = value }

    var pluginFormTooLong: String
        get() = (values["pluginFormTooLong"] as? (String)) ?: "超出长度"
        set(value) { values["pluginFormTooLong"] = value }

    var pluginFormOutOfRange: String
        get() = (values["pluginFormOutOfRange"] as? (String)) ?: "超出范围"
        set(value) { values["pluginFormOutOfRange"] = value }

    var pluginFormTooFewItems: String
        get() = (values["pluginFormTooFewItems"] as? (String)) ?: "至少 {n} 项"
        set(value) { values["pluginFormTooFewItems"] = value }

    var pluginFormTooManyItems: String
        get() = (values["pluginFormTooManyItems"] as? (String)) ?: "最多 {n} 项"
        set(value) { values["pluginFormTooManyItems"] = value }

    var pluginFormDuplicateItem: String
        get() = (values["pluginFormDuplicateItem"] as? (String)) ?: "不能重复"
        set(value) { values["pluginFormDuplicateItem"] = value }

    var pluginFileChoose: String
        get() = (values["pluginFileChoose"] as? (String)) ?: "选择文件"
        set(value) { values["pluginFileChoose"] = value }
    var pluginFileSelected: String
        get() = (values["pluginFileSelected"] as? (String)) ?: "等待上传完成"
        set(value) { values["pluginFileSelected"] = value }
    var pluginFileUploading: String
        get() = (values["pluginFileUploading"] as? (String)) ?: "上传中"
        set(value) { values["pluginFileUploading"] = value }
    var pluginFileUploaded: String
        get() = (values["pluginFileUploaded"] as? (String)) ?: "上传完成"
        set(value) { values["pluginFileUploaded"] = value }
    var pluginFileRejected: String
        get() = (values["pluginFileRejected"] as? (String)) ?: "请选择符合格式与大小限制的文件"
        set(value) { values["pluginFileRejected"] = value }
    var pluginFileFailed: String
        get() = (values["pluginFileFailed"] as? (String)) ?: "上传未完成，请重试或重新选择"
        set(value) { values["pluginFileFailed"] = value }
    var pluginFileReplace: String
        get() = (values["pluginFileReplace"] as? (String)) ?: "更换文件"
        set(value) { values["pluginFileReplace"] = value }
    var pluginFileRemove: String
        get() = (values["pluginFileRemove"] as? (String)) ?: "移除文件"
        set(value) { values["pluginFileRemove"] = value }
    var pluginFilePreview: String
        get() = (values["pluginFilePreview"] as? (String)) ?: "查看文件"
        set(value) { values["pluginFilePreview"] = value }
    var pluginFormInvalid: String
        get() = (values["pluginFormInvalid"] as? (String)) ?: "格式不正确"
        set(value) { values["pluginFormInvalid"] = value }

    var locationOsmAttribution: String
        get() = (values["locationOsmAttribution"] as? (String)) ?: "© OpenStreetMap contributors"
        set(value) { values["locationOsmAttribution"] = value }

    var loading: String
        get() = (values["loading"] as? (String)) ?: "加载中"
        set(value) { values["loading"] = value }

    var selectDate: String
        get() = (values["selectDate"] as? (String)) ?: "选择日期"
        set(value) { values["selectDate"] = value }

    var selectTime: String
        get() = (values["selectTime"] as? (String)) ?: "选择时间"
        set(value) { values["selectTime"] = value }

    // 消息表面、元信息、回执；插件视图 v2；红包第五版（2026-10-22）
    // 群聊本人消息的已读摘要：{count} 为未读人数（spec/message-receipt-vectors.json）
    var messageReadSummaryUnread: String
        get() = (values["messageReadSummaryUnread"] as? String) ?: "{count} 人未读"
        set(value) { values["messageReadSummaryUnread"] = value }
    var messageReadSummaryAllRead: String
        get() = (values["messageReadSummaryAllRead"] as? String) ?: "全部已读"
        set(value) { values["messageReadSummaryAllRead"] = value }
    // 卡片与裸媒体下方的失败重试键（spec/message-meta-placement-vectors.json）
    var messageSendFailedRetry: String
        get() = (values["messageSendFailedRetry"] as? String) ?: "发送失败，重试"
        set(value) { values["messageSendFailedRetry"] = value }
    // 已删除消息的居中提示行
    var messageDeleted: String
        get() = (values["messageDeleted"] as? String) ?: "消息已删除"
        set(value) { values["messageDeleted"] = value }
    // 文件大小；{n} 按 Kit locale 格式化
    var fileSizeBytes: String
        get() = (values["fileSizeBytes"] as? String) ?: "{n} B"
        set(value) { values["fileSizeBytes"] = value }
    var fileSizeKilobytes: String
        get() = (values["fileSizeKilobytes"] as? String) ?: "{n} KB"
        set(value) { values["fileSizeKilobytes"] = value }
    var fileSizeMegabytes: String
        get() = (values["fileSizeMegabytes"] as? String) ?: "{n} MB"
        set(value) { values["fileSizeMegabytes"] = value }
    var fileSizeGigabytes: String
        get() = (values["fileSizeGigabytes"] as? String) ?: "{n} GB"
        set(value) { values["fileSizeGigabytes"] = value }
    // 插件卡片 ⋯ 菜单键的读屏名
    var pluginViewMore: String
        get() = (values["pluginViewMore"] as? String) ?: "更多操作"
        set(value) { values["pluginViewMore"] = value }

    var pluginViewUnknownStatus: String
        get() = (values["pluginViewUnknownStatus"] as? String) ?: "未知状态"
        set(value) { values["pluginViewUnknownStatus"] = value }

    var pluginViewOffline: String
        get() = (values["pluginViewOffline"] as? String) ?: "网络不可用，显示的是上次读取的内容"
        set(value) { values["pluginViewOffline"] = value }

    var pluginViewAvailableOnline: String
        get() = (values["pluginViewAvailableOnline"] as? String) ?: "联网后可用"
        set(value) { values["pluginViewAvailableOnline"] = value }

    var pluginViewLoadFailedTitle: String
        get() = (values["pluginViewLoadFailedTitle"] as? String) ?: "没有读到内容"
        set(value) { values["pluginViewLoadFailedTitle"] = value }

    var pluginViewNoOptions: String
        get() = (values["pluginViewNoOptions"] as? String) ?: "暂无可选项"
        set(value) { values["pluginViewNoOptions"] = value }

    var pluginViewNoOptionsHelp: String
        get() = (values["pluginViewNoOptionsHelp"] as? String) ?: "暂时无法选择，请稍后再试"
        set(value) { values["pluginViewNoOptionsHelp"] = value }

    var pluginViewUploading: String
        get() = (values["pluginViewUploading"] as? String) ?: "正在上传 {done}/{total}"
        set(value) { values["pluginViewUploading"] = value }

    var pluginViewGroupCommon: String
        get() = (values["pluginViewGroupCommon"] as? String) ?: "常用"
        set(value) { values["pluginViewGroupCommon"] = value }

    var pluginViewGroupRecords: String
        get() = (values["pluginViewGroupRecords"] as? String) ?: "记录与设置"
        set(value) { values["pluginViewGroupRecords"] = value }

    var pluginViewDone: String
        get() = (values["pluginViewDone"] as? String) ?: "完成"
        set(value) { values["pluginViewDone"] = value }

    var pluginViewEndOfList: String
        get() = (values["pluginViewEndOfList"] as? String) ?: "没有更多了"
        set(value) { values["pluginViewEndOfList"] = value }

    var pluginViewReferences: String
        get() = (values["pluginViewReferences"] as? String) ?: "单号与凭据"
        set(value) { values["pluginViewReferences"] = value }

    var pluginViewFilterEmpty: String
        get() = (values["pluginViewFilterEmpty"] as? String) ?: "这个筛选下没有记录"
        set(value) { values["pluginViewFilterEmpty"] = value }

    var pluginViewClearFilter: String
        get() = (values["pluginViewClearFilter"] as? String) ?: "清除筛选"
        set(value) { values["pluginViewClearFilter"] = value }
    var pluginPageRefresh: String
        get() = (values["pluginPageRefresh"] as? String) ?: "刷新"
        set(value) { values["pluginPageRefresh"] = value }
    // 分组名单里当前用户的标识
    var pluginViewMe: String
        get() = (values["pluginViewMe"] as? String) ?: "我"
        set(value) { values["pluginViewMe"] = value }
    // 多选上限提示；{n} 为上限
    var pluginViewMaxSelections: String
        get() = (values["pluginViewMaxSelections"] as? String) ?: "最多选 {n} 项"
        set(value) { values["pluginViewMaxSelections"] = value }
    // 插件页面筛选标签的第一项
    var pluginViewAll: String
        get() = (values["pluginViewAll"] as? String) ?: "全部"
        set(value) { values["pluginViewAll"] = value }
    // 插件页面行列表的空态、没有原因的不可用页面
    var accountTransactions: String
        get() = (values["accountTransactions"] as? String) ?: "交易记录"
        set(value) { values["accountTransactions"] = value }
    var accountEmpty: String
        get() = (values["accountEmpty"] as? String) ?: "暂无交易记录"
        set(value) { values["accountEmpty"] = value }
    var accountEmptyDescription: String
        get() = (values["accountEmptyDescription"] as? String) ?: "收支明细会显示在这里"
        set(value) { values["accountEmptyDescription"] = value }
    var accountInformation: String
        get() = (values["accountInformation"] as? String) ?: "账户说明与规则"
        set(value) { values["accountInformation"] = value }
    var accountOtherWallets: String
        get() = (values["accountOtherWallets"] as? String) ?: "其他钱包"
        set(value) { values["accountOtherWallets"] = value }
    var accountEntryDetails: String
        get() = (values["accountEntryDetails"] as? String) ?: "交易详情"
        set(value) { values["accountEntryDetails"] = value }
    var accountEntryId: String
        get() = (values["accountEntryId"] as? String) ?: "记录编号"
        set(value) { values["accountEntryId"] = value }
    var accountType: String
        get() = (values["accountType"] as? String) ?: "类型"
        set(value) { values["accountType"] = value }
    var accountToday: String
        get() = (values["accountToday"] as? String) ?: "今天"
        set(value) { values["accountToday"] = value }
    var accountYesterday: String
        get() = (values["accountYesterday"] as? String) ?: "昨天"
        set(value) { values["accountYesterday"] = value }

    var walletSetupTitle: String
        get() = (values["walletSetupTitle"] as? String) ?: "开通钱包"
        set(value) { values["walletSetupTitle"] = value }

    var walletSetupBody: String
        get() = (values["walletSetupBody"] as? String) ?: "开通后可充值、提现、收付款和查看账单"
        set(value) { values["walletSetupBody"] = value }

    var realnamePhotosNeeded: String
        get() = (values["realnamePhotosNeeded"] as? String) ?: "还差 {count} 张照片"
        set(value) { values["realnamePhotosNeeded"] = value }

    var realnamePhotosNeededOne: String
        get() = (values["realnamePhotosNeededOne"] as? String) ?: "还差 {count} 张照片"
        set(value) { values["realnamePhotosNeededOne"] = value }
    var accountOtherEntries: String
        get() = (values["accountOtherEntries"] as? String) ?: "其他记录"
        set(value) { values["accountOtherEntries"] = value }
    var accountShowBalance: String
        get() = (values["accountShowBalance"] as? String) ?: "显示余额"
        set(value) { values["accountShowBalance"] = value }
    var accountHideBalance: String
        get() = (values["accountHideBalance"] as? String) ?: "隐藏余额"
        set(value) { values["accountHideBalance"] = value }
    var accountBalanceHidden: String
        get() = (values["accountBalanceHidden"] as? String) ?: "余额已隐藏"
        set(value) { values["accountBalanceHidden"] = value }
    var accountDayFormat: String
        get() = (values["accountDayFormat"] as? String) ?: "M月d日"
        set(value) { values["accountDayFormat"] = value }
    var accountDayYearFormat: String
        get() = (values["accountDayYearFormat"] as? String) ?: "y年M月d日"
        set(value) { values["accountDayYearFormat"] = value }
    var pluginViewEmpty: String
        get() = (values["pluginViewEmpty"] as? String) ?: "暂无记录"
        set(value) { values["pluginViewEmpty"] = value }
    var pluginViewLoading: String
        get() = (values["pluginViewLoading"] as? String) ?: "正在加载"
        set(value) { values["pluginViewLoading"] = value }
    var pluginViewLoadMore: String
        get() = (values["pluginViewLoadMore"] as? String) ?: "加载更多"
        set(value) { values["pluginViewLoadMore"] = value }
    var pluginFormMoneyRange: String
        get() = (values["pluginFormMoneyRange"] as? String) ?: "金额范围：{min}–{max} {currency}"
        set(value) { values["pluginFormMoneyRange"] = value }
    var pluginViewStepPosition: String
        get() = (values["pluginViewStepPosition"] as? String) ?: "第 {index} 步，共 {count} 步"
        set(value) { values["pluginViewStepPosition"] = value }
    // ResolvedPluginView.unavailableReason 的文案（spec/plugin-view-vectors.json unavailableReasons）
    var pluginViewUnavailableDisabled: String
        get() = (values["pluginViewUnavailableDisabled"] as? String) ?: "插件已停用"
        set(value) { values["pluginViewUnavailableDisabled"] = value }
    var pluginViewUnavailableNotInstalled: String
        get() = (values["pluginViewUnavailableNotInstalled"] as? String) ?: "插件未安装"
        set(value) { values["pluginViewUnavailableNotInstalled"] = value }
    var pluginViewUnavailableNoPermission: String
        get() = (values["pluginViewUnavailableNoPermission"] as? String) ?: "没有使用该插件的权限"
        set(value) { values["pluginViewUnavailableNoPermission"] = value }
    var pluginViewUnavailableUnsupportedPlatform: String
        get() = (values["pluginViewUnavailableUnsupportedPlatform"] as? String) ?: "该插件不支持此设备"
        set(value) { values["pluginViewUnavailableUnsupportedPlatform"] = value }
    var pluginViewUnavailableIncompatibleVersion: String
        get() = (values["pluginViewUnavailableIncompatibleVersion"] as? String) ?: "请更新应用后查看"
        set(value) { values["pluginViewUnavailableIncompatibleVersion"] = value }
    var pluginViewUnavailableCatalogUnreachable: String
        get() = (values["pluginViewUnavailableCatalogUnreachable"] as? String) ?: "暂时无法加载，请稍后再试"
        set(value) { values["pluginViewUnavailableCatalogUnreachable"] = value }
    var pluginViewUnavailableUnboundCopy: String
        get() = (values["pluginViewUnavailableUnboundCopy"] as? String) ?: "副本，仅供查看"
        set(value) { values["pluginViewUnavailableUnboundCopy"] = value }
    var pluginViewUnavailableUpgradeRequired: String
        get() = (values["pluginViewUnavailableUpgradeRequired"] as? String) ?: "更新应用后查看"
        set(value) { values["pluginViewUnavailableUpgradeRequired"] = value }
    var pluginUpgradeAction: String
        get() = (values["pluginUpgradeAction"] as? String) ?: "去更新"
        set(value) { values["pluginUpgradeAction"] = value }
    var pluginUpgradeNotAvailable: String
        get() = (values["pluginUpgradeNotAvailable"] as? String) ?: "当前版本暂不支持，新版本发布后可用"
        set(value) { values["pluginUpgradeNotAvailable"] = value }
    var pluginUpgradeBadge: String
        get() = (values["pluginUpgradeBadge"] as? String) ?: "需更新"
        set(value) { values["pluginUpgradeBadge"] = value }
    var pluginUpgradeTitle: String
        get() = (values["pluginUpgradeTitle"] as? String) ?: "需要更新应用"
        set(value) { values["pluginUpgradeTitle"] = value }
    var pluginUpgradeDescription: String
        get() = (values["pluginUpgradeDescription"] as? String) ?: "此内容需要更新到新版本后才能使用"
        set(value) { values["pluginUpgradeDescription"] = value }
    var pluginViewQrExpired: String
        get() = (values["pluginViewQrExpired"] as? String) ?: "二维码已失效"
        set(value) { values["pluginViewQrExpired"] = value }
    var pluginViewQrRefresh: String
        get() = (values["pluginViewQrRefresh"] as? String) ?: "刷新二维码"
        set(value) { values["pluginViewQrRefresh"] = value }
    var pluginViewStepPending: String
        get() = (values["pluginViewStepPending"] as? String) ?: "未开始"
        set(value) { values["pluginViewStepPending"] = value }
    var pluginViewStepCurrent: String
        get() = (values["pluginViewStepCurrent"] as? String) ?: "进行中"
        set(value) { values["pluginViewStepCurrent"] = value }
    var pluginViewStepDone: String
        get() = (values["pluginViewStepDone"] as? String) ?: "已完成"
        set(value) { values["pluginViewStepDone"] = value }
    var pluginViewStepFailed: String
        get() = (values["pluginViewStepFailed"] as? String) ?: "未通过"
        set(value) { values["pluginViewStepFailed"] = value }
    var pluginViewTrendUp: String
        get() = (values["pluginViewTrendUp"] as? String) ?: "上升"
        set(value) { values["pluginViewTrendUp"] = value }
    var pluginViewTrendDown: String
        get() = (values["pluginViewTrendDown"] as? String) ?: "下降"
        set(value) { values["pluginViewTrendDown"] = value }
    var pluginViewTrendFlat: String
        get() = (values["pluginViewTrendFlat"] as? String) ?: "持平"
        set(value) { values["pluginViewTrendFlat"] = value }
    var pluginViewImageUnavailable: String
        get() = (values["pluginViewImageUnavailable"] as? String) ?: "图片无法显示"
        set(value) { values["pluginViewImageUnavailable"] = value }
    var pluginFormatSeconds: String
        get() = (values["pluginFormatSeconds"] as? String) ?: "{n} 秒"
        set(value) { values["pluginFormatSeconds"] = value }
    var pluginFormatCountUnits: String
        get() = (values["pluginFormatCountUnits"] as? String) ?: "4:万|8:亿"
        set(value) { values["pluginFormatCountUnits"] = value }
    var pluginFormChooseImage: String
        get() = (values["pluginFormChooseImage"] as? String) ?: "选择图片"
        set(value) { values["pluginFormChooseImage"] = value }
    var pluginFormCaptureDocument: String
        get() = (values["pluginFormCaptureDocument"] as? String) ?: "拍摄证件"
        set(value) { values["pluginFormCaptureDocument"] = value }
    var pluginFormDocumentFront: String
        get() = (values["pluginFormDocumentFront"] as? String) ?: "证件正面"
        set(value) { values["pluginFormDocumentFront"] = value }
    var pluginFormDocumentBack: String
        get() = (values["pluginFormDocumentBack"] as? String) ?: "证件反面"
        set(value) { values["pluginFormDocumentBack"] = value }
    var pluginFormDocumentHolding: String
        get() = (values["pluginFormDocumentHolding"] as? String) ?: "手持证件"
        set(value) { values["pluginFormDocumentHolding"] = value }
    var capabilityConsentTitle: String
        get() = (values["capabilityConsentTitle"] as? String) ?: "「{plugin}」想要使用"
        set(value) { values["capabilityConsentTitle"] = value }
    var capabilityConsentPurpose: String
        get() = (values["capabilityConsentPurpose"] as? String) ?: "用途"
        set(value) { values["capabilityConsentPurpose"] = value }
    var capabilityConsentAllowOnce: String
        get() = (values["capabilityConsentAllowOnce"] as? String) ?: "仅本次允许"
        set(value) { values["capabilityConsentAllowOnce"] = value }
    var capabilityConsentAllowAlways: String
        get() = (values["capabilityConsentAllowAlways"] as? String) ?: "始终允许"
        set(value) { values["capabilityConsentAllowAlways"] = value }
    var capabilityConsentDeny: String
        get() = (values["capabilityConsentDeny"] as? String) ?: "不允许"
        set(value) { values["capabilityConsentDeny"] = value }
    var capabilityConsentNote: String
        get() = (values["capabilityConsentNote"] as? String) ?: "可以随时在设置里撤销授权"
        set(value) { values["capabilityConsentNote"] = value }
    var capabilityDocumentCapture: String
        get() = (values["capabilityDocumentCapture"] as? String) ?: "相机，用于拍摄证件"
        set(value) { values["capabilityDocumentCapture"] = value }
    var capabilityPaymentConfirmation: String
        get() = (values["capabilityPaymentConfirmation"] as? String) ?: "付款，每次付款都需你确认"
        set(value) { values["capabilityPaymentConfirmation"] = value }
    var capabilityLocationCoarse: String
        get() = (values["capabilityLocationCoarse"] as? String) ?: "你的大致位置（仅本次）"
        set(value) { values["capabilityLocationCoarse"] = value }
    var capabilityLocationFine: String
        get() = (values["capabilityLocationFine"] as? String) ?: "你的精确位置（仅本次）"
        set(value) { values["capabilityLocationFine"] = value }
    // 插件 Web 包宿主（设计 8.4）与桥错误码（8.6）
    var pluginBundleOpening: String
        get() = (values["pluginBundleOpening"] as? String) ?: "正在打开…"
        set(value) { values["pluginBundleOpening"] = value }
    var pluginBundleUnavailable: String
        get() = (values["pluginBundleUnavailable"] as? String) ?: "页面暂时无法打开"
        set(value) { values["pluginBundleUnavailable"] = value }
    var pluginBundleCrashed: String
        get() = (values["pluginBundleCrashed"] as? String) ?: "页面意外停止"
        set(value) { values["pluginBundleCrashed"] = value }
    var pluginBundleCrashedHint: String
        get() = (values["pluginBundleCrashedHint"] as? String) ?: "重新加载后可以继续使用"
        set(value) { values["pluginBundleCrashedHint"] = value }
    var pluginBundleReload: String
        get() = (values["pluginBundleReload"] as? String) ?: "重新加载"
        set(value) { values["pluginBundleReload"] = value }
    var pluginBundleClosed: String
        get() = (values["pluginBundleClosed"] as? String) ?: "页面已关闭"
        set(value) { values["pluginBundleClosed"] = value }
    var pluginBundleExternalTitle: String
        get() = (values["pluginBundleExternalTitle"] as? String) ?: "打开外部链接"
        set(value) { values["pluginBundleExternalTitle"] = value }
    var pluginBundleExternalMessage: String
        get() = (values["pluginBundleExternalMessage"] as? String) ?: "将在浏览器中打开以下地址，请确认来源可信。"
        set(value) { values["pluginBundleExternalMessage"] = value }
    var pluginBundleExternalOpen: String
        get() = (values["pluginBundleExternalOpen"] as? String) ?: "打开"
        set(value) { values["pluginBundleExternalOpen"] = value }
    var pluginBundleCopied: String
        get() = (values["pluginBundleCopied"] as? String) ?: "已复制"
        set(value) { values["pluginBundleCopied"] = value }
    var pluginBridgeErrorInvalidEnvelope: String
        get() = (values["pluginBridgeErrorInvalidEnvelope"] as? String) ?: "请求格式不正确"
        set(value) { values["pluginBridgeErrorInvalidEnvelope"] = value }
    var pluginBridgeErrorUnsupportedBridge: String
        get() = (values["pluginBridgeErrorUnsupportedBridge"] as? String) ?: "当前版本不支持该页面"
        set(value) { values["pluginBridgeErrorUnsupportedBridge"] = value }
    var pluginBridgeErrorNotReady: String
        get() = (values["pluginBridgeErrorNotReady"] as? String) ?: "页面还没准备好"
        set(value) { values["pluginBridgeErrorNotReady"] = value }
    var pluginBridgeErrorMethodNotFound: String
        get() = (values["pluginBridgeErrorMethodNotFound"] as? String) ?: "不支持该操作"
        set(value) { values["pluginBridgeErrorMethodNotFound"] = value }
    var pluginBridgeErrorInvalidParams: String
        get() = (values["pluginBridgeErrorInvalidParams"] as? String) ?: "请求参数不正确"
        set(value) { values["pluginBridgeErrorInvalidParams"] = value }
    var pluginBridgeErrorPayloadTooLarge: String
        get() = (values["pluginBridgeErrorPayloadTooLarge"] as? String) ?: "请求内容过大"
        set(value) { values["pluginBridgeErrorPayloadTooLarge"] = value }
    var pluginBridgeErrorPermissionDenied: String
        get() = (values["pluginBridgeErrorPermissionDenied"] as? String) ?: "没有权限执行该操作"
        set(value) { values["pluginBridgeErrorPermissionDenied"] = value }
    var pluginBridgeErrorRateLimited: String
        get() = (values["pluginBridgeErrorRateLimited"] as? String) ?: "操作太频繁，请稍后再试"
        set(value) { values["pluginBridgeErrorRateLimited"] = value }
    var pluginBridgeErrorCancelled: String
        get() = (values["pluginBridgeErrorCancelled"] as? String) ?: "已取消"
        set(value) { values["pluginBridgeErrorCancelled"] = value }
    var pluginBridgeErrorGestureRequired: String
        get() = (values["pluginBridgeErrorGestureRequired"] as? String) ?: "请先点按页面再试"
        set(value) { values["pluginBridgeErrorGestureRequired"] = value }
    var pluginBridgeErrorQuotaExceeded: String
        get() = (values["pluginBridgeErrorQuotaExceeded"] as? String) ?: "存储空间已满"
        set(value) { values["pluginBridgeErrorQuotaExceeded"] = value }
    var pluginBridgeErrorNotFound: String
        get() = (values["pluginBridgeErrorNotFound"] as? String) ?: "找不到要打开的内容"
        set(value) { values["pluginBridgeErrorNotFound"] = value }
    var pluginBridgeErrorUnavailable: String
        get() = (values["pluginBridgeErrorUnavailable"] as? String) ?: "暂时不可用，请稍后再试"
        set(value) { values["pluginBridgeErrorUnavailable"] = value }
    var pluginBridgeErrorTimeout: String
        get() = (values["pluginBridgeErrorTimeout"] as? String) ?: "请求超时，请重试"
        set(value) { values["pluginBridgeErrorTimeout"] = value }
    var pluginBridgeErrorOperationFailed: String
        get() = (values["pluginBridgeErrorOperationFailed"] as? String) ?: "操作失败"
        set(value) { values["pluginBridgeErrorOperationFailed"] = value }
    var pluginBridgeErrorRevoked: String
        get() = (values["pluginBridgeErrorRevoked"] as? String) ?: "页面已被停用"
        set(value) { values["pluginBridgeErrorRevoked"] = value }
    var pluginBridgeErrorInternal: String
        get() = (values["pluginBridgeErrorInternal"] as? String) ?: "出现问题，请稍后再试"
        set(value) { values["pluginBridgeErrorInternal"] = value }
    var capabilityCamera: String
        get() = (values["capabilityCamera"] as? String) ?: "相机"
        set(value) { values["capabilityCamera"] = value }
    var capabilityMicrophone: String
        get() = (values["capabilityMicrophone"] as? String) ?: "麦克风"
        set(value) { values["capabilityMicrophone"] = value }
    var capabilityRtcSession: String
        get() = (values["capabilityRtcSession"] as? String) ?: "语音和视频通话"
        set(value) { values["capabilityRtcSession"] = value }
    var capabilityGeneric: String
        get() = (values["capabilityGeneric"] as? String) ?: "设备上的一项能力"
        set(value) { values["capabilityGeneric"] = value }
    var documentCaptureHintFront: String
        get() = (values["documentCaptureHintFront"] as? String) ?: "将证件人像面放入框内"
        set(value) { values["documentCaptureHintFront"] = value }
    var documentCaptureHintBack: String
        get() = (values["documentCaptureHintBack"] as? String) ?: "将证件国徽面放入框内"
        set(value) { values["documentCaptureHintBack"] = value }
    var documentCaptureHintHolding: String
        get() = (values["documentCaptureHintHolding"] as? String) ?: "手持证件，人脸与证件都要清晰"
        set(value) { values["documentCaptureHintHolding"] = value }
    var documentCaptureShoot: String
        get() = (values["documentCaptureShoot"] as? String) ?: "拍摄"
        set(value) { values["documentCaptureShoot"] = value }
    var documentCaptureRetake: String
        get() = (values["documentCaptureRetake"] as? String) ?: "重拍"
        set(value) { values["documentCaptureRetake"] = value }
    var documentCaptureUse: String
        get() = (values["documentCaptureUse"] as? String) ?: "使用照片"
        set(value) { values["documentCaptureUse"] = value }

    var documentCaptureHintGlare: String
        get() = (values["documentCaptureHintGlare"] as? String) ?: "避免反光和遮挡"
        set(value) { values["documentCaptureHintGlare"] = value }

    var documentSlotTapToCapture: String
        get() = (values["documentSlotTapToCapture"] as? String) ?: "点击拍摄"
        set(value) { values["documentSlotTapToCapture"] = value }

    var documentSlotUploadFailed: String
        get() = (values["documentSlotUploadFailed"] as? String) ?: "上传失败，点按重试"
        set(value) { values["documentSlotUploadFailed"] = value }
    var documentSlotUploading: String
        get() = (values["documentSlotUploading"] as? String) ?: "正在上传 {percent}%"
        set(value) { values["documentSlotUploading"] = value }
    var documentSlotCaptured: String
        get() = (values["documentSlotCaptured"] as? String) ?: "已拍摄"
        set(value) { values["documentSlotCaptured"] = value }
    var documentSlotCapturedRetake: String
        get() = (values["documentSlotCapturedRetake"] as? String) ?: "已拍摄，点按重拍"
        set(value) { values["documentSlotCapturedRetake"] = value }
    var documentCaptureFromAlbum: String
        get() = (values["documentCaptureFromAlbum"] as? String) ?: "相册"
        set(value) { values["documentCaptureFromAlbum"] = value }
    var documentCaptureProcessing: String
        get() = (values["documentCaptureProcessing"] as? String) ?: "正在处理"
        set(value) { values["documentCaptureProcessing"] = value }
    var documentCaptureCameraUnavailable: String
        get() = (values["documentCaptureCameraUnavailable"] as? String) ?: "无法使用相机，可从相册选择"
        set(value) { values["documentCaptureCameraUnavailable"] = value }
    var documentCaptureTooLarge: String
        get() = (values["documentCaptureTooLarge"] as? String) ?: "照片超过 5 MB，请换一张"
        set(value) { values["documentCaptureTooLarge"] = value }
    var documentCaptureFailed: String
        get() = (values["documentCaptureFailed"] as? String) ?: "没有处理成功，请重拍"
        set(value) { values["documentCaptureFailed"] = value }
    var documentCaptureFormat: String
        get() = (values["documentCaptureFormat"] as? String) ?: "只支持 JPG 和 PNG"
        set(value) { values["documentCaptureFormat"] = value }
    var documentCaptureNotAccepted: String
        get() = (values["documentCaptureNotAccepted"] as? String) ?: "这里不接受照片，请联系服务提供方"
        set(value) { values["documentCaptureNotAccepted"] = value }
    var paymentConfirmationTitle: String
        get() = (values["paymentConfirmationTitle"] as? String) ?: "确认付款"
        set(value) { values["paymentConfirmationTitle"] = value }
    var paymentConfirmationPayee: String
        get() = (values["paymentConfirmationPayee"] as? String) ?: "收款方"
        set(value) { values["paymentConfirmationPayee"] = value }
    var paymentConfirmationItem: String
        get() = (values["paymentConfirmationItem"] as? String) ?: "付款说明"
        set(value) { values["paymentConfirmationItem"] = value }
    var paymentConfirmationOrder: String
        get() = (values["paymentConfirmationOrder"] as? String) ?: "订单号"
        set(value) { values["paymentConfirmationOrder"] = value }
    var paymentConfirmationRequestedBy: String
        get() = (values["paymentConfirmationRequestedBy"] as? String) ?: "由「{plugin}」发起"
        set(value) { values["paymentConfirmationRequestedBy"] = value }
    var paymentConfirmationExpiresIn: String
        get() = (values["paymentConfirmationExpiresIn"] as? String) ?: "{time} 内有效"
        set(value) { values["paymentConfirmationExpiresIn"] = value }
    var paymentConfirmationExpired: String
        get() = (values["paymentConfirmationExpired"] as? String) ?: "付款已过期"
        set(value) { values["paymentConfirmationExpired"] = value }
    var paymentConfirmationInvalid: String
        get() = (values["paymentConfirmationInvalid"] as? String) ?: "订单金额无法识别，不能付款"
        set(value) { values["paymentConfirmationInvalid"] = value }
    var paymentConfirmationConfirm: String
        get() = (values["paymentConfirmationConfirm"] as? String) ?: "确认付款"
        set(value) { values["paymentConfirmationConfirm"] = value }
    var paymentConfirmationVerifying: String
        get() = (values["paymentConfirmationVerifying"] as? String) ?: "正在验证身份…"
        set(value) { values["paymentConfirmationVerifying"] = value }

    var paymentConfirmationInsufficient: String
        get() = (values["paymentConfirmationInsufficient"] as? String) ?: "余额不足，还差 {amount}"
        set(value) { values["paymentConfirmationInsufficient"] = value }

    var paymentConfirmationTopUp: String
        get() = (values["paymentConfirmationTopUp"] as? String) ?: "去充值"
        set(value) { values["paymentConfirmationTopUp"] = value }

    var paymentConfirmationStartAgain: String
        get() = (values["paymentConfirmationStartAgain"] as? String) ?: "重新发起"
        set(value) { values["paymentConfirmationStartAgain"] = value }
    var pinInputProgress: String
        get() = (values["pinInputProgress"] as? String) ?: "{label}，已输入 {count} 位"
        set(value) { values["pinInputProgress"] = value }
    var pluginProtectedMediaReason: String
        get() = (values["pluginProtectedMediaReason"] as? String) ?: "查看原因"
        set(value) { values["pluginProtectedMediaReason"] = value }
    var pluginProtectedMediaNotice: String
        get() = (values["pluginProtectedMediaNotice"] as? String) ?: "查看受保护材料需要说明原因，操作会留下审计记录。"
        set(value) { values["pluginProtectedMediaNotice"] = value }
    var pluginProtectedMediaOwnNotice: String
        get() = (values["pluginProtectedMediaOwnNotice"] as? String) ?: "仅你本人可查看，图片不会保存到设备。"
        set(value) { values["pluginProtectedMediaOwnNotice"] = value }
    var pluginProtectedMediaView: String
        get() = (values["pluginProtectedMediaView"] as? String) ?: "查看"
        set(value) { values["pluginProtectedMediaView"] = value }
    var pluginProtectedMediaTapToView: String
        get() = (values["pluginProtectedMediaTapToView"] as? String) ?: "{label}，点按查看"
        set(value) { values["pluginProtectedMediaTapToView"] = value }
    var pluginProtectedMediaHide: String
        get() = (values["pluginProtectedMediaHide"] as? String) ?: "隐藏"
        set(value) { values["pluginProtectedMediaHide"] = value }
    var pluginProtectedMediaUnavailable: String
        get() = (values["pluginProtectedMediaUnavailable"] as? String) ?: "无法显示，请重试"
        set(value) { values["pluginProtectedMediaUnavailable"] = value }
    var pluginProtectedMediaNotPreviewable: String
        get() = (values["pluginProtectedMediaNotPreviewable"] as? String) ?: "此类文件不能在这里预览"
        set(value) { values["pluginProtectedMediaNotPreviewable"] = value }
    var pluginLocationLocate: String
        get() = (values["pluginLocationLocate"] as? String) ?: "获取位置"
        set(value) { values["pluginLocationLocate"] = value }
    var pluginLocationRelocate: String
        get() = (values["pluginLocationRelocate"] as? String) ?: "重新获取"
        set(value) { values["pluginLocationRelocate"] = value }
    var pluginLocationClear: String
        get() = (values["pluginLocationClear"] as? String) ?: "清除"
        set(value) { values["pluginLocationClear"] = value }
    var pluginLocationLocating: String
        get() = (values["pluginLocationLocating"] as? String) ?: "正在获取位置"
        set(value) { values["pluginLocationLocating"] = value }
    var pluginLocationEmpty: String
        get() = (values["pluginLocationEmpty"] as? String) ?: "尚未获取位置"
        set(value) { values["pluginLocationEmpty"] = value }
    var pluginLocationCoarse: String
        get() = (values["pluginLocationCoarse"] as? String) ?: "大致位置"
        set(value) { values["pluginLocationCoarse"] = value }
    var pluginLocationFine: String
        get() = (values["pluginLocationFine"] as? String) ?: "精确位置"
        set(value) { values["pluginLocationFine"] = value }
    var pluginLocationAccuracy: String
        get() = (values["pluginLocationAccuracy"] as? String) ?: "精度约 {m} 米"
        set(value) { values["pluginLocationAccuracy"] = value }
    // 红包第五版卡片与详情（spec/red-packet-vectors.json）
    var packetView: String
        get() = (values["packetView"] as? String) ?: "查看红包"
        set(value) { values["packetView"] = value }
    var packetRefunded: String
        get() = (values["packetRefunded"] as? String) ?: "已退回"
        set(value) { values["packetRefunded"] = value }
    var packetBadgeLucky: String
        get() = (values["packetBadgeLucky"] as? String) ?: "拼手气"
        set(value) { values["packetBadgeLucky"] = value }
    var packetBadgeLuckyShort: String
        get() = (values["packetBadgeLuckyShort"] as? String) ?: "拼"
        set(value) { values["packetBadgeLuckyShort"] = value }
    var packetBadgeExclusive: String
        get() = (values["packetBadgeExclusive"] as? String) ?: "专属"
        set(value) { values["packetBadgeExclusive"] = value }
    var packetForRecipient: String
        get() = (values["packetForRecipient"] as? String) ?: "给 {name}"
        set(value) { values["packetForRecipient"] = value }
    var packetNotEligibleName: String
        get() = (values["packetNotEligibleName"] as? String) ?: "仅 {name} 可领取"
        set(value) { values["packetNotEligibleName"] = value }
    var packetDeposited: String
        get() = (values["packetDeposited"] as? String) ?: "已存入钱包"
        set(value) { values["packetDeposited"] = value }
    var packetSummarySender: String
        get() = (values["packetSummarySender"] as? String) ?: "已领取 {claimed}/{shares} 个，共 {claimedMoney}/{totalMoney}"
        set(value) { values["packetSummarySender"] = value }
    var packetSummaryCompleted: String
        get() = (values["packetSummaryCompleted"] as? String) ?: "{shares} 个红包共 {totalMoney}，{duration}被抢光"
        set(value) { values["packetSummaryCompleted"] = value }
    var packetSummaryCount: String
        get() = (values["packetSummaryCount"] as? String) ?: "已领取 {claimed}/{shares} 个"
        set(value) { values["packetSummaryCount"] = value }
    var packetRefundAt: String
        get() = (values["packetRefundAt"] as? String) ?: "未领取部分将于 {time} 退回"
        set(value) { values["packetRefundAt"] = value }
    var packetRefundedNote: String
        get() = (values["packetRefundedNote"] as? String) ?: "已退回 {money} · {time}"
        set(value) { values["packetRefundedNote"] = value }
    var packetDurationSeconds: String
        get() = (values["packetDurationSeconds"] as? String) ?: "{n} 秒"
        set(value) { values["packetDurationSeconds"] = value }
    var packetDurationMinutes: String
        get() = (values["packetDurationMinutes"] as? String) ?: "{n} 分钟"
        set(value) { values["packetDurationMinutes"] = value }
    var packetDurationHours: String
        get() = (values["packetDurationHours"] as? String) ?: "{n} 小时"
        set(value) { values["packetDurationHours"] = value }
    var packetDurationDays: String
        get() = (values["packetDurationDays"] as? String) ?: "{n} 天"
        set(value) { values["packetDurationDays"] = value }
    var callRecordVoice: String
        get() = (values["callRecordVoice"] as? String) ?: "语音通话"
        set(value) { values["callRecordVoice"] = value }
    var callRecordVideo: String
        get() = (values["callRecordVideo"] as? String) ?: "视频通话"
        set(value) { values["callRecordVideo"] = value }
    var callRecordWaitingAnswer: String
        get() = (values["callRecordWaitingAnswer"] as? String) ?: "等待对方接听"
        set(value) { values["callRecordWaitingAnswer"] = value }
    var callRecordIncoming: String
        get() = (values["callRecordIncoming"] as? String) ?: "邀请你通话"
        set(value) { values["callRecordIncoming"] = value }
    var callRecordGroupRinging: String
        get() = (values["callRecordGroupRinging"] as? String) ?: "群通话呼叫中"
        set(value) { values["callRecordGroupRinging"] = value }
    var callRecordInCall: String
        get() = (values["callRecordInCall"] as? String) ?: "通话中"
        set(value) { values["callRecordInCall"] = value }
    var callRecordGroupOngoing: String
        get() = (values["callRecordGroupOngoing"] as? String) ?: "群通话进行中 · {n} 人"
        set(value) { values["callRecordGroupOngoing"] = value }
    var callRecordGroupInProgress: String
        get() = (values["callRecordGroupInProgress"] as? String) ?: "群通话进行中"
        set(value) { values["callRecordGroupInProgress"] = value }
    var callRecordDuration: String
        get() = (values["callRecordDuration"] as? String) ?: "通话时长 {duration}"
        set(value) { values["callRecordDuration"] = value }
    var callRecordGroupEndedDuration: String
        get() = (values["callRecordGroupEndedDuration"] as? String) ?: "群通话已结束 · 时长 {duration}"
        set(value) { values["callRecordGroupEndedDuration"] = value }
    var callRecordGroupEnded: String
        get() = (values["callRecordGroupEnded"] as? String) ?: "群通话已结束"
        set(value) { values["callRecordGroupEnded"] = value }
    var callRecordCancelledByYou: String
        get() = (values["callRecordCancelledByYou"] as? String) ?: "已取消"
        set(value) { values["callRecordCancelledByYou"] = value }
    var callRecordCancelledByCaller: String
        get() = (values["callRecordCancelledByCaller"] as? String) ?: "对方已取消"
        set(value) { values["callRecordCancelledByCaller"] = value }
    var callRecordDeclinedByPeer: String
        get() = (values["callRecordDeclinedByPeer"] as? String) ?: "对方已拒绝"
        set(value) { values["callRecordDeclinedByPeer"] = value }
    var callRecordDeclinedByYou: String
        get() = (values["callRecordDeclinedByYou"] as? String) ?: "已拒绝"
        set(value) { values["callRecordDeclinedByYou"] = value }
    var callRecordNoAnswer: String
        get() = (values["callRecordNoAnswer"] as? String) ?: "对方未接听"
        set(value) { values["callRecordNoAnswer"] = value }
    var callRecordMissed: String
        get() = (values["callRecordMissed"] as? String) ?: "未接听"
        set(value) { values["callRecordMissed"] = value }
    var callRecordPeerBusy: String
        get() = (values["callRecordPeerBusy"] as? String) ?: "对方忙线中"
        set(value) { values["callRecordPeerBusy"] = value }
    var callRecordMissedBusy: String
        get() = (values["callRecordMissedBusy"] as? String) ?: "忙线未接听"
        set(value) { values["callRecordMissedBusy"] = value }
    var callRecordUnavailable: String
        get() = (values["callRecordUnavailable"] as? String) ?: "通话不可用"
        set(value) { values["callRecordUnavailable"] = value }
    var callRecordFailed: String
        get() = (values["callRecordFailed"] as? String) ?: "通话失败"
        set(value) { values["callRecordFailed"] = value }
    var callRecordJoin: String
        get() = (values["callRecordJoin"] as? String) ?: "加入"
        set(value) { values["callRecordJoin"] = value }
    var callRecordCallBack: String
        get() = (values["callRecordCallBack"] as? String) ?: "回拨"
        set(value) { values["callRecordCallBack"] = value }
    var callRecordConfirmCallBack: String
        get() = (values["callRecordConfirmCallBack"] as? String) ?: "确认回拨此通话？"
        set(value) { values["callRecordConfirmCallBack"] = value }
    // 已读名单（ReadReceiptSheet，spec/read-receipt-vectors.json）：读取失败、不可用、分页末尾键、没有摘要数字时的标签
    var readReceiptLoadFailed: String
        get() = (values["readReceiptLoadFailed"] as? String) ?: "名单读取失败"
        set(value) { values["readReceiptLoadFailed"] = value }
    var readReceiptUnavailable: String
        get() = (values["readReceiptUnavailable"] as? String) ?: "这条消息的已读名单不可查看"
        set(value) { values["readReceiptUnavailable"] = value }
    var readReceiptLoadMore: String
        get() = (values["readReceiptLoadMore"] as? String) ?: "加载更多"
        set(value) { values["readReceiptLoadMore"] = value }
    var readReceiptLoadMoreFailed: String
        get() = (values["readReceiptLoadMoreFailed"] as? String) ?: "加载失败，点按重试"
        set(value) { values["readReceiptLoadMoreFailed"] = value }
    var readReceiptRead: String
        get() = (values["readReceiptRead"] as? String) ?: "已读"
        set(value) { values["readReceiptRead"] = value }
    var readReceiptUnread: String
        get() = (values["readReceiptUnread"] as? String) ?: "未读"
        set(value) { values["readReceiptUnread"] = value }
    // 红包浮层的「已退回」（RedPacketOpenSheet refunded）
    var packetRefundedNotice: String
        get() = (values["packetRefundedNotice"] as? String) ?: "红包已退回"
        set(value) { values["packetRefundedNotice"] = value }
    // 「我」页菜单的内置项与插件项回落标题（flareMeMenuSections）
    var meMenuMoments: String
        get() = (values["meMenuMoments"] as? String) ?: "圈子"
        set(value) { values["meMenuMoments"] = value }
    var meMenuReports: String
        get() = (values["meMenuReports"] as? String) ?: "我的举报"
        set(value) { values["meMenuReports"] = value }
    var meMenuInvite: String
        get() = (values["meMenuInvite"] as? String) ?: "我的邀请"
        set(value) { values["meMenuInvite"] = value }
    var meMenuSettings: String
        get() = (values["meMenuSettings"] as? String) ?: "设置"
        set(value) { values["meMenuSettings"] = value }
    var meMenuPluginFallback: String
        get() = (values["meMenuPluginFallback"] as? String) ?: "插件"
        set(value) { values["meMenuPluginFallback"] = value }
    // 合并转发记录（ForwardRecordMessage，spec/message-forward-vectors.json）；*One 是英文等语言的单数形态
    var forwardRecordTitle: String
        get() = (values["forwardRecordTitle"] as? String) ?: "合并转发"
        set(value) { values["forwardRecordTitle"] = value }
    var forwardRecordTotal: String
        get() = (values["forwardRecordTotal"] as? String) ?: "共 {count} 条消息"
        set(value) { values["forwardRecordTotal"] = value }
    var forwardRecordTotalOne: String
        get() = (values["forwardRecordTotalOne"] as? String) ?: "共 {count} 条消息"
        set(value) { values["forwardRecordTotalOne"] = value }
    var forwardRecordMore: String
        get() = (values["forwardRecordMore"] as? String) ?: "还有 {count} 条消息…"
        set(value) { values["forwardRecordMore"] = value }
    var forwardRecordMoreOne: String
        get() = (values["forwardRecordMoreOne"] as? String) ?: "还有 {count} 条消息…"
        set(value) { values["forwardRecordMoreOne"] = value }
    var forwardRecordViewDetails: String
        get() = (values["forwardRecordViewDetails"] as? String) ?: "点击查看详情"
        set(value) { values["forwardRecordViewDetails"] = value }
    var forwardRecordUnknownSender: String
        get() = (values["forwardRecordUnknownSender"] as? String) ?: "未知发送者"
        set(value) { values["forwardRecordUnknownSender"] = value }
    var forwardRecordEmpty: String
        get() = (values["forwardRecordEmpty"] as? String) ?: "暂无转发内容"
        set(value) { values["forwardRecordEmpty"] = value }
    var forwardRecordCountSuffix: String
        get() = (values["forwardRecordCountSuffix"] as? String) ?: "（{count} 条）"
        set(value) { values["forwardRecordCountSuffix"] = value }
    var forwardRecordCardLabel: String
        get() = (values["forwardRecordCardLabel"] as? String) ?: "{title}，{subtitle}"
        set(value) { values["forwardRecordCardLabel"] = value }
    // 计数文案的单数形态（flarePlural，spec/plural-vectors.json）：count 落在 one 类别时用它，中文与复数形态相同
    var pluginViewVotesOne: String
        get() = (values["pluginViewVotesOne"] as? String) ?: "{count} 票"
        set(value) { values["pluginViewVotesOne"] = value }
    var storageUsageFileCountOne: String
        get() = (values["storageUsageFileCountOne"] as? String) ?: "{count} 个文件"
        set(value) { values["storageUsageFileCountOne"] = value }
    var myInviteCountOnlyOne: String
        get() = (values["myInviteCountOnlyOne"] as? String) ?: "{count} 人"
        set(value) { values["myInviteCountOnlyOne"] = value }
}


val LocalFlareStrings = staticCompositionLocalOf { FlareStrings() }

/** 当前生效的组件文案。宿主可用 [LocalFlareStrings] 覆盖。 */
@Composable
@ReadOnlyComposable
fun flareStrings(): FlareStrings = LocalFlareStrings.current
