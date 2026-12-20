import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/group_management.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'group_member_name.dart';
import 'flare_button.dart';
import 'flare_section_title.dart';
import 'flare_settings_list.dart';

/// Contact profile — a centred identity (avatar, name, 账号 line), the friend's full-bleed rows (备注与标签, 朋友的动态, 朋友权限),
/// then the page's main key (发消息) after the rows, full width. Purely
/// presentational: it renders state from props and raises intents; the host
/// owns the edit pages and persistence. Spec: Contacts/ContactDetail
/// (`FlareContactDetail`).
///
/// The 账号 line shows the public [FlareContact.flareId] and is left out
/// without one; the account id is never shown. The person's own
/// [FlareContact.signature] follows it.
///
/// An intent appears only when the host handles it: an action shows only with
/// its callback, each row only with its callback ([onRemarkAndTags],
/// [onMoments], [onPermissions], [onSearchHistory]), and the footer holds only the handled
/// [extraActions], [onBlock] / [onRemove]. A stranger's profile therefore gets
/// no friend-only rows.
///
/// Someone who is not a contact yet gets the page's main step from the host:
/// [primaryActionLabel] with [onPrimaryAction] leads the action row as the
/// primary key ("添加到通讯录"), and Message, when handled, follows as a
/// secondary key. While the host runs it, [primaryActionBusy] puts a spinner
/// in place of its icon and takes that key's taps away.
///
/// [contextLines] are short lines the host already knows about this person
/// in the place the page was opened from (「这是我」, 「已申请添加」,
/// 「由 X 推荐」), drawn under the 账号 line; blank ones are left out.
///
/// [after] sits below the actions, inside the page's scroll (the host's
/// relation bar for someone who is not a friend). [busy] disables the rows
/// while the host writes.
class FlareContactDetail extends StatelessWidget {
  const FlareContactDetail({
    super.key,
    required this.contact,
    this.memberRole,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.primaryActionBusy = false,
    this.labels,
    this.onMessage,
    this.onCall,
    this.onVideo,
    this.onRemarkAndTags,
    this.onMoments,
    this.onPermissions,
    this.onSearchHistory,
    this.onBlock,
    this.onRemove,
    this.extraActions = const [],
    this.onExtraAction,
    this.after,
    this.busy = false,
    this.contextLines = const [],
  });

  final FlareContact contact;
  final FlareGroupMemberRole? memberRole;

  /// Label of the page's primary action for someone who is not a contact yet;
  /// drawn with [onPrimaryAction].
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;

  /// The host is carrying out the primary action (sending the friend
  /// request): that key shows a spinner and takes no taps, keys or focus,
  /// and reads as an unavailable button; the other actions stay usable.
  final bool primaryActionBusy;

  /// Copy; null takes [FlareContactDetailLabels.of] the environment.
  final FlareContactDetailLabels? labels;

  final VoidCallback? onMessage;
  final VoidCallback? onCall;
  final VoidCallback? onVideo;

  /// Opens the friend's 备注与标签 page (remark, description, star).
  final VoidCallback? onRemarkAndTags;

  /// Opens the friend's 朋友的动态.
  final VoidCallback? onMoments;

  /// Opens the friend's 朋友权限.
  final VoidCallback? onPermissions;

  /// Offered when the profile is the detail page of an open conversation.
  final VoidCallback? onSearchHistory;

  /// Host actions the kit cannot know about (report, share, an admin tool), drawn with the
  /// kit's own footer buttons; the kit reports the id back and nothing else (FR-046).
  final List<FlareDetailExtraAction> extraActions;
  final ValueChanged<String>? onExtraAction;
  final VoidCallback? onBlock;
  final VoidCallback? onRemove;
  final Widget? after;
  final bool busy;

  /// Already localized lines under the 账号 line; null-free, blanks dropped.
  final List<String> contextLines;

  /// The identity's avatar (prototype 86).
  static const double avatarSize = 86;

