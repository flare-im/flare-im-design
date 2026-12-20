import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind, kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart' show FlareControlSize;
import '../models/display_name.dart' show flareQuoteSenderText;
import '../models/image_copy.dart';
import '../models/message_content.dart';
import '../models/message_data.dart';
import '../models/locate_highlight.dart';
import '../models/message_lifecycle.dart';
import '../models/message_grouping.dart';
import '../models/message_preview.dart';
import '../models/message_surface.dart';
import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'group_member_name.dart';
import 'flare_ephemeral_message.dart';
import 'flare_hit_slop.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_message_change.dart';
import 'flare_overlay.dart';
import 'flare_route_scope.dart';
import 'flare_message_reaction_picker.dart';
import 'flare_message_card_shell.dart';
import 'flare_quoted_image_thumbnail.dart';
import 'flare_message_content_view.dart';
import 'flare_projected_message_card.dart';
import 'flare_locate_highlight_scope.dart';
import 'flare_message_meta.dart';
import 'flare_message_motion_scope.dart';
import 'flare_upload_progress.dart';
import 'flare_message_status.dart';
import 'flare_reaction_summary.dart';
import 'message_batch_colors.dart';

part 'flare_message_bubble_surface.dart';
part 'flare_message_bubble_layout.dart';

/// Conversation kind — spec union `'single' | 'group' | 'ai'`.
/// What a conversation is, in one vocabulary for every kit (FR-056): `channel` and `system`
/// join the three that were always here, so a header never needs words of its own.
enum FlareConversationKind { single, group, channel, ai, system }

/// One message in a thread — content, sender, receipt. Each incoming group
/// message shows the sender's name and any role badge.
/// Spec: Message/MessageBubble (`FlareMessageBubble`). Pure/presentational:
/// status comes from host-owned state (the core SDK's receipt projection),
/// never a network wait.
///
/// The row draws its content on one surface (`spec/message-surface-vectors.json`,
/// [surface], derived from the content when absent): a coloured [bubble], bare
/// media, a card — the content's own shell, with no background, border,
/// padding or tail drawn around it, so a plugin card, red packet, location or
/// contact card is one container — or a centred notice (system lines, recall
/// and delete notices).
///
/// The meta row (time and receipt) follows
/// `spec/message-meta-placement-vectors.json`: after the last line of a text
/// (or in its own row when the line is full), in its own row inside other
/// bubbles, and under bare media and cards at the trailing edge in the default
/// palette, where a failure is the key "发送失败，重试". Group receipts use
/// the same checks as direct messages. [onReadReceiptOpen] opens the details.
/// The retry and
/// summary keys answer a tap anywhere in their `layout.touchTarget` square.
///
/// The bubble is at most the compact ratio of the row inside its 11 gutters on
/// a phone-width pane (the prototype's `.phone .bubble>div{max-width:80%}`),
/// or the regular ratio of the room beside the avatar wider, capped by
/// `layout.bubbleMaxWidth`; cards keep their own width (`richCardWidth`).
///
/// In [multiSelectMode] the content is inert and a tap anywhere on the row
/// toggles its selection. With a fine pointer (desktop, web) a secondary click
/// opens the message menu ([onContextMenu], else [onLongPress]) and hovering
/// shows a toolbar — react, reply and more.
///
/// The row is one reading unit for screen readers: sender, content summary,
/// time and status or read summary, with custom actions for reply, the menu
/// and retry while failed.
class FlareMessageBubble extends StatelessWidget {
  const FlareMessageBubble({
    super.key,
    required this.message,
    required this.currentUserId,
    this.conversationKind = FlareConversationKind.single,
    this.conversationId,
    this.rowPresentation = const FlareMessageRowPresentation(),
    this.surface,
    this.selected = false,
    this.multiSelectMode = false,
    this.mediaState,
    this.locale,
    this.onLongPress,
    this.onContextMenu,
    this.onAvatarTap,
    this.onMediaAction,
    this.onOpenFile,
    this.onOpenLink,
    this.onResend,
    this.onResumeUpload,
    this.onCancelUpload,
    this.resendDisabledReason,
    this.onToggleSelect,
    this.onReact,
    this.canReact = true,
    this.canCopy = false,
    this.onReply,
    this.onReadReceiptOpen,
    this.onLocateMessage,
    this.imageCopy,
    this.onVote,
    this.onPollDetails,
    this.onTaskToggle,
    this.onCardOpen,
    this.onLocationOpen,
    this.onMediaDownload,
    this.onMediaReveal,
  });

