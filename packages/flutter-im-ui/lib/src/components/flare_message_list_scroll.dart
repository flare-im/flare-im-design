part of 'flare_message_list.dart';

/// A position relative to a row survives pagination and new messages.
extension FlareMessageListRestoration on FlareMessageListController {
  /// First visible row and its signed distance from the top. Null follows latest.
  ({String id, double offset})? get readingAnchor {
    final list = _list;
    if (list == null ||
        !scroll.hasClients ||
        (list._followTail && !list.widget.hasNewer)) {
      return null;
    }
    return list._visibleAnchor(null);
  }

  /// The first row intersecting the viewport, including at the latest.
  ({String id, double offset})? viewportAnchor([String? id]) =>
      _list?._visibleAnchor(null, only: id, viewportOnly: true);

  /// The host may open a history window and retry when this returns false.
  /// Unlike a search hit this scroll does not highlight or read the row aloud.
  Future<bool> restoreReadingAnchor(String id, double offset) async {
    _locateRevision++;
    final list = _list;
    final index = _rows[id];
    if (list == null ||
        index == null ||
        !offset.isFinite ||
        !scroll.hasClients ||
        !list._canLocate(id)) {
      return false;
    }
    return list._scrollToRow(index, offset: offset);
  }
}

extension _FlareMessageListScroll on _FlareMessageListState {
  ({String id, double offset})? _visibleAnchor(
    Set<String>? surviving, {
    String? only,
    bool viewportOnly = false,
  }) {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final top = viewport.localToGlobal(Offset.zero).dy;
    final rows = <({String id, double offset})>[];
    for (final entry in _rowKeys.entries) {
      if (surviving != null && !surviving.contains(entry.key)) continue;
      if (only != null && entry.key != only) continue;
      final row = entry.value.currentContext?.findRenderObject();
      // The painted message follows the optional date and unread dividers.
      // Measuring it for diagnostics keeps a moved divider out of the offset.
      final box = switch ((viewportOnly, row)) {
        (true, RenderConstrainedBox(child: RenderFlex(:final lastChild))) =>
          lastChild,
        _ => row,
      };
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy - top;
      // Search and the keyboard can leave only the paging button or no
      // height at all. Keep the first cached row below the top in that case.
      if (y + box.size.height > 0 &&
          ((!viewportOnly && only == null) || y < viewport.size.height))
        rows.add((id: entry.key, offset: y));
    }
    rows.sort((a, b) => a.offset.compareTo(b.offset));
    return rows.firstOrNull;
  }

  void _tellBottom(bool? answer) {
    if (answer == null) return;
    _bottomPending.add(answer);
    if (_bottomFlushScheduled) return;
    _bottomFlushScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _flushBottom());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _flushBottom() {
    _bottomFlushScheduled = false;
    if (!mounted) return;
    final answers = List.of(_bottomPending);
    _bottomPending.clear();
    for (final answer in answers) {
      widget.onAtBottomChange?.call(answer);
    }
  }

  /// One layout or scroll, as the bottom report reads it: the view runs bottom
  /// to top, so the end of the timeline is at the smallest offset.
  void _measureBottom(ScrollMetrics metrics) {
    if (widget.messages.isEmpty) return;
    _tellBottom(
      _bottom.layout(
        (metrics.pixels - metrics.minScrollExtent).clamp(0, double.infinity),
      ),
    );
  }