  Widget? _settings(BuildContext context, FlareContactDetailLabels labels) {
    final rows = [
      if (onRemarkAndTags != null)
        FlareSettingsItem(
          key: 'remarkAndTags',
          label: labels.remarkAndTags,
          icon: 'edit',
          disabled: busy,
        ),
      if (onMoments != null)
        FlareSettingsItem(
          key: 'moments',
          label: labels.moments,
          icon: 'images',
          disabled: busy,
        ),
      if (onPermissions != null)
        FlareSettingsItem(
          key: 'permissions',
          label: labels.permissions,
          icon: 'admin',
          disabled: busy,
        ),
      if (onSearchHistory != null)
        FlareSettingsItem(
          key: 'searchHistory',
          label: FlareStrings.of(context).conversationHeaderSearch,
          icon: 'search',
          disabled: busy,
        ),
    ];
    if (rows.isEmpty) return null;
    return FlareSettingsList(
      shrinkWrap: true,
      sections: [FlareSettingsSection(items: rows)],
      onSelect: (item) => switch (item.key) {
        'remarkAndTags' => onRemarkAndTags?.call(),
        'moments' => onMoments?.call(),
        'permissions' => onPermissions?.call(),
        'searchHistory' => onSearchHistory?.call(),
        _ => null,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final labels =
        this.labels ??
        FlareContactDetailLabels.of(
          FlareStrings.of(context),
          FlareAppStrings.of(context),
        );
    final flareId = contact.flareId ?? '';
    final primaryLabel = primaryActionLabel ?? '';
    // The host's primary action leads the row; Message is then a secondary
    // key, so the row has one primary.
    final lead = primaryLabel.isNotEmpty && onPrimaryAction != null;
    final actions = [
      if (lead)
        _action(
          primaryLabel,
          'person-add',
          onPrimaryAction!,
          primary: true,
          busy: primaryActionBusy,
          key: const ValueKey('flare-contact-primary-action'),
        ),
      // Message is a label-only key, as in the Vue kit.
      if (onMessage != null)
        _action(labels.message, null, onMessage!, primary: !lead),
      if (onCall != null) _action(labels.voice, 'phone', onCall!),
      if (onVideo != null) _action(labels.video, 'video', onVideo!),
    ];
    final dangers = [
      for (final action in extraActions)
        _footButton(
          action.label,
          () => onExtraAction?.call(action.id),
          danger: action.danger,
        ),
      if (onBlock != null) _footButton(labels.block, onBlock!, danger: false),
      if (onRemove != null) _footButton(labels.remove, onRemove!, danger: true),
    ];
    // Prototype `.desc`: 14/23.1, 8 apart, 26 over the rows (F3).
    final secondary = TextStyle(
      color: colors.textSecondary,
      fontSize: FlareSizes.fontSizeLg,
      height: 1.65,
    );
    Widget line(String text) => Padding(
      padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
      child: Text(text, textAlign: TextAlign.center, style: secondary),
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingLg),
      children: [
        // The centred identity (F3/F4).
        Padding(
          padding: const EdgeInsets.fromLTRB(
            flarePageInset,
            FlareSizes.spacingXl,
            flarePageInset,
            FlareSizes.spacingLg + FlareSizes.spacing2sm,
          ),
          child: Column(
            children: [
              FlareAvatar(
                userId: contact.id,
                displayName: contact.name,
                avatarUrl: contact.avatarUrl,
                localPath: contact.avatarLocalPath,
                size: avatarSize,
                presence: contact.presence,
              ),
              const SizedBox(height: FlareSizes.spacing2xs),
              Semantics(
                header: true,
                container: memberRole != null,
                child: groupMemberName(
                  context,
                  contact.name,
                  memberRole,
                  wrapName: true,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: FlareTextRoles.stateTitle.fontSize,
                    fontWeight: FontWeight.w700,
                    height: FlareTextRoles.stateTitle.lineHeight,
                  ),
                ),
              ),
              // 账号　<id>: an ideographic space between the label and the id.
              if (flareId.isNotEmpty) line('${labels.account}\u3000$flareId'),
              // The person's own signature, then the host's context lines.
              for (final text in [?contact.signature, ...contextLines])
                if (text.trim().isNotEmpty) line(text),
            ],
          ),
        ),
        ?_settings(context, labels),
        // The main keys follow the rows, full width (F7/F9).
        for (final action in actions)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              flarePageInset,
              FlareSizes.spacingLg,
              flarePageInset,
              0,
            ),
            child: action,
          ),
        ?after,
        if (dangers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              flarePageInset,
              FlareSizes.spacingLg,
              flarePageInset,
              0,
            ),
            child: Column(children: dangers),
          ),
      ],
    );
  }

  Widget _action(
    String label,
    String? icon,
    VoidCallback onTap, {
    bool primary = false,
    bool busy = false,
    Key? key,
  }) {
    return FlareButton(
      key: key,
      label: label,
      icon: icon,
      block: true,
      variant: primary
          ? FlareButtonVariant.primary
          : FlareButtonVariant.secondary,
      size: FlareControlSize.lg,
      maintainTouchTarget: true,
      loading: busy,
      onPressed: onTap,
    );
  }

  Widget _footButton(String label, VoidCallback onTap, {required bool danger}) {
    return FlareButton(
      label: label,
      onPressed: onTap,
      block: true,
      size: FlareControlSize.lg,
      maintainTouchTarget: true,
      variant: danger
          ? FlareButtonVariant.danger
          : FlareButtonVariant.secondary,
    );
  }
}

/// Localizable copy for [FlareContactDetail] (Chinese defaults).
class FlareContactDetailLabels {
  const FlareContactDetailLabels({
    this.account = '账号',
    this.remarkAndTags = '备注与标签',
    this.moments = '朋友的动态',
    this.permissions = '朋友权限',
    this.message = '发消息',
    this.voice = '语音通话',
    this.video = '视频通话',
    this.block = '加入黑名单',
    this.remove = '删除好友',
  });

  final String account;
  final String remarkAndTags;
  final String moments;
  final String permissions;
  final String message;
  final String voice;
  final String video;
  final String block;
  final String remove;

  /// The labels in the environment's language.
  factory FlareContactDetailLabels.of(
    FlareStrings strings,
    FlareAppStrings app,
  ) => FlareContactDetailLabels(
    account: app.authAccountLabel,
    remarkAndTags: app.contactDetailRemarkAndTags,
    moments: app.contactsFriendMoments,
    permissions: app.contactDetailFriendPermissions,
    message: strings.sendMessage,
    voice: strings.contactDetailVoice,
    video: strings.contactDetailVideo,
    block: strings.contactDetailBlock,
    remove: strings.contactDetailRemove,
  );
}
