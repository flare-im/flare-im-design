import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:extended_text_field/extended_text_field.dart';
import 'flare_inline_voice.dart';
import 'flare_mention_picker.dart';
import '../emoji_sticker/flare_composer_emoji_span_builder.dart';
import '../emoji_sticker/flare_emoji_sticker_catalog.dart';
import '../emoji_sticker/flare_emoji_sticker_picker.dart';
import 'composer/composer_field_row.dart';
import 'composer/rich_text_composer_formatter.dart';

import '../strings/flare_composer_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_action_menu.dart';
import 'flare_overlay.dart'
    show flareOverlayDefaultMaxHeight, flareOverlayScopes;
import 'composer/flare_composer_action_panel.dart';
import 'composer/flare_composer_parts.dart';
import '../models/directory_data.dart' show FlareMentionCandidate;
import '../models/emoji_recent.dart';
import '../models/form_behavior.dart';
import '../models/display_name.dart' show flareQuoteSenderText;
import '../models/message_data.dart' show FlareReplyTarget;
import '../platform/flare_platform.dart';

export 'composer/flare_composer_action_panel.dart';
export 'composer/flare_composer_parts.dart';
export 'composer/flare_voice_hold_button.dart';
export '../models/message_data.dart' show FlareReplyTarget;

part 'composer/flare_composer_controller.dart';
part 'flare_composer_format_bar.dart';
part 'flare_composer_layout.dart';
part 'flare_composer_panels.dart';

enum FlareComposerSubmitMode { enter, modifierEnter }

enum _ComposerPanel { emoji, mention, more }

/// The message input — the **complete, ready-to-use** composer, assembled from
/// composable parts (voice / attach panel / emoji / send / reply strip). Spec:
/// Composer/Composer (`FlareComposer`). [onSend] reports whether the send was
/// accepted; the text and the reply clear only then. The host owns local echo
/// and persistence.
///
/// Free composition: the parts are exported (`FlareVoiceHoldButton`,
/// `FlareComposerActionPanel`, `FlareComposerIconButton`, `FlareComposerSendButton`,
/// `FlareComposerReplyStrip`) so a product can build its own bar instead.
class FlareComposer extends StatefulWidget {
  const FlareComposer({
    super.key,
    this.conversationKey = '',
    this.specialTextSpanBuilder,
    this.controller,
    this.focusNode,
    this.onSendRich,
    this.onImage,
    this.onPasteImage,
    this.rich = false,
    this.placeholder,
    this.disabled = false,
    this.replyTo,
    this.maxLength,
    this.onSend,
    this.onAttach,
    this.onEmoji,
    this.onSendSticker,
    this.onTyping,
    this.onCancelReply,
    this.actions,
    this.capabilities = const FlareComposerCapabilities(),
    this.onAction,
    this.actionPanelLoading = false,
    this.onActionsOpen,
    this.replyLabel,
    this.enableVoice = false,
    this.voiceLabel,
    this.voiceRecordingLabel,
    this.voiceCancelLabel,
    this.onVoiceSend,
    this.onVoiceStart,
    this.onVoiceEnd,
    this.onVoiceCancel,
    this.desktopSubmitMode = FlareComposerSubmitMode.enter,
    this.mentionCandidates = const [],
    this.enableMentions = true,
    this.editing = false,
    this.editPreview,
    this.onClearEdit,
    this.statusHint,
    this.sendBlocked = false,
    this.recentEmoji = const [],
    this.onRecentEmojiChange,
  });

  final String conversationKey;
  final SpecialTextSpanBuilder? specialTextSpanBuilder;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSendRich;
  final VoidCallback? onImage;
  /// Read an image only on explicit paste. Return false for normal text paste.
  final Future<bool> Function()? onPasteImage;
  final bool rich;

  /// Copy for the inline reply strip and the hold-to-talk button. Defaults are
  /// Chinese; hosts localize by passing their own.
  final String? replyLabel;
  final String? voiceLabel;
  final String? voiceRecordingLabel;
  final String? voiceCancelLabel;
  final String? placeholder;
  final bool disabled;
  final FlareReplyTarget? replyTo;
  final int? maxLength;