  final FlareMessageData message;
  final String currentUserId;
  final FlareConversationKind conversationKind;

  /// The conversation the message is in; custom content builders receive it
  /// in `FlareContentContext.conversationId`. [FlareMessageList] fills it in.
  final String? conversationId;
  final FlareMessageRowPresentation rowPresentation;

  /// The surface the row draws its content on; null derives it from the
  /// content, the quote, the recall / delete state and the content registry
  /// (`FlareContentScope.surfaceOf`). [FlareMessageList] passes the one it
  /// grouped by.
  final FlareMessageSurface? surface;
  final bool selected;
  final bool multiSelectMode;
  final FlareMediaDownloadState? mediaState;

  /// Language tag of the row's reading unit (its list separator); defaults to
  /// the app's [Localizations] locale.
  final String? locale;

  final void Function(FlareMessageData message)? onLongPress;

  /// A secondary click (fine pointers) or the hover toolbar's more key, with
  /// where the menu should open. Without it both raise [onLongPress].
  final void Function(FlareMessageData message, Offset globalPosition)?
  onContextMenu;
  final void Function(FlareMessageData message)? onAvatarTap;

  /// Takes every media tap. Without it the kit opens images and videos in its
  /// full-screen viewer and plays voice messages in the bubble
  /// ([FlareMessageContentView]).
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaAction;

  /// A file tap when there is no [onMediaAction]: the host opens the file (the
  /// kit never leaves the app), and images, videos and voice keep the kit
  /// defaults.
  final void Function(FlareMessageData message, FlareFileContent file)?
  onOpenFile;

  /// A link tapped in a text body or on a link card; the kit only reports an
  /// address that passed `safeExternalUrl` and never opens it itself.
  final void Function(FlareMessageData message, String url)? onOpenLink;

  /// The viewer's own failed message retries through it: the red round badge
  /// outside the bubble and the row's retry action.
  final void Function(FlareMessageData message)? onResend;
  final ValueChanged<FlareMessageData>? onResumeUpload;
  final ValueChanged<FlareMessageData>? onCancelUpload;

  /// Why a retry cannot run now (offline, say): the failed badge stays, does
  /// not retry and says this on hover, on a tap and in the row's name.
  final String? resendDisabledReason;
  final void Function(FlareMessageData message)? onToggleSelect;

  /// Tapping a reaction pill toggles the current user's reaction; without it
  /// the pills are display-only. The hover toolbar's react key opens the
  /// reaction picker, which reacts through it too.
  final void Function(FlareMessageData message, String emoji)? onReact;

  /// The message can take a reaction now (the core's `canReact`): without it
  /// the hover toolbar has no react key. The pills follow [onReact] alone.
  final bool canReact;

  /// The host allows copying this message, including its code blocks.
  final bool canCopy;

  /// The hover toolbar's reply key and the row's reply action for screen
  /// readers; without it neither is offered.
  final void Function(FlareMessageData message)? onReply;

  /// The read ring was tapped: the host opens the read receipt sheet for the
  /// message. Without it the ring is an image.
  final void Function(FlareMessageData message)? onReadReceiptOpen;

  /// A tapped poll option, by its index; without it, or in multi-select mode
  /// (the body ignores taps then), the poll is read-only.
  final void Function(FlareMessageData message, int optionIndex)? onVote;
  final ValueChanged<FlareMessageData>? onPollDetails;

  /// A tapped task checkbox, with the done state asked for; without it, or in
  /// multi-select mode (the body ignores taps then), the task is read-only.
  final void Function(FlareMessageData message, bool done)? onTaskToggle;

  /// A tapped person's card, with its user id; without it, or in multi-select
  /// mode, the card only displays.
  final void Function(FlareMessageData message, String userId)? onCardOpen;

  /// A tapped location card; without it the platform's default map link goes
  /// to [onOpenLink].
  final void Function(FlareMessageData message, FlareLocationContent location)?
  onLocationOpen;

  /// The download key of a file card, the kit's image preview and its video
  /// player; without it none of them has a download key.
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaDownload;

  /// The folder key that replaces the download key once [mediaState] says the
  /// media is saved on this device (`FlareMessageContentView.onMediaReveal`).
  final void Function(FlareMessageData message, FlareMessageContent content)?
  onMediaReveal;

  /// Tapping the quote asks to show the quoted message (its
  /// [FlareReplyTarget.messageId]). Without it, without that id, or while
  /// selecting, the quote is plain text rather than a control.
  final ValueChanged<String>? onLocateMessage;
  final FlareImageCopySource? imageCopy;

