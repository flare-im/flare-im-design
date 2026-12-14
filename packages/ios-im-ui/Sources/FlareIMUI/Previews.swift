#if DEBUG
import SwiftUI

// Xcode-canvas demos for every FlareIMUI component — the iOS equivalent of the web
// docs demos. Each renders the REAL component with mock data (no mockups). Target is
// iOS 16, so these use `PreviewProvider` rather than the iOS-17 `#Preview` macro.

private func demoRow(_ id: String, _ name: String, _ text: String, self isSelf: Bool = false,
                     _ status: FlareMessageDeliveryStatus = .read) -> FlareMessageData {
    FlareMessageData(id: id, senderId: isSelf ? "me" : id, senderName: name,
                     content: FlareTextContent(text), timeLabel: "14:30", status: status)
}

// MARK: General

struct FlareAvatar_Previews: PreviewProvider {
    static var previews: some View {
        HStack(spacing: 12) {
            AvatarView(userId: "u1", displayName: "Ivy Chen", presence: .online)
            AvatarView(userId: "u2", displayName: "Henry Ford", presence: .busy)
            AvatarView(userId: "u3", displayName: "Kai")
        }.padding()
    }
}

struct FlareDatePill_Previews: PreviewProvider {
    static var previews: some View {
        VStack { DatePillView(label: "今天"); DatePillView(label: "昨天"); DatePillView(label: "7月15日", floating: true) }.padding()
    }
}

struct FlareMessageStatus_Previews: PreviewProvider {
    static var previews: some View {
        HStack(spacing: 16) {
            MessageStatusView(status: .pending)
            MessageStatusView(status: .sending)
            MessageStatusView(status: .sent)
            MessageStatusView(status: .read)
            MessageStatusView(status: .failed)
        }.padding()
    }
}

struct FlareMessageMeta_Previews: PreviewProvider {
    static var previews: some View {
        MessageMetaView(
            timestamp: "14:32",
            edited: true,
            status: .read,
            ephemeral: .burnAfterRead
        ).padding()
    }
}

struct FlareEmptyState_Previews: PreviewProvider {
    static var previews: some View {
        EmptyStateView(title: "还没有会话", description: "发起一个聊天，或从通讯录里找人开始对话。", actionText: "发起聊天").padding()
    }
}

struct FlareSearchBar_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 12) {
            SearchBarView(text: .constant(""), placeholder: "搜索联系人、群组、消息")
            SearchBarView(text: .constant(""), placeholder: "搜索", readOnly: true, onActivate: {})
        }.padding()
    }
}

struct FlareBottomSheet_Previews: PreviewProvider {
    static var previews: some View {
        BottomSheetView(title: "消息操作") {
            MessageActionSheetView(availability: .init(canReply: true, canCopy: true, canDelete: true),
                                   content: FlareTextContent("周五的评审挪到下午三点"))
        }
    }
}

struct FlareDrawer_Previews: PreviewProvider {
    static var previews: some View {
        DrawerView(title: "群聊信息", footer: AnyView(ButtonView(label: "退出群聊", variant: .danger, block: true) {}),
                   onClose: {}) {
            Text("成员、公告与设置").frame(maxWidth: .infinity, alignment: .leading).padding()
        }
        .frame(width: 1024, height: 700)
    }
}

struct FlareModal_Previews: PreviewProvider {
    static var previews: some View {
        ModalView(title: "修改群名称", footer: AnyView(ButtonView(label: "保存") {}), onClose: {}) {
            InputView(text: .constant("设计评审组"))
        }
        .frame(width: 1024, height: 700)
    }
}

struct FlareInput_Previews: PreviewProvider {
    static var previews: some View { InputView(text: .constant("Flare IM 组件库"), placeholder: "请输入…", maxLength: 40, clearable: true).padding() }
}

struct FlareMarkdownPreview_Previews: PreviewProvider {
    static var previews: some View { MarkdownPreviewView(content: "## 新版设计稿\n\n- **加粗** / *斜体* / `代码`\n- [链接](https://flare.im)", showStats: true).padding() }
}

