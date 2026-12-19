part of 'flare_message_list.dart';

/// The message thread as a **sliver**, for chat screens that drive their own
/// [CustomScrollView] (tail-following scroll controller, pull-to-refresh,
/// near-top load-older) and build each row themselves — so a rich per-message
/// row (multi-select, reply, edit, media) stays owned by the host while the kit
/// standardises the padded list / empty / loading sliver treatment. Order is
/// oldest→newest (top→bottom); [keys] are stable message keys.
///
/// Complements [FlareMessageList] (the self-contained `ListView` variant that
/// renders [FlareMessageBubble]s from [FlareMessageData]): reach for this when
/// the host owns the row visuals/affordances and the surrounding scroll view.
class FlareMessageSliverList extends StatelessWidget {
  const FlareMessageSliverList({
    super.key,
    required this.keys,
    required this.rowBuilder,
    this.loading = false,
    this.emptyPlaceholder,
    this.padding = const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacingLg,
      vertical: FlareSizes.spacingSm,
    ),
  });

  /// Stable message keys in display order (oldest→newest); the host owns
  /// ordering / paging / grouping.
  final List<String> keys;

  /// Builds one row for [key]. Return a widget that subscribes to just that
  /// message so a single message update rebuilds only its row.
  final Widget Function(BuildContext context, String key) rowBuilder;

  /// Initial-load spinner (shown only when [keys] is empty).
  final bool loading;

  /// Shown (filling the viewport) when [keys] is empty and not loading. The host
  /// supplies its own layout/padding; falls back to a plain default.
  final Widget? emptyPlaceholder;

  /// Padding around the row list.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (keys.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : (emptyPlaceholder ??
                  Center(
                    child: _Empty(FlareStrings.of(context).messageListEmpty),
                  )),
      );
    }
    return SliverPadding(
      padding: padding,
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => KeyedSubtree(
            key: ValueKey(keys[index]),
            child: rowBuilder(context, keys[index]),
          ),
          findChildIndexCallback: (key) {
            final index = keys.indexOf((key as ValueKey<String>).value);
            return index < 0 ? null : index;
          },
          childCount: keys.length,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Text(
      text,
      style: TextStyle(
        color: colors.textTertiary,
        fontSize: FlareSizes.fontSizeLg,
      ),
    );
  }
}

/// A message row that starts a reply when it is dragged towards the trailing
/// edge and let go. The rule lives in [flareSwipeReplyGesture] so this kit,
/// SwiftUI and Compose all arm at the same distance and give way to a vertical
/// scroll in the same place; this widget only draws it. The gesture is never
/// the only way to reply — the message menu carries the same intent — so it
/// adds no semantics of its own.
class _SwipeReplyRow extends StatefulWidget {
  const _SwipeReplyRow({
    super.key,
    required this.side,
    required this.onReply,
    required this.child,
  });

  final FlareAvatarPlacement side;

  final VoidCallback onReply;
  final Widget child;

  @override
  State<_SwipeReplyRow> createState() => _SwipeReplyRowState();
}

class _SwipeReplyRowState extends State<_SwipeReplyRow> {
  double _dx = 0;
  double _dy = 0;
  bool _dragging = false;
  FlareSwipeReplyGesture _gesture = FlareSwipeReplyGesture.none;

  void _reset() {
    _dx = 0;
    _dy = 0;
    _dragging = false;
    _gesture = FlareSwipeReplyGesture.none;
  }