  /// The hover toolbar (tests).
  static const Key hoverToolbarKey = ValueKey('flare-message-hover-toolbar');

  /// The surface a bubble-surface row paints (tests).
  static const Key bubbleSurfaceKey = ValueKey('flare-message-bubble-surface');

  bool get _self => message.senderId == currentUserId;

  @override
  Widget build(BuildContext context) {
    final expired =
        message.lifecycle?.ephemeral == FlareMessageEphemeralState.expired;
    // A previously resolved surface must never bypass a tombstone.
    final removed = message.isDeleted || message.isRecalled;
    final strings = FlareStrings.of(context);
    return FlareMessageChange(
      key: ValueKey((conversationId, message.id)),
      value: removed || expired ? (expired, message.lifecycle?.mutation) : null,
      child: removed
          ? _NoticeLine(_noticeText(context))
          : expired
          ? FlareMessageBubble(
              message: FlareMessageData(
                id: message.id,
                senderId: message.senderId,
                senderName: message.senderName,
                senderAvatarUrl: message.senderAvatarUrl,
                senderRole: message.senderRole,
                timeLabel: message.timeLabel,
                content: FlarePlaceholderContent(
                  _self
                      ? strings.messageEphemeralSentExpired
                      : strings.messageExpiredTitle,
                  description: _self
                      ? strings.messageEphemeralSentExpiredDetail
                      : strings.messageExpiredDetail,
                  kind: FlarePlaceholderKind.expired,
                ),
              ),
              currentUserId: currentUserId,
              conversationKind: conversationKind,
              rowPresentation: rowPresentation,
              locale: locale,
            )
          : _visible(context),
    );
  }

  Widget _visible(BuildContext context) {
    if (message.isEphemeral) {
      return _FlareMessageRow(bubble: this, surface: FlareMessageSurface.card);
    }
    final surface =
        this.surface ?? FlareContentScope.surfaceOf(context, message);
    if (surface == FlareMessageSurface.centered) {
      return _NoticeLine(_noticeText(context));
    }
    return _FlareMessageRow(bubble: this, surface: surface);
  }

  /// The words of a centred row: who recalled it, that it was deleted, or the
  /// system line itself.
  String _noticeText(BuildContext context) {
    final strings = FlareStrings.of(context);
    if (message.isRecalled) {
      return _self
          ? strings.messageRecalledSelf
          : conversationKind == FlareConversationKind.group
          ? strings.messageRecalledGroupOther(message.senderName)
          : strings.messageRecalledPeer;
    }
    if (message.isDeleted) return strings.messageDeleted;
    return switch (message.content) {
      FlareNotificationContent c => flareNotificationText(c, strings),
      FlareGenericContent c when c.label.trim().isNotEmpty => c.label,
      final content => flareMessageReplySummary(content, strings),
    };
  }
}

/// A message row with its hover state (fine pointers).
class _FlareMessageRow extends StatefulWidget {
  const _FlareMessageRow({required this.bubble, required this.surface});

  final FlareMessageBubble bubble;
  final FlareMessageSurface surface;

  @override
  State<_FlareMessageRow> createState() => _FlareMessageRowState();
}

class _FlareMessageRowState extends State<_FlareMessageRow> {
  bool _hovered = false;
  bool _focused = false;
  ({int pointer, Offset start})? _touch;

  void _release(PointerEvent event) {
    if (mounted && _touch?.pointer == event.pointer) {
      setState(() => _touch = null);
    }
  }

  // InkWell waits for the tap deadline. Give touch users the pressed
  // colour from contact, without taking over the scroll or reply gesture.
  Widget _pressFeedback(Widget child) => Listener(
    onPointerDown: (event) {
      if (_touch == null && event.kind == PointerDeviceKind.touch) {
        setState(
          () => _touch = (pointer: event.pointer, start: event.position),
        );
      }
    },
    onPointerMove: (event) {
      final touch = _touch;
      if (touch != null &&
          (touch.start - event.position).distance > kTouchSlop) {
        _release(event);
      }
    },
    onPointerCancel: _release,
    onPointerUp: _release,
    child: child,
  );

  FlareMessageBubble get b => widget.bubble;
  FlareMessageData get message => b.message;
  bool get _self => b._self;
  bool get _trailing => b.rowPresentation.isTrailing(self: _self);
  bool get _group => b.conversationKind == FlareConversationKind.group;

