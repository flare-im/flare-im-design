part of 'flare_message_list.dart';

enum _MessageMenuKind { sheet, pointer, reactions }

/// One long press or secondary click, including the picker it may open.
/// Never hold on to the original message to dispatch an action.
class _MessageMenuTarget extends FlareRouteScope {
  _MessageMenuTarget(
    FlareMessageData message,
    this.picture,
    this.kind,
    this.copyTarget,
  ) : id = message.id,
      sender = message.senderId,
      placeholder = message.content is FlarePlaceholderContent,
      image = _pictureOf(message, picture);

  final String id;
  final String sender;
  final bool placeholder;
  final int? picture;
  final FlareCopyImageTarget? copyTarget;
  final FlareImageContent? image;
  _MessageMenuKind kind;
  Timer? waiting;
  bool asked = false;
  bool resolving = false;
  bool dispatched = false;

  static FlareImageContent? _pictureOf(FlareMessageData message, int? index) =>
      switch (message.content) {
        FlareImageGroupContent(:final images)
            when index != null && index >= 0 && index < images.length =>
          images[index],
        FlareImageContent image => image,
        _ => null,
      };

  bool matches(FlareMessageData message) {
    if (sender != message.senderId ||
        placeholder != (message.content is FlarePlaceholderContent) ||
        message.isEphemeral ||
        message.isRecalled ||
        message.isDeleted ||
        message.isSystem) {
      return false;
    }
    final current = _pictureOf(message, picture);
    if (current == null) return image == null && picture == null;
    return identical(current, image) || image?.sameSourceAs(current) == true;
  }

  @override
  void revoke() {
    waiting?.cancel();
    super.revoke();
  }
}

extension _FlareMessageListMenu on _FlareMessageListState {
  // A normal release is allowed to precede the host's snapshot. A different
  // press, cancellation or movement off the target ends that request.
  Widget _menuGestures(Widget child) => Listener(
    onPointerDown: (event) {
      _cancelWaiting();
      _menuPress = (pointer: event.pointer, position: event.position);
    },
    onPointerMove: (event) {
      final press = _menuPress;
      if (press != null &&
          event.pointer == press.pointer &&
          (event.position - press.position).distance > kTouchSlop) {
        _cancelWaiting();
      }
    },
    onPointerUp: (event) {
      if (_menuPress?.pointer == event.pointer) _menuPress = null;
    },
    onPointerCancel: (event) {
      if (_menuPress?.pointer != event.pointer) return;
      _menuPress = null;
      _cancelWaiting();
    },
    child: child,
  );

  void _cancelWaiting() {
    if (_menuTarget?.waiting != null) _cancelMenu();
  }

  void _cancelMenu() {
    _menuTarget?.revoke();
    _menuTarget = null;
  }

  FlareMessageData? _menuMessage(_MessageMenuTarget target) {
    if (!mounted ||
        target != _menuTarget ||
        target.revoked ||
        widget.menu == null ||
        widget.multiSelectMode ||
        !_onScreen) {
      return null;
    }
    final index = _indexes[target.id];
    if (index == null || !_canLocate(target.id)) return null;
    final message = widget.messages[index];
    return target.matches(message) ? message : null;
  }

  bool _visible(_MessageMenuTarget target) =>
      _visibleAnchor(null, only: target.id) != null;

