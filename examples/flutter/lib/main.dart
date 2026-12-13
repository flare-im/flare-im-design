import 'package:flutter/material.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'reference_app.dart';

// Gallery app — the Flutter equivalent of the web docs demos. Every entry renders
// the REAL flare_im_design widget with mock data.
void main() => runApp(const GalleryApp());

FlareMessageData _msg(
  String id,
  String name,
  String text, {
  bool self = false,
  FlareMessageDeliveryStatus status = FlareMessageDeliveryStatus.read,
}) {
  return FlareMessageData(
    id: id,
    senderId: self ? 'me' : id,
    senderName: name,
    content: FlareTextContent(text),
    timeLabel: '14:30',
    status: status,
  );
}

class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  // Start in dark mode so semantic surfaces can be inspected immediately;
  // the AppBar action toggles light and dark modes.
  ThemeMode _mode = ThemeMode.dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flare_im_design gallery',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      themeMode: _mode,
      home: ReferenceIMApp(
        gallery: _Gallery(
          isDark: _mode == ThemeMode.dark,
          onToggleTheme: () => setState(
            () => _mode = _mode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark,
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.child);
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          child,
          const Divider(height: 28),
        ],
      ),
    );
  }
}

class _CommandPaletteDemo extends StatefulWidget {
  const _CommandPaletteDemo();

  @override
  State<_CommandPaletteDemo> createState() => _CommandPaletteDemoState();
}

class _CommandPaletteDemoState extends State<_CommandPaletteDemo> {
  bool _open = false;
  String _query = '';
  String _selectedId = 'new-message';

  static const _groups = [
    FlareCommandPaletteGroup(
      id: 'workspace',
      label: '工作区',
      commands: [
        FlareCommandPaletteCommand(
          id: 'new-message',
          label: '发起新会话',
          description: '选择联系人或群组',
          shortcut: 'Ctrl+N',
        ),
        FlareCommandPaletteCommand(
          id: 'search',
          label: '搜索消息',
          description: '在当前工作区中查找',
          shortcut: 'Ctrl+F',
        ),
        FlareCommandPaletteCommand(
          id: 'settings',
          label: '打开设置',
          shortcut: 'Ctrl+,',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 360,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: FlareButton(
              label: '打开命令面板',
              onPressed: () => setState(() => _open = true),
            ),
          ),
          FlareCommandPalette(
            open: _open,
            query: _query,
            groups: _groups,
            label: '工作区命令',
            placeholder: '搜索命令',
            emptyText: '没有匹配的命令',
            selectedId: _selectedId,
            onQueryChange: (value) => setState(() => _query = value),
            onSelectedIdChange: (value) => setState(() => _selectedId = value),
            onInvoke: (_) => setState(() => _open = false),
            onClose: () => setState(() => _open = false),
          ),
        ],
      ),
    );
  }
}

/// Opens the update prompt in each of its forms. A real host passes
/// `update://state` through; the actions here only close it.
class _UpdatePromptDemo extends StatefulWidget {
  const _UpdatePromptDemo();

  @override
  State<_UpdatePromptDemo> createState() => _UpdatePromptDemoState();
}

class _UpdatePromptDemoState extends State<_UpdatePromptDemo> {
  FlareUpdatePromptForm? _form;

  void _close() => setState(() => _form = null);