// MARK: Conversation

struct FlareConversationRow_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            ConversationRowView(item: ConversationRowData(id: "c1", title: "Ivy Chen", preview: "好的，那明天上午同步一下 👍", timestampLabel: "14:32", unreadCount: 3, pinned: true, tags: [ConversationRowTag(text: "Official", tone: .warning)]))
            ConversationRowView(item: ConversationRowData(id: "c2", title: "设计评审组", preview: "Kai: 新稿已上传", timestampLabel: "13:05", tags: [ConversationRowTag(text: "Group", tone: .info)]))
        }.padding()
    }
}

struct FlareConversationList_Previews: PreviewProvider {
    static var previews: some View {
        ConversationListView(items: [
            ConversationRowData(id: "c1", title: "Ivy Chen", preview: "好的 👍", timestampLabel: "14:32", unreadCount: 3, pinned: true),
            ConversationRowData(id: "c2", title: "设计评审组", preview: "Kai: 新稿已上传", timestampLabel: "13:05"),
        ], activeId: "c1")
    }
}

struct FlareConversationDetails_Previews: PreviewProvider {
    static var previews: some View {
        ConversationDetailsView(conversation: FlareConversationSummary(id: "c1", title: "设计评审组", kind: .group, memberCount: 12), connectionText: "已连接", connectionTone: .ok, messageCount: 128).padding()
    }
}

// MARK: Contacts / Profile

struct FlareContactItem_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            ContactItemView(item: Contact(id: "u1", name: "Henry Ford", signature: "Keep it simple.", presence: .online), onSelect: {})
            ContactItemView(item: Contact(id: "u2", name: "Ivy Chen", signature: "设计即沟通", presence: .busy),
                            selectable: true, selected: true, onToggleSelect: {})
            ContactItemView(item: Contact(id: "u3", name: "Kai"), showPresence: false,
                            trailing: AnyView(ButtonView(label: "移出", variant: .secondary, size: .sm, action: {})))
        }.padding()
    }
}

struct FlareContactList_Previews: PreviewProvider {
    static var previews: some View {
        ContactListView(items: [
            Contact(id: "u1", name: "Henry Ford", presence: .online),
            Contact(id: "u2", name: "Ivy Chen", presence: .busy),
            Contact(id: "u3", name: "Kai"),
        ])
    }
}

struct FlareContactDetail_Previews: PreviewProvider {
    static var previews: some View { FlareContactDetail(contact: Contact(id: "u2", name: "Ivy Chen", signature: "设计即沟通", presence: .online)).padding() }
}

struct FlareGroupList_Previews: PreviewProvider {
    static var previews: some View {
        GroupListView(items: [GroupSummary(id: "g1", name: "设计评审组", memberCount: 12), GroupSummary(id: "g2", name: "Flare 前端", memberCount: 34)])
    }
}

struct FlareNewFriendRequests_Previews: PreviewProvider {
    static var previews: some View {
        NewFriendRequestsView(items: [FriendRequest(id: "r1", name: "Ivy Chen", message: "一起做设计～"),
                                      FriendRequest(id: "r2", name: "Kai", message: "加个好友", direction: .outgoing)],
                              onAccept: { _ in }, onReject: { _ in }, onWithdraw: { _ in })
    }
}

struct FlareProfilePanel_Previews: PreviewProvider {
    static var previews: some View { ProfilePanelView(user: UserProfile(id: "me", name: "Ivy Chen", signature: "设计即沟通", flareId: "ivy_chen")) }
}

struct FlareProfileEditor_Previews: PreviewProvider {
    static var previews: some View { ProfileEditorView(user: UserProfile(id: "me", name: "Ivy Chen", signature: "设计即沟通", flareId: "ivy_chen")) }
}

