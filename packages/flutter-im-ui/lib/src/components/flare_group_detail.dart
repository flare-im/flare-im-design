import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../models/group_management.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_checkbox.dart';
import 'flare_contact_list.dart';
import 'flare_empty_state.dart';
import 'flare_group_member_grid.dart';
import 'flare_icon_button.dart';
import 'flare_qr_card.dart';
import 'flare_radio_group.dart';
import 'flare_scene_panels.dart';
import 'flare_search_bar.dart';
import 'flare_settings_list.dart';
import 'flare_screen.dart';

part 'flare_group_detail_settings.dart';
part 'flare_group_detail_sheets.dart';

/// Group detail / management — hero, member grid and Feishu-style settings:
/// 群信息 / 我在本群 / 群管理 / 群权限, plus member actions, join-request
/// approval, invite picker, join policy and invite link. Purely presentational —
/// it renders [model] and raises intents; the host performs the im.group.*
/// writes and refreshes the model. It owns its editing sheets and dialogs, and
/// reuses [FlareGroupMemberGrid].
///
/// Every management entry follows the host's answer: `model.capabilities`
/// through [groupManagementEntries], and each member's sheet through
/// `model.memberActions` ([groupDetailMemberActions]). The kit reads no role or
/// owner rule of its own.
///
/// Transferring ownership is confirmed here, inside the member sheet it starts
/// from. Removing a member and leaving / dissolving are emitted as tapped: the
/// host confirms them (e.g. with `FlareDangerConfirm.show(action:)`) because it
/// owns the busy and error states of the write.
///
/// The member grid previews the first [previewMemberCells] cells (the add
/// tile included when the viewer may invite); its header opens a sheet of
/// every member with a search field, where choosing a member opens the same
/// member actions as the grid.
///
/// Editing the name, the announcement or my nickname opens the kit's prompt.
/// With [submitEdit] the prompt waits for the host's write: it stays busy while
/// the write runs, keeps the draft and shows the error when the write fails
/// (confirming again retries), and closes once it succeeds. Without it the
/// prompt closes on confirm and [onUpdateName], [onUpdateAnnouncement] or
/// [onUpdateMyNickname] reports the value.
///
/// Hosts place their own content in two slots, [afterInfo] and [footer], which
/// scroll with the page; nothing is drawn for a slot left null.
/// Spec: Contacts/GroupDetail (`FlareGroupDetail`).
class FlareGroupDetail extends StatefulWidget {
  const FlareGroupDetail({
    super.key,
    required this.model,
    this.loading = false,
    this.joinRequests = const [],
    this.loadingJoinRequests = false,
    this.inviteCode,
    this.inviteQrPayload,
    this.submitRemarkName,
    this.loadingInviteLink = false,
    this.invitableContacts = const [],
    this.labels = const FlareGroupDetailLabels(),
    this.onBack,
    this.onOpenChat,
    this.submitEdit,
    this.onUpdateName,
    this.onUpdateAnnouncement,
    this.onUpdateMyNickname,
    this.onToggleDiscoverable,
    this.onSetJoinPolicy,
    this.onToggleMuteAll,
    this.onSetFlag,
    this.onRequestFriend,
    this.onToggleMyMuted,
    this.onToggleMyPinned,
    this.onLoadJoinRequests,
    this.onRespondRequest,
    this.onEnsureInviteLink,
    this.onPromoteMember,
    this.onMuteMember,
    this.onTransferOwner,
    this.onRemoveMember,
    this.onLoadContacts,
    this.onInviteMembers,
    this.onSearchMembers,
    this.onLeave,
    this.extraActions = const [],
    this.onExtraAction,
    this.afterInfo,
    this.footer,
  });

  final FlareGroupDetailModel? model;
  final bool loading;
  final List<FlareGroupJoinRequestView> joinRequests;
  final bool loadingJoinRequests;
  final String? inviteCode;
  final String? inviteQrPayload;
  final Future<void> Function(String)? submitRemarkName;
  final bool loadingInviteLink;

  /// Friends the viewer can add to the group (already-members are filtered out).
  final List<FlareContact> invitableContacts;

  final FlareGroupDetailLabels labels;

  final VoidCallback? onBack;

  /// Opens the group's conversation. The 发消息 button is drawn only when the
  /// host handles it.
  final void Function(List<String> userIds, String name)? onOpenChat;

