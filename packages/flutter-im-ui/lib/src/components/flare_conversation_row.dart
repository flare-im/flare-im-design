import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../models/conversation_row_data.dart';
import '../primitives/flare_unread_badge.dart';
import '../tokens/flare_tokens.dart';
import '../tokens/flare_strings.dart';
import '../models/workspace_layout.dart';
import 'conversation_list_scope.dart';
import 'flare_icon.dart';
import 'flare_avatar.dart';
import 'flare_conversation_action_sheet.dart';
import 'flare_message_bubble.dart' show FlareConversationKind;
import 'flare_shell_scope.dart';

/// Host-approved swipe intent with its localized label. The kit owns its presentation.
class FlareConversationSwipeAction {
  const FlareConversationSwipeAction(
    this.action,
    this.label, {
    this.enabled = true,
  });
  final FlareConversationAction action;
  final String label;
  final bool enabled;
}

/// Canonical inbox row. SDK commands and action capabilities remain host-owned.
class FlareConversationRow extends StatefulWidget {
  const FlareConversationRow({
    super.key,
    required this.item,
    this.active = false,
    this.avatarSize = FlareSizes.componentConversationAvatarMobileSize,
    this.avatarBuilder,
    this.avatarRetryGeneration = 0,
    this.draftLabel,
    this.mentionLabel,
    this.onSelect,
    this.onLongPress,
    this.onContextMenu,
    this.previewSpansBuilder,
    this.compact,
    this.swipeActions = const [],
    this.onAction,
  });
  final ConversationRowData item;
  final bool active;
  final double avatarSize;
  final Widget Function(FlareAvatar avatar)? avatarBuilder;
  final int avatarRetryGeneration;

  /// Host override for the draft / mentioned prefix; defaults to `FlareStrings`
  /// (`conversationRowDraft` / `conversationRowMention`), the same fallback the
  /// SwiftUI row uses.
  final String? draftLabel;
  final String? mentionLabel;
  final VoidCallback? onSelect;
  final VoidCallback? onLongPress;

  /// A secondary click, with the pointer's global position, so the host can
  /// open the menu where the pointer is (Vue's right-click). Without it a
  /// secondary click is a long press.
  final ValueChanged<Offset>? onContextMenu;
  final bool? compact;
  final List<FlareConversationSwipeAction> swipeActions;
  final ValueChanged<FlareConversationAction>? onAction;
  final List<InlineSpan> Function(BuildContext context, TextStyle baseStyle)?
  previewSpansBuilder;

  /// Whether rows under [context] take the list-pane density (Vue desktop row)
  /// rather than the phone's: inside a shell by its mode, else by width.
  static bool denseIn(BuildContext context) {
    final shellMode = FlareShellScope.responsiveModeOf(context);
    return shellMode == null
        ? MediaQuery.sizeOf(context).width >= 1024
        : shellMode != FlareApplicationResponsiveMode.mobile;
  }

  @override
  State<FlareConversationRow> createState() => _FlareConversationRowState();
}

/// The row tracks its own keyboard focus so the box can draw a real 2px ring.
/// The Compose and SwiftUI rows draw one; the Material focus wash this used to
/// rely on is a 35%-alpha tint that reaches ~1.7:1 against the unfocused row,
/// under WCAG 2.4.11's 3:1 floor. The ink well still owns the focus node, so
/// this stays one tab stop.
class _FlareConversationRowState extends State<FlareConversationRow> {
  bool _focused = false;
  bool _hovering = false;

