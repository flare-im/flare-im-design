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
    final picture = _pressedPictureOf(message);
    if (availability == null) {
      // The host reads, then the sheet opens (didUpdateWidget).
      _pendingSheet = (id: message.id, at: DateTime.now(), picture: picture);
      menu.prefetch?.call([message.id]);
      return;
    }
    _pendingSheet = null;
    unawaited(_showMenuSheet(menu, message, availability, picture: picture));
  }

  Future<void> _showMenuSheet(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareMessageActionAvailability availability, {
    int? picture,
  }) async {
    final state = _mediaDownload(message, picture);
    final selection = await FlareMessageActionSheet.show(
      context,
      availability: availability,
      content: message.content,
      saved: state?.isSaved ?? false,
      hiddenActions: {
        ...menu.hiddenActions,
        ..._albumHidden(message, picture),
        if (state?.isDownloading == true) 'save',
      },
      actions: [
        if (availability.canSave &&
            !menu.hiddenActions.contains('save') &&
            state?.isDownloading == true &&
            state?.onCancel != null)
          _cancelSaveEntry(FlareStrings.of(context)),
        ...menu.extraActionsFor(message),
      ],
      selectedReactions: _ownReactions(message),
    );
    if (selection == null || !mounted) return;
    final actionId = selection.actionId;
    final reaction = selection.reaction;
    if (actionId != null) {
      _performMenuAction(message, actionId, picture);
    } else if (reaction != null) {
      widget.onReact?.call(message, reaction);
    }
  }

  /// The album picture a press on [message] is on, if any.
  int? _pressedPictureOf(FlareMessageData message) {
    final pressed = _pressedPicture;
    return pressed != null &&
            pressed.id == message.id &&
            message.content is FlareImageGroupContent
        ? pressed.index
        : null;
  }

  /// An album's menu saves one picture: opened off its pictures (from the
  /// keyboard, or on the album's caption) it offers neither save nor locate.
  Set<String> _albumHidden(FlareMessageData message, int? picture) =>
      message.content is FlareImageGroupContent && picture == null
      ? const {'save', 'locate'}
      : const {};

  /// An album's save and locate act on the picture the menu was opened on,
  /// through the timeline's media handlers; every other action goes to the
  /// menu source.
  void _performMenuAction(
    FlareMessageData message,
    String actionId,
    int? picture,
  ) {
    if (actionId == 'cancelSave') {
      _mediaDownload(message, picture)?.onCancel?.call();
      return;
    }
    if (message.content case FlareImageGroupContent(
      :final images,
    ) when picture != null && picture < images.length) {
      final handler = switch (actionId) {
        'save' => widget.onMediaDownload,
        'locate' => widget.onMediaReveal,
        _ => null,
      };
      if (handler != null) {
        handler(message, images[picture]);
        return;
      }
    }
    widget.menu?.perform(message, actionId);
  }

  FlareMessageMenuEntry _cancelSaveEntry(FlareStrings strings) =>
      FlareMessageMenuEntry(
        id: 'cancelSave',
        label: strings.mediaCancelSave,
        icon: 'close',
      );

  /// Menus follow just the item a press started on, including album pages.
  FlareMediaDownloadState? _mediaDownload(
    FlareMessageData message,
    int? picture,
  ) {
    final key = switch (message.content) {
      FlareImageGroupContent(:final images)
          when picture != null && picture < images.length =>
        flareMediaDownloadStateKey(message, images[picture]),
      final content => flareMediaDownloadStateKey(message, content),
    };
    return widget.mediaDownloadStates[key];
  }

  /// The reactions the viewer put on [message], outlined in the pickers.
  Set<String> _ownReactions(FlareMessageData message) => {
    for (final group in message.reactions)
      if (group.reactedBySelf) group.emoji,
  };

  /// The pointer menu's entries for [message] (null without a snapshot) and
  /// its items: the reactions row only when the core lets it take one.
  ({List<FlareMessageMenuEntry>? entries, List<FlareActionItem> items})
  _pointerMenuOf(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareStrings strings,
  ) {
    final picture = _pointerPicture;
    final state = _mediaDownload(message, picture);
    final entries = menu.entriesFor(
      message,
      strings,
      saved: state?.isSaved ?? false,
      compact: flareCapabilitiesOf(context).bottomSheet,
      hidden: _albumHidden(message, picture),
    );
    if (entries != null &&
        state?.isDownloading == true &&
        entries.any((entry) => entry.id == 'save')) {
      entries.removeWhere((entry) => entry.id == 'save');
      if (state?.onCancel != null) entries.add(_cancelSaveEntry(strings));
    }
    return (
      entries: entries,
      items: flareMessagePointerMenuItems(
        entries,
        strings,
        reactions:
            entries != null &&
            widget.onReact != null &&
            menu.availability(message)?.canReact == true,
      ),
    );
  }

  /// The pointer menu where the secondary click landed (or under the hover
  /// toolbar's more key): the same entries as the sheet, or one disabled
  /// "loading" entry while there is no snapshot.
  void _openPointerMenu(
    FlareMessageData message,
    Offset position, {
    int? picture,
  }) {
    final menu = widget.menu;
    if (menu == null) return;
    final strings = FlareStrings.of(context);
    _pointerPicture = picture ?? _pressedPictureOf(message);
    final shownPicture = _pointerPicture;
    final (:entries, :items) = _pointerMenuOf(menu, message, strings);
    if (entries == null) menu.prefetch?.call([message.id]);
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
        width: FlareSizes.componentMessageContextMenuWidth,
      ).then((picked) {
        // The message as the menu last drew it: the host may have replaced it.
        final current = _pointerMessage ?? message;
        if (_pointerMessage?.id == message.id) {
          _pointerMessage = null;
          _pointerAsked = false;
          _pointerPicture = null;
        }
        if (picked == null ||
            picked == FlareMessageMenuSource.loadingEntryId ||
            !mounted) {
          return;
        }
        if (picked == FlareMessageMenuSource.reactionsEntryId) {
          unawaited(_openReactionPicker(current, position, shownPicture));
          return;
        }
        _performMenuAction(current, picked, shownPicture);
      }),
    );
  }

  /// The reactions row's picker, where the menu was; Escape goes back to the
  /// menu.
  Future<void> _openReactionPicker(
    FlareMessageData message,
    Offset position,
    int? picture,
  ) async {
    final emoji = await FlareMessageReactionPicker.show(
      context,
      anchor: Rect.fromLTWH(position.dx, position.dy, 0, 0),
      selected: _ownReactions(message),
    );
    if (!mounted || emoji == null) return;
    if (emoji == FlareMessageReactionPicker.escaped) {
      _openPointerMenu(message, position, picture: picture);
      return;
    }
    widget.onReact?.call(message, emoji);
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
    final (:entries, :items) = _pointerMenuOf(menu, message, strings);
    if (entries != null) {
      _pointerAsked = false;
    } else if (!_pointerAsked && listed != null) {
      _pointerAsked = true;
      _requestPrefetch(message.id);
    }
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
    final presentation = flareMessageRowPresentation(
      item: _items[i],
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
      resendDisabledReason: widget.resendDisabledReason,
      onToggleSelect: widget.onToggleSelect,
      onReact: widget.onReact,
      // The hover toolbar's ☺ follows the core's answer when the list owns
      // the menus.
      canReact: menu == null || availability?.canReact == true,
      canCopy:
          availability?.canCopy == true &&
          !menu!.hiddenActions.contains('copy'),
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
    if (!msg.isEphemeral &&
        widget.onSwipeReply != null &&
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
            KeyedSubtree(key: const ValueKey('bubble'), child: bubble),
          ],
        ),
      ),
    );
  }

  void _downloadGalleryPicture(FlareImageGalleryItem item) {
    final target = _galleryTarget(item);
    if (target != null)
      widget.onMediaDownload?.call(target.message, target.image);
  }

  void _revealGalleryPicture(FlareImageGalleryItem item) {
    final target = _galleryTarget(item);
    if (target != null)
      widget.onMediaReveal?.call(target.message, target.image);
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