  @override
  Widget build(BuildContext context) {
    final form = _form ?? FlareUpdatePromptForm.sheet;
    final forced = form == FlareUpdatePromptForm.fullscreen;
    return FlareUpdatePromptPresenter(
      open: _form != null,
      prompt: FlareUpdatePrompt(
        form: form,
        version: '2.4.0',
        notes: const ['重连后消息同步更快', '语音播放更清晰'],
        sizeBytes: 52428800,
        mandatory: forced,
        state: forced ? 'required' : 'available',
        onUpdate: _close,
        onLater: _close,
        onSkip: _close,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in FlareUpdatePromptForm.values)
            FlareButton(
              label: item.name,
              variant: FlareButtonVariant.secondary,
              onPressed: () => setState(() => _form = item),
            ),
        ],
      ),
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.isDark, required this.onToggleTheme});
  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final moment = FlareMoment(
      id: 'm1',
      author: const FlareMomentAuthor(id: 'u2', name: 'Ivy Chen'),
      text: '新版 Aurora 主题上线 ✨ 深色下用品牌紫做「暗处的光源」，卡片浮起来了。',
      images: const [
        FlareGridImage(alt: '设计稿一'),
        FlareGridImage(alt: '设计稿二'),
      ],
      location: '深圳·科技园',
      time: '刚刚',
      likes: const [
        FlareMomentLike(id: 'u1', name: 'Henry'),
        FlareMomentLike(id: 'u3', name: 'Kai'),
      ],
      comments: const [
        FlareMomentComment(
          id: 'c1',
          author: FlareMomentAuthor(id: 'u1', name: 'Henry'),
          text: '这个紫太顶了',
          time: '刚刚',
        ),
      ],
      likedBySelf: true,
    );
    const profile = FlareUserProfile(
      id: 'u2',
      name: 'Ivy Chen',
      signature: '设计即沟通',
      flareId: 'ivy_chen',
    );
    const profileEntries = [
      FlareSettingsItem(
        key: 'moments',
        label: '我的圈子',
        icon: 'moments',
        kind: FlareSettingKind.navigation,
      ),
      FlareSettingsItem(
        key: 'favorites',
        label: '收藏',
        icon: 'star',
        kind: FlareSettingKind.navigation,
      ),
      FlareSettingsItem(
        key: 'settings',
        label: '设置',
        icon: 'settings',
        kind: FlareSettingKind.navigation,
      ),
    ];

    final contacts = [
      FlareContact(
        id: 'u1',
        name: 'Henry Ford',
        signature: 'Keep it simple.',
        presence: FlarePresence.online,
      ),
      FlareContact(
        id: 'u2',
        name: 'Ivy Chen',
        signature: '设计即沟通',
        presence: FlarePresence.busy,
      ),
      FlareContact(id: 'u3', name: 'Kai', presence: FlarePresence.away),
    ];
    final conversations = [
      ConversationRowData(
        id: 'c1',
        title: 'Ivy Chen',
        preview: '好的，那明天上午同步一下 👍',
        timestampLabel: '14:32',
        unreadCount: 3,
        pinned: true,
      ),
      ConversationRowData(
        id: 'c2',
        title: '设计评审组',
        preview: 'Kai: 新稿已上传',
        timestampLabel: '13:05',
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('flare_im_design · 组件 Gallery'),
        actions: [
          IconButton(
            tooltip: isDark ? '切换浅色' : '切换深色',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: onToggleTheme,
          ),
        ],
      ),
      body: ListView(
        children: [
          const _Section('CommandPalette', _CommandPaletteDemo()),
          _Section(
            'FlareScreen (brand)',
            SizedBox(
              // Tall enough for the whole card: at 200 it overflowed.
              height: 320,
              child: FlareScreen(
                title: '我的',
                surface: FlareScreenSurface.brand,
                scroll: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  // No-op callbacks so the gallery shows the actions.
                  child: FlareProfileCard(
                    user: const FlareContact(
                      id: 'u2',
                      name: 'Ivy Chen',
                      signature: '设计即沟通',
                      presence: FlarePresence.online,
                      flareId: 'ivy_chen',
                    ),
                    onMessage: () {},
                    onCall: () {},
                    onVideo: () {},
                  ),
                ),
              ),
            ),
          ),
          _Section(
            'MomentsCoverHeader',
            FlareMomentsCoverHeader(
              userId: profile.id,
              name: profile.name,
              signature: profile.signature,
              onEditCover: () {},
              onAvatar: () {},
            ),
          ),
          _Section(
            'MomentCard (elevated)',
            FlareMomentCard(
              moment: moment,
              onSelectAuthor: (_) {},
              onSelectLiker: (_) {},
              onSelectComment: (_) {},
            ),
          ),
          _Section(
            'ProfilePanel (identity card)',
            SizedBox(
              height: 320,
              child: FlareProfilePanel(
                user: profile,
                entries: profileEntries,
                onEdit: () {},
                onQr: () {},
              ),
            ),
          ),
          _Section(
            'Avatar',
            Row(
              children: const [
                FlareAvatar(
                  userId: 'u1',
                  displayName: 'Ivy Chen',
                  presence: FlarePresence.online,
                ),
                SizedBox(width: 12),
                FlareAvatar(
                  userId: 'u2',
                  displayName: 'Henry Ford',
                  presence: FlarePresence.busy,
                ),
              ],
            ),
          ),
          _Section(
            'DatePill',
            Column(
              children: const [
                FlareDatePill(label: '今天'),
                SizedBox(height: 8),
                FlareDatePill(label: '7月15日'),
              ],
            ),
          ),
          _Section(
            'MessageStatus',
            Row(
              children: const [
                FlareMessageStatus(status: FlareMessageDeliveryStatus.pending),
                SizedBox(width: 16),
                FlareMessageStatus(status: FlareMessageDeliveryStatus.sending),
                SizedBox(width: 16),
                FlareMessageStatus(status: FlareMessageDeliveryStatus.sent),
                SizedBox(width: 16),
                FlareMessageStatus(status: FlareMessageDeliveryStatus.read),
                SizedBox(width: 16),
                FlareMessageStatus(status: FlareMessageDeliveryStatus.failed),
              ],
            ),
          ),
          const _Section(
            'MessageMeta',
            FlareMessageMeta(
              timestamp: '14:32',
              edited: true,
              status: FlareMessageDeliveryStatus.read,
              ephemeral: FlareMessageEphemeralState.burnAfterRead,
            ),
          ),
          const _Section(
            'EmptyState',
            FlareEmptyState(
              title: '还没有会话',
              description: '发起一个聊天，或从通讯录里找人开始对话。',
              actionText: '发起聊天',
            ),
          ),
          const _Section(
            'SearchBar',
            FlareSearchBar(placeholder: '搜索联系人、群组、消息'),
          ),
          _Section(
            'Button states',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FlareButton(label: '确认', onPressed: () {}),
                FlareButton(label: '处理中', loading: true, onPressed: () {}),
                const FlareButton(label: '不可用', disabled: true),
                FlareButton(
                  label: '打开模态框',
                  variant: FlareButtonVariant.secondary,
                  onPressed: () => FlareModal.show<void>(
                    context,
                    builder: (modalContext) => FlareModal(
                      title: '确认操作',
                      footer: [
                        FlareButton(
                          label: '关闭',
                          onPressed: () => Navigator.pop(modalContext),
                        ),
                      ],
                      child: const Text('这是真实的公共 Modal 组件。'),
                    ),
                  ),
                ),
                FlareButton(
                  label: '打开侧边抽屉',
                  variant: FlareButtonVariant.secondary,
                  onPressed: () => FlareDrawer.show<void>(
                    context,
                    title: '会话详情',
                    navigable: false,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(FlareSizes.spacingLg),
                      child: Text('这是真实的公共 Drawer 组件。'),
                    ),
                  ),
                ),
                FlareButton(
                  label: '打开底部面板',
                  variant: FlareButtonVariant.secondary,
                  onPressed: () => FlareBottomSheet.show<void>(
                    context,
                    title: '选择操作',
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(FlareSizes.spacingLg),
                      child: Text('手机上是底部面板，宽屏交给模态框。'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const _Section(
            'Input',
            FlareInput(placeholder: '输入内容', clearable: true),
          ),
          _Section(
            'Tabs',
            FlareFilterTabs(
              options: const [
                FlareFilterTabOption(value: 'all', label: '全部'),
                FlareFilterTabOption(value: 'unread', label: '未读', badge: 3),
              ],
              selected: 'all',
              onSelect: (_) {},
            ),
          ),
          const _Section(
            'Toast',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FlareToast(message: '已保存', variant: FlareToastVariant.success),
                FlareToast(message: '正在同步', variant: FlareToastVariant.loading),
              ],
            ),
          ),
          const _Section(
            'Loading / reduced motion',
            FlareSkeleton(
              variant: FlareSkeletonVariant.message,
              rows: 2,
              still: true,
            ),
          ),
          const _Section(
            'Progress',
            FlareTransferProgress(
              name: '设计规范.pdf',
              state: FlareTransferState.transferring,
              statusText: '上传中 42%',
              progress: 0.42,
            ),
          ),
          const _Section(
            'ProgressBar',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FlareProgressBar(value: 0.42, label: '下载中'),
                SizedBox(height: 8),
                FlareProgressBar(
                  value: 1,
                  tone: FlareProgressBarTone.success,
                  label: '已完成',
                ),
                SizedBox(height: 8),
                FlareProgressBar(indeterminate: true, label: '正在校验'),
              ],
            ),
          ),
          const _Section('UpdatePrompt', _UpdatePromptDemo()),
          _Section(
            'VersionPanel',
            FlareVersionPanel(
              version: '2.3.2',
              build: 20302,
              channel: 'stable',
              updateState: 'upToDate',
              onCheck: () {},
              onUpdate: () {},
            ),
          ),
          const _Section(
            'Offline / Error',
            Column(
              children: [
                FlareStatusBanner(
                  text: '当前离线，消息将在恢复连接后发送',
                  tone: FlareStatusTone.neutral,
                ),
                SizedBox(height: 8),
                FlareStatusBanner(
                  text: '同步失败',
                  tone: FlareStatusTone.danger,
                  actionText: '重试',
                ),
              ],
            ),
          ),
          _Section(
            'ConversationRow',
            FlareConversationRow(item: conversations.first),
          ),
          _Section(
            'ConversationList',
            SizedBox(
              height: 140,
              child: FlareConversationList(items: conversations),
            ),
          ),
          _Section('ContactItem', FlareContactItem(item: contacts[1])),
          _Section(
            'ContactList',
            SizedBox(height: 180, child: FlareContactList(items: contacts)),
          ),
          _Section(
            'GroupList',
            SizedBox(
              height: 120,
              child: FlareGroupList(
                items: [
                  FlareGroupSummary(id: 'g1', name: '设计评审组', memberCount: 12),
                  FlareGroupSummary(
                    id: 'g2',
                    name: 'Flare 前端',
                    memberCount: 34,
                  ),
                ],
              ),
            ),
          ),
          _Section(
            'TextMessage',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FlareMessageBubble(
                  message: _msg(
                    'text-out',
                    'Me',
                    '收到，我下午过一遍给你反馈 👍',
                    self: true,
                  ),
                  currentUserId: 'me',
                ),
                const SizedBox(height: 8),
                FlareMessageBubble(
                  message: _msg('text-in', 'Ivy Chen', '新版设计稿已经上传啦，帮忙看下～'),
                  currentUserId: 'me',
                ),
              ],
            ),
          ),
          _Section(
            'Message bodies',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FlareImageMessage(alt: '示例图片'),
                const SizedBox(height: 10),
                const FlareVideoMessage(duration: '01:24'),
                const SizedBox(height: 10),
                const FlareVoiceMessage(seconds: 12),
                const SizedBox(height: 10),
                const FlareFileMessage(
                  name: '设计规范.pdf',
                  size: '2.4 MB',
                  ext: 'pdf',
                ),
                const SizedBox(height: 10),
                const FlareLocationMessage(
                  title: '深圳湾科技生态园',
                  address: '科技南路 · 3 栋',
                ),
                const SizedBox(height: 10),
                const FlareContactMessage(name: 'Ivy Chen', subtitle: '设计师'),
                const SizedBox(height: 10),
                const FlareLinkCardMessage(
                  title: 'Flare IM Design',
                  domain: 'flare.im',
                  description: '一套契约，四端原生实现',
                ),
                const SizedBox(height: 10),
                const FlareTaskMessage(title: '提交本周周报', meta: '周五 18:00'),
                const SizedBox(height: 10),
                Row(
                  children: const [
                    FlareStickerMessage(),
                    SizedBox(width: 12),
                    FlareEmojiMessage(),
                  ],
                ),
                const SizedBox(height: 10),
                const FlareSystemMessage(text: 'Ivy 加入了群聊'),
              ],
            ),
          ),
          _Section(
            'MessageBubble',
            Column(
              children: [
                FlareMessageBubble(
                  message: _msg('2', 'Ivy Chen', '新版设计稿已经上传啦～'),
                  currentUserId: 'me',
                  conversationKind: FlareConversationKind.group,
                ),
                FlareMessageBubble(
                  message: _msg('3', 'Me', '收到，下午看', self: true),
                  currentUserId: 'me',
                  conversationKind: FlareConversationKind.group,
                ),
              ],
            ),
          ),
          _Section(
            'MessageList',
            SizedBox(
              height: 220,
              child: FlareMessageList(
                messages: [
                  _msg('1', 'Ivy Chen', '新版设计稿已经上传啦～'),
                  _msg('2', 'Me', '收到，下午看', self: true),
                  _msg('3', 'Ivy Chen', '辛苦～重点看会话列表'),
                ],
                currentUserId: 'me',
                conversationKind: FlareConversationKind.group,
              ),
            ),
          ),
          _Section(
            'MessageList (menu)',
            SizedBox(
              height: 160,
              child: FlareMessageList(
                messages: [
                  _msg('menu-1', 'Ivy Chen', '长按或右键这条消息'),
                  _msg('menu-2', 'Me', '两处是同一份菜单', self: true),
                ],
                currentUserId: 'me',
                menu: FlareMessageMenuSource(
                  availability: (_) => const FlareMessageActionAvailability(
                    canReply: true,
                    canForward: true,
                    canCopy: true,
                    canDelete: true,
                    canReact: true,
                  ),
                  // Report only on someone else's message.
                  extraActions: (m) => m.senderId == 'me'
                      ? const []
                      : const [
                          FlareMessageMenuEntry(
                            id: 'report',
                            label: '举报',
                            icon: 'report',
                          ),
                        ],
                  perform: (_, _) {},
                ),
              ),
            ),
          ),
          _Section(
            'ReadReceiptSheet',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FlareReadReceiptSheet(
                  readers: const [
                    FlareContact(id: 'r1', name: 'Ivy Chen'),
                    FlareContact(id: 'r2', name: 'Kai'),
                  ],
                  unread: const [FlareContact(id: 'u1', name: 'Mia')],
                  readCount: 12,
                  unreadCount: 3,
                  readHasMore: true,
                  onLoadMore: (_) {},
                ),
                const SizedBox(height: 12),
                FlareReadReceiptSheet(
                  readers: const [],
                  unread: const [],
                  state: FlareReadReceiptState.error,
                  onRetry: () {},
                ),
                const SizedBox(height: 12),
                const FlareReadReceiptSheet(
                  readers: [],
                  unread: [],
                  state: FlareReadReceiptState.unavailable,
                ),
              ],
            ),
          ),
          _Section(
            'ForwardMessage',
            FlareMessageContentView(
              content: FlareForwardContent(
                title: '林夏和周屿的聊天记录',
                mode: FlareForwardMode.merged,
                items: [
                  FlareForwardItem(senderName: '林夏', plainText: '今晚七点见'),
                  FlareForwardItem(senderName: '周屿', plainText: '好的'),
                  FlareForwardItem(
                    senderName: '林夏',
                    content: FlareFileContent(name: '方案.pdf', url: ''),
                  ),
                  FlareForwardItem(senderName: '周屿', plainText: '收到'),
                ],
              ),
            ),
          ),
          _Section(
            'Me page (flareMePage)',
            Builder(
              builder: (context) {
                final page = flareMePage(
                  const FlareMeMenu(
                    items: [
                      FlareMeMenuItem(
                        kind: FlareMeMenuItemKind.builtin,
                        id: 'moments',
                        icon: 'moments',
                      ),
                      FlareMeMenuItem(
                        kind: FlareMeMenuItemKind.plugin,
                        id: 'plugin:plugin.redpacket.wallet-entry',
                        icon: 'wallet',
                        title: '钱包',
                      ),
                      FlareMeMenuItem(
                        kind: FlareMeMenuItemKind.plugin,
                        id: 'plugin:acme.points',
                        icon: 'coins-stack',
                        title: '积分',
                      ),
                      FlareMeMenuItem(
                        kind: FlareMeMenuItemKind.builtin,
                        id: 'settings',
                        icon: 'settings',
                      ),
                    ],
                  ),
                  strings: FlareStrings.of(context),
                  appStrings: FlareAppStrings.of(context),
                );
                return FlareProfilePanel(
                  user: const FlareUserProfile(id: 'me', name: '林夏'),
                  services: page.services,
                  onAllServices: () {},
                  sections: [
                    FlareSettingsSection(items: page.records),
                    FlareSettingsSection(items: [?page.settings]),
                  ],
                  onEntry: (_) {},
                );
              },
            ),
          ),
          _Section(
            'RedPacketComposer (JPY, exponent 0)',
            FlareRedPacketComposer(
              kinds: const [
                FlareRedPacketKind.lucky,
                FlareRedPacketKind.normal,
              ],
              currencyExponent: 0,
              total: '¥0',
            ),
          ),
          _Section(
            'RedPacketOpenSheet (refunded)',
            SizedBox(
              height: 560,
              child: FlareRedPacketOpenSheet(
                senderName: 'Ivy Chen',
                blessing: '恭喜发财，大吉大利',
                state: FlareRedPacketOpenState.refunded,
                onViewDetails: () {},
                onClose: () {},
              ),
            ),
          ),
          const _Section(
            'Reaction',
            FlareReactionSummary(
              reactions: [
                FlareReactionGroup(emoji: '👍', count: 3, reactedBySelf: true),
                FlareReactionGroup(emoji: '🎉', count: 2),
              ],
            ),
          ),
          _Section(
            'Thread',
            FlareCommentThread(
              comments: moment.comments,
              onSelect: (_) {},
              onSelectAuthor: (_) {},
            ),
          ),
          const _Section(
            'SearchResult empty',
            FlareSearchResults(groups: [], query: 'missing'),
          ),
          _Section(
            'Composer',
            FlareComposer(
              placeholder: '发送消息',
              desktopSubmitMode: FlareComposerSubmitMode.modifierEnter,
              onSend: (_) => true,
            ),
          ),
          const _Section(
            'AppLayout / detail',
            SizedBox(
              height: 260,
              child: FlareAppLayout(
                primary: Center(child: Text('会话列表')),
                content: Center(child: Text('消息内容')),
                detail: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('会话详情'),
                ),
                hasDetail: true,
              ),
            ),
          ),
          const _FormShowcase(),
        ],
      ),
    );
  }
}