  /// Before dispatch, re-check current availability for [target]. When the
  /// synchronous snapshot has expired (null) and the host supplies
  /// [FlareMessageMenuSource.readAvailability], re-query authoritative
  /// availability for the current message and conversation without falling back
  /// to the expired snapshot, allowing at most one dispatch per target.
  Future<FlareMessageData?> _resolveAllowed(
    _MessageMenuTarget target,
    String id,
  ) async {
    final menu = widget.menu;
    final message = _menuMessage(target);
    if (menu == null ||
        message == null ||
        target.resolving ||
        target.dispatched ||
        !_visible(target)) {
      return null;
    }
    final strings = FlareStrings.of(context);
    final cached = menu.availability(message);
    if (cached != null) {
      final items = _menuItemsFor(menu, message, cached, strings);
      if (items.any((item) => item.id == id && item.enabled)) {
        target.dispatched = true;
        return message;
      }
      menu.onActionDenied?.call(message, id, cached);
      return null;
    }
    final readAvailability = menu.readAvailability;
    if (readAvailability == null) return null;

    final conversation = widget.conversationId;
    final user = widget.currentUserId;
    final window = widget.windowId;
    target.resolving = true;
    FlareMessageActionAvailability? fresh;
    try {
      fresh = await readAvailability(message);
    } catch (_) {
      fresh = null;
    } finally {
      target.resolving = false;
    }
    if (!mounted ||
        target != _menuTarget ||
        target.revoked ||
        target.dispatched ||
        widget.conversationId != conversation ||
        widget.currentUserId != user ||
        widget.windowId != window) {
      return null;
    }
    final currentMenu = widget.menu;
    final current = _menuMessage(target);
    if (currentMenu == null || current == null || !_visible(target)) {
      return null;
    }
    final currentStrings = FlareStrings.of(context);
    if (fresh == null) {
      currentMenu.onActionDenied?.call(current, id, null);
      return null;
    }
    final items = _menuItemsFor(currentMenu, current, fresh, currentStrings);
    if (items.any((item) => item.id == id && item.enabled)) {
      target.dispatched = true;
      return current;
    }
    currentMenu.onActionDenied?.call(current, id, fresh);
    return null;
  }

  void _openMenuSheet(FlareMessageData message, {int? focusedPicture}) {
    final menu = widget.menu;
    if (menu == null) return;
    _cancelMenu();
    final picture = focusedPicture ?? _pressedPictureOf(message);
    final target = _menuTarget = _MessageMenuTarget(
      message,
      picture,
      _MessageMenuKind.sheet,
      _bodyCopyTarget(message, picture),
    );
    _openPendingSheet(target);
  }

  void _openPendingSheet(_MessageMenuTarget target) {
    final message = _menuMessage(target);
    if (message == null ||
        !_visible(target) ||
        ModalRoute.isCurrentOf(context) == false) {
      _cancelMenu();
      return;
    }
    final menu = widget.menu!;
    final availability = menu.availability(message);
    if (availability == null) {
      if (target.waiting == null) {
        target.waiting = Timer(const Duration(seconds: 5), _cancelWaiting);
        menu.prefetch?.call([message.id]);
      }
      return;
    }
    target.waiting?.cancel();
    target.waiting = null;
    _pointerItems.value = _menuOf(
      menu,
      message,
      FlareStrings.of(context),
    ).items;
    unawaited(_showMenuSheet(menu, message, availability, target));
  }

  Future<void> _showMenuSheet(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareMessageActionAvailability availability,
    _MessageMenuTarget target,
  ) async {
    final picture = target.picture;
    final state = _mediaDownload(message, picture);
    final selection = await FlareMessageActionSheet.show(
      context,
      scope: target,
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
        if (_copyImageEntry(menu, message, target, FlareStrings.of(context))
            case final copy?)
          copy,
        ...menu.extraActionsFor(message),
      ],
      selectedReactions: _ownReactions(message),
    );
    if (!mounted || target != _menuTarget || selection == null) {
      if (target == _menuTarget) _menuTarget = null;
      return;
    }
    final action = selection.actionId;
    final reaction = selection.reaction;
    try {
      final current = await _resolveAllowed(
        target,
        action ?? FlareMessageMenuSource.reactionsEntryId,
      );
      if (!mounted || current == null) return;
      if (action != null) {
        _performMenuAction(current, action, picture, target.copyTarget);
      } else if (reaction != null) {
        _emitReaction(current, reaction);
      }
    } finally {
      if (target == _menuTarget) _menuTarget = null;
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
    FlareCopyImageTarget? copyTarget,
  ) {
    if (actionId == 'copyImage') {
      final source = widget.menu?.imageCopy;
      if (copyTarget != null &&
          copyTarget == _bodyCopyTarget(message, picture) &&
          source?.stateFor(copyTarget) == FlareImageCopyState.available) {
        source!.onCopyImage(copyTarget);
      }
      return;
    }
    if (actionId == 'cancelSave') {
      _mediaDownload(message, picture)?.onCancel?.call();
      return;
    }
    if (message.content case FlareImageGroupContent(
      :final images,
    ) when picture != null && picture < images.length) {
      final handler = switch (actionId) {
        'save' => _mediaAction(FlareMessageIntentAction.mediaDownload),
        'locate' => _mediaAction(FlareMessageIntentAction.mediaReveal),
        _ => null,
      };
      if (handler != null) {
        handler(message, images[picture]);
        return;
      }
    }
    widget.menu?.perform(message, actionId);
  }

