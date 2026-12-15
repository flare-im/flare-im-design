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
  }) {
    final rich = _effectiveRich;
    final inset = _voiceTool
        ? FlareSizes.spacingMd - (_voiceTarget - 34) / 2
        : FlareSizes.spacingMd;
    final vertical = _voiceTool && _voiceTarget == 48
        ? 7.0
        : FlareSizes.spacingSm;
    final panel = _panelContent(m);
    final (hasText, hasLineBreak) = FlareComposerState._rowInputs(
      _controller.text,
    );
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
        panel,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ..._header(m),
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
                    ComposerFieldRow(
                      key: const ValueKey('composer-field-row'),
                      measure: m.wide,
                      hasText: hasText,
                      hasLineBreak: hasLineBreak,
                      keysAtBottom: _expanded,
                      field: _inputField(m, colors, compactDraft: compactDraft),
                      keys: m.wide ? _tools(m) : _resizeTool(m),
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
    Widget? panel,
    Widget editor,
  ) {
    if (!m.mobile) return editor;
    return _ComposerTray(
      keyboard: keyboard,
      panel: _voiceMode ? null : _panel,
      resume: _returnToKeyboard,
      scope: (_controller, widget.conversationKey),
      revision: _panelRevision,
      disabled: widget.disabled || _voiceMode,
      editor: editor,
      content: panel,
    );
  }

  List<Widget> _header(_Metrics m) {
    // Voice replaces the field with its own recording-specific explanation.
    final hint = _sendDisabledReason ?? widget.statusHint?.trim() ?? '';
    final strip = _targetStrip(m);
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
            (_canSend || _controller.text.trim().isNotEmpty) &&
            (widget.onSend != null || widget.onSendRich != null),
        disabledReason: _sendDisabledReason,
        busy: _sending,
        onTap: () {
          _focusNode.unfocus();
          _send();
        },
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
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editor.contextMenuAnchors,
      buttonItems: items,
    );
  }

  KeyEventResult _handleFieldKey(_Metrics m, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_panel != null && event.logicalKey == LogicalKeyboardKey.escape) {
      dismissPanel();
      return KeyEventResult.handled;
    }
    if ((m.wide || FlarePlatform.of(context).capabilities.keyboardShortcut) &&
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
                builder: (minLines) => ExtendedTextField(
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
                  minLines: minLines,
                  maxLines: compactDraft
                      ? 2
                      : _expanded
                      ? 14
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
    );
    return Actions(
      actions: {if (_canPasteImage) PasteTextIntent: _PasteImageAction(_paste)},
      child: field,
    );
  }

  Widget _mentionPanel() {
    final range = _typedMentionRange(_controller.value);
    final query = range == null
        ? ''
        : _controller.text.substring(range.start + 1, range.end).toLowerCase();
    final candidates = _availableMentionCandidates;
    final conversationKey = widget.conversationKey;
    final controller = _controller;
    final picker = FlareMentionPicker(
      candidates: query.isEmpty
          ? candidates
          : candidates.where((candidate) {
              return candidate.name.toLowerCase().contains(query) ||
                  (candidate.detail?.toLowerCase().contains(query) ?? false);
            }).toList(),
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
  // composer unbounded height. Let the picker yield to the measured editor.
  Widget _phoneComposer(
    BuildContext context,
    _Metrics m,
    FlareColors colors,
    MediaQueryData media,
  ) {
    final available = flareOverlayDefaultMaxHeight(context, ratio: 1);
    final height = math.max(0.0, available - FlareSizes.headerHeightMobile);
    final consumed =
        MediaQuery.viewInsetsOf(context).bottom - media.viewInsets.bottom;
    final composer = _composerBand(
      m,
      colors,
      keyboard: math.max(0, consumed),
      compactDraft:
          _panel != null && height < FlareSizes.componentEmojiPanelHeight,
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

/// The two shapes a composer takes, resolved once from the width it is given so
/// build() reads as one composer with values in it rather than two layouts
/// interleaved.
///
/// [wide] follows the same container breakpoint as the Web composer. A wide
/// chat puts the field and compact tools on one flat footer row; a narrower
/// chat keeps full touch targets on a second row.
class _Metrics {
  const _Metrics({
    required this.wide,
    required this.mobile,
    required this.text,
    required this.stripHeight,
    required this.stripInset,
    required this.toolInset,
  });

  /// The phone band's side inset (C1).
  static const double phoneInset = 6;

  final bool wide;
  final bool mobile;
  final EdgeInsets text;
  final double stripHeight;
  final double stripInset;
  final double toolInset;

  factory _Metrics.of(
    double width,
    int keys, {
    required bool mobile,
    required double micExtra,
  }) {
    // The Web kit's FLARE_BREAKPOINT_TABLET_MIN is the same 600px boundary.
    if (width >= FlareSizes.navigationRailMinWidth) {
      return _Metrics(
        wide: true,
        mobile: mobile,
        text: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingLg,
          vertical: FlareSizes.spacing2sm,
        ),
        stripHeight: 32,
        stripInset: 0,
        toolInset: 0,
      );
    }
    // The prototype's phone field: a 16/24 line with 10 above and below, the
    // text 9 in from the band's 6 inset (C2). The keys spread edge to edge
    // inside that inset (C4); seven 44px targets already fill a 320px screen,
    // so the inset gives way first — the targets must not shrink.
    return _Metrics(
      wide: false,
      mobile: mobile,
      text: const EdgeInsets.fromLTRB(
        9,
        FlareSizes.spacing2sm,
        0,
        FlareSizes.spacing2sm,
      ),
      stripHeight: FlareSizes.componentComposerActionWidth,
      stripInset: 6,
      toolInset: ((width - keys * 44.0 - micExtra) / 2).clamp(0.0, phoneInset),
    );
  }
}

/// Why the conversation takes no messages right now, over the field: a
/// warning dot and the reason, announced as a status (Vue
/// `.composer-status-hint`). A phone composer draws it full width, closed by a
/// hairline like the reply strip.
class _ComposerStatusHint extends StatelessWidget {
  const _ComposerStatusHint({required this.text, required this.flush});

  final String text;
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Semantics(
      key: const ValueKey('composer-status-hint'),
      container: true,
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: EdgeInsets.symmetric(
          horizontal: flush ? FlareSizes.spacingLg : FlareSizes.spacingSm,
          vertical: FlareSizes.spacingXs,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.borderPrimary)),
        ),
        child: Row(
          children: [
            Container(
              width: FlareSizes.spacingSm,
              height: FlareSizes.spacingSm,
              decoration: BoxDecoration(
                color: colors.warning,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: FlareSizes.spacingSm),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: colors.warningText,
                  fontSize: FlareSizes.fontSizeSm,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