  /// Reads where the list is once the frame being built is laid out: the first
  /// layout, a window placed at its newest row, rows added or removed. An empty
  /// list is at its bottom.
  void _measureBottomAfterFrame() {
    if (_bottomMeasureScheduled) return;
    _bottomMeasureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _bottomMeasureScheduled = false;
      if (!mounted) return;
      if (widget.messages.isEmpty) {
        _tellBottom(_bottom.emptied());
        return;
      }
      final controller = _laidOutController ?? _controller;
      if (!controller.hasClients) return;
      final position = controller.position;
      if (!position.hasContentDimensions || !position.hasPixels) return;
      _measureBottom(position);
      _fill(position);
    });
  }

  /// Row index by message id, rebuilt when the host hands over a new list.
  Map<String, int> get _indexes {
    if (!identical(_indexedMessages, widget.messages)) {
      _indexedMessages = widget.messages;
      _indexById = {
        for (var i = 0; i < widget.messages.length; i++)
          widget.messages[i].id: i,
      };
    }
    return _indexById;
  }

  /// Row index by every id a row answers to: its own [FlareMessageData.id] and
  /// the core id it was drawn from ([FlareMessageData.serverId]), which differ
  /// for a message this device sent. One rule for the two readers that need
  /// it — a tapped quote, which names its message by the core's id, and
  /// [FlareMessageListController.scrollToMessage], which is handed that same
  /// id back. A row's own id outranks another row's core id.
  Map<String, int> get _locatable {
    if (!identical(_locatableMessages, widget.messages)) {
      _locatableMessages = widget.messages;
      final byRowId = _indexes;
      final byCoreId = <String, int>{};
      for (var i = 0; i < widget.messages.length; i++) {
        final coreId = widget.messages[i].serverId;
        if (coreId != null &&
            coreId.isNotEmpty &&
            !byRowId.containsKey(coreId)) {
          byCoreId[coreId] = i;
        }
      }
      _locatableById = byCoreId.isEmpty ? byRowId : (byCoreId..addAll(byRowId));
    }
    return _locatableById;
  }

  /// Surfaces, day starts and the unread row, recomputed only when the host
  /// hands over a new list (`spec/message-grouping-vectors.json`): one
  /// numeric calendar comparison per message, no formatting.
  void _indexTimeline() {
    final messages = widget.messages;
    if (identical(_timelineMessages, messages) &&
        _timelineUnreadId == widget.unreadFromId &&
        _timelineDependencies == _dependencies) {
      return;
    }
    _timelineMessages = messages;
    _timelineUnreadId = widget.unreadFromId;
    _timelineDependencies = _dependencies;
    _surfaces = [
      for (final message in messages)
        FlareContentScope.surfaceOf(context, message),
    ];
    _items = [
      for (var i = 0; i < messages.length; i++)
        FlareTimelineItem.of(messages[i], _surfaces[i]),
    ];
    final layout = flareTimelineLayout(
      _items,
      unreadFromId: widget.unreadFromId,
    );
    _dayStarts = layout.dayStarts;
    _unreadIndex = layout.unreadIndex;
  }

  String _dayLabel(FlareMessageData message) {
    final strings = FlareStrings.of(context);
    return FlareTimeFormat.timelineDate(
      DateTime.fromMillisecondsSinceEpoch(message.sentAtMs),
      today: strings.today,
      yesterday: strings.yesterday,
      locale:
          widget.locale ??
          Localizations.maybeLocaleOf(context)?.toLanguageTag() ??
          SchedulerBinding.instance.platformDispatcher.locale.toLanguageTag(),
    );
  }

  bool _canLocate(String id) => widget.canLocateMessage?.call(id) ?? true;

  void _locate(FlareMessageData message, String id) {
    if (_handle._rows.containsKey(id) && _handle.scrollToMessage(id)) return;
    _sendIntent(FlareLocateMessageIntent(message, id));
  }

  /// Brings a loaded row into view. Rows are built lazily, so a row outside
  /// the built window is first approached by jumping over the rows in between,
  /// estimated from the heights of the rows that are built.
  Future<bool> _scrollToRow(int index, {double? offset}) async {
    if (index >= widget.messages.length) return false;
    _awaitingInitialLatest = false;
    final id = widget.messages[index].id;
    final handle = _handle;
    final revision = handle.locateRevision;
    final window = _windowRevision;
    _locatedHoldId = null;
    for (var attempt = 0; attempt < 12 && mounted; attempt++) {
      if (!_onScreen ||
          handle != _handle ||
          revision != handle.locateRevision ||
          window != _windowRevision ||
          (attempt > 0 && !_canLocate(id))) {
        return false;
      }
      final current = _indexes[id];
      if (current == null) return false;
      final row = _rowKeys[id]?.currentContext;
      if (row != null) {
        if (offset != null) {
          final box = row.findRenderObject();
          final viewport = _viewportKey.currentContext?.findRenderObject();
          if (box is! RenderBox ||
              viewport is! RenderBox ||
              !box.hasSize ||
              !viewport.hasSize ||
              !_controller.hasClients) {
            return false;
          }
          final y =
              box.localToGlobal(Offset.zero).dy -
              viewport.localToGlobal(Offset.zero).dy;
          final position = _controller.position;
          // A text reflow can make the restored row shorter.
          final top = offset.clamp(1 - box.size.height, viewport.size.height);
          position.jumpTo(
            (position.pixels + top - y).clamp(
              position.minScrollExtent,
              position.maxScrollExtent,
            ),
          );
          return true;
        }
        _markLocated(id);
        _locatedHoldId = id;
        // A rebuild can precede the first scroll notification. A locate has
        // already left tail-follow mode even during that first frame.
        if (_followTail) _browseTailId = widget.messages.lastOrNull?.id;
        _followTail = false;
        _tellBottom(_bottom.located());
        _centering = revision;
        await Scrollable.ensureVisible(
          row,
          alignment: 0.5,
          duration: flareReduceMotion(context)
              ? Duration.zero
              : FlareMotion.slow,
          curve: FlareMotion.slowCurve,
        );
        if (mounted && _centering == revision) _centering = null;
        return true;
      }
      final built = _builtRows();
      if (built.isEmpty || !_controller.hasClients) return false;
      final nearest = current < built.first.index ? built.first : built.last;
      final rowExtent =
          built.fold(0.0, (sum, row) => sum + row.height) / built.length;
      final position = _controller.position;
      // The view runs bottom to top: older rows are at larger offsets.
      position.jumpTo(
        (position.pixels + (nearest.index - current) * rowExtent).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    return false;
  }

  /// What a screen reader is told when a jump lands. The ring tells everyone else; a reader who cannot
  /// see it gets the same fact in words — which row, and what it says — from the one summary a reply
  /// strip would show, so the message reads the same wherever it is named.
  void _announceLocated(String id) {
    final message = widget.messages.where((m) => m.id == id).firstOrNull;
    if (message == null || !mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      flareLocatedAnnouncement(message, FlareStrings.of(context)),
      Directionality.of(context),
    );
  }

  List<({int index, double height})> _builtRows() {
    final rows = <({int index, double height})>[];
    for (final entry in _rowKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject();
      final index = _indexes[entry.key];
      if (box is! RenderBox || !box.hasSize || index == null) continue;
      rows.add((index: index, height: box.size.height));
    }
    return rows..sort((a, b) => a.index.compareTo(b.index));
  }

  /// Moves the scroll offset to [pixels] before the next layout, without a
  /// scroll notification: a running fling or drag carries on from there.
  void _correctPixels(double pixels) {
    final controller = _laidOutController ?? _controller;
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasPixels) return;
    final delta = pixels - position.pixels;
    if (delta.abs() > 0.01) position.correctBy(delta);
    // An update that changes no row may skip layout; the new offset needs one.
    _centerKey.currentContext?.findRenderObject()?.markNeedsLayout();
  }

  /// Every row in the center sliver at offset 0: the newest message at the
  /// bottom.
  void _showNewest() {
    _pivotId = null;
    _locatedHoldId = null;
    _followTail = true;
    _browseTailId = null;
    _correctPixels(0);
  }

  bool get _initialSyncPending =>
      widget.followInitialSync &&
      widget.unreadFromId == null &&
      (widget.hasNewer || widget.messages.isEmpty);

  void _updatePosition(FlareMessageList oldWidget, Set<String> surviving) {
    // The cached segment and its repair belong to one open. A newer page
    // requested by a reader follows the ordinary history path below.
    if (!widget.followInitialSync || widget.unreadFromId != null) {
      _awaitingInitialLatest = false;
    }
    if (_awaitingInitialLatest) {
      _awaitingInitialLatest = _initialSyncPending;
      _detachedSinceRows = widget.hasNewer;
      _showNewest();
      return;
    }
    if (oldWidget.messages == widget.messages) return;
    final wasDetached = _detachedSinceRows;
    _detachedSinceRows = widget.hasNewer;
    final appended = _FlareMessageListState._appendedCount(
      oldWidget.messages,
      widget.messages,
    );
    final ownNewest =
        appended > 0 && widget.messages.last.senderId == widget.currentUserId;
    if (flareMessageListNewerPage(
      [for (final m in oldWidget.messages) m.id],
      [for (final m in widget.messages) m.id],
      wasDetached: wasDetached,
    )) {
      // A newer page read into a detached window grows under the reader,
      // who stays on the rows they are reading even when it ends in one of
      // their own messages; what arrives later is counted from its last row.
      _keepReaderInPlace(surviving);
      _followTail = false;
      _browseTailId = widget.messages.last.id;
    } else if (oldWidget.messages.isEmpty || _followTail || ownNewest) {
      // A message of the reader's own takes them to the newest row: the
      // reader arriving there.
      if (ownNewest) _tellBottom(_bottom.wentToLatest());
      _showNewest();
      if (widget.hasNewer) {
        _followTail = false;
        _browseTailId = widget.messages.lastOrNull?.id;
      }
    } else {
      _keepReaderInPlace(surviving);
    }
  }

  /// A reader who scrolled up keeps the top row in view where it is: it becomes
  /// the pivot, so rows added or resized above it grow upwards and rows below
  /// it grow downwards. The pivot's top edge is the center, drawn at viewport
  /// height + offset from the top.
  void _keepReaderInPlace(Set<String> surviving) {
    if (_keepLocatedRow(surviving)) return;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final anchor = viewport is RenderBox && viewport.hasSize
        ? _pivotRow(surviving, viewport)
        : null;
    if (anchor == null || viewport is! RenderBox) {
      if (_pivotId != null && !surviving.contains(_pivotId)) _pivotId = null;
      return;
    }
    // A cached center can report the viewport edge while off screen.
    // Reapplying its offset would jump back to that center.
    if (_pivotId == anchor.id) return;
    _pivotId = anchor.id;
    _correctPixels(anchor.offset - viewport.size.height);
  }

  /// The top row on screen, unless less than a screen of the list lies above
  /// it. Scrolled to the far end the center sits at the bottom edge, so that
  /// pivot would leave a blank above the oldest row; the first row with a
  /// screen above it takes its place.
  ({String id, double offset})? _pivotRow(
    Set<String> surviving,
    RenderBox viewport,
  ) {
    final top = _visibleAnchor(surviving);
    final controller = _laidOutController ?? _controller;
    if (top == null || !controller.hasClients) return top;
    final position = controller.position;
    if (!position.hasContentDimensions || !position.hasPixels) return top;
    final height = viewport.size.height;
    final aboveScreen = position.maxScrollExtent - position.pixels;
    if (top.offset + aboveScreen >= height) return top;
    final origin = viewport.localToGlobal(Offset.zero).dy;
    ({String id, double offset})? pivot;
    for (final entry in _rowKeys.entries) {
      if (!surviving.contains(entry.key)) continue;
      final box = entry.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy - origin;
      if (y + aboveScreen >= height && (pivot == null || y < pivot.offset)) {
        pivot = (id: entry.key, offset: y);
      }
    }
    return pivot ?? top;
  }

  /// Under a locate the located row is what stays (`locateAfterReplace`): it
  /// becomes the pivot, so rows added above it grow upwards from it, and once
  /// this frame is laid out the scroll that was taking the reader there ends at
  /// once, with the row in the middle where the locate puts it — that scroll
  /// aimed at an offset measured before the rows changed. False when there is
  /// no located row, or it is gone.
  bool _keepLocatedRow(Set<String> surviving) {
    final id = _locatedHoldId;
    if (id == null || !surviving.contains(id)) return false;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final anchor = _visibleAnchor(surviving, only: id);
    if (anchor != null && viewport is RenderBox && viewport.hasSize) {
      _pivotId = id;
      _correctPixels(anchor.offset - viewport.size.height);
    }
    _centerAfterLayout(id);
    return true;
  }

  void _centerAfterLayout(String id) {
    final revision = _handle.locateRevision;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final row = _rowKeys[id]?.currentContext;
      if (!mounted ||
          _handle.locateRevision != revision ||
          _locatedHoldId != id ||
          row == null)
        return;
      unawaited(
        Scrollable.ensureVisible(row, alignment: 0.5, duration: Duration.zero),
      );
    });
  }

  /// Messages that arrived below a reader who scrolled up.
  int get _newBelow {
    final tail = _browseTailId;
    if (_followTail || tail == null) return 0;
    final index = _indexes[tail];
    return index == null ? 0 : widget.messages.length - 1 - index;
  }

  /// Whether this update hands the list a new window
  /// ([flareMessageListWindowReplaced]).
  bool _replaced(FlareMessageList oldWidget) {
    final jump = _jumpRequested && !widget.hasNewer;
    if (!jump &&
        identical(oldWidget.messages, widget.messages) &&
        oldWidget.windowId == widget.windowId) {
      return false;
    }
    return flareMessageListWindowReplaced(
      [for (final m in oldWidget.messages) m.id],
      [for (final m in widget.messages) m.id],
      jumpRequested: _jumpRequested,
      hasNewer: widget.hasNewer,
      previousWindowId: oldWidget.windowId,
      windowId: widget.windowId,
    );
  }

  // Both paging controls belong to the scrollable content. A docked panel
  // and keyboard can leave less height than a single button.
  Widget _timelineScrollView(FlareColors colors) {
    final pivot = _pivotId == null ? null : _indexes[_pivotId];
    final split = pivot ?? widget.messages.length;
    final before = [for (var i = split - 1; i >= 0; i--) widget.messages[i].id];
    final after = widget.messages.skip(split).map((m) => m.id).toList();
    final olderEdge = flareMessageListEdge(_olderEnd);
    final newerEdge = flareMessageListEdge(_newerEnd);

    final newer = newerEdge.visible
        ? _endBand(
            newerEdge,
            error: widget.newerError,
            label: FlareStrings.of(context).messageListLoadNewer,
            requested: _requestedNewer,
            load: () => _requestNewer(retry: true),
            colors: colors,
          )
        : null;
    // Before the reader has a pivot, the first item of the center sliver
    // is the bottom of the window. Otherwise newer rows grow below it.
    final bottom = [
      if (after.isEmpty && newer != null) newer,
      if (widget.footer case final footer?) footer,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final previous = _viewportHeight;
        _viewportHeight = height;
        // The center is at the bottom, so a reader at
        // the newest message stays there by itself; a
        // reader who scrolled up keeps the top rows.
        if (previous != null &&
            previous != height &&
            !_followTail &&
            _controller.hasClients &&
            _controller.position.hasPixels) {
          _controller.position.correctBy(previous - height);
        }

        final caps = flareCapabilitiesOf(context);
        final mediaQuerySize = MediaQuery.maybeSizeOf(context) ?? Size.zero;
        final gutter = mediaQuerySize.width < FlareSizes.navigationRailMinWidth
            ? FlareSizes.spacing2sm + 1
            : FlareSizes.spacingLg;
        final timelineWidth = math.max(0.0, constraints.maxWidth - gutter * 2);
        final mqInset = MediaQuery.viewInsetsOf(context).bottom;
        final rawView = View.maybeOf(context);
        final rawInset = rawView == null || rawView.devicePixelRatio <= 0
            ? 0.0
            : rawView.viewInsets.bottom / rawView.devicePixelRatio;
        final bottomInset = math.max(mqInset, rawInset);
        final editableFocused = flareIsEditableTextFocused();
        final resizesForBottomInset =
            Scaffold.maybeOf(context)?.widget.resizeToAvoidBottomInset ?? true;
        final timelineMetrics = _viewportStability.resolve(
          timelineWidth: timelineWidth,
          viewportHeight: height,
          windowSize: mediaQuerySize,
          bottomInset: bottomInset,
          desktop: caps.pointer == FlarePointerKind.fine,
          editableFocused: editableFocused,
          resizesForBottomInset: resizesForBottomInset,
        );
        return FlareTimelineMetricsScope(
          metrics: timelineMetrics,
          child: CustomScrollView(
            key: _viewportKey,
            controller: _controller,
            keyboardDismissBehavior:
                caps.bottomSheet && caps.pointer == FlarePointerKind.coarse
                ? ScrollViewKeyboardDismissBehavior.onDrag
                : ScrollViewKeyboardDismissBehavior.manual,
            reverse: true,
            center: _centerKey,
            slivers: [
              if (after.isNotEmpty && newer != null)
                SliverToBoxAdapter(child: newer),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _message(split + i),
                  childCount: after.length,
                  findChildIndexCallback: (key) {
                    final i = after.indexOf((key as ValueKey<String>).value);
                    return i < 0 ? null : i;
                  },
                ),
              ),
              SliverList(
                key: _centerKey,
                delegate: SliverChildBuilderDelegate(
                  (context, i) => i < bottom.length
                      ? bottom[i]
                      : _message(split - 1 - (i - bottom.length)),
                  childCount: before.length + bottom.length,
                  findChildIndexCallback: (key) {
                    final i = before.indexOf((key as ValueKey<String>).value);
                    return i < 0 ? null : i + bottom.length;
                  },
                ),
              ),
              if (olderEdge.visible)
                SliverToBoxAdapter(
                  child: _endBand(
                    olderEdge,
                    error: widget.olderError,
                    label: _loadOlderText,
                    requested: _requested,
                    load: () => _requestOlder(retry: true),
                    colors: colors,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Pages are asked for within the shared distance of either edge while the
  /// reader drags. The view runs bottom to top, so the top is the far end.
  void _askForPages(ScrollMetrics metrics) {
    final wanted = flareMessageListRequests(
      fromTop: (metrics.maxScrollExtent - metrics.pixels).clamp(
        0,
        double.infinity,
      ),
      fromBottom: (metrics.pixels - metrics.minScrollExtent).clamp(
        0,
        double.infinity,
      ),
      older: _olderEnd,
      newer: _newerEnd,
    );
    if (wanted.older) _requestOlder();
    if (wanted.newer) _requestNewer();
  }

  /// A window that fits the viewport or barely overflows it cannot be dragged
  /// far enough to ask for a page (one that fits does not scroll at all under
  /// clamping physics), so it asks by itself until it overflows or there is
  /// nothing more (`fill`). Read after a layout, never during one.
  void _fill(ScrollMetrics metrics) {
    if (_pagingHeld ||
        widget.messages.isEmpty ||
        metrics.viewportDimension <= 0) {
      return;
    }
    final overflow = (metrics.maxScrollExtent - metrics.minScrollExtent).clamp(
      0.0,
      double.infinity,
    );
    final fromTop = (metrics.maxScrollExtent - metrics.pixels).clamp(
      0.0,
      overflow,
    );
    final fromBottom = overflow - fromTop;
    if (!flareMessageListFillsViewport(
      fromTop: fromTop,
      fromBottom: fromBottom,
    )) {
      return;
    }
    final wanted = flareMessageListRequests(
      fromTop: fromTop,
      fromBottom: fromBottom,
      older: _olderEnd,
      newer: _newerEnd,
    );
    if (!wanted.older && !wanted.newer) return;
    final shown =
        '${widget.messages.first.id}|${widget.messages.last.id}|${overflow.round()}';
    if (shown == _fillAskedFor) return;
    _fillAskedFor = shown;
    if (wanted.older) _requestOlder();
    if (wanted.newer) _requestNewer();
  }

  /// The floating key: back to the latest messages for a detached window,
  /// else straight to the newest message.
  void _onLatestKey(FlareMessageListLatestAction? action) {
    if (_jumpRequested) return;
    _handle._locateRevision++;
    if (action == FlareMessageListLatestAction.jumpToLatest) {
      _jumpRequested = true;
      widget.onJumpToLatest?.call();
    } else {
      _goToNewest();
    }
  }

  /// The two ends of the window (`spec/message-list-paging-vectors.json`):
  /// one rule above and below the timeline.
  FlareMessageListEnd get _olderEnd => FlareMessageListEnd(
    has: widget.hasOlder,
    loading: widget.loadingOlder,
    error: widget.olderError,
    handled: widget.onLoadOlder != null,
  );

  FlareMessageListEnd get _newerEnd => FlareMessageListEnd(
    has: widget.hasNewer,
    loading: widget.loadingNewer,
    error: widget.newerError,
    handled: widget.onLoadNewer != null,
  );
}