struct FlareSettingsList_Previews: PreviewProvider {
    static var previews: some View {
        SettingsListView(sections: [
            FlareSettingsSection(title: "通用", items: [
                FlareSettingsItem(key: "notify", label: "新消息通知", kind: .toggle, value: true),
                FlareSettingsItem(key: "lang", label: "语言", detail: "简体中文"),
            ]),
        ])
    }
}

// MARK: Message bodies

struct FlareTextMessage_Previews: PreviewProvider {
    static var previews: some View {
        VStack(alignment: .leading, spacing: 8) {
            MessageBubbleView(message: demoRow("text-out", "Me", "收到，我下午过一遍给你反馈 👍", self: true), currentUserId: "me")
            MessageBubbleView(message: demoRow("text-in", "Ivy Chen", "新版设计稿已经上传啦，帮忙看下～"), currentUserId: "me")
        }.padding()
    }
}

struct FlareMessageBodies_Previews: PreviewProvider {
    static var previews: some View {
        VStack(alignment: .leading, spacing: 12) {
            ImageMessageView(alt: "示例图片")
            VideoMessageView(duration: "01:24")
            VoiceMessageView(seconds: 12)
            FileMessageView(name: "设计规范.pdf", size: "2.4 MB", ext: "pdf")
            LocationMessageView(title: "深圳湾科技生态园", address: "科技南路 · 3 栋")
            ContactMessageView(name: "Ivy Chen", subtitle: "设计师")
            LinkCardMessageView(title: "Flare IM Design", domain: "flare.im", description: "一套契约，四端原生实现")
            TaskMessageView(title: "提交本周周报", meta: "周五 18:00", done: false)
            VoteMessageView(title: "周会时间", options: [FlareVoteOption("周三上午", 60), FlareVoteOption("周四下午", 40)], total: "10 票")
            HStack { StickerMessageView(); EmojiMessageView() }
            SystemMessageView(text: "Ivy 加入了群聊")
        }.padding()
    }
}

struct FlareMessageBubble_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 4) {
            MessageBubbleView(message: demoRow("2", "Ivy Chen", "新版设计稿已经上传啦，帮忙看下～"), currentUserId: "me", conversationKind: .group)
            MessageBubbleView(message: FlareMessageData(id: "3", senderId: "me", senderName: "Me", content: FlareTextContent("收到，我下午过一遍给你反馈 👍"),
                                                        timeLabel: "14:30", status: .read,
                                                        replyTo: FlareReplyTarget(senderName: "Ivy Chen", summary: "新版设计稿已经上传啦，帮忙看下～", messageId: "2")),
                              currentUserId: "me", conversationKind: .group, onLocateMessage: { _ in })
        }.padding()
    }
}

struct FlareMessageList_Previews: PreviewProvider {
    static var previews: some View {
        MessageListView(messages: [
            demoRow("1", "Ivy Chen", "新版设计稿已经上传啦～"),
            demoRow("2", "Me", "收到，下午看", self: true),
            demoRow("3", "Ivy Chen", "辛苦～重点看会话列表"),
        ], currentUserId: "me", conversationKind: .group)
    }
}

struct FlarePinnedMessageBar_Previews: PreviewProvider {
    static var previews: some View {
        PinnedMessageBarView(items: [FlarePinnedMessage(id: "1", summary: "周五 15:00 设计评审", senderName: "Ivy Chen")]).padding()
    }
}

// MARK: Composer

struct FlareComposerParts_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            FlareVoiceHoldButton()
            FlareComposerActionPanel()
            FlareComposerSendButton(active: true)
            FlareComposerReplyStrip(senderName: "Ivy Chen", summary: "新版设计稿已经上传啦")
        }.padding()
    }
}

struct FlareComposer_Previews: PreviewProvider {
    static var previews: some View { ComposerView(placeholder: "发送给 Ivy Chen").padding() }
}

struct FlareRichMarkdownInput_Previews: PreviewProvider {
    static var previews: some View { RichMarkdownInputView(text: .constant("支持 **加粗** / *斜体* / 链接"), formattingPreview: true).padding() }
}