  /// What the receipt shows: the lifecycle's projection outranks the status.
  FlareMessageDeliveryStatus get _status =>
      message.lifecycle?.visualStatus ?? message.status;

  void _openMenuAt(Offset position) {
    final contextMenu = b.onContextMenu;
    if (contextMenu != null) {
      contextMenu(message, position);
    } else {
      b.onLongPress?.call(message);
    }
  }

  bool get _hasMenu => b.onContextMenu != null || b.onLongPress != null;

  // Under a 900 window the toolbar keeps only more (message-menu.css): react
  // and reply wait in the menu.
  bool get _wideWindow =>
      MediaQuery.sizeOf(context).width >= FlareSizes.appShellCompactMinWidth;
  bool get _toolbarReact => _wideWindow && b.canReact && b.onReact != null;
  bool get _toolbarReply => _wideWindow && b.onReply != null;
  int get _toolbarCount =>
      (_toolbarReact ? 1 : 0) + (_toolbarReply ? 1 : 0) + (_hasMenu ? 1 : 0);

  /// The viewer's own failed message: its red badge sits outside the bubble.
  bool get _failedBadge =>
      _self && _status == FlareMessageDeliveryStatus.failed;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final capabilities = flareCapabilitiesOf(context);
    final trailing = _trailing;
    final presentation = b.rowPresentation;
    final selecting = b.multiSelectMode && !message.isEphemeral;
    final toolbarAvailable =
        !message.isEphemeral &&
        capabilities.hover &&
        !selecting &&
        _toolbarCount > 0;
    final toolbar = !toolbarAvailable
        ? null
        : SizedBox.fromSize(
            size: _HoverToolbar.sizeFor(_toolbarCount),
            // Keep the same room while hidden: hovering must never reflow a
            // long message, its timestamp, or the rows below it.
            child: _HoverToolbar(
              key: ValueKey((b.conversationId, b.currentUserId, message.id)),
              visible: _hovered || _focused,
              message: message,
              onReact: _toolbarReact
                  ? (emoji) => b.onReact!(message, emoji)
                  : null,
              onReply: _toolbarReply ? () => b.onReply!(message) : null,
              onMore: _hasMenu ? _openMenuAt : null,
            ),
          );