/// Stateful showcase for the interactive Form components (Select sheet, Textarea,
/// Stepper, Slider, Rating). Each renders the REAL flare_im_design widget with local
/// state wired through value / onChanged.
class _FormShowcase extends StatefulWidget {
  const _FormShowcase();

  @override
  State<_FormShowcase> createState() => _FormShowcaseState();
}

class _FormShowcaseState extends State<_FormShowcase> {
  String _selectValue = '';
  String _timeValue = '';
  String _dateValue = '';
  String _textareaValue = '';
  num _stepperValue = 1;
  double _sliderValue = 40;
  int _ratingValue = 3;

  static const _selectOptions = [
    FlareSelectOption(value: 'online', label: '在线'),
    FlareSelectOption(value: 'busy', label: '忙碌'),
    FlareSelectOption(value: 'away', label: '离开'),
    FlareSelectOption(value: 'invisible', label: '隐身', disabled: true),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Section(
          'Select (bottom sheet)',
          Align(
            alignment: Alignment.centerLeft,
            child: FlareSelect(
              options: _selectOptions,
              value: _selectValue,
              placeholder: '选择状态',
              title: '设置在线状态',
              onChanged: (v) => setState(() => _selectValue = v),
            ),
          ),
        ),
        _Section(
          'TimePicker (bottom sheet)',
          Align(
            alignment: Alignment.centerLeft,
            child: FlareTimePicker(
              value: _timeValue,
              placeholder: '选择时间',
              title: '设置提醒时间',
              onChanged: (v) => setState(() => _timeValue = v),
            ),
          ),
        ),
        _Section(
          'DatePicker (bottom sheet)',
          Align(
            alignment: Alignment.centerLeft,
            child: FlareDatePicker(
              value: _dateValue,
              placeholder: '选择日期',
              title: '设置日期',
              onChanged: (v) => setState(() => _dateValue = v),
            ),
          ),
        ),
        _Section(
          'Textarea',
          FlareTextarea(
            value: _textareaValue,
            placeholder: '说点什么…（⌘/Ctrl+Enter 提交）',
            showCount: true,
            maxlength: 140,
            maxRows: 5,
            onChanged: (v) => setState(() => _textareaValue = v),
          ),
        ),
        _Section(
          'Stepper',
          Align(
            alignment: Alignment.centerLeft,
            child: FlareStepper(
              value: _stepperValue,
              min: 0,
              max: 10,
              onChanged: (v) => setState(() => _stepperValue = v),
            ),
          ),
        ),
        _Section(
          'Slider',
          FlareSlider(
            value: _sliderValue,
            showValue: true,
            onChanged: (v) => setState(() => _sliderValue = v),
          ),
        ),
        _Section(
          'Rating',
          Align(
            alignment: Alignment.centerLeft,
            child: FlareRating(
              value: _ratingValue,
              clearable: true,
              onChanged: (v) => setState(() => _ratingValue = v),
            ),
          ),
        ),
      ],
    );
  }
}