struct FlareMessageActionSheet_Previews: PreviewProvider {
    static var previews: some View { MessageActionSheetView().padding() }
}

// MARK: Chat header / Call

struct FlareChatHeader_Previews: PreviewProvider {
    static var previews: some View {
        ConversationHeaderView(identity: ConversationIdentity(id: "u2", title: "Ivy Chen", subtitle: "在线", presence: .online,
                                                              action: ConversationHeaderAction(id: "details", label: "会话详情")),
                               actions: [ConversationHeaderAction(id: "mute", label: "免打扰", icon: "mute", pressed: true)],
                               showBack: true, onBack: {}, onAction: { _ in })
    }
}

struct FlareActionMenu_Previews: PreviewProvider {
    static var previews: some View {
        ActionMenuView(items: [
            FlareActionItem(id: "addFriend", label: "加好友", icon: "person-add", group: "new"),
            FlareActionItem(id: "createGroup", label: "发起群聊", icon: "people", group: "new"),
            FlareActionItem(id: "requests", label: "新的联系人", icon: "notification", group: "manage", badge: "3"),
            FlareActionItem(id: "mute", label: "消息免打扰", group: "manage", pressed: true),
            FlareActionItem(id: "export", label: "导出聊天记录", icon: "download", group: "manage",
                            enabled: false, disabledReason: "仅群主可导出"),
            FlareActionItem(id: "leave", label: "退出群聊", icon: "logout", group: "danger", danger: true),
        ], accessibilityLabel: "更多操作", onSelect: { _ in }) {
            Image(systemName: flareIconSymbol("add"))
        }
        .padding()
    }
}

struct FlareCall_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            CallControlsView(cameraOn: true, mode: .video)
            IncomingCallView(callerName: "Ivy Chen", mode: .video)
        }
    }
}

struct FlareCallView_Previews: PreviewProvider {
    static var previews: some View {
        CallView(peerName: "Ivy Chen", mode: .video, state: .connected, durationLabel: "03:24", onMinimize: {},
                 localVideo: AnyView(Color.gray))
        CallView(peerName: "Ivy Chen", mode: .audio, state: .connected, durationLabel: "03:24", peerSpeaking: true)
        CallView(peerName: "Ivy Chen", mode: .audio, state: .connected, durationLabel: "03:24", peerMuted: true)
        CallView(peerName: "Ivy Chen", mode: .audio, state: .connected, durationLabel: "03:24", onStartVideo: {})
    }
}

struct FlareGroupCallView_Previews: PreviewProvider {
    static let participants = [CallParticipant(id: "ivy", name: "Ivy Chen", speaking: true),
                               CallParticipant(id: "leo", name: "Leo Wang", muted: true),
                               CallParticipant(id: "mia", name: "Mia Zhao", cameraOff: true),
                               CallParticipant(id: "me", name: "我", isSelf: true)]
    static var previews: some View {
        GroupCallView(participants: participants, mode: .video, state: .connected, durationLabel: "12:07",
                      tile: { p in p.id == "me" ? nil : AnyView(Color.gray) })
        GroupCallView(participants: participants, mode: .audio, state: .connected, durationLabel: "12:07",
                      onAddMember: {}, onStartVideo: {})
    }
}

struct FlareCallRecordCard_Previews: PreviewProvider {
    static var previews: some View {
        VStack(alignment: .leading, spacing: 12) {
            CallRecordCardView(media: .audio, scope: .single, state: .ended, endReason: .completed, durationSeconds: 192,
                               viewerIsInitiator: true, canJoin: false, canCallBack: true, onCallBack: {})
            CallRecordCardView(media: .video, scope: .single, state: .ended, endReason: .missed,
                               viewerIsInitiator: false, canJoin: false, canCallBack: true, onCallBack: {})
            CallRecordCardView(media: .audio, scope: .single, state: .ringing, viewerIsInitiator: true,
                               canJoin: false, canCallBack: false)
            CallRecordCardView(media: .video, scope: .group, state: .ongoing, joinedCount: 3, viewerIsInitiator: false,
                               canJoin: true, canCallBack: false, onJoin: {})
            CallRecordCardView(media: .audio, scope: .group, state: .ongoing, joinedCount: 3, viewerIsInitiator: false,
                               canJoin: true, canCallBack: false, busy: true, onJoin: {})
            CallRecordCardView(media: .audio, scope: .group, state: .ended, endReason: .completed, durationSeconds: 754,
                               viewerIsInitiator: false, canJoin: false, canCallBack: false, disabled: true)
        }
        .padding()
        .previewDisplayName("Call record card")
    }
}