  @override
  void didUpdateWidget(covariant _SwipeReplyRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.side != widget.side) _reset();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final trailing = widget.side == FlareAvatarPlacement.trailing;
    final towardsLeft = rtl != trailing;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final progress = (_gesture.travel / flareSwipeReplyArmDistance).clamp(
      0.0,
      1.0,
    );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => setState(_reset),
      onHorizontalDragUpdate: (details) => setState(() {
        _dx += details.delta.dx;
        _dy += details.delta.dy;
        _dragging = true;
        final next = flareSwipeReplyGesture(_dx, _dy, rtl: towardsLeft);
        // Crossing the arming distance changes what letting go means, so it is felt as well as seen.
        if (flareHapticCrossed(was: _gesture.armed, now: next.armed)) {
          flareHapticTick();
        }
        _gesture = next;
      }),
      onHorizontalDragCancel: () => setState(_reset),
      onHorizontalDragEnd: (_) {
        final armed = _gesture.armed;
        setState(_reset);
        if (armed) widget.onReply();
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: trailing
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FlareSizes.spacingMd,
                  ),
                  child: Opacity(
                    key: const ValueKey('swipe-reply-affordance'),
                    // Full strength exactly at the arming distance: the reader
                    // sees that one more millimetre replies before letting go.
                    opacity: progress,
                    child: FlareIcon(
                      'reply',
                      size: FlareSizes.iconSizeMd,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _gesture.travel),
            // Following a finger is direct manipulation, not an animation; only
            // the spring back to rest is animated, and not under Reduce Motion.
            duration: _dragging || reduceMotion
                ? Duration.zero
                : FlareMotion.fast,
            curve: FlareMotion.fastCurve,
            builder: (context, travel, child) => Transform.translate(
              offset: Offset(towardsLeft ? -travel : travel, 0),
              child: child,
            ),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

/// Calls [onMounted] once each time its row is built into the list's
/// viewport (or its cache), not on every rebuild: a row scrolled away and
/// back counts again.
class _OnScreen extends StatefulWidget {
  const _OnScreen({required this.onMounted, required this.child});

  final VoidCallback onMounted;
  final Widget child;

  @override
  State<_OnScreen> createState() => _OnScreenState();
}

class _OnScreenState extends State<_OnScreen> {
  @override
  void initState() {
    super.initState();
    widget.onMounted();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

extension _FlareMessageListRows on _FlareMessageListState {
  /// Hands the viewers the host's latest states after this frame: they are in
  /// other routes, which must not be marked dirty while this list builds.
  void _publishDownloadStates() {
    if (mapEquals(_downloadStates.value, widget.mediaDownloadStates) ||
        _downloadStatesQueued) {
      return;
    }
    _downloadStatesQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _downloadStatesQueued = false;
      if (!mounted) return;
      _downloadStates.value = Map.of(widget.mediaDownloadStates);
    });
  }

  FlareMediaController get _media =>
      widget.mediaController ?? (_ownMedia ??= FlareMediaController());

  void _requestPrefetch(String id) {
    _prefetchQueue.add(id);
    if (_prefetchScheduled) return;
    _prefetchScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _prefetchScheduled = false;
      if (!mounted || _prefetchQueue.isEmpty) return;
      final ids = _prefetchQueue.toList();
      _prefetchQueue.clear();
      widget.menu?.prefetch?.call(ids);
    });
  }