  /// Sends [text] and answers whether it went out. The field clears — and
  /// [onCancelReply] drops the reply — only on true. While a returned Future
  /// is pending the send key shows busy and repeat sends are ignored; false
  /// or a thrown error keeps the text for another try.
  final FutureOr<bool> Function(String text)? onSend;
  final VoidCallback? onAttach;
  final VoidCallback? onEmoji;
  final void Function(String packageId, String stickerId)? onSendSticker;
  final ValueChanged<String>? onTyping;
  final VoidCallback? onCancelReply;

  /// When provided, the "+" button toggles an inline action panel (下方功能区)
  /// with these actions; otherwise "+" calls [onAttach].
  final List<FlareComposerAction>? actions;
  final FlareComposerCapabilities capabilities;
  final void Function(FlareComposerAction action)? onAction;

  /// The plugin items of [actions] are still loading: the panel opens at
  /// once with skeleton squares in their place
  /// ([FlareComposerActionPanel.loading], docs/plugin-experience.md §4.1).
  final bool actionPanelLoading;

  /// Called when the user opens the optional actions panel.
  final VoidCallback? onActionsOpen;

  /// Show the voice (按住说话) toggle.
  final bool enableVoice;
  final Future<bool> Function(String path, int durationMs)? onVoiceSend;
  final VoidCallback? onVoiceStart;
  final VoidCallback? onVoiceEnd;
  final VoidCallback? onVoiceCancel;
  final FlareComposerSubmitMode desktopSubmitMode;

  /// Members to mention. Typing "@" at the start of a word, or the mention
  /// tool, opens a [FlareMentionPicker] over them. On phones it replaces the
  /// keyboard in the emoji slot. A pick writes "@name " and resumes editing.
  /// Empty, both only put in "@".
  final List<FlareMentionCandidate> mentionCandidates;

  /// Whether this conversation supports mentions. Pass false for 1:1 chats so
  /// the desktop tool row matches Web instead of showing an inert `@` action.
  /// A group may keep this true while its roster is still loading.
  final bool enableMentions;

  /// While editing, the strip shows [editPreview] and the send key saves.
  /// [onSend] receives the exact input, including significant whitespace in
  /// rich source. The host owns its format and restores the draft on success.
  final bool editing;
  final String? editPreview;

  /// The editing strip's close control (the Vue kit's `clear-edit`): the host
  /// ends the edit and puts back what the field held before it.
  final VoidCallback? onClearEdit;

  /// Why the conversation takes no messages right now (removed from a group,
  /// muted, read-only), drawn as a status line over the field (the Vue kit's
  /// `statusHint`). Pair it with [disabled]; empty or null draws nothing.
  final String? statusHint;

  /// Offline, keep editing, emoji, mentions and local voice recording available.
  /// Explain why sending, attachments, stickers and "+" actions have to wait.
  final bool sendBlocked;

  /// The person's recently used emoji keys, most recent first (P6-3). The host
  /// stores them per app and account on this device; the emoji panel reads
  /// them each time it opens.
  final List<String> recentEmoji;

  /// An emoji went into the field: the recent list as it now is
  /// ([flareRecordEmojiUse]), for the host to store.
  final ValueChanged<List<String>>? onRecentEmojiChange;

  @override
  State<FlareComposer> createState() => FlareComposerState();
}

class FlareComposerState extends State<FlareComposer> {
  bool _allowsTool(String id) => widget.capabilities.allowsTool(id);

  /// Editing retains the original format. Only new messages can switch modes.
  bool get _richTool => _allowsTool('richText') && !widget.editing;
  bool get _voiceTool =>
      widget.enableVoice && _allowsTool('voice') && !widget.editing;
  bool get _effectiveRich => _richTool && (_richMode || widget.rich);
  List<FlareComposerAction> get _resolvedActions => resolveFlareComposerActions(
    actions: widget.actions,
    capabilities: widget.capabilities,
  );
  bool get _hasActionPanel =>
      _resolvedActions.isNotEmpty &&
      (widget.actions != null || widget.onAttach == null);