// MARK: Form controls

/// Stateful host so the interactive form controls can be driven inside the canvas.
private struct FormControlsDemo: View {
    @State private var select = "sf"
    @State private var bio = "Flare IM 设计系统 —— 多行输入，聚焦有焦点环，自动增高。"
    @State private var qty: Double = 2
    @State private var volume: Double = 40
    @State private var stars = 3
    @State private var time = "09:30"
    @State private var date = "2026-07-16"

    private let cities = [
        FlareSelectOption(value: "sf", label: "San Francisco"),
        FlareSelectOption(value: "ny", label: "New York"),
        FlareSelectOption(value: "tk", label: "Tokyo"),
        FlareSelectOption(value: "sh", label: "Shanghai（暂不可选）", disabled: true),
        FlareSelectOption(value: "ld", label: "London"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Group {
                    Text("Select（底部 Sheet）").font(.system(size: 13, weight: .medium))
                    SelectView(options: cities, selection: $select, placeholder: "选择城市", title: "选择城市")
                }
                Group {
                    Text("TimePicker（底部 Sheet + 原生滚轮）").font(.system(size: 13, weight: .medium))
                    TimePickerView(value: $time, placeholder: "选择时间", minuteStep: 15, title: "选择时间")
                }
                Group {
                    Text("DatePicker（底部 Sheet + 月历）").font(.system(size: 13, weight: .medium))
                    DatePickerView(value: $date, placeholder: "选择日期",
                                   min: "2026-01-01", max: "2026-12-31", title: "选择日期")
                }
                Group {
                    Text("Textarea").font(.system(size: 13, weight: .medium))
                    TextareaView(text: $bio, placeholder: "介绍一下…", rows: 3, maxRows: 6,
                                 showCount: true, maxlength: 120)
                }
                Group {
                    Text("Stepper").font(.system(size: 13, weight: .medium))
                    HStack(spacing: 16) {
                        StepperView(value: $qty, min: 0, max: 10, size: .sm)
                        StepperView(value: $qty, min: 0, max: 10)
                        StepperView(value: $qty, min: 0, max: 10, size: .lg, readonly: true)
                    }
                }
                Group {
                    Text("Slider").font(.system(size: 13, weight: .medium))
                    SliderView(value: $volume, showValue: true)
                }
                Group {
                    Text("Rating").font(.system(size: 13, weight: .medium))
                    VStack(alignment: .leading, spacing: 10) {
                        RatingView(value: $stars, clearable: true)
                        RatingView(value: .constant(4), size: 18, readonly: true)
                    }
                }
            }
            .padding()
        }
    }
}

struct FlareFormControls_Previews: PreviewProvider {
    static var previews: some View {
        FormControlsDemo()
        FormControlsDemo().preferredColorScheme(.dark)
    }
}

private struct StatusBannerDemo: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("StatusBanner（tone / dot / pulse / action）").font(.system(size: 13, weight: .medium))
                StatusBannerView(text: "已连接，实时同步中", tone: .success)
                StatusBannerView(text: "正在重新连接…", tone: .warning, pulse: true)
                StatusBannerView(text: "网络已断开", tone: .danger,
                                 actionText: "重试", onAction: {})
                StatusBannerView(text: "离线草稿，稍后发送", tone: .neutral, dot: false)
                StatusBannerView(text: "有 3 条新公告", tone: .info,
                                 actionText: "查看", onAction: {})
            }
            .padding()
        }
    }
}