  FlareCopyImageTarget? _bodyCopyTarget(
    FlareMessageData message,
    int? picture,
  ) {
    if (message.isRecalled || message.isDeleted || message.isEphemeral) {
      return null;
    }
    final index = switch (message.content) {
      FlareImageContent() => 0,
      FlareImageGroupContent(:final images)
          when picture != null && picture >= 0 && picture < images.length =>
        picture,
      _ => null,
    };
    return index == null
        ? null
        : widget.menu?.imageCopy?.bodyTarget(message.id, index);
  }

  FlareMessageMenuEntry? _copyImageEntry(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    _MessageMenuTarget target,
    FlareStrings strings,
  ) {
    if (menu.hiddenActions.contains('copy') ||
        menu.hiddenActions.contains('copyImage') ||
        target.copyTarget != _bodyCopyTarget(message, target.picture))
      return null;
    final state = menu.imageCopy?.stateFor(target.copyTarget);
    if (state == null || state == FlareImageCopyState.unavailable) return null;
    return FlareMessageMenuEntry(
      id: 'copyImage',
      label: state == FlareImageCopyState.preparing
          ? strings.mediaImageCopyPreparing
          : strings.messageActionCopy,
      icon: 'copy',
      enabled: state == FlareImageCopyState.available,
    );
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
  ({List<FlareMessageMenuEntry>? entries, List<FlareActionItem> items}) _menuOf(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareStrings strings,
  ) {
    final availability = menu.availability(message);
    return _menuEntriesAndItemsFor(menu, message, availability, strings);
  }

  List<FlareActionItem> _menuItemsFor(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareMessageActionAvailability? availability,
    FlareStrings strings,
  ) => _menuEntriesAndItemsFor(menu, message, availability, strings).items;

  ({List<FlareMessageMenuEntry>? entries, List<FlareActionItem> items})
  _menuEntriesAndItemsFor(
    FlareMessageMenuSource menu,
    FlareMessageData message,
    FlareMessageActionAvailability? availability,
    FlareStrings strings,
  ) {
    final picture = _menuTarget?.picture;
    final state = _mediaDownload(message, picture);
    final entries = availability == null
        ? null
        : messageMenuEntries(
            availability,
            strings,
            hidden: {...menu.hiddenActions, ..._albumHidden(message, picture)},
            extra: menu.extraActionsFor(message),
            content: message.content,
            saved: state?.isSaved ?? false,
            compact: flareCapabilitiesOf(context).bottomSheet,
          );
    final target = _menuTarget;
    final copy = target == null
        ? null
        : _copyImageEntry(menu, message, target, strings);
    if (entries != null && copy != null) {
      entries.removeWhere((entry) => entry.id == 'copyImage');
      entries.add(copy);
    }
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
            _allows(FlareMessageIntentAction.react) &&
            availability?.canReact == true,
      ),
    );
  }

  /// Escape from reactions goes back to the original anchor with a fresh
  /// snapshot, keeping one revocation scope across both routes.
  void _openPointerMenu(
    FlareMessageData message,
    Offset position,
    FlareAvatarPlacement side,
  ) {
    _cancelMenu();
    final target = _menuTarget = _MessageMenuTarget(
      message,
      _pressedPictureOf(message),
      _MessageMenuKind.pointer,
      _bodyCopyTarget(message, _pressedPictureOf(message)),
    );
    final row = _rowKeys[message.id]?.currentContext?.findRenderObject();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // A point aligns the menu's start edge. A trailing row anchors its end
    // edge at the pointer, using the row's logical start as the other edge.
    final start = side == FlareAvatarPlacement.trailing && row is RenderBox
        ? row.localToGlobal(Offset(rtl ? row.size.width : 0, 0)).dx
        : position.dx;
    final anchor = Rect.fromPoints(Offset(start, position.dy), position);
    unawaited(_showPointerMenu(target, anchor));
  }

  Future<void> _showPointerMenu(_MessageMenuTarget target, Rect anchor) async {
    try {
      while (true) {
        final message = _menuMessage(target);
        if (message == null || !_visible(target)) return;
        final menu = widget.menu!;
        final strings = FlareStrings.of(context);
        final (:entries, :items) = _menuOf(menu, message, strings);
        target.kind = _MessageMenuKind.pointer;
        target.asked = entries == null;
        if (target.asked) menu.prefetch?.call([message.id]);
        _pointerItems.value = items;
        final picked = await FlareActionMenu.show(
          context,
          scope: target,
          label: strings.messageActionSheetLabel,
          anchor: anchor,
          presentation: FlareActionMenuPresentation.anchored,
          items: items,
          updates: _pointerItems,
          width: FlareSizes.componentMessageContextMenuWidth,
        );
        if (!mounted || picked == null) return;
        final current = await _resolveAllowed(target, picked);
        if (!mounted || current == null) return;
        if (picked != FlareMessageMenuSource.reactionsEntryId) {
          _performMenuAction(
            current,
            picked,
            target.picture,
            target.copyTarget,
          );
          return;
        }
        // Picking the reactions submenu opens the picker; reset dispatched so
        // the final emoji selection runs through the same single-dispatch gate.
        target.dispatched = false;
        target.kind = _MessageMenuKind.reactions;
        final emoji = await FlareMessageReactionPicker.show(
          context,
          submenu: true,
          scope: target,
          anchor: anchor,
          selected: _ownReactions(current),
        );
        if (!mounted || emoji == null) return;
        if (emoji == FlareMessageReactionPicker.escaped) continue;
        final allowed = await _resolveAllowed(target, picked);
        if (!mounted || allowed == null) return;
        _emitReaction(allowed, emoji);
        return;
      }
    } finally {
      if (target == _menuTarget) _menuTarget = null;
    }
  }

  /// Only the anchored menu can refresh its entries in place. A sheet or
  /// picker with revoked actions must close.
  void _onImageCopyUpdate() => _refreshMenu(widget);

  void _refreshMenu(FlareMessageList previous) {
    final target = _menuTarget;
    if (target == null) return;
    final message = _menuMessage(target);
    if (previous.conversationId != widget.conversationId ||
        previous.currentUserId != widget.currentUserId ||
        previous.windowId != widget.windowId ||
        previous.alignment != widget.alignment ||
        message == null ||
        target.copyTarget != _bodyCopyTarget(message, target.picture)) {
      _cancelMenu();
      return;
    }
    final menu = widget.menu!;
    if (target.resolving) return;
    if (target.waiting == null) {
      final (:entries, :items) = _menuOf(
        menu,
        message,
        FlareStrings.of(context),
      );
      switch (target.kind) {
        case _MessageMenuKind.sheet:
          // A host with authoritative selection-time recheck may expire its
          // synchronous snapshot (entries == null) while the sheet stays open;
          // keep the sheet alive for the same valid row and recheck on tap.
          if (entries == null && menu.readAvailability != null) break;
          if (!listEquals(items, _pointerItems.value)) _cancelMenu();
        case _MessageMenuKind.reactions:
          if (menu.availability(message) == null &&
              menu.readAvailability != null &&
              _allows(FlareMessageIntentAction.react)) {
            break;
          }
          if (menu.availability(message)?.canReact != true ||
              !_allows(FlareMessageIntentAction.react))
            _cancelMenu();
        case _MessageMenuKind.pointer:
          if (entries == null && !target.asked) _requestPrefetch(message.id);
          target.asked = entries == null;
      }
    }
    // Re-check after layout: the row may have moved or been recycled.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || target != _menuTarget) return;
      final current = _menuMessage(target);
      if (current == null || !_visible(target)) {
        _cancelMenu();
      } else if (target.waiting != null) {
        _openPendingSheet(target);
      } else if (target.kind == _MessageMenuKind.pointer) {
        final items = _menuOf(
          widget.menu!,
          current,
          FlareStrings.of(context),
        ).items;
        if (!listEquals(items, _pointerItems.value))
          _pointerItems.value = items;
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }
}