  /// "+" with nothing to open or attach is hidden, not drawn disabled.
  bool get _plusShown =>
      _allowsTool('attachments') &&
      (_hasActionPanel || widget.onAttach != null);
  String get _placeholder =>
      widget.placeholder ??
      (widget.editing
          ? FlareStrings.of(context).composerEditingPlaceholder
          : FlareStrings.of(context).composerPlaceholder);
  String get _replyLabel =>
      widget.replyLabel ?? FlareStrings.of(context).composerReply;
  late TextEditingController _controller;
  late bool _ownsController;
  late FocusNode _focusNode;
  late bool _ownsFocusNode;
  _ComposerPanel? _panel;
  bool _phone = false;
  bool _expanded = false;
  bool _richMode = false;
  bool _formatLevelsOpen = false;
  RichComposerFormatting _formatting = const RichComposerFormatting();
  void dismissPanel() {
    if (_panel != null) setState(_closeTransientPanels);
  }

  /// The emoji and "+" keys: a desktop popover hands focus back to its key.
  final FocusNode _emojiTrigger = FocusNode(debugLabel: 'composer emoji');
  final FocusNode _moreTrigger = FocusNode(debugLabel: 'composer more');

  /// The open desktop popover (P6-4), rebuilt from [_popoverRevision] when
  /// the composer's widget changes.
  ModalRoute<Object?>? _popoverRoute;
  double? _popoverTop;
  final ValueNotifier<int> _popoverRevision = ValueNotifier(0);

  /// How the field got focus, drawn on the bar's top edge (P6-2).
  _FocusEdge _focusEdge = _FocusEdge.idle;
  bool _pointerDown = false;
  late List<String> _recentEmoji = widget.recentEmoji;

  bool _canSend = false;
  bool _voiceMode = false;
  bool _sending = false;
  int? _typedMentionOffset;
  TextEditingValue _lastValue = TextEditingValue.empty;
  bool _suppressTyping = false;