private struct UpdateDemo: View {
    @State private var presented = false
    @State private var form: FlareUpdatePromptForm = .sheet
    @State private var mandatory = false
    private let notes = ["重连后消息同步更快", "语音播放更清晰"]

    private func open(_ next: FlareUpdatePromptForm, mandatory forced: Bool = false) {
        form = next; mandatory = forced; presented = true
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("ProgressBar（value / indeterminate / tone）").font(.system(size: 13, weight: .medium))
                ProgressBarView(value: 0.42, label: "下载中")
                ProgressBarView(value: 1, tone: .success, label: "已完成")
                ProgressBarView(value: 0.86, tone: .warning, label: "接近上限")
                ProgressBarView(value: 0.3, tone: .danger, label: "已中断")
                ProgressBarView(indeterminate: true, label: "正在校验")
                Text("UpdatePrompt（打开三种形态）").font(.system(size: 13, weight: .medium))
                ButtonView(label: "可选版本 · sheet", variant: .secondary) { open(.sheet) }
                ButtonView(label: "推荐版本 · modal", variant: .secondary) { open(.modal) }
                ButtonView(label: "强制版本 · fullscreen", variant: .secondary) { open(.fullscreen, mandatory: true) }
                UpdatePromptView(form: .modal, version: "2.4.0", sizeBytes: 52_428_800, state: "downloading",
                                 progress: FlareUpdateProgress(received: 26_214_400, total: 52_428_800), onLater: {})
                UpdatePromptView(form: .modal, version: "2.4.0", state: "failed", errorCode: "update.downloadFailed",
                                 onLater: {}, onRetry: {}, onFallback: {})
                Text("VersionPanel").font(.system(size: 13, weight: .medium))
                VersionPanelView(version: "2.3.2", build: 20302, channel: "stable", updateState: "available",
                                 onCheck: {}, onUpdate: {})
            }
            .padding()
        }
        .flareUpdatePrompt(isPresented: $presented, prompt: UpdatePromptView(
            form: form, version: "2.4.0", notes: notes, sizeBytes: 52_428_800, mandatory: mandatory,
            state: mandatory ? "required" : "available",
            onUpdate: { presented = false }, onLater: { presented = false }, onSkip: { presented = false }))
    }
}

struct FlareUpdate_Previews: PreviewProvider {
    static var previews: some View {
        UpdateDemo()
        UpdateDemo().preferredColorScheme(.dark)
    }
}

struct FlareStatusBanner_Previews: PreviewProvider {
    static var previews: some View {
        StatusBannerDemo()
        StatusBannerDemo().preferredColorScheme(.dark)
    }
}

private struct FilterTabsDemo: View {
    @State private var selection = "all"
    private let options: [FlareFilterTabOption] = [
        FlareFilterTabOption(value: "all", label: "全部"),
        FlareFilterTabOption(value: "unread", label: "未读", badge: 8),
        FlareFilterTabOption(value: "groups", label: "群聊", icon: "group"),
        FlareFilterTabOption(value: "mentions", label: "@我", badge: 2),
        FlareFilterTabOption(value: "bots", label: "机器人", icon: "mini-app"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("FilterTabs（横向可滚动筛选）").font(.system(size: 13, weight: .medium))
            FilterTabsView(options: options, selection: $selection)
            Text("当前：\(selection)").font(.system(size: 12)).foregroundColor(.secondary)
        }
        .padding()
    }
}

struct FlareFilterTabs_Previews: PreviewProvider {
    static var previews: some View {
        FilterTabsDemo()
        FilterTabsDemo().preferredColorScheme(.dark)
    }
}

private struct CommandPaletteDemo: View {
    @State private var query = ""
    @State private var selectedId: String? = "new-message"