    final row = LayoutBuilder(
      builder: (context, constraints) {
        // The pane: the width this row is given (the timeline column), not
        // the screen — a two-pane window must not size bubbles by the screen.
        final pane = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final avatar = presentation.reserveAvatarSpace
            ? _avatar(presentation.showAvatar, _avatarGap(pane))
            : null;
        return Row(
          mainAxisAlignment: trailing
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!trailing && avatar != null) avatar,
            Flexible(child: _column(context, colors, pane, toolbar: toolbar)),
            if (trailing && avatar != null) avatar,
          ],
        );
      },
    );

    final pointerMenu = capabilities.contextMenu && !selecting && _hasMenu;
    // The desktop column is 880 inside the 912 timeline; a phone's gutter is
    // the prototype thread's 11 (T6).
    final gutter =
        (MediaQuery.maybeSizeOf(context)?.width ?? double.infinity) <
            FlareSizes.navigationRailMinWidth
        ? FlareSizes.spacing2sm + 1
        : FlareSizes.spacingLg;
    final body = selecting
        ? _selection(row, gutter)
        : Container(
            color: b.selected
                ? colors.messageSelectedBackground
                : _touch != null && b.onLongPress != null
                ? colors.bgHover
                : Colors.transparent,
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: rowPadding,
            ),
            child: row,
          );

    if (message.isEphemeral) {
      return Semantics(
        container: true,
        label: _senderLabel(strings),
        child: body,
      );
    }
    Widget gestures = InkWell(
      // The hover affordance belongs to the compact actions, not a full-width
      // timeline highlight. Selection keeps its explicit background above.
      highlightColor: !selecting && b.onLongPress != null
          ? Colors.transparent
          : null,
      hoverColor: toolbarAvailable ? Colors.transparent : null,
      focusColor: toolbarAvailable ? Colors.transparent : null,
      onTap: selecting && b.onToggleSelect != null
          ? () => b.onToggleSelect!(message)
          : null,
      onFocusChange: selecting
          ? (value) => setState(() => _focused = value)
          : null,
      overlayColor: selecting
          ? const WidgetStatePropertyAll(Colors.transparent)
          : null,
      splashFactory: selecting ? NoSplash.splashFactory : null,
      onLongPress: selecting || b.onLongPress == null
          ? null
          : () => b.onLongPress!(message),
      onSecondaryTapUp: pointerMenu
          ? (details) => _openMenuAt(details.globalPosition)
          : null,
      child: selecting ? body : FlareHitSlopRegion(child: body),
    );
    if (!selecting && b.onLongPress != null) {
      gestures = _pressFeedback(gestures);
    }
    if (toolbarAvailable) {
      gestures = Focus(
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: gestures,
      );
    }
    if (capabilities.hover) {
      gestures = MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: gestures,
      );
    }
    return _semantics(context, strings, gestures);
  }

  Widget _selection(Widget row, double gutter) {
    final colors = MessageBatchColors.of(context);
    final direction = Directionality.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter - 7, vertical: 1),
      child: MessageBatchTint(
        color: b.selected ? colors.tint : Colors.transparent,
        immediate:
            flareReduceMotion(context) ||
            FlareMessageMotionScope.bulkOf(context),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: FlareSizes.touchTargetMin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 7,
            vertical: rowPadding - 1,
          ),
          child: Row(
            textDirection: !_trailing
                ? direction
                : direction == TextDirection.ltr
                ? TextDirection.rtl
                : TextDirection.ltr,
            children: [
              Padding(
                padding: _trailing
                    ? const EdgeInsetsDirectional.only(start: 14, end: 8)
                    : const EdgeInsetsDirectional.only(start: 8, end: 14),
                child: FlareMessageChange(
                  value: b.selected,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: b.selected ? colors.focus : null,
                      border: Border.all(
                        color: b.selected ? colors.focus : colors.off,
                        width: 1.6,
                      ),
                      boxShadow: _focused
                          ? [
                              BoxShadow(color: colors.focus, spreadRadius: 5),
                              BoxShadow(
                                color: b.selected
                                    ? colors.tint
                                    : colors.surface,
                                spreadRadius: 3,
                              ),
                            ]
                          : null,
                    ),
                    child: b.selected
                        ? Center(
                            child: FlareIcon(
                              'check',
                              size: 16,
                              color: colors.check,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              Expanded(
                child: ExcludeFocus(
                  child: ExcludeSemantics(child: IgnorePointer(child: row)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One reading unit (receipt vectors → accessibility): sender, summary,
  /// time and the receipt, with reply, menu, retry and the read receipt as
  /// custom actions. The sender name and the meta row are in the label, so
  /// they are not read again; the content keeps its own nodes (links, the
  /// quote, a card's controls, an image's description), inert in multi-select.
  Widget _semantics(BuildContext context, FlareStrings strings, Widget child) {
    final locale =
        b.locale ?? Localizations.maybeLocaleOf(context)?.toLanguageTag();
    final label = flareMessageAccessibilityLabel(
      sender: _senderLabel(strings),
      // Rich body nodes announce visible runs. Flat text can expose spoilers.
      preview: message.content is FlareRichTextContent
          ? strings.previewRichText
          : flareMessageReplySummary(message.content, strings, locale: locale),
      time: message.timeLabel,
      self: _self,
      status: _status,
      strings: strings,
      locale: locale,
      group: _group,
      readSummary: message.readSummary,
      resendDisabledReason: b.resendDisabledReason,
    );
    final selecting = b.multiSelectMode;
    final receipt = flareMessageReceiptPresentation(
      self: _self,
      status: _status,
      group: _group,
      readSummary: message.readSummary,
    );
    final actions = <CustomSemanticsAction, VoidCallback>{
      if (!selecting && b.onReply != null)
        CustomSemanticsAction(label: strings.messageActionReply): () =>
            b.onReply!(message),
      if (!selecting && b.onLongPress != null)
        CustomSemanticsAction(label: strings.messageActionSheetLabel): () =>
            b.onLongPress!(message),
      if (!selecting &&
          _failedBadge &&
          b.onResend != null &&
          b.resendDisabledReason == null)
        CustomSemanticsAction(label: strings.messageSendFailedRetry): () =>
            b.onResend!(message),
      if (!selecting && receipt.ring != null && b.onReadReceiptOpen != null)
        CustomSemanticsAction(label: strings.messageReadRingOpen): () =>
            b.onReadReceiptOpen!(message),
    };
    return Semantics(
      container: true,
      explicitChildNodes: !selecting,
      button: selecting ? true : null,
      label: label,
      selected: selecting ? b.selected : null,
      customSemanticsActions: actions.isEmpty ? null : actions,
      onTap: selecting && b.onToggleSelect != null
          ? () => b.onToggleSelect!(message)
          : null,
      child: child,
    );
  }

  /// Half the space between two rows (the prototype's 14).
  static const double rowPadding = FlareSizes.spacing2md / 2;

  /// The space between the avatar and the surface: 6 in a phone pane, 11 in
  /// a wide one (the prototype's daily chat).
  double _avatarGap(double pane) => pane < FlareSizes.navigationRailMinWidth
      ? FlareSizes.spacing2xs
      : FlareSizes.spacing2sm + 1;

  /// The avatar sits on the row’s side. A tap can open another sender’s profile.
  Widget _avatar(bool show, double gap) {
    const size = FlareSizes.componentMessageAvatarSize;
    if (!show) return SizedBox(width: size + gap);
    final avatar = FlareAvatar(
      userId: message.senderId,
      displayName: message.senderName,
      avatarUrl: message.senderAvatarUrl,
      localPath: message.senderAvatarLocalPath,
      size: size,
    );
    return Padding(
      padding: _trailing
          ? EdgeInsetsDirectional.only(start: gap)
          : EdgeInsetsDirectional.only(end: gap),
      child: _self
          ? avatar
          : GestureDetector(
              onTap: b.multiSelectMode
                  ? null
                  : () => b.onAvatarTap?.call(message),
              child: avatar,
            ),
    );
  }

  Widget _column(
    BuildContext context,
    FlareColors colors,
    double pane, {
    Widget? toolbar,
  }) {
    final self = _self;
    final surface = message.isEphemeral
        ? FlareEphemeralMessageCard(
            message: message,
            self: self,
            selecting: b.multiSelectMode,
          )
        : _surface(context, colors, pane, toolbar: toolbar);
    // Keep the body mounted across the first/last reaction. In particular,
    // a card's presentation and focus belong to the row, not its footer.
    final content = message.isEphemeral
        ? surface
        : ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _surfaceWidth(pane) + _toolbarSpace(toolbar),
            ),
            child: _BubbleColumn(
              end: _trailing,
              textDirection: Directionality.of(context),
              fitLast: _hasReactions,
              metaGap: FlareSizes.spacingXs,
              children: [surface, _reactionFooter(colors, toolbar)],
            ),
          );
    return Column(
      crossAxisAlignment: _trailing
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (b.rowPresentation.showSenderName) _senderName(context, colors),
        content,
      ],
    );
  }

  bool get _hasReactions => message.reactions.isNotEmpty;

  bool get _hasMeta =>
      message.timeLabel.isNotEmpty ||
      message.edited ||
      message.lifecycle != null ||
      _self;

  Widget _reactionFooter(FlareColors colors, Widget? toolbar) {
    const layout = FlareMessageMetaLayout(
      placement: FlareMessageMetaPlacement.below,
      tone: FlareMessageMetaTone.standard,
    );
    final actionRoom = _belowKeyRoom(layout);
    return Padding(
      padding: _trailing
          ? EdgeInsetsDirectional.only(start: _toolbarSpace(toolbar))
          : EdgeInsetsDirectional.only(end: _toolbarSpace(toolbar)),
      child: FlareReactionSummary(
        reactions: message.reactions,
        hideAdd: true,
        alignEnd: _trailing,
        onToggle: b.onReact == null || b.multiSelectMode
            ? null
            : (emoji) => b.onReact!(message, emoji),
        trailing: !_hasReactions || !_hasMeta
            ? null
            : _meta(colors, layout, wrap: true),
        trailingOnOwnLine: actionRoom > 0,
      ),
    );
  }

  /// The surface with the hover toolbar on the outer side.
  Widget _withActions(Widget surface, Widget? toolbar) {
    if (toolbar == null) return surface;
    const gap = SizedBox(width: FlareSizes.spacingSm);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_trailing) ...[toolbar, gap],
        Flexible(child: surface),
        if (!_trailing) ...[gap, toolbar],
      ],
    );
  }

  /// The room beside the surface reserved for the hover toolbar.
  double _toolbarSpace(Widget? toolbar) => toolbar == null
      ? 0
      : _HoverToolbar.sizeFor(_toolbarCount).width + FlareSizes.spacingSm;

  /// Incoming controls sit after the frame, but its footer still ends at the
  /// frame's edge. Outgoing footers already share their frame's trailing edge.
  Widget _footerWithActions(Widget footer, Widget? toolbar) {
    if (_trailing || _toolbarSpace(toolbar) == 0) return footer;
    return Padding(
      padding: EdgeInsetsDirectional.only(end: _toolbarSpace(toolbar)),
      child: footer,
    );
  }
}
