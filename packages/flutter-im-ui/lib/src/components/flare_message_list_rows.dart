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
                  Center(child: _Empty(FlareStrings.of(context).noMessages))),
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
  const _SwipeReplyRow({super.key, required this.onReply, required this.child});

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
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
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
        final next = flareSwipeReplyGesture(_dx, _dy, rtl: rtl);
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
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: FlareSizes.spacingMd,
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
              offset: Offset(rtl ? -travel : travel, 0),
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

  /// The long-press sheet, from the menu source's entries.
  void _openMenuSheet(FlareMessageData message) {
    final menu = widget.menu;
    if (menu == null) return;
    final availability = menu.availability(message);
    if (availability == null) {
      // The host reads, then the sheet opens (didUpdateWidget).
      _pendingSheet = (id: message.id, at: DateTime.now());
      menu.prefetch?.call([message.id]);
      return;
    }
    _pendingSheet = null;
    unawaited(_showMenuSheet(menu, message, availability));
  }

  Future<void> _showMenuSheet(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareMessageActionAvailability availability,
  ) async {
    final selection = await FlareMessageActionSheet.show(
      context,
      availability: availability,
      content: message.content,
      hiddenActions: menu.hiddenActions,
      actions: menu.extraActionsFor(message),
    );
    if (selection == null || !mounted) return;
    final actionId = selection.actionId;
    final reaction = selection.reaction;
    if (actionId != null) {
      widget.menu?.perform(message, actionId);
    } else if (reaction != null) {
      widget.onReact?.call(message, reaction);
    }
  }

  /// The pointer menu where the secondary click landed: the same entries as
  /// the sheet, or one disabled "loading" entry while there is no snapshot.
  void _openPointerMenu(FlareMessageData message, Offset position) {
    final menu = widget.menu;
    if (menu == null) return;
    final strings = FlareStrings.of(context);
    final entries = menu.entriesFor(message, strings);
    if (entries == null) menu.prefetch?.call([message.id]);
    final items = flareMessagePointerMenuItems(entries, strings);
    _pointerMessage = message;
    _pointerAsked = entries == null;
    _pointerItems.value = items;
    unawaited(
      FlareActionMenu.show(
        context,
        label: strings.messageActionSheetLabel,
        anchor: Rect.fromLTWH(position.dx, position.dy, 0, 0),
        presentation: FlareActionMenuPresentation.anchored,
        items: items,
        updates: _pointerItems,
      ).then((picked) {
        // The message as the menu last drew it: the host may have replaced it.
        final current = _pointerMessage ?? message;
        if (_pointerMessage?.id == message.id) {
          _pointerMessage = null;
          _pointerAsked = false;
        }
        if (picked == null ||
            picked == FlareMessageMenuSource.loadingEntryId ||
            !mounted) {
          return;
        }
        widget.menu?.perform(current, picked);
      }),
    );
  }

  /// The open pointer menu follows the host: when the snapshot of its message
  /// arrives or changes, its items become that snapshot's entries in place
  /// (the loading entry gives way to the entries; an action the core no longer
  /// allows leaves; a host entry it disables is drawn disabled), without
  /// closing or moving the menu.
  ///
  /// When the host drops that snapshot while the menu is open (the message
  /// moved, or the snapshot grew old), the menu shows the loading entry and the
  /// list asks the host for the message again — once, until a snapshot is
  /// back; the host only drops snapshots and answers prefetch.
  void _refreshPointerMenu() {
    final open = _pointerMessage;
    final menu = widget.menu;
    if (open == null || menu == null) return;
    final listed = widget.messages.where((m) => m.id == open.id).firstOrNull;
    final message = listed ?? open;
    _pointerMessage = message;
    final strings = FlareStrings.of(context);
    final entries = menu.entriesFor(message, strings);
    if (entries != null) {
      _pointerAsked = false;
    } else if (!_pointerAsked && listed != null) {
      _pointerAsked = true;
      _requestPrefetch(message.id);
    }
    final items = flareMessagePointerMenuItems(entries, strings);
    if (listEquals(items, _pointerItems.value)) return;
    // The menu is a route of its own, outside this subtree: it rebuilds on the
    // next frame rather than in the middle of this one.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pointerMessage?.id == open.id) {
        _pointerItems.value = items;
      }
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
    final groupPosition = flareMessageGroupPosition(
      _items,
      i,
      breaksBefore: _breaksBefore,
    );
    final presentation = flareMessageRowPresentation(
      item: _items[i],
      position: groupPosition,
      currentUserId: widget.currentUserId,
      groupConversation: widget.conversationKind == FlareConversationKind.group,
      showIncomingAvatar: widget.showIncomingAvatar,
      showSelfAvatar: widget.showSelfAvatar,
      showGroupSenderName: widget.showGroupSenderName,
    );
    Widget bubble = FlareMessageBubble(
      message: msg,
      currentUserId: widget.currentUserId,
      conversationKind: widget.conversationKind,
      conversationId: widget.conversationId,
      groupPosition: groupPosition,
      rowPresentation: presentation,
      surface: surface,
      locale: widget.locale,
      multiSelectMode: widget.multiSelectMode,
      selected: widget.selectedIds.contains(msg.id),
      mediaState: widget.mediaDownloadStates[msg.id],
      onLongPress: widget.menu == null
          ? widget.onMessageLongPress
          : _openMenuSheet,
      onContextMenu: widget.menu == null ? null : _openPointerMenu,
      onAvatarTap: widget.onAvatarTap,
      onMediaAction: widget.onMediaAction,
      onOpenFile: widget.onOpenFile,
      onOpenLink: widget.onOpenLink,
      onMediaDownload: widget.onMediaDownload,
      onMediaReveal: widget.onMediaReveal,
      onVote: widget.onVote,
      onTaskToggle: widget.onTaskToggle,
      onCardOpen: widget.onCardOpen,
      onLocationOpen: widget.onLocationOpen,
      onResend: widget.onResend,
      onToggleSelect: widget.onToggleSelect,
      onReact: widget.onReact,
      onReply: widget.onReply ?? widget.onSwipeReply,
      onReadReceiptOpen: widget.onReadReceiptOpen,
      // Loaded quotes scroll here; others go to the host when it can load them.
      onLocateMessage:
          quotedId != null &&
              (widget.onLocateMessage != null ||
                  _locatable.containsKey(quotedId))
          ? _locate
          : null,
    );
    // Notices (system lines, recalled messages) carry no message actions; the
    // bubble itself wires no long-press for them.
    if (widget.onSwipeReply != null &&
        !widget.multiSelectMode &&
        surface != FlareMessageSurface.centered) {
      bubble = _SwipeReplyRow(
        key: ValueKey('swipe-reply-${msg.id}'),
        onReply: () => widget.onSwipeReply!(msg),
        child: bubble,
      );
    }
    // The day comes first, then where the unread messages start inside it.
    // Both belong to the message's row, so a row stays one message for
    // scrolling and anchoring.
    if (widget.menu?.prefetch != null &&
        surface != FlareMessageSurface.centered) {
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
            if (_dayStarts.contains(i))
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: FlareSizes.spacingXs,
                ),
                child: FlareDatePill(label: _dayLabel(msg)),
              ),
            if (i == _unreadIndex) FlareUnreadDivider(count: _unreadCount),
            KeyedSubtree(key: const ValueKey('bubble'), child: bubble),
          ],
        ),
      ),
    );
  }

  /// Saves a picture of the gallery with the message it belongs to.
  void _downloadGalleryPicture(FlareImageGalleryItem item) {
    final download = widget.onMediaDownload;
    final message = _galleryMessage(item);
    if (download != null && message != null) download(message, item.image);
  }

  /// Shows a saved picture of the gallery in its folder.
  void _revealGalleryPicture(FlareImageGalleryItem item) {
    final reveal = widget.onMediaReveal;
    final message = _galleryMessage(item);
    if (reveal != null && message != null) reveal(message, item.image);
  }

  /// The live download state of this gallery picture.
  ValueListenable<FlareMediaDownloadState?>? _galleryPictureState(
    FlareImageGalleryItem item,
  ) {
    final message = _galleryMessage(item);
    if (message == null) return null;
    final key = flareMediaDownloadStateKey(message, item.image);
    return key == null ? null : flareMediaDownloadEntry(_downloadStates, key);
  }

  FlareMessageData? _galleryMessage(FlareImageGalleryItem item) {
    final index = _indexes[item.messageId];
    return index == null ? null : widget.messages[index];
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