    private let groups = [
        FlareCommandPaletteGroup(id: "workspace", label: "工作区", commands: [
            FlareCommandPaletteCommand(id: "new-message", label: "发起新会话",
                                       description: "选择联系人或群组", shortcut: "⌘N"),
            FlareCommandPaletteCommand(id: "search", label: "搜索消息",
                                       description: "在当前工作区中查找", shortcut: "⌘F"),
            FlareCommandPaletteCommand(id: "settings", label: "打开设置", shortcut: "⌘,"),
        ]),
    ]

    var body: some View {
        CommandPaletteView(
            open: true,
            query: query,
            groups: groups,
            label: "工作区命令",
            placeholder: "搜索命令",
            emptyText: "没有匹配的命令",
            onQueryChange: { query = $0 },
            onInvoke: { _ in },
            onClose: {},
            selectedId: selectedId,
            onSelectedIdChange: { selectedId = $0 }
        )
    }
}

struct FlareCommandPalette_Previews: PreviewProvider {
    static var previews: some View {
        CommandPaletteDemo()
        CommandPaletteDemo().preferredColorScheme(.dark)
    }
}

// MARK: Read list, forward record, 我 menu, red packet amounts, message menu

struct FlareReadReceiptSheet_Previews: PreviewProvider {
    static let readers = (1...6).map { Contact(id: "r\($0)", name: "已读成员 \($0)") }
    static let unread = (1...3).map { Contact(id: "u\($0)", name: "未读成员 \($0)") }
    static var previews: some View {
        Group {
            // The first page of 30 readers, with the summary counts and a next page.
            ReadReceiptSheetView(readers: readers, unread: unread, readCount: 30, unreadCount: 12, readHasMore: true,
                                 dismissible: true, onClose: {})
            ReadReceiptSheetView(readers: readers, unread: unread, readCount: 30, unreadCount: 12, readHasMore: true,
                                 loadingMore: .read)
            ReadReceiptSheetView(readers: readers, unread: unread, unreadHasMore: true, loadMoreFailed: .unread,
                                 initialTab: .unread)
            ReadReceiptSheetView(readers: [], unread: [], readCount: 5, unreadCount: 7, state: .loading)
            ReadReceiptSheetView(readers: [], unread: [], state: .error, onRetry: {})
            ReadReceiptSheetView(readers: [], unread: [], state: .unavailable)
            // In a kit sheet: no shell, its own header, the rows take the height.
            BottomSheetView(title: "已读回执", fill: true) {
                ReadReceiptSheetView(readers: readers, unread: unread, readCount: 30, unreadCount: 12, readHasMore: true)
            }
            .frame(height: 420)
        }
        .padding()
    }
}

struct FlareForwardMessage_Previews: PreviewProvider {
    static let items = [
        FlareForwardItem(senderName: "林夏", sentAtMs: 1_761_100_000_000, plainText: "今晚七点见"),
        FlareForwardItem(senderName: "周屿", sentAtMs: 1_761_100_060_000, plainText: "",
                         content: FlareImageContent(url: "https://example.invalid/a.png")),
        FlareForwardItem(senderName: "", sentAtMs: 1_761_100_120_000, plainText: "好的"),
        FlareForwardItem(senderName: "林夏", sentAtMs: 1_761_100_180_000, plainText: "到了说一声"),
    ]
    static var previews: some View {
        VStack(alignment: .leading, spacing: 16) {
            MessageContentView(content: FlareForwardContent(title: "林夏和周屿的聊天记录", mode: .merged, items: items))
            MessageContentView(content: FlareForwardContent(mode: .merged, items: Array(items.prefix(1))))
            MessageContentView(content: FlareForwardContent(items: Array(items.prefix(1))))
            MessageContentView(content: FlareForwardContent(mode: .merged))
            MessageContentView(content: FlareForwardContent(mode: .merged, items: items), selectionMode: true)
        }
        .padding()
    }
}

