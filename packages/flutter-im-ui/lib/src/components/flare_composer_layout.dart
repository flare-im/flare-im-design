part of 'flare_composer.dart';

class _PasteImageAction extends Action<PasteTextIntent> {
  _PasteImageAction(this.paste);

  final Future<void> Function(VoidCallback) paste;

  @override
  Object? invoke(PasteTextIntent intent) {
    final editor = callingAction;
    return paste(() => editor?.invoke(intent));
  }
}

// The composer layout: tool keys, the input field, inline panels, the width
// metrics and the status hint over the field.
extension _FlareComposerLayout on FlareComposerState {
  String? get _sendDisabledReason {
    final hint = widget.statusHint?.trim() ?? '';
    if (widget.disabled && hint.isNotEmpty) return hint;
    return widget.sendBlocked ? FlareComposerStrings.of(context).offline : null;
  }

  Widget _composerBand(
    _Metrics m,
    FlareColors colors, {
    bool compactDraft = false,
    double keyboard = 0,
    double? maxHeight,
  }) {
    final rich = _effectiveRich;
    final inset = m.tight
        ? FlareSizes.spacingSm
        : _voiceTool
        ? FlareSizes.spacingMd - (_voiceTarget - 34) / 2
        : FlareSizes.spacingMd;
    final vertical = m.tight
        ? FlareSizes.spacing3xs
        : _voiceTool && _voiceTarget == 48
        ? 7.0
        : FlareSizes.spacingSm;
    final verticalChrome =
        1.0 + (m.wide ? (rich ? vertical : vertical * 2) : FlareSizes.spacingXs);
    final editorMaxHeight = maxHeight == null
        ? null
        : math.max(0.0, maxHeight - verticalChrome);
    final panel = _panelContent(m);
    final (hasText, hasLineBreak) = FlareComposerState._rowInputs(
      _controller.text,
    );
    final hasTarget = widget.editing || widget.replyTo != null;
    final inlineTargetWidth = m.tight && hasTarget && !_voiceMode
        ? (m.width - inset * 2 - _keyCount * 34.0 - 96.0).clamp(0.0, 156.0)
        : 0.0;
    final useInlineTarget = inlineTargetWidth >= 72.0;
    return Container(
      decoration: BoxDecoration(
        // White on every width, as the prototype draws it (C1).
        color: colors.bgPrimary,
        // The one line between the composer and the timeline, as on
        // every kit (Vue `--flare-component-composer-border`): the
        // timeline is the same bg.primary as the band, so without it the
        // field reads as part of the thread.
        border: Border(top: BorderSide(color: colors.borderPrimary)),
      ),
      // Focus redraws that line over the band, so the composer's size
      // never changes (P6-2): a pointer only strengthens it, Tab draws
      // the brand edge. Never null: a Container that gains one wraps
      // its child anew, which would remount the field.
      foregroundDecoration: BoxDecoration(
        border: switch (_focusEdge) {
          _FocusEdge.idle => null,
          _FocusEdge.pointer => Border(
            top: BorderSide(color: colors.borderHover),
          ),
          _FocusEdge.keyboard => Border(
            top: BorderSide(
              color: colors.primary,
              width: FlareSizes.componentFocusRingWidth,
            ),
          ),
        },
      ),
      padding: m.wide
          ? EdgeInsets.fromLTRB(inset, rich ? 0 : vertical, inset, vertical)
          // The prototype's phone band: 4 above, nothing below (C1).
          : const EdgeInsets.only(top: FlareSizes.spacingXs),
      child: _bandWithPanel(
        m,
        keyboard,
        editorMaxHeight,
        panel,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ..._header(m, hideTarget: useInlineTarget),
            if (_voiceMode)
              _draftBar(_voice!)
            else ...[
              if (!m.mobile && panel != null) panel,
              Container(
                key: const ValueKey('composer-editor'),
                // Never null (see foregroundDecoration above).
                margin: EdgeInsets.symmetric(
                  horizontal: m.wide ? 0 : _Metrics.phoneInset,
                ),
                color: colors.bgPrimary,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (rich) _formatBar(m, colors),
                    Row(
                      children: [
                        if (useInlineTarget) _inlineTargetPill(inlineTargetWidth),
                        Expanded(
                          child: ComposerFieldRow(
                            key: const ValueKey('composer-field-row'),
                            measure: m.wide && !m.tight,
                            hasText: hasText,
                            hasLineBreak: hasLineBreak,
                            keysAtBottom: _expanded && !m.tight,
                            field: _inputField(
                              m,
                              colors,
                              compactDraft: compactDraft,
                            ),
                            keys: m.wide ? _tools(m) : _resizeTool(m),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!m.wide) _tools(m),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bandWithPanel(
    _Metrics m,
    double keyboard,
    double? editorMaxHeight,
    Widget? panel,
    Widget editor,
  ) {
    if (!m.mobile) return editor;
    return _ComposerTray(
      keyboard: keyboard,
      maxHeight: editorMaxHeight,
      panel: _voiceMode ? null : _panel,
      resume: _returnToKeyboard,
      scope: (_controller, widget.conversationKey),
      revision: _panelRevision,
      disabled: widget.disabled || _voiceMode,
      editor: editor,
      content: panel,
    );
  }

  Widget _inlineTargetPill(double maxWidth) {
    final strings = FlareStrings.of(context);
    if (widget.editing) {
      return _CompactTargetPill(
        maxWidth: maxWidth,
        label: strings.composerEditingMessage,
        senderName: '',
        summary: (widget.editPreview?.trim().isNotEmpty ?? false)
            ? widget.editPreview!.trim()
            : _controller.text.trim(),
        cancelLabel: strings.composerCancelEdit,
        onCancel: widget.onClearEdit,
        focusGroupId: _focusNode,
      );
    }
    final reply = widget.replyTo!;
    return _CompactTargetPill(
      maxWidth: maxWidth,
      label: _replyLabel,
      senderName: flareQuoteSenderText(reply, strings),
      summary: reply.summary,
      cancelLabel: strings.cancelReply,
      onCancel: widget.onCancelReply,
      focusGroupId: _focusNode,
    );
  }

  List<Widget> _header(_Metrics m, {bool hideTarget = false}) {
    // Voice replaces the field with its own recording-specific explanation.
    final hint = _sendDisabledReason ?? widget.statusHint?.trim() ?? '';
    final strip = hideTarget ? null : _targetStrip(m);
    final reply = widget.replyTo;
    final animate =
        !widget.disabled &&
        !flareReduceMotion(context) &&
        TickerMode.valuesOf(context).enabled &&
        View.of(context).viewInsets.bottom == 0;
    return [
      if (!_voiceMode && hint.isNotEmpty)
        _ComposerStatusHint(text: hint, flush: !m.wide),
      if (!animate)
        strip ?? const SizedBox.shrink()
      else
        AnimatedSize(
          // Drop a pending resize on keyboard hand-off or preference changes.
          key: ValueKey((
            widget.conversationKey,
            m.wide,
            MediaQuery.sizeOf(context),
            MediaQuery.textScalerOf(context),
            Localizations.localeOf(context),
          )),
          alignment: Alignment.bottomCenter,
          duration: strip == null ? FlareMotion.fast : FlareMotion.normal,
          curve: strip == null
              ? FlareMotion.fastCurve.flipped
              : FlareMotion.normalCurve,
          child: strip == null
              ? const SizedBox(width: double.infinity)
              : FlareContentTransition(
                  changeKey: widget.editing
                      ? (widget.controller, widget.editPreview)
                      : reply!.messageId ?? (reply.senderName, reply.summary),
                  motion: FlareContentMotion.peer,
                  child: strip,
                ),
        ),
    ];
  }

  FlareComposerReplyStrip? _targetStrip(_Metrics m) {
    final strings = FlareStrings.of(context);
    if (widget.editing) {
      return FlareComposerReplyStrip(
        key: const ValueKey('composer-edit-strip'),
        label: strings.composerEditingMessage,
        senderName: '',
        summary: (widget.editPreview?.trim().isNotEmpty ?? false)
            ? widget.editPreview!.trim()
            : _controller.text.trim(),
        cancelLabel: strings.composerCancelEdit,
        onCancel: widget.onClearEdit,
        flush: !m.wide,
      );
    }
    final reply = widget.replyTo;
    if (reply == null) return null;
    return FlareComposerReplyStrip(
      label: _replyLabel,
      senderName: flareQuoteSenderText(reply, strings),
      summary: reply.summary,
      onCancel: widget.onCancelReply,
      flush: !m.wide,
    );
  }

  Widget _tool(
    String icon,
    String label,
    VoidCallback? action, {
    bool active = false,
    bool expandable = false,
    Color? activeColor,
    String? disabledReason,
    bool compact = false,
    FocusNode? focusNode,
  }) {
    final colors = FlareColors.of(context);
    // On a desktop the key of the open panel takes the prototype's soft fill
    // behind a mute glyph (D3); a phone tints the glyph instead.
    final filled = active && compact;
    final disabled = widget.disabled || disabledReason != null;
    return IconButton(
      focusNode: focusNode,
      tooltip: label,
      onPressed: disabled ? null : action,
      iconSize: flareControlIconSize(context, compact: compact),
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(
        width: compact ? 34 : FlareSizes.componentComposerActionWidth,
        height: compact ? 36 : FlareSizes.componentComposerActionWidth,
      ),
      style: IconButton.styleFrom(
        backgroundColor: !filled
            ? Colors.transparent
            : activeColor == null
            ? colors.bgHover
            : colors.bgSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(
          compact ? 34 : FlareSizes.componentComposerActionWidth,
          compact ? 36 : FlareSizes.componentComposerActionWidth,
        ),
        maximumSize: Size(compact ? 34 : 44, compact ? 36 : 44),
      ),
      icon: Semantics(
        hint: disabledReason,
        expanded: expandable ? active : null,
        child: FlareIcon.themed(
          icon,
          color: disabled
              ? colors.textDisabled
              : activeColor ??
                    (active && !compact
                        ? colors.primary
                        : colors.textSecondary),
        ),
      ),
    );
  }

  // The same ordered tools live beside the field on a wide chat and on their
  // own touch-friendly row below it everywhere else.
  Widget _tools(_Metrics m) {
    final s = FlareStrings.of(context);
    final keys = <Widget>[
      if (m.wide) _resizeTool(m),
      if (_allowsTool('emoji'))
        _tool(
          'emoji',
          s.composerEmoji,
          () => _onEmoji(m),
          active: _panel == _ComposerPanel.emoji,
          compact: m.wide,
          focusNode: _emojiTrigger,
        ),
      if (widget.enableMentions && _allowsTool('mention'))
        _tool(
          'mention',
          s.composerMention,
          () => _onMention(m),
          expandable: true,
          active: _panel == _ComposerPanel.mention,
          compact: m.wide,
        ),
      if (_voiceTool) _micKey(m, s),
      if (_allowsTool('image'))
        _tool(
          'image',
          s.actionImage,
          _openImage,
          disabledReason: _sendDisabledReason,
          compact: m.wide,
        ),
      if (_richTool)
        _tool(
          'rich-text',
          s.composerRichText,
          _toggleRichMode,
          active: _effectiveRich,
          compact: m.wide,
        ),
      // Open, the key turns into ×, still mute (C8); a desktop fills it (D3).
      if (_plusShown)
        _tool(
          _panel == _ComposerPanel.more ? 'close' : 'add',
          s.composerMore,
          () => _onPlus(m),
          disabledReason: _hasActionPanel ? null : _sendDisabledReason,
          active: m.wide && _panel == _ComposerPanel.more,
          compact: m.wide,
          focusNode: _moreTrigger,
        ),
      FlareComposerSendButton(
        active:
            !widget.disabled &&
            !widget.sendBlocked &&
            !_isComposing(_controller.value) &&
            (_canSend || _controller.text.trim().isNotEmpty) &&
            (widget.onSend != null || widget.onSendRich != null),
        disabledReason: _sendDisabledReason,
        busy: _sending,
        onTap: _send,
        compact: m.wide,
        label: widget.editing ? s.composerSaveEdit : null,
      ),
    ];
    return TapRegion(
      groupId: _focusNode,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: m.toolInset),
        child: Row(
          // Beside or under a wide field the keys take only their own width.
          mainAxisSize: m.wide ? MainAxisSize.min : MainAxisSize.max,
          // Spread across the band when there are keys; the send key alone
          // sits at the end, not at the start.
          mainAxisAlignment: m.wide || keys.length == 1
              ? MainAxisAlignment.end
              : MainAxisAlignment.spaceBetween,
          children: keys,
        ),
      ),
    );
  }

  Widget _resizeTool(_Metrics m) {
    final colors = FlareColors.of(context);
    final label = _expanded
        ? FlareStrings.of(context).composerCollapseInput
        : FlareStrings.of(context).composerExpandInput;
    return IconButton(
      key: const ValueKey('composer-resize-action'),
      tooltip: label,
      onPressed: widget.disabled ? null : _toggleExpanded,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(
        width: m.wide ? 34 : FlareSizes.componentComposerActionWidth,
        height: m.wide ? 36 : FlareSizes.componentComposerActionWidth,
      ),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(
          m.wide ? 34 : FlareSizes.componentComposerActionWidth,
          m.wide ? 36 : FlareSizes.componentComposerActionWidth,
        ),
        maximumSize: Size(m.wide ? 34 : 44, m.wide ? 36 : 44),
      ),
      color: _expanded ? colors.primary : colors.textSecondary,
      disabledColor: colors.textDisabled,
      icon: FlareIcon.themed(
        _expanded ? 'collapse' : 'expand',
        key: const ValueKey('composer-resize-glyph'),
        size: flareControlIconSize(context, compact: m.wide),
      ),
    );
  }

  /// Emoji, mention, [voice], image, rich text, more, send.
  int get _keyCount =>
      1 +
      ['emoji', 'image'].where(_allowsTool).length +
      (_richTool ? 1 : 0) +
      (_plusShown ? 1 : 0) +
      (_voiceTool ? 1 : 0) +
      (widget.enableMentions && _allowsTool('mention') ? 1 : 0);

  bool get _canPasteImage =>
      widget.onPasteImage != null &&
      !widget.disabled &&
      !widget.editing &&
      !widget.sendBlocked &&
      _allowsTool('image');

  Future<void> _paste(VoidCallback pasteText) async {
    final controller = _controller;
    final conversation = widget.conversationKey;
    if (_canPasteImage && await widget.onPasteImage!()) return;
    if (mounted &&
        !widget.disabled &&
        _focusNode.hasFocus &&
        _controller == controller &&
        widget.conversationKey == conversation) {
      pasteText();
    }
  }

  Widget _editMenu(BuildContext context, ExtendedEditableTextState editor) {
    final items = editor.contextMenuButtonItems;
    if (_canPasteImage) {
      final index = items.indexWhere(
        (item) => item.type == ContextMenuButtonType.paste,
      );
      final paste = ContextMenuButtonItem(
        type: ContextMenuButtonType.paste,
        onPressed: () {
          editor.hideToolbar();
          unawaited(
            _paste(() => editor.pasteText(SelectionChangedCause.toolbar)),
          );
        },
      );
      if (index == -1) {
        // Flutter checks for text only. An image may still be available.
        items.add(paste);
      } else {
        items[index] = paste;
      }
    }
    // The overlay toolbar is part of the editor's tap region.
    return TextFieldTapRegion(
      groupId: _focusNode,
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: editor.contextMenuAnchors,
        buttonItems: items,
      ),
    );
  }

  KeyEventResult _handleFieldKey(_Metrics m, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_panel != null && event.logicalKey == LogicalKeyboardKey.escape) {
      dismissPanel();
      return KeyEventResult.handled;
    }
    if (((m.wide && !m.tight) ||
            FlarePlatform.of(context).capabilities.keyboardShortcut) &&
        _shouldSubmit(event)) {
      _send();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _inputField(
    _Metrics m,
    FlareColors colors, {
    required bool compactDraft,
  }) {
    final inline = _effectiveRich
        ? _formatting.inlineStyles
        : const <RichComposerInlineStyle>{};
    final singleLineHeight =
        MediaQuery.textScalerOf(context).scale(FlareSizes.fontSize2xl) *
        FlareSizes.lineHeightNormal;
    final field = Padding(
      padding: m.text,
      child: Focus(
        // Only sees the field's keys; Tab goes straight to the field (P6-2).
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) => _handleFieldKey(m, event),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          // Dismiss after the tap reaches its target. Changing the keyboard
          // inset on pointer down can move a toolbar button before it is tapped.
          child: TapRegion(
            groupId: _focusNode,
            onTapUpOutside: (_) {
              _focusNode.unfocus();
              dismissPanel();
            },
            child: Listener(
              onPointerDown: _fieldPointerDown,
              child: ComposerDraftSpace(
                target: _resizeTarget,
                compact: compactDraft,
                builder: (minLines) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: m.tight ? singleLineHeight : double.infinity,
                  ),
                  child: ExtendedTextField(
                    // Re-keying when the catalog loads loses the first keystroke.
                    // The span builder repaints restored `[key]` drafts in place.
                    key: const ValueKey('composer-input'),
                    extendedContextMenuBuilder: _editMenu,
                    specialTextSpanBuilder: FlareComposerEmojiSpanBuilder(
                      delegate: widget.specialTextSpanBuilder,
                      locale: Localizations.localeOf(context).toLanguageTag(),
                    ),
                    controller: _controller,
                    focusNode: _focusNode,
                    groupId: _focusNode,
                    onTap: _resumeEditing,
                    onTapAlwaysCalled: true,
                    onTapOutside: (_) {},
                    enabled: !widget.disabled,
                    keyboardType: TextInputType.multiline,
                    minLines: minLines,
                    maxLines: _expanded
                        ? 14
                        : compactDraft && !m.tight
                        ? 2
                        : 6,
                  maxLength: widget.maxLength,
                  textInputAction: TextInputAction.newline,
                  onSubmitted: (_) => _send(),
                  buildCounter:
                      (
                        _, {
                        required currentLength,
                        maxLength,
                        required isFocused,
                      }) => null,
                  style: TextStyle(
                    color: inline.contains(RichComposerInlineStyle.link)
                        ? colors.primary
                        : colors.textPrimary,
                    fontSize: FlareSizes.fontSize2xl,
                    height: FlareSizes.lineHeightNormal,
                    fontWeight: inline.contains(RichComposerInlineStyle.bold)
                        ? FontWeight.bold
                        : FontWeight.normal,
                    fontStyle: inline.contains(RichComposerInlineStyle.italic)
                        ? FontStyle.italic
                        : FontStyle.normal,
                    decoration:
                        inline.contains(RichComposerInlineStyle.strike) ||
                            inline.contains(
                              RichComposerInlineStyle.underline,
                            ) ||
                            inline.contains(RichComposerInlineStyle.link)
                        ? TextDecoration.combine([
                            if (inline.contains(RichComposerInlineStyle.strike))
                              TextDecoration.lineThrough,
                            if (inline.contains(
                                  RichComposerInlineStyle.underline,
                                ) ||
                                inline.contains(RichComposerInlineStyle.link))
                              TextDecoration.underline,
                          ])
                        : null,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: _placeholder,
                    hintStyle: TextStyle(color: colors.textSecondary),
                    // The field row measures the text alone, not the hint.
                    maintainHintSize: false,
                  ),
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Actions(
      actions: {if (_canPasteImage) PasteTextIntent: _PasteImageAction(_paste)},
      child: field,
    );
  }

  Widget _mentionPanel() {
    final range = _typedMentionRange(_controller.value);
    final conversationKey = widget.conversationKey;
    final controller = _controller;
    final picker = FlareMentionPicker(
      candidates: _availableMentionCandidates,
      editorQuery: range == null || _phone
          ? null
          : controller.text.substring(range.start + 1, range.end),
      framed: false,
      docked: _phone,
      onClose: dismissPanel,
      onSelect: (candidate) {
        if (mounted &&
            widget.conversationKey == conversationKey &&
            identical(_controller, controller)) {
          _selectMention(candidate);
        }
      },
    );
    return picker;
  }

  /// The panel drawn in the composer itself: the mention list, and on a phone
  /// the emoji and "+" panels below the tools. A desktop opens those two as
  /// popovers at their keys instead ([_openPopover]).
  Widget? _panelContent(_Metrics m) {
    final content = switch (_panel) {
      _ComposerPanel.mention => _mentionPanel(),
      final panel? when m.mobile => _inlinePanel(panel),
      _ => null,
    };
    if (content == null) return null;
    final panel = TapRegion(groupId: _focusNode, child: content);
    if (!m.mobile) return panel;
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) dismissPanel();
      },
      child: panel,
    );
  }

  // Scaffold consumes the keyboard inset and its chat column gives the
  // composer unbounded height. Let the picker yield to the measured editor,
  // and collapse to a compact single-row bar when short landscape IME heights
  // cannot fit the 2-row phone band alongside the message list.
  Widget _phoneComposer(
    BuildContext context,
    double width,
    bool mobile,
    FlareColors colors,
    MediaQueryData media,
  ) {
    final available = flareOverlayDefaultMaxHeight(context, ratio: 1);
    final windowWidth = MediaQuery.sizeOf(context).width;
    final headerHeight = windowWidth < FlareSizes.navigationRailMinWidth
        ? FlareSizes.headerHeightMobile
        : FlareSizes.headerHeight;
    final height = math.max(0.0, available - headerHeight);
    final consumed = math.max(
      0.0,
      MediaQuery.viewInsetsOf(context).bottom - media.viewInsets.bottom,
    );
    final tight =
        height < 93.0 ||
        (consumed > 0 &&
            windowWidth >= FlareSizes.navigationRailMinWidth &&
            height < 128.0);
    final m = _Metrics.of(
      width,
      _keyCount,
      micExtra: _voiceTool ? _voiceTarget - 44 : 0,
      mobile: mobile,
      tight: tight,
    );
    _phone = m.mobile && !m.wide;
    final composer = _composerBand(
      m,
      colors,
      keyboard: consumed,
      maxHeight: height,
      compactDraft:
          tight ||
          (_panel != null && height < FlareSizes.componentEmojiPanelHeight),
    );
    return MediaQuery(
      data: media,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: height),
        child: Theme.of(context).platform == TargetPlatform.iOS
            ? Stack(
                fit: StackFit.passthrough,
                children: [composer, if (_panel != null) _backEdge(context)],
              )
            : composer,
      ),
    );
  }

  // PopScope disables Cupertino's route swipe. Outside the composer the
  // existing tap region dismisses the picker, including on an edge swipe.
  Widget _backEdge(BuildContext context) {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    return PositionedDirectional(
      start: 0,
      top: 0,
      bottom: 0,
      width: 20,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: (drag) {
          if (ltr ? drag.delta.dx > 0 : drag.delta.dx < 0) dismissPanel();
        },
      ),
    );
  }
}