  /// Persists an edit before its prompt closes; a thrown error stays in the
  /// prompt with the draft. When given, the three `onUpdate…` callbacks are
  /// not called.
  final Future<void> Function(FlareGroupEditKind kind, String value)?
  submitEdit;
  final ValueChanged<String>? onUpdateName;
  final ValueChanged<String>? onUpdateAnnouncement;
  final ValueChanged<String>? onUpdateMyNickname;

  /// Controls whether this group is returned by public group search.
  final ValueChanged<bool>? onToggleDiscoverable;

  /// The join policy the viewer picked and saved.
  final ValueChanged<FlareGroupJoinPolicy>? onSetJoinPolicy;
  final ValueChanged<bool>? onToggleMuteAll;

  /// key ∈ {onlyAdminCanAtAll, onlyAdminCanPin, shareCardPermission}.
  final void Function(String key, bool value)? onSetFlag;
  final ValueChanged<String>? onRequestFriend;
  final ValueChanged<bool>? onToggleMyMuted;
  final ValueChanged<bool>? onToggleMyPinned;
  final VoidCallback? onLoadJoinRequests;
  final void Function(String requestId, bool accept)? onRespondRequest;
  final VoidCallback? onEnsureInviteLink;

  /// `admin` is the role the member should have after the change: true makes
  /// them an admin, false revokes it — the change the tapped button named.
  final void Function(String userId, bool admin)? onPromoteMember;

  /// `muted` is the state the member should have after the change.
  final void Function(String userId, bool muted)? onMuteMember;
  final ValueChanged<String>? onTransferOwner;
  final ValueChanged<String>? onRemoveMember;
  final VoidCallback? onLoadContacts;
  final ValueChanged<List<String>>? onInviteMembers;

  /// Optional host-backed member search. When absent, the members sheet keeps
  /// its local filter over [FlareGroupDetailModel.members].
  final Future<List<FlareContact>> Function(String keyword)? onSearchMembers;
  final VoidCallback? onLeave;

  /// Host actions the kit cannot know about (report, an admin tool), drawn above leaving the
  /// group; the kit reports the id back and nothing else (FR-046).
  final List<FlareDetailExtraAction> extraActions;
  final ValueChanged<String>? onExtraAction;

  /// Host content drawn right after the group information section (群信息),
  /// inset like its card — e.g. the announcement read bar.
  final Widget? afterInfo;

  /// Host content drawn after the message and leave buttons, inset like them —
  /// e.g. a report entry.
  final Widget? footer;

  /// Cells in the member preview grid, the add tile included: four rows of
  /// five.
  static const previewMemberCells = 20;

  @override
  State<FlareGroupDetail> createState() => _FlareGroupDetailState();
}

class _FlareGroupDetailState extends State<FlareGroupDetail> {
  static const _leaveKey = 'flare.groupDetail.leave';
  static const _extraPrefix = 'flare.groupDetail.extra:';

  FlareGroupDetailModel? get _m => widget.model;

  /// The management entries the host's capabilities name; nothing else is
  /// offered (Vue `groupManagementEntries`).
  Set<FlareGroupManagementEntry> get _entries =>
      groupManagementEntries(_m?.capabilities).toSet();
  bool _can(FlareGroupManagementEntry entry) => _entries.contains(entry);

  /// My group nickname is editable when the host persists it.
  bool get _canEditNickname =>
      widget.submitEdit != null || widget.onUpdateMyNickname != null;
  FlareGroupDetailLabels get _l => widget.labels;
  FlareStrings get _strings => FlareStrings.of(context);

  /// "A setting the host could not read". Not in [FlareGroupDetailLabels]:
  /// new copy goes to the platform strings table, which hosts already
  /// override as a whole.
  String get _settingUnavailable =>
      FlareStrings.of(context).groupDetailSettingUnavailable;

  /// The latest model for the sheets this view presents: they live in routes
  /// of their own and do not rebuild with it.
  late final _model = ValueNotifier<FlareGroupDetailModel?>(widget.model);

  /// The invite link the host is fetching for the open sheet: the code arrives
  /// after the sheet opened, so the sheet follows these props instead of
  /// reading them once.
  late final _invite = ValueNotifier<(String?, String?, bool)>((
    widget.inviteCode,
    widget.inviteQrPayload,
    widget.loadingInviteLink,
  ));