struct FlareMeMenu_Previews: PreviewProvider {
    static let menu = FlareMeMenu(items: [
        FlareMeMenuItem(kind: .builtin, id: "moments", icon: "moments", order: 10),
        FlareMeMenuItem(kind: .builtin, id: "reports", icon: "reports", order: 20),
        FlareMeMenuItem(kind: .builtin, id: "invite", icon: "person-add", order: 30),
        FlareMeMenuItem(kind: .plugin, id: "plugin:plugin.redpacket.wallet-entry", icon: "wallet", title: "钱包", order: 100),
        FlareMeMenuItem(kind: .plugin, id: "plugin:acme.points", icon: "coins-stack", title: " ", order: 110),
        FlareMeMenuItem(kind: .builtin, id: "settings", icon: "settings", order: Int(Int32.max)),
    ])
    static var previews: some View {
        let page = flareMePage(menu)
        ProfilePanelView(user: .init(id: "preview", name: "Lin"),
                         sections: [page.records, [page.settings].compactMap { $0 }].map { .init(items: $0) },
                         services: page.services.map {
                             MeServicesView(services: $0, onSelect: { _ in }, onAll: {}, onManage: {})
                         })
    }
}

struct FlareRedPacketAmounts_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // A whole-number currency (JPY): no decimal point, "0" as the placeholder.
            RedPacketComposerView(kinds: [.lucky, .normal], kind: .lucky, amount: "", currencyExponent: 0, count: 3,
                                  total: "¥0") { EmptyView() }
            RedPacketComposerView(kinds: [.normal], kind: .normal, amount: "", currencyExponent: 3,
                                  total: "KWD 0.000") { EmptyView() }
            RedPacketOpenSheet(senderName: "Ann", blessing: "恭喜发财", state: .refunded, onViewDetails: {}, onClose: {})
        }
    }
}

struct FlareMessageMenu_Previews: PreviewProvider {
    static let messages = [
        FlareMessageData(id: "1", senderId: "u1", senderName: "Ivy", content: FlareTextContent("右键或长按这条消息"),
                         timeLabel: "14:30"),
        FlareMessageData(id: "2", senderId: "u2", senderName: "Kai", content: FlareTextContent("这条的可用性还在读取"),
                         timeLabel: "14:31"),
    ]
    static var previews: some View {
        MessageListView(messages: messages, currentUserId: "me", conversationKind: .group, menu: FlareMessageMenuSource(
            availability: { $0.id == "1" ? FlareMessageActionAvailability(canReply: true, canForward: true, canCopy: true,
                                                                          canDelete: true, canReact: true) : nil },
            extraActions: { message in
                message.senderId == "me" ? [] : [FlareMessageMenuEntry(id: "report", label: FlareStrings().report, icon: "report")]
            },
            perform: { _, _ in }))
    }
}

struct FlarePluginPage_Previews: PreviewProvider {
    static var previews: some View {
        FlarePluginPage(
            page: PluginPageRef(pluginId: "plugin.redpacket", page: "plugin.redpacket.wallet"),
            view: PluginPageViewModel(view: PluginViewModel(
                available: true, title: "钱包",
                fields: [PluginViewField(label: "可用余额", value: "¥128.50")],
                blocks: [.rows(PluginRowsBlock(
                    columns: [PluginRowsColumn(label: "金额"), PluginRowsColumn(label: "对方")],
                    rows: [PluginRow(key: "l1", cells: [PluginRowCell(text: "+¥1.00"), PluginRowCell(text: "Alice")],
                                     actions: [PluginRowAction(id: "open")],
                                     badge: PluginBadge(text: "收到红包", tone: .success)),
                           PluginRow(key: "l2", cells: [PluginRowCell(text: "-¥5.00"), PluginRowCell(text: "")],
                                     badge: PluginBadge(text: "发出红包"))],
                    actions: [PluginViewAction(id: "open", label: "查看")], filters: ["kind"]))],
                inputs: [PluginInput(id: "kind", kind: .select, label: "类型",
                                     choices: [PluginInputChoice(value: "send", label: "发出"),
                                               PluginInputChoice(value: "claim", label: "收到")])],
                nextCursor: "next")),
            onBack: {}, onRefresh: { _ in }, onLoadMore: { _ in }, onFilter: { _ in })
    }
}
#endif