  Widget _avatar(bool dense) {
    final avatar = FlareAvatar(
      userId: widget.item.id,
      displayName: widget.item.title,
      avatarUrl: widget.item.avatarUrl,
      localPath: widget.item.avatarLocalPath,
      size: dense ? FlareSizes.avatarSize : widget.avatarSize,
      presence: widget.item.presence,
      group: widget.item.kind == FlareConversationKind.group,
      retryGeneration: widget.avatarRetryGeneration,
    );
    return widget.avatarBuilder?.call(avatar) ?? avatar;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final dense = widget.compact ?? FlareConversationRow.denseIn(context);
    final kind = widget.item.previewKind;
    // Every prefix is a red tag before the preview (prototype `.draftTag`).
    final prefix = switch (kind) {
      'failed' => '[${strings.messageFailed}] ',
      'draft' => widget.draftLabel ?? strings.conversationRowDraft,
      'mention' => widget.mentionLabel ?? strings.conversationRowMention,
      _ => '',
    };
    final preview = kind == 'draft'
        ? widget.item.draftPreview!.trim()
        : kind == 'typing'
        ? strings.typing
        : widget.item.preview;
    final base = TextStyle(
      fontSize: dense ? FlareSizes.fontSizeMd : FlareSizes.fontSizeLg,
      color: colors.textSecondary,
      height: FlareTextRoles.listRow.lineHeight,
    );
    final spans = <InlineSpan>[
      if (prefix.isNotEmpty)
        TextSpan(
          text: prefix,
          style: TextStyle(color: colors.errorText),
        ),
      ...((kind == 'normal' || kind == 'mention' || kind == 'failed')
          ? widget.previewSpansBuilder?.call(context, base) ??
                [TextSpan(text: preview)]
          : [TextSpan(text: preview)]),
    ];
    final label = [
      widget.item.title,
      if (widget.item.hasUnread) strings.unreadTab(widget.item.unreadCount),
      if (widget.item.pinned) strings.conversationActionSheetPin,
      if (widget.item.muted) strings.conversationActionSheetMute,
      '$prefix$preview',
      widget.item.timestampLabel,
    ].where((value) => value.isNotEmpty).join(', ');
    // At accessibility sizes the preview gets its own width; the metadata
    // moves below it so the timestamp and badges cannot crowd it out.
    final largeText =
        MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeMd) >=
        2 * FlareSizes.fontSizeMd;
    final menu = widget.onContextMenu;
    // Prototype `.rowMenu`: a pointer over a pane row shows a ⋯ key in place
    // of the time.
    final menuKey = dense && _hovering && menu != null;
    final timestamp = widget.item.timestampLabel.isEmpty
        ? null
        : Text(
            widget.item.timestampLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FlareSizes.fontSizeSm,
              color: menuKey ? Colors.transparent : colors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );
    final previewText = Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: largeText ? 2 : 1,
      overflow: TextOverflow.ellipsis,
    );
    final motion = ConversationRowMotion.of(context);
    final unreadBadge = [
      if (widget.item.hasUnread)
        ConstrainedBox(
          // The same trailing slot as the time. Larger counts may grow at
          // accessibility sizes, where the preview already has its own line.
          constraints: const BoxConstraints(
            minWidth: FlareSizes.componentConversationRowMetaWidth,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: 1,
            child: FadeTransition(
              opacity: motion?.badge == widget.item.id
                  ? motion!.opacity
                  : kAlwaysCompleteAnimation,
              child: FlareUnreadBadge(
                count: widget.item.unreadCount,
                maxCount: 999,
                quiet: widget.item.muted,
              ),
            ),
          ),
        ),
    ];
    // Muted wins over pinned: one 14px mark after the title, never both.
    final mark = widget.item.muted
        ? Icons.notifications_off_outlined
        : widget.item.pinned
        ? Icons.push_pin_outlined
        : null;
    final selected = dense && widget.active;
    final title = Row(
      children: [
        Flexible(
          child: Text(
            widget.item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: dense
                  ? FlareTextRoles.listRow.fontSize
                  : FlareTextRoles.listRowMobile.fontSize,
              // Fixed weight: unread is the badge's job. A selected pane row is bolder.
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (mark != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 3),
            child: Icon(
              mark,
              size: FlareSizes.iconSizeXs,
              color: colors.textSecondary,
            ),
          ),
      ],
    );
    final row = Semantics(
      label: label,
      selected: widget.active,
      button: widget.onSelect != null,
      // Prototype `.session`: full-bleed rows; a pinned row sits on the
      // secondary surface, the selected one on the selection tint.
      child: Material(
        color: widget.active
            ? colors.bgSelected
            : widget.item.pinned
            ? colors.bgSecondary
            : Colors.transparent,
        child: InkWell(
          onTap: widget.onSelect,
          onLongPress: widget.onLongPress,
          onSecondaryTap: widget.onContextMenu == null
              ? widget.onLongPress
              : null,
          onSecondaryTapUp: widget.onContextMenu == null
              ? null
              : (details) => widget.onContextMenu!(details.globalPosition),
          hoverColor: colors.bgHover,
          onHover: (value) => setState(() => _hovering = value),
          focusColor: Colors.transparent,
          onFocusChange: (value) => setState(() => _focused = value),
          child: ExcludeSemantics(
            child: Stack(
              children: [
                ConstrainedBox(
                  // 74 on a phone with 11/17 insets and a 48 avatar; 69 in a
                  // list pane with 10/14 insets and a 44 avatar.
                  constraints: BoxConstraints(
                    minHeight: dense
                        ? FlareSizes.conversationRowDesktopHeight
                        : FlareSizes.conversationRowMobileHeight,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: dense
                          ? FlareSizes.spacing2md
                          : FlareSizes.componentConversationRowMobilePaddingX,
                      vertical: dense
                          ? FlareSizes.spacing2sm
                          : FlareSizes.componentConversationRowMobilePaddingY,
                    ),
                    child: Row(
                      children: [
                        _avatar(dense),
                        SizedBox(width: dense ? 11 : 13),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: title),
                                  if (!largeText && timestamp != null)
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: FlareSizes
                                            .componentConversationRowMetaWidth,
                                      ),
                                      child: Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              start: FlareSizes.spacingSm,
                                            ),
                                        child: timestamp,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              if (largeText) ...[
                                previewText,
                                if (timestamp != null ||
                                    unreadBadge.isNotEmpty) ...[
                                  const SizedBox(height: FlareSizes.spacingXs),
                                  Row(
                                    children: [
                                      Expanded(
                                        child:
                                            timestamp ??
                                            const SizedBox.shrink(),
                                      ),
                                      ...unreadBadge,
                                    ],
                                  ),
                                ],
                              ] else
                                Row(
                                  children: [
                                    Expanded(child: previewText),
                                    ...unreadBadge,
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // The selected pane row's 3x28 primary bar on its leading edge.
                if (selected)
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Container(
                        width: 3,
                        height: 28,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius:
                              const BorderRadiusDirectional.horizontal(
                                end: Radius.circular(3),
                              ),
                        ),
                      ),
                    ),
                  ),
                if (menuKey)
                  PositionedDirectional(
                    end: FlareSizes.spacing2xs,
                    top: FlareSizes.spacing3xs,
                    child: _RowMenuKey(
                      background: widget.active
                          ? colors.bgSelected
                          : colors.bgHover,
                      onOpen: menu,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // Shift+F10 / the context-menu key open the menu at the row's top-left
    // plus (16, 40), as the Vue row does.
    void menuFromKey() {
      final box = context.findRenderObject();
      if (menu != null && box is RenderBox && box.hasSize) {
        menu(box.localToGlobal(const Offset(16, 40)));
      }
    }

    final framed = DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: _focused ? colors.borderSelected : Colors.transparent,
          width: 2,
        ),
      ),
      child: menu == null
          ? row
          : CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.f10, shift: true):
                    menuFromKey,
                const SingleActivator(LogicalKeyboardKey.contextMenu):
                    menuFromKey,
              },
              child: row,
            ),
    );
    if (widget.swipeActions.isEmpty || widget.onAction == null) {
      if (motion == null) return framed;
      return FadeTransition(
        opacity: motion.row == widget.item.id
            ? motion.opacity
            : kAlwaysCompleteAnimation,
        child: framed,
      );
    }
    return Slidable(
      key: ValueKey(widget.item.id),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: (widget.swipeActions.length * .23).clamp(.23, .7),
        children: [
          for (final action in widget.swipeActions)
            CustomSlidableAction(
              onPressed: action.enabled
                  ? (_) => widget.onAction!(action.action)
                  : null,
              // The sheet's danger group: clear history and delete.
              backgroundColor: switch (action.action) {
                FlareConversationAction.clearHistory ||
                FlareConversationAction.delete => colors.errorText,
                _ => colors.primary,
              },
              foregroundColor: colors.messageOutgoingForeground,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: FlareIcon.themed(
                      FlareConversationActionSheet.iconFor(action.action),
                    ),
                  ),
                  const SizedBox(height: FlareSizes.spacingXs),
                  Flexible(
                    child: Text(action.label, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
        ],
      ),
      child: framed,
    );
  }
}

/// The pane row's hover ⋯ key: 38x36, the ink glyph, opening the row's menu
/// under the key. A pointer affordance only; keyboard and readers reach the
/// same menu through the row (Shift+F10, long press).
class _RowMenuKey extends StatelessWidget {
  const _RowMenuKey({required this.background, required this.onOpen});

  final Color background;
  final ValueChanged<Offset> onOpen;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final box = context.findRenderObject()! as RenderBox;
        onOpen(box.localToGlobal(Offset(0, box.size.height)));
      },
      child: Container(
        width: FlareSizes.componentIconButtonSideMd,
        height: FlareSizes.controlHeightMd,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        ),
        child: FlareIcon.themed(
          'more',
          size: FlareSizes.iconSizeMd,
          color: FlareColors.of(context).textPrimary,
        ),
      ),
    );
  }
}