  /// The join requests for the open sheet: the host loads them after the
  /// sheet opened and reloads them after each answer, so the sheet follows
  /// these props instead of copying them once.
  late final _joinRequests =
      ValueNotifier<(List<FlareGroupJoinRequestView>, bool)>((
        widget.joinRequests,
        widget.loadingJoinRequests,
      ));

  @override
  void didUpdateWidget(covariant FlareGroupDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final invite = (
      widget.inviteCode,
      widget.inviteQrPayload,
      widget.loadingInviteLink,
    );
    final modelChanged = !identical(widget.model, oldWidget.model);
    final joinChanged =
        !identical(widget.joinRequests, oldWidget.joinRequests) ||
        widget.loadingJoinRequests != oldWidget.loadingJoinRequests;
    if (!modelChanged && !joinChanged && invite == _invite.value) return;
    // The listeners are outside this subtree; tell them after this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (modelChanged) _model.value = widget.model;
      _invite.value = (
        widget.inviteCode,
        widget.inviteQrPayload,
        widget.loadingInviteLink,
      );
      if (joinChanged) {
        _joinRequests.value = (widget.joinRequests, widget.loadingJoinRequests);
      }
    });
  }

  @override
  void dispose() {
    _model.dispose();
    _invite.dispose();
    _joinRequests.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final m = _m;
    if (m == null) {
      if (widget.loading)
        return const Center(child: CircularProgressIndicator());
      return FlareEmptyState(
        icon: 'group',
        title: _l._unavailable ?? _strings.groupDetailUnavailable,
        description: _l._unavailableHint ?? _strings.groupDetailUnavailableHint,
      );
    }
    final name = m.name.isNotEmpty ? m.name : _l.groupFallback;
    final sections = _sections();
    final afterInfo = widget.afterInfo;
    final footer = widget.footer;
    final onOpenChat = widget.onOpenChat;
    FlareSettingsList settings(List<FlareSettingsSection> shown) =>
        FlareSettingsList(
          sections: shown,
          onSelect: _onSelect,
          onToggle: _onToggle,
          shrinkWrap: true,
        );
    final content = ListView(
      children: [
        // Hero: the avatar beside the name; a manager renames from the name
        // or the pencil beside it (Vue `__hero`).
        Padding(
          // In a detail pane the screen owns the gutter (Vue `.is-detail`).
          padding: FlareScreen.detailOf(context)
              ? const EdgeInsets.only(bottom: FlareSizes.spacingMd)
              : const EdgeInsets.all(FlareSizes.spacingMd),
          child: Row(
            children: [
              FlareAvatar(
                userId: m.groupId,
                displayName: name,
                avatarUrl: m.avatarUrl,
                size: 52,
              ),
              const SizedBox(width: FlareSizes.spacingMd),
              Flexible(
                child: _titleText(
                  name,
                  colors,
                  _can(FlareGroupManagementEntry.editName) ? _editName : null,
                ),
              ),
              if (_can(FlareGroupManagementEntry.editName))
                FlareIconButton(
                  icon: 'edit',
                  semanticLabel: _l._editName ?? _strings.groupDetailEditName,
                  tintColor: colors.textTertiary,
                  onPressed: _editName,
                ),
            ],
          ),
        ),

        FlareGroupMemberGrid(
          // A preview: a 500-member group does not draw 500 avatars here.
          members: m.members
              .take(
                _can(FlareGroupManagementEntry.inviteMembers)
                    ? FlareGroupDetail.previewMemberCells - 1
                    : FlareGroupDetail.previewMemberCells,
              )
              .toList(),
          total: m.memberCount,
          title: _l.members == const FlareGroupDetailLabels().members
              ? FlareStrings.of(context).groupMembers
              : _l.members,
          memberCountText:
              _l.memberCount == FlareGroupDetailLabels._defaultMemberCount
              ? null
              : _l.memberCount,
          ownerId: m.ownerId,
          adminIds: m.adminIds,
          showAdd: _can(FlareGroupManagementEntry.inviteMembers),
          onSelect: _onMemberSelect,
          onAddMember: _openInvite,
          onOpenMembers: _showMembers,
        ),

        // The host's slot follows the group information section (the first),
        // inset like the section cards; without it the list stays one piece.
        if (afterInfo == null)
          settings(sections)
        else ...[
          settings(sections.take(1).toList()),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlareSizes.spacingMd,
              0,
              FlareSizes.spacingMd,
              FlareSizes.spacingSm,
            ),
            child: afterInfo,
          ),
          settings(sections.skip(1).toList()),
        ],

        // The page's own actions close it as rows, like signing out in Me:
        // leaving (or dissolving) last and in red, not large filled buttons
        // (HIG menus: destructive items last; Vue `__foot`).
        FlareSettingsList(
          sections: [
            FlareSettingsSection(
              items: [
                for (final action in widget.extraActions)
                  FlareSettingsItem(
                    key: '$_extraPrefix${action.id}',
                    label: action.label,
                    kind: FlareSettingKind.action,
                    danger: action.danger,
                  ),
                FlareSettingsItem(
                  key: _leaveKey,
                  label: _can(FlareGroupManagementEntry.dissolve)
                      ? _l.dissolve
                      : _l.leave,
                  kind: FlareSettingKind.action,
                  danger: true,
                ),
              ],
            ),
          ],
          onSelect: (item) {
            // Leaving is the host's to confirm: the tap is the intent.
            if (item.key == _leaveKey) {
              widget.onLeave?.call();
            } else if (item.key.startsWith(_extraPrefix)) {
              widget.onExtraAction?.call(
                item.key.substring(_extraPrefix.length),
              );
            }
          },
          shrinkWrap: true,
        ),

        if (footer != null)
          Padding(
            // Lined up with the section cards above it.
            padding: EdgeInsets.fromLTRB(
              FlareScreen.detailOf(context) ? 0 : FlareSizes.spacingMd,
              0,
              FlareScreen.detailOf(context) ? 0 : FlareSizes.spacingMd,
              FlareSizes.spacingLg,
            ),
            child: footer,
          ),
      ],
    );
    if (onOpenChat == null) return content;
    return Column(
      children: [
        Expanded(child: content),
        ColoredBox(
          color: colors.bgPrimary,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingMd,
                vertical: FlareSizes.spacingSm,
              ),
              child: FlareButton(
                block: true,
                size: FlareControlSize.lg,
                label: _l.message,
                onPressed: () => onOpenChat(
                  m.members.map((member) => member.id).toList(),
                  name,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What a [FlareGroupDetail] edit changes, as [FlareGroupDetail.submitEdit]
/// receives it.
enum FlareGroupEditKind { name, announcement, nickname }

/// Localizable copy for [FlareGroupDetail] (Chinese defaults).
class FlareGroupDetailLabels {
  const FlareGroupDetailLabels({
    this.groupFallback = '群聊',
    this.info = '群信息',
    String? name,
    this.announcement = '群公告',
    this.members = '群成员',
    this.notSet = '未设置',
    this.myInGroup = '我在本群',
    this.myNickname = '我的群昵称',
    this.myRemarkName = '群备注',
    this.remarkNamePlaceholder = '仅自己可见，留空清除',
    String? nicknamePlaceholder,
    this.muteNotif = '消息免打扰',
    this.pinGroup = '置顶该群',
    this.manage = '群管理',
    // The component recognizes this legacy const default and resolves the
    // environment string, so a FlareStringsScope still localizes the row.
    this.discoverable = FlareStrings.groupDetailDiscoverableDefault,
    this.joinMode = '进群方式',
    this.joinOpen = '允许任何人加入',
    this.joinApproval = '需管理员审批',
    this.joinInvite = '仅邀请加入',
    this.joinRequests = '入群申请',
    this.muteAll = '全员禁言',
    this.inviteLink = '群邀请链接',
    String? inviteLinkHint,
    String? copyCode,
    String? cannotGenerate,
    this.perms = '群权限',
    this.onlyAdminAtAll = '仅管理员可@全体成员',
    this.onlyAdminPin = '仅管理员可置顶消息',
    this.shareCard = '允许分享群名片',
    this.message = '发消息',
    this.leave = '退出群聊',
    this.dissolve = '解散群聊',
    this.cancel = '取消',
    this.save = '保存',
    String? editName,
    String? editAnnouncement,
    this.memberManage = '成员管理',
    this.setAdmin = '设为管理员',
    this.unsetAdmin = '取消管理员',
    String? mute,
    String? unmute,
    this.transferOwner = '转让群主',
    this.confirmTransfer = '确认转让',
    this.removeMember = '移出群聊',
    String? invite,
    String? inviteEmpty,
    this.reject = '拒绝',
    this.approve = '通过',
    this.loading = '加载中…',
    String? noRequests,
    String? unavailable,
    String? unavailableHint,
    this.memberCount = _defaultMemberCount,
    this.inviteConfirm = _defaultInviteConfirm,
    String Function(String name)? transferConfirm,
  }) : _name = name,
       _nicknamePlaceholder = nicknamePlaceholder,
       _inviteLinkHint = inviteLinkHint,
       _copyCode = copyCode,
       _cannotGenerate = cannotGenerate,
       _editName = editName,
       _editAnnouncement = editAnnouncement,
       _mute = mute,
       _unmute = unmute,
       _invite = invite,
       _inviteEmpty = inviteEmpty,
       _noRequests = noRequests,
       _unavailable = unavailable,
       _unavailableHint = unavailableHint,
       _transferConfirm = transferConfirm;

  final String groupFallback;
  final String info;
  final String? _name;
  String get name => _name ?? const FlareStrings().groupDetailName;
  final String announcement;
  final String members;
  final String notSet;
  final String myInGroup;
  final String myNickname;
  final String myRemarkName;
  final String remarkNamePlaceholder;
  final String? _nicknamePlaceholder;
  String get nicknamePlaceholder =>
      _nicknamePlaceholder ??
      const FlareStrings().groupDetailNicknamePlaceholder;
  final String muteNotif;
  final String pinGroup;
  final String manage;
  final String discoverable;
  final String joinMode;
  final String joinOpen;
  final String joinApproval;
  final String joinInvite;
  final String joinRequests;
  final String muteAll;
  final String inviteLink;
  final String? _inviteLinkHint;
  String get inviteLinkHint =>
      _inviteLinkHint ?? const FlareStrings().groupDetailInviteLinkHint;
  final String? _copyCode;
  String get copyCode => _copyCode ?? const FlareStrings().groupDetailCopyCode;
  final String? _cannotGenerate;
  String get cannotGenerate =>
      _cannotGenerate ?? const FlareStrings().groupDetailCannotGenerate;
  final String perms;
  final String onlyAdminAtAll;
  final String onlyAdminPin;
  final String shareCard;
  final String message;
  final String leave;
  final String dissolve;
  final String cancel;
  final String save;
  final String? _editName;
  String get editName => _editName ?? const FlareStrings().groupDetailEditName;
  final String? _editAnnouncement;
  String get editAnnouncement =>
      _editAnnouncement ?? const FlareStrings().groupDetailEditAnnouncement;
  final String memberManage;
  final String setAdmin;
  final String unsetAdmin;
  final String? _mute;
  String get mute => _mute ?? const FlareStrings().groupDetailMute;
  final String? _unmute;
  String get unmute => _unmute ?? const FlareStrings().groupDetailUnmute;
  final String transferOwner;
  final String confirmTransfer;
  final String removeMember;
  final String? _invite;
  String get invite => _invite ?? const FlareStrings().groupDetailInvite;
  final String? _inviteEmpty;
  String get inviteEmpty =>
      _inviteEmpty ?? const FlareStrings().groupDetailInviteEmpty;
  final String reject;
  final String approve;
  final String loading;
  final String? _noRequests;
  String get noRequests =>
      _noRequests ?? const FlareStrings().groupDetailNoRequests;
  final String? _unavailable;
  String get unavailable =>
      _unavailable ?? const FlareStrings().groupDetailUnavailable;
  final String? _unavailableHint;
  String get unavailableHint =>
      _unavailableHint ?? const FlareStrings().groupDetailUnavailableHint;

  /// e.g. `(3) => '3 位成员'`.
  final String Function(int count) memberCount;

  /// e.g. `(2) => '邀请 (2)'`.
  final String Function(int count) inviteConfirm;

  /// e.g. `('Alice') => '确定把群主转让给「Alice」…'`.
  final String Function(String name)? _transferConfirm;
  String Function(String name) get transferConfirm =>
      _transferConfirm ?? const FlareStrings().groupDetailTransferConfirm;

  static String _defaultMemberCount(int count) => '$count 位成员';
  static String _defaultInviteConfirm(int count) => '邀请 ($count)';
}