  /// One end of the window: the spinner while a page loads, else the error and
  /// the load or retry button.
  Widget _endBand(
    FlareMessageListEdge edge, {
    required String? error,
    required String label,
    required bool requested,
    required VoidCallback load,
    required FlareColors colors,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          if (edge.error && error != null)
            Text(error, style: TextStyle(color: colors.textPrimary)),
          if (edge.spinner)
            const SizedBox(
              height: 48,
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (edge.button)
            TextButton(
              onPressed: requested ? null : load,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(label),
            ),
        ],
      ),
    );
  }

  Widget _emptyWindow() {
    // The first window of a conversation says what it is waiting for, as the
    // Vue host's `#empty` slot does; a page turn keeps the bare spinner.
    if (widget.loading) {
      return FlareEmptyState(
        loading: true,
        title: FlareStrings.of(context).conversationWorkspaceChatLoading,
      );
    }
    if (widget.loadingOlder || widget.loadingNewer) {
      return const CircularProgressIndicator();
    }
    if (widget.emptyPlaceholder case final placeholder?) {
      return placeholder;
    }
    if (!widget.hasOlder &&
        !widget.hasNewer &&
        widget.olderError == null &&
        widget.newerError == null) {
      return _Empty(_emptyText);
    }

    // A window with more history has not proved that this conversation is
    // empty. Keep the failure recoverable without automatically requesting it.
    final strings = FlareStrings.of(context);
    final older = widget.hasOlder;
    final handled = older
        ? widget.onLoadOlder != null
        : widget.hasNewer && widget.onLoadNewer != null;
    final requested = older ? _requested : _requestedNewer;
    return FlareEmptyState(
      title:
          widget.olderError ??
          widget.newerError ??
          strings.conversationWorkspaceChatFailure,
      tone: FlareEmptyStateTone.error,
      actionText: handled ? strings.retry : null,
      onAction: !handled || requested
          ? null
          : () =>
                older ? _requestOlder(retry: true) : _requestNewer(retry: true),
    );
  }

  Widget _message(int i) {
    _indexTimeline();
    final msg = widget.messages[i];
    final quotedId = msg.replyTo?.messageId;
    final surface = _surfaces[i];
    final presentation = flareMessageRowPresentation(
      item: _items[i],
      alignment: widget.alignment,
      currentUserId: widget.currentUserId,
      groupConversation: widget.conversationKind == FlareConversationKind.group,
      showIncomingAvatar: widget.showIncomingAvatar,
      showSelfAvatar: widget.showSelfAvatar,
      showGroupSenderName: widget.showGroupSenderName,
    );
    final menu = msg.isEphemeral ? null : widget.menu;
    final availability = menu?.availability(msg);
    Widget bubble = FlareMessageBubble(
      message: msg,
      currentUserId: widget.currentUserId,
      conversationKind: widget.conversationKind,
      conversationId: widget.conversationId,
      rowPresentation: presentation,
      surface: surface,
      locale: widget.locale,
      multiSelectMode: widget.multiSelectMode,
      selected: widget.selectedIds.contains(msg.id),
      mediaState: widget.mediaDownloadStates[msg.id],
      onLongPress: widget.menu == null
          ? _rowAction(FlareMessageIntentAction.longPress)
          : _openMenuSheet,
      onContextMenu: widget.menu == null
          ? null
          : (message, position) => _openPointerMenu(
              message,
              position,
              presentation.avatarPlacement,
            ),
      onAvatarTap: _rowAction(FlareMessageIntentAction.avatar),
      onMediaAction: _mediaAction(FlareMessageIntentAction.mediaOpen),
      onOpenFile: _allows(FlareMessageIntentAction.openFile)
          ? (message, file) => _sendIntent(FlareOpenFileIntent(message, file))
          : null,
      onOpenLink: _allows(FlareMessageIntentAction.openLink)
          ? (message, url) =>
                _sendIntent(FlareOpenMessageLinkIntent(message, url))
          : null,
      onMediaDownload: _mediaAction(FlareMessageIntentAction.mediaDownload),
      onMediaReveal: _mediaAction(FlareMessageIntentAction.mediaReveal),
      onPollDetails: _rowAction(FlareMessageIntentAction.openPollDetails),
      onVote: _allows(FlareMessageIntentAction.vote)
          ? (message, index) => _sendIntent(FlareVoteIntent(message, index))
          : null,
      onTaskToggle: _allows(FlareMessageIntentAction.taskToggle)
          ? (message, done) => _sendIntent(FlareTaskToggleIntent(message, done))
          : null,
      onCardOpen: _allows(FlareMessageIntentAction.cardOpen)
          ? (message, userId) =>
                _sendIntent(FlareOpenContactCardIntent(message, userId))
          : null,
      onLocationOpen: _allows(FlareMessageIntentAction.locationOpen)
          ? (message, location) =>
                _sendIntent(FlareOpenLocationIntent(message, location))
          : null,
      onResend: _rowAction(FlareMessageIntentAction.resend),
      onResumeUpload: _rowAction(FlareMessageIntentAction.resumeUpload),
      onCancelUpload: _rowAction(FlareMessageIntentAction.cancelUpload),
      resendDisabledReason: widget.resendDisabledReason,
      onToggleSelect: _rowAction(FlareMessageIntentAction.toggleSelect),
      onReact: _allows(FlareMessageIntentAction.react) ? _emitReaction : null,
      canReact: menu == null || availability?.canReact == true,
      canCopy:
          availability?.canCopy == true &&
          !menu!.hiddenActions.contains('copy'),
      onReply:
          _rowAction(FlareMessageIntentAction.reply) ??
          _rowAction(FlareMessageIntentAction.swipeReply),
      onReadReceiptOpen: _rowAction(FlareMessageIntentAction.readReceiptOpen),
      // Loaded quotes scroll here; others go to the host when it can load them.
      imageCopy: menu?.imageCopy,
      onLocateMessage:
          quotedId != null &&
              (_allows(FlareMessageIntentAction.locate) ||
                  _locatable.containsKey(quotedId))
          ? (target) => _locate(msg, target)
          : null,
    );
    if (msg.cardPresentation != null) {
      bubble = FlareMessageCardActions(
        available: widget.onIntent == null ? const {} : widget.availableIntents,
        invoke: _sendIntent,
        child: bubble,
      );
    }
    // Notices (system lines, recalled messages) carry no message actions; the
    // bubble itself wires no long-press for them.
    if (!msg.isEphemeral &&
        _allows(FlareMessageIntentAction.swipeReply) &&
        !widget.multiSelectMode &&
        surface != FlareMessageSurface.centered) {
      bubble = _SwipeReplyRow(
        key: ValueKey('swipe-reply-${msg.id}'),
        side: presentation.avatarPlacement,
        onReply: () => _sendIntent(
          FlareRowIntent(FlareMessageIntentAction.swipeReply, msg),
        ),
        child: bubble,
      );
    }
    // The day comes first, then where the unread messages start inside it.
    // Both belong to the message's row, so a row stays one message for
    // scrolling and anchoring.
    if (menu?.prefetch != null && surface != FlareMessageSurface.centered) {
      bubble = _OnScreen(
        onMounted: () => _requestPrefetch(msg.id),
        child: bubble,
      );
    }
    return KeyedSubtree(
      key: ValueKey(msg.id),
      child: SizedBox(
        key: _rowKeys.putIfAbsent(msg.id, GlobalKey.new),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_dayStarts.contains(i)) FlareDatePill(label: _dayLabel(msg)),
            if (i == _unreadIndex) const FlareUnreadDivider(),
            FlareMessageMotionScope(
              key: const ValueKey('bubble'),
              bulk: _bulk,
              entry: _entry?.rowId == msg.id ? _entry : null,
              child: bubble,
            ),
          ],
        ),
      ),
    );
  }

  void _downloadGalleryPicture(FlareImageGalleryItem item) {
    final target = _galleryTarget(item);
    if (target != null)
      _sendIntent(
        FlareMessageMediaIntent(
          FlareMessageIntentAction.mediaDownload,
          target.message,
          target.image,
        ),
      );
  }

  void _revealGalleryPicture(FlareImageGalleryItem item) {
    final target = _galleryTarget(item);
    if (target != null)
      _sendIntent(
        FlareMessageMediaIntent(
          FlareMessageIntentAction.mediaReveal,
          target.message,
          target.image,
        ),
      );
  }

  ValueListenable<FlareMediaDownloadState?>? _galleryPictureState(
    FlareImageGalleryItem item,
  ) {
    final target = _galleryTarget(item);
    if (target == null) {
      return const AlwaysStoppedAnimation(
        FlareMediaDownloadState(status: FlareMediaDownloadStatus.unavailable),
      );
    }
    final key = flareMediaDownloadStateKey(target.message, target.image);
    return key == null ? null : flareMediaDownloadEntry(_downloadStates, key);
  }

  /// A gallery keeps its opening snapshot. Pair the current row with its
  /// current picture, but never substitute a replacement at the same index.
  ({FlareMessageData message, FlareImageContent image})? _galleryTarget(
    FlareImageGalleryItem item,
  ) {
    final index = _indexes[item.messageId];
    if (!mounted || index == null) return null;
    final message = widget.messages[index];
    if (message.isRecalled || message.isDeleted || message.isEphemeral)
      return null;
    final image = switch (message.content) {
      FlareImageContent single when item.index == 0 => single,
      FlareImageGroupContent(:final images) when item.index < images.length =>
        images[item.index],
      _ => null,
    };
    if (image == null || !image.sameSourceAs(item.image)) return null;
    return (message: message, image: image);
  }

  /// The gallery of the rows on screen, rebuilt only when the host passes new rows.
  List<FlareImageGalleryItem> _gallery() {
    if (!identical(_galleryMessages, widget.messages)) {
      _galleryMessages = widget.messages;
      _galleryItems = flareImageGalleryItems(widget.messages);
    }
    return _galleryItems!;
  }
}