  List<FlareMentionCandidate> get _availableMentionCandidates =>
      widget.disabled || !widget.enableMentions || !_allowsTool('mention')
      ? const []
      : widget.mentionCandidates;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_focusEdgeChanged);
    _canSend = _controller.text.trim().isNotEmpty;
    _lastValue = _controller.value;
    _controller.addListener(_changed);
    FlareEmojiStickerCatalog.instance.addListener(_emojiCatalogChanged);
    FlareEmojiStickerCatalog.instance.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _emojiCatalogChanged() {
    if (mounted) setState(() {});
  }

  /// The composer's own clear — after a send, or when the conversation changes — is not an edit by the
  /// person, so [FlareComposer.onTyping] stays quiet for it. A host driving a typing signal from
  /// `onTyping` would otherwise read the composer's housekeeping as someone typing.
  void _clearWithoutTyping() {
    _suppressTyping = true;
    try {
      _controller.clear();
    } finally {
      _suppressTyping = false;
    }
  }

  void _changed() {
    final previous = _lastValue;
    final rowsBefore = _rowInputs(previous.text);
    final value = _controller.value;
    final typedAt = _typedMentionAt(previous, value);
    // A controller notifies for the caret and the selection too. Tapping into a composer that already
    // holds a draft changes nothing about the text, and must not tell the conversation someone is typing.
    final textChanged = previous.text != value.text;
    _lastValue = value;
    final can = value.text.trim().isNotEmpty;
    if (can != _canSend ||
        rowsBefore != _rowInputs(value.text) ||
        (_typedMentionOffset != null && previous != value)) {
      setState(() {
        _canSend = can;
        if (_typedMentionOffset != null && _typedMentionRange(value) == null) {
          _closeTransientPanels();
        }
      });
    }
    if (textChanged && !_suppressTyping) widget.onTyping?.call(value.text);
    if (typedAt != null && _availableMentionCandidates.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _controller.value == value &&
            _availableMentionCandidates.isNotEmpty) {
          if (_phone) _focusNode.unfocus();
          setState(() {
            _closeTransientPanels();
            _panel = _ComposerPanel.mention;
            _typedMentionOffset = typedAt;
          });
        }
      });
    }
  }

  /// What the field row reads from the text; its own layout measures the
  /// rest (P6-1).
  static (bool, bool) _rowInputs(String text) =>
      (text.isNotEmpty, text.contains('\n'));

  void _focusInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _closeTransientPanels() {
    _panel = null;
    _typedMentionOffset = null;
    _formatLevelsOpen = false;
    _schedulePopoverClose();
  }

  void _togglePanel(_ComposerPanel panel, {required bool hideKeyboard}) {
    if (hideKeyboard) _focusNode.unfocus();
    final next = _panel == panel ? null : panel;
    setState(() {
      _closeTransientPanels();
      _panel = next;
    });
  }

  void _toggleExpanded() {
    _focusNode.unfocus();
    setState(() {
      _closeTransientPanels();
      _expanded = !_expanded;
    });
  }

  /// Where "@" was just typed at the start of a word as a pure insertion
  /// (keystroke, input-method commit or paste), or null. An "@" the input
  /// method is still composing does not count.
  static int? _typedMentionAt(TextEditingValue before, TextEditingValue after) {
    final text = after.text;
    final caret = after.selection;
    if (text.length != before.text.length + 1 || !caret.isCollapsed) {
      return null;
    }
    final at = caret.baseOffset - 1;
    if (at < 0 || at >= text.length || text[at] != '@') return null;
    if (text.substring(0, at) != before.text.substring(0, at) ||
        text.substring(at + 1) != before.text.substring(at)) {
      return null;
    }
    final composing = after.composing;
    if (composing.isValid && composing.start <= at && at < composing.end) {
      return null;
    }
    return at == 0 || text[at - 1].trim().isEmpty ? at : null;
  }

  TextRange? _typedMentionRange(TextEditingValue value) {
    final start = _typedMentionOffset;
    final caret = value.selection.end;
    if (start == null ||
        !value.selection.isCollapsed ||
        caret <= start ||
        caret > value.text.length ||
        value.text[start] != '@' ||
        value.text.substring(start + 1, caret).contains(RegExp(r'\s'))) {
      return null;
    }
    return TextRange(start: start, end: caret);
  }

  void _onMention(_Metrics m) {
    if (_panel == _ComposerPanel.mention ||
        _availableMentionCandidates.isNotEmpty) {
      _togglePanel(_ComposerPanel.mention, hideKeyboard: m.mobile);
    } else {
      if (m.mobile) _focusNode.unfocus();
      dismissPanel();
      _insert('@');
    }
  }

  /// Use the latest authorized roster even if an older row callback runs.
  void _selectMention(FlareMentionCandidate picked) {
    if (_panel != _ComposerPanel.mention) return;
    final current = _availableMentionCandidates
        .where(
          (candidate) =>
              candidate.id == picked.id &&
              candidate.isEveryone == picked.isEveryone,
        )
        .firstOrNull;
    if (current == null) return;
    final mention = '@${current.name} ';
    final range = _typedMentionRange(_controller.value);
    if (_typedMentionOffset != null && range == null) return;
    setState(_closeTransientPanels);
    if (range != null) {
      _controller.value = TextEditingValue(
        text: _controller.text.replaceRange(range.start, range.end, mention),
        selection: TextSelection.collapsed(
          offset: range.start + mention.length,
        ),
      );
    } else {
      _insert(mention);
    }
    if (_controller case FlareComposerController controller when current.isEveryone) {
      controller._pickedEveryone(mention);
    }
    // The mention tool closed the keyboard on a phone; the pick hands the
    // caret back so the next keystroke lands after the mention.
    if (!_focusNode.hasFocus) _focusInput();
  }

  @override
  void didUpdateWidget(covariant FlareComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Revocation changes presentation immediately, including already-open
    // panels. The controller/draft is deliberately not cleared.
    final panelAvailable = switch (_panel) {
      _ComposerPanel.emoji => _allowsTool('emoji'),
      _ComposerPanel.mention => widget.enableMentions && _allowsTool('mention'),
      _ComposerPanel.more => _allowsTool('attachments') && _hasActionPanel,
      null => true,
    };
    if (widget.disabled || !panelAvailable) _closeTransientPanels();
    if (widget.disabled || !_voiceTool) _voiceMode = false;
    // Editing temporarily hides the draft's tools and keeps its formatting.
    if (!_allowsTool('richText') || (widget.disabled && !widget.editing)) {
      _richMode = false;
      _formatLevelsOpen = false;
      _formatting = const RichComposerFormatting();
    }
    // Choosing edit on a message (or another message while one is open) puts
    // the caret in the field, so the user types right away (as on Web).
    if (widget.editing &&
        !widget.disabled &&
        (!oldWidget.editing || oldWidget.editPreview != widget.editPreview)) {
      _focusInput();
    }
    // Choosing reply does the same, so the answer is typed right away.
    final reply = widget.replyTo;
    if (reply != null &&
        !widget.disabled &&
        (oldWidget.replyTo == null ||
            oldWidget.replyTo!.messageId != reply.messageId)) {
      _focusInput();
    }
    if (widget.controller != oldWidget.controller) {
      if (_panel == _ComposerPanel.mention) _closeTransientPanels();
      _controller.removeListener(_changed);
      if (_ownsController) _controller.dispose();
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? TextEditingController();
      _controller.addListener(_changed);
      _canSend = _controller.text.trim().isNotEmpty;
      _lastValue = _controller.value;
    }
    if (widget.focusNode != oldWidget.focusNode) {
      _focusNode.removeListener(_focusEdgeChanged);
      if (_ownsFocusNode) _focusNode.dispose();
      _ownsFocusNode = widget.focusNode == null;
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_focusEdgeChanged);
      _focusEdge = _FocusEdge.idle;
    }
    if (!identical(widget.recentEmoji, oldWidget.recentEmoji)) {
      _recentEmoji = widget.recentEmoji;
    }
    if (widget.conversationKey != oldWidget.conversationKey) {
      if (_ownsController) _clearWithoutTyping();
      _voiceMode = false;
      _closeTransientPanels();
      _expanded = false;
      _formatting = const RichComposerFormatting();
      _richMode = false;
    }
    _refreshPopover();
  }

  @override
  void dispose() {
    FlareEmojiStickerCatalog.instance.removeListener(_emojiCatalogChanged);
    _controller.removeListener(_changed);
    _focusNode.removeListener(_focusEdgeChanged);
    _schedulePopoverClose();
    if (_ownsController) _controller.dispose();
    if (_ownsFocusNode) _focusNode.dispose();
    _emojiTrigger.dispose();
    _moreTrigger.dispose();
    _popoverRevision.dispose();
    super.dispose();
  }

  /// [setState] for the part files: an extension on this State may not call
  /// the protected member itself.
  void _setState(VoidCallback change) => setState(change);

  Future<void> _send() async {
    final controller = _controller;
    final input = controller.text;
    final text = input.trim();
    if (widget.disabled ||
        widget.sendBlocked ||
        _sending ||
        text.isEmpty ||
        (widget.onSend == null && widget.onSendRich == null))
      return;
    if (_effectiveRich && widget.onSendRich != null) {
      widget.onSendRich!(
        RichComposerMarkdownSerializer.serialize(text, _formatting),
      );
      _clearWithoutTyping();
      setState(() {
        _expanded = false;
        _closeTransientPanels();
      });
      return;
    }
    final onSend = widget.onSend;
    if (onSend == null) return;
    var sent = false;
    try {
      final result = onSend(widget.editing ? input : text);
      if (result is Future<bool>) {
        setState(() => _sending = true);
        sent = await result;
      } else {
        sent = result;
      }
    } catch (_) {
      // A thrown error is a failed send: the text stays for another try.
    } finally {
      if (_sending && mounted) setState(() => _sending = false);
    }
    if (!sent || !mounted || controller != _controller) return;
    // Preserve any changes made while the request was in flight.
    if (controller.text == input) _clearWithoutTyping();
    if (widget.replyTo != null) widget.onCancelReply?.call();
    setState(() {
      _expanded = false;
      _closeTransientPanels();
    });
  }

  bool _shouldSubmit(KeyDownEvent event) {
    if (HardwareKeyboard.instance.isShiftPressed) return false;
    final modifierPressed =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    // Ask the shared contract instead of re-deciding: `composing.isValid` is the
    // IME's half-typed word, and Enter belongs to it until the word is committed.
    final intent = resolveFormKeyboardIntent(
      event.logicalKey == LogicalKeyboardKey.enter
          ? 'enter'
          : event.logicalKey.keyLabel,
      composing: _controller.value.composing.isValid,
      submitOnEnter:
          widget.desktopSubmitMode == FlareComposerSubmitMode.enter ||
          modifierPressed,
    );
    return intent == FlareFormKeyboardIntent.submit;
  }

  void _onPlus(_Metrics m) {
    if (widget.disabled || !_allowsTool('attachments')) return;
    if (_hasActionPanel && !m.mobile) {
      widget.onActionsOpen?.call();
      unawaited(_openPopover(_ComposerPanel.more));
    } else if (_hasActionPanel) {
      _togglePanel(_ComposerPanel.more, hideKeyboard: true);
      if (_panel == _ComposerPanel.more) widget.onActionsOpen?.call();
    } else if (!widget.sendBlocked) {
      _focusNode.unfocus();
      dismissPanel();
      widget.onAttach?.call();
    }
  }

  void _activatePanelAction(FlareComposerAction action) {
    if (widget.disabled ||
        widget.sendBlocked ||
        !_allowsTool('attachments') ||
        !_resolvedActions.any((x) => x.id == action.id && x.enabled))
      return;
    _focusNode.unfocus();
    // Closed first, so a page the host opens for the action lands on top.
    _closePopover();
    // Voice is already a first-class composer mode. The Web composer exposes
    // it both in the toolbar and in the "+" surface; selecting either entry
    // must reach the same recorder instead of asking every host to recreate
    // the composer's private state transition.
    if (action.id == 'voice' && _voiceTool && widget.onVoiceSend != null) {
      setState(() {
        _voiceMode = true;
        _expanded = false;
        _closeTransientPanels();
      });
      return;
    }
    widget.onAction?.call(action);
    dismissPanel();
  }

  void _onEmoji(_Metrics m) {
    if (widget.disabled || !_allowsTool('emoji')) return;
    final handler = widget.onEmoji;
    if (handler == null && !m.mobile) {
      unawaited(_openPopover(_ComposerPanel.emoji));
      return;
    }
    if (handler == null) {
      _togglePanel(_ComposerPanel.emoji, hideKeyboard: true);
      return;
    }
    _focusNode.unfocus();
    setState(_closeTransientPanels);
    handler();
  }

  void _openImage() {
    if (widget.disabled || widget.sendBlocked || !_allowsTool('image')) return;
    _focusNode.unfocus();
    setState(_closeTransientPanels);
    (widget.onImage ?? widget.onAttach)?.call();
  }

  void _toggleRichMode() {
    if (widget.disabled || !_richTool) return;
    _focusNode.unfocus();
    setState(() {
      _richMode = !_richMode;
      _closeTransientPanels();
      if (!_richMode) _formatting = const RichComposerFormatting();
    });
  }

  void _insert(String insert) {
    final value = _controller.value;
    final start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    _controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, insert),
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    // Toolbar density follows the pane width. Panel direction follows the
    // form factor so a narrow desktop pane still opens above the editor.
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final m = _Metrics.of(
            constraints.maxWidth,
            _keyCount,
            mobile: FlarePlatform.usesMobileComposerPanels(context),
          );
          _phone = m.mobile && !m.wide;
          return _phone
              ? _phoneComposer(context, m, colors)
              : _composerBand(m, colors);
        },
      ),
    );
  }

  Widget _composerBand(
    _Metrics m,
    FlareColors colors, {
    bool compactDraft = false,
  }) {
    final rich = _effectiveRich;
    final panel = _panelContent(m);
    final (hasText, hasLineBreak) = _rowInputs(_controller.text);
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
          ? EdgeInsets.fromLTRB(
              FlareSizes.spacingMd,
              rich ? 0 : FlareSizes.spacingSm,
              FlareSizes.spacingMd,
              FlareSizes.spacingSm,
            )
          // The prototype's phone band: 4 above, nothing below (C1).
          : const EdgeInsets.only(top: FlareSizes.spacingXs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ..._header(m),
          if (_voiceMode && widget.onVoiceSend != null)
            FlareInlineVoice(
              disabled: widget.disabled,
              sendBlocked: widget.sendBlocked,
              onKeyboard: () {
                setState(() => _voiceMode = false);
                _focusInput();
              },
              onSend: widget.onVoiceSend!,
            )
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
            if (m.mobile && panel != null) panel,
          ],
        ],
      ),
    );
  }
}
