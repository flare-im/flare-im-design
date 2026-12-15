part of 'flare_message_list.dart';

extension _MessageListEntry on _FlareMessageListState {
  // Use the same pass that collects IDs for anchoring. Projection rebuilds
  // replace data objects even when none of the visible marks have changed.
  Set<String> _updateMotion(FlareMessageList old) {
    final rows = widget.messages;
    final previous = old.messages;
    final surviving = <String>{};
    var changes = (rows.length - previous.length).abs();
    var append = rows.length == previous.length + 1;
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      surviving.add(row.id);
      if (i >= previous.length || identical(previous[i], row)) continue;
      if (previous[i].id != row.id) append = false;
      if (changes < 2 && _marksChanged(previous[i], row)) changes++;
    }
    final switched =
        old.conversationId != widget.conversationId ||
        old.currentUserId != widget.currentUserId ||
        old.windowId != widget.windowId ||
        old.controller != widget.controller;
    _bulk =
        switched ||
        changes > 1 ||
        old.multiSelectMode != widget.multiSelectMode ||
        _selectionBatch(old.selectedIds, widget.selectedIds);
    final offer = widget.entry;
    final fresh = offer != null && offer.occurrence != _spent;
    if (offer != null) _spent = offer.occurrence;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (offer == null ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        (!fresh && _entry != null && _entry!.rowId != offer.rowId) ||
        switched ||
        _bulk ||
        rows.isEmpty ||
        !_eligible(rows.last, offer.rowId) ||
        !_onScreen ||
        flareReduceMotion(context) ||
        widget.loading ||
        old.loading ||
        old.hasNewer ||
        widget.hasNewer ||
        widget.loadingNewer ||
        widget.multiSelectMode ||
        _jumpRequested ||
        (_controller.hasClients &&
            _controller.position.isScrollingNotifier.value)) {
      _finishEntry();
    } else if (fresh) {
      _finishEntry();
      if (append && surviving.length == rows.length) _startEntry(offer.rowId);
    }
    return surviving;
  }

  bool _eligible(FlareMessageData row, String id) =>
      row.id == id &&
      id.isNotEmpty &&
      widget.currentUserId.isNotEmpty &&
      row.senderId == widget.currentUserId &&
      !row.isRecalled &&
      !row.isDeleted &&
      !row.isEphemeral &&
      !row.edited &&
      row.status != FlareMessageDeliveryStatus.failed &&
      _canLocate(id) &&
      switch (row.content) {
        FlareTextContent() ||
        FlareRichTextContent() ||
        FlareEmojiContent() ||
        FlareStickerContent() ||
        FlareImageContent() ||
        FlareImageGroupContent() ||
        FlareVideoContent() ||
        FlareAudioContent() ||
        FlareFileContent() ||
        FlareLocationContent() ||
        FlareCardContent() ||
        FlareLinkCardContent() => true,
        _ => false,
      };

  void _startEntry(String id) {
    final entry = _entry = FlareMessageEntry(id, this);
    entry.clock.addListener(() {
      if (entry.clock.value < 1 || entry.finished) return;
      // The simulation may request another tick at exactly the duration.
      // Release after this paint, outside the controller's notification.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(_entry, entry)) _finishEntry();
      });
    });
    entry.clock.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(_entry, entry) && !entry.painted) _finishEntry();
    });
  }

  void _finishEntry() {
    final entry = _entry;
    _entry = null;
    entry?.finish();
  }
}

bool _selectionBatch(Set<String> before, Set<String> after) {
  if (identical(before, after)) return false;
  final delta = after.length - before.length;
  return delta.abs() > 1 ||
      !(delta < 0 ? before.containsAll(after) : after.containsAll(before));
}

bool _marksChanged(FlareMessageData a, FlareMessageData b) {
  if (a.id != b.id ||
      a.status != b.status ||
      a.edited != b.edited ||
      a.readSummary != b.readSummary ||
      a.lifecycle?.visualStatus != b.lifecycle?.visualStatus ||
      a.lifecycle?.mutation != b.lifecycle?.mutation ||
      a.lifecycle?.ephemeral != b.lifecycle?.ephemeral ||
      a.reactions.length != b.reactions.length)
    return true;
  for (var i = 0; i < a.reactions.length; i++) {
    final x = a.reactions[i], y = b.reactions[i];
    if (x.emoji != y.emoji ||
        x.reactedBySelf != y.reactedBySelf ||
        x.count != y.count) {
      return true;
    }
  }
  return false;
}
