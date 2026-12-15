part of 'flare_message_bubble.dart';

/// The pointer hover toolbar of a message row: react (the reaction picker, in
/// one step), reply and more (the message menu), the Vue kit's set.
class _HoverToolbar extends StatefulWidget {
  const _HoverToolbar({
    super.key,
    required this.visible,
    required this.message,
    this.onReact,
    this.onReply,
    this.onMore,
  });

  final bool visible;
  final FlareMessageData message;
  final ValueChanged<String>? onReact;
  final VoidCallback? onReply;
  final ValueChanged<Offset>? onMore;

  /// The prototype's 34 square keys in a box 1 wider on each side (three
  /// keys: 104 × 36).
  static const double _key = 34;

  static Size sizeFor(int actionCount) =>
      Size(actionCount * _key + 2, _key + 2);

  @override
  State<_HoverToolbar> createState() => _HoverToolbarState();
}

class _HoverToolbarState extends State<_HoverToolbar>
    with TickerProviderStateMixin {
  AnimationController? _fade;
  FlareRouteScope? _picker;
  bool _visitingMenu = false;

  bool get _visible => widget.visible || _picker != null || _visitingMenu;
  bool get _animate =>
      !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fade != null && !_animate) _stop();
  }

  @override
  void didUpdateWidget(_HoverToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasVisible = oldWidget.visible || _picker != null || _visitingMenu;
    if (widget.onReact == null) {
      _picker?.revoke();
      _picker = null;
    }
    if (_visible != wasVisible) _transition();
  }

  void _transition() {
    if (!_animate) return _stop();
    final target = _visible ? 1.0 : 0.0;
    final fade = _fade ??= AnimationController(vsync: this, value: 1 - target);
    final distance = (target - fade.value).abs();
    if (distance == 0) return _stop();
    fade
        .animateTo(
          target,
          duration: FlareMotion.fast * distance,
          curve: _visible
              ? FlareMotion.fastCurve
              : FlareMotion.fastCurve.flipped,
        )
        .then((_) {
          if (mounted && identical(fade, _fade)) setState(_stop);
        });
  }

  void _stop() {
    _fade?.dispose();
    _fade = null;
  }

  @override
  void dispose() {
    _picker?.revoke();
    _stop();
    super.dispose();
  }

  // Keep the original keyboard target mounted while focus visits its picker.
  Future<void> _react(BuildContext trigger) async {
    if (_picker != null || !_visible) return;
    final box = trigger.findRenderObject() as RenderBox?;
    final scope = _picker = FlareRouteScope();
    try {
      final picked = await FlareMessageReactionPicker.show(
        trigger,
        scope: scope,
        anchor: box == null || !box.hasSize
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
        selected: {
          for (final group in widget.message.reactions)
            if (group.reactedBySelf) group.emoji,
        },
      );
      if (mounted &&
          !scope.revoked &&
          picked != null &&
          picked != FlareMessageReactionPicker.escaped) {
        widget.onReact?.call(picked);
      }
    } finally {
      if (mounted && identical(scope, _picker)) {
        setState(() {
          _picker = null;
          if (!widget.visible) _transition();
        });
      }
    }
  }

  void _openMore(BuildContext trigger) {
    final route = ModalRoute.of(context);
    widget.onMore!(_anchorOf(trigger));
    if (mounted &&
        route?.isCurrent == false &&
        HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty) {
      setState(() => _visitingMenu = true);
    }
  }

  static Offset _anchorOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Offset.zero;
    return box.localToGlobal(box.size.bottomLeft(Offset.zero));
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible && _fade == null) return const SizedBox.shrink();
    // Keep the keyboard's focus node mounted, but neither painted nor
    // actionable. Let the route restore it before releasing the toolbar.
    if (_visitingMenu && ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _visitingMenu &&
            ModalRoute.of(context)?.isCurrent == true) {
          setState(() => _visitingMenu = false);
        }
      });
    }
    return Offstage(
      offstage: _visitingMenu,
      child: IgnorePointer(
        ignoring: !_visible,
        child: ExcludeSemantics(
          excluding: !_visible,
          child: ExcludeFocus(
            excluding: !_visible,
            child: FadeTransition(
              opacity: _fade ?? kAlwaysCompleteAnimation,
              alwaysIncludeSemantics: true,
              child: _tools(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tools(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    Widget key(String icon, String label, void Function(BuildContext) onTap) =>
        Builder(
          builder: (context) => _ToolbarButton(
            icon: icon,
            label: label,
            onPressed: () {
              if (_visible && !_visitingMenu) onTap(context);
            },
          ),
        );
    return Material(
      key: FlareMessageBubble.hoverToolbarKey,
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bgElevated,
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
          border: Border.all(color: colors.borderPrimary),
          boxShadow: FlareShadows.of(Theme.of(context).brightness).card,
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onReact != null)
                key('smile', strings.addReaction, _react),
              if (widget.onReply != null)
                key(
                  'reply',
                  strings.messageActionReply,
                  (_) => widget.onReply!(),
                ),
              if (widget.onMore != null) key('more', strings.more, _openMore),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keyboard adaptation of the shared icon button, local to pointer toolbars.
/// Focus stays inside the message while moving between react, reply and more.
class _ToolbarButton extends StatefulWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final String icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_ToolbarButton> createState() => _ToolbarButtonState();
}

class _ToolbarButtonState extends State<_ToolbarButton> {
  bool _focusHighlight = false;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
    },
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onPressed();
          return null;
        },
      ),
    },
    onShowFocusHighlight: (value) => setState(() => _focusHighlight = value),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
        border: _focusHighlight
            ? Border.all(color: FlareColors.of(context).focusRing, width: 2)
            : null,
      ),
      child: SizedBox.square(
        dimension: _HoverToolbar._key,
        child: FlareIconButton(
          icon: widget.icon,
          semanticLabel: widget.label,
          size: FlareControlSize.sm,
          onPressed: widget.onPressed,
        ),
      ),
    ),
  );
}

/// Centred notice line for system lines, recall and delete notices: plain
/// caption text with no pill, and no avatar, name, status, menu or selection.
class _NoticeLine extends StatelessWidget {
  const _NoticeLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingLg,
        vertical: FlareSizes.spacingSm,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: FlareColors.of(context).messageMetaForeground,
          fontSize: FlareSizes.fontSizeSm,
          height: FlareSizes.lineHeightNormal,
        ),
      ),
    );
  }
}

/// The rows of a bubble, as wide as its widest row. Content rows sit on the
/// sender's edge — the end for the current user's messages ([end]), the start
/// for everyone else's — and with [trailingLast] the last row (the meta row)
/// sits on the trailing edge for everyone, so every message's time lines up on
/// the same side, [metaGap] under the row above it. With [quote] the first row
/// is a quote that stretches to the width of the others, or widens the bubble
/// up to its limit.
///
/// With [inlineMeta] (a text bubble, `spec/message-meta-placement-vectors.json`
/// `inline`) the meta row tries the end of the text's last line first: when
/// the line leaves room for it the meta sits there, bottom-aligned and never
/// over the text, and the bubble grows to fit up to its limit; otherwise it
/// drops to its own trailing row (`bubbleFooter`). Laid out without intrinsic
/// measuring, which content renderers (host-registered ones included) are not
/// required to support.
class _BubbleColumn extends MultiChildRenderObjectWidget {
  const _BubbleColumn({
    required this.end,
    required this.textDirection,
    this.quote = false,
    this.trailingLast = false,
    this.inlineMeta = false,
    this.fitLast = false,
    this.metaGap = 0,
    required super.children,
  });

  /// Rows sit on the end edge, as in the current user's bubbles.
  final bool end;
  final TextDirection textDirection;

  /// The first row is a quote that takes the bubble's full width.
  final bool quote;

  /// The last row sits on the trailing edge whatever [end] says.
  final bool trailingLast;

  /// The last row is the meta of a text: put it after the last line if it fits.
  final bool inlineMeta;

  /// The external reaction footer uses the surface width as its minimum.
  final bool fitLast;

  /// Space above the meta row when it has a row of its own.
  final double metaGap;

  @override
  _RenderBubbleColumn createRenderObject(BuildContext context) =>
      _RenderBubbleColumn(
        end: end,
        quote: quote,
        trailingLast: trailingLast,
        inlineMeta: inlineMeta,
        fitLast: fitLast,
        metaGap: metaGap,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBubbleColumn renderObject,
  ) {
    renderObject
      ..end = end
      ..quote = quote
      ..trailingLast = trailingLast
      ..inlineMeta = inlineMeta
      ..fitLast = fitLast
      ..metaGap = metaGap
      ..textDirection = textDirection;
  }
}

class _BubbleColumnParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderBubbleColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BubbleColumnParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BubbleColumnParentData> {
  _RenderBubbleColumn({
    required bool end,
    required bool quote,
    required bool trailingLast,
    required bool inlineMeta,
    required bool fitLast,
    required double metaGap,
    required TextDirection textDirection,
  }) : _end = end,
       _quote = quote,
       _trailingLast = trailingLast,
       _inlineMeta = inlineMeta,
       _fitLast = fitLast,
       _metaGap = metaGap,
       _textDirection = textDirection;

  bool _end;
  set end(bool value) {
    if (value == _end) return;
    _end = value;
    markNeedsLayout();
  }

  bool _quote;
  set quote(bool value) {
    if (value == _quote) return;
    _quote = value;
    markNeedsLayout();
  }

  bool _trailingLast;
  set trailingLast(bool value) {
    if (value == _trailingLast) return;
    _trailingLast = value;
    markNeedsLayout();
  }

  bool _inlineMeta;
  set inlineMeta(bool value) {
    if (value == _inlineMeta) return;
    _inlineMeta = value;
    markNeedsLayout();
  }

  bool _fitLast;
  set fitLast(bool value) {
    if (value == _fitLast) return;
    _fitLast = value;
    markNeedsLayout();
  }

  double _metaGap;
  set metaGap(double value) {
    if (value == _metaGap) return;
    _metaGap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Whether the last layout put the meta after the text's last line (tests).
  bool debugMetaInline = false;

  /// Space between the end of the text and an inline meta.
  static const double _inlineGap = FlareSizes.spacingSm;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BubbleColumnParentData) {
      child.parentData = _BubbleColumnParentData();
    }
  }

  /// The last paragraph drawn in [root], depth first: the text whose last
  /// line an inline meta follows.
  static RenderParagraph? _lastParagraph(RenderObject root) {
    RenderParagraph? found;
    void visit(RenderObject node) {
      if (node is RenderParagraph) found = node;
      node.visitChildren(visit);
    }

    visit(root);
    return found;
  }

  /// Where the text in [body] ends: the end of its last line and the top of
  /// that line, in [body]'s coordinates; null when there is no plain
  /// paragraph to read (a selectable text, a custom renderer) or the text
  /// runs right to left.
  ({double x, double lineTop})? _textEnd(RenderBox body) {
    if (_textDirection != TextDirection.ltr) return null;
    final paragraph = _lastParagraph(body);
    if (paragraph == null || !paragraph.hasSize) return null;
    if (paragraph.textDirection != TextDirection.ltr) return null;
    final length = paragraph.text
        .toPlainText(includeSemanticsLabels: false)
        .length;
    final caret = paragraph.getOffsetForCaret(
      TextPosition(offset: length),
      Rect.zero,
    );
    final transform = paragraph.getTransformTo(body);
    final point = MatrixUtils.transformPoint(transform, caret);
    return (x: point.dx, lineTop: point.dy);
  }

  /// Sizes every child and, unless [dry], positions it.
  Size _arrange(BoxConstraints constraints, {required bool dry}) {
    Size measure(RenderBox child, BoxConstraints childConstraints) {
      if (dry) return child.getDryLayout(childConstraints);
      child.layout(childConstraints, parentUsesSize: true);
      return child.size;
    }

    final first = firstChild;
    if (first == null) return constraints.smallest;
    final quote = _quote ? first : null;
    final maxWidth = constraints.maxWidth;
    final rows = <(RenderBox, Size)>[];
    var width = 0.0;
    for (
      var row = quote == null ? first : childAfter(quote);
      row != null;
      row = childAfter(row)
    ) {
      final size = measure(
        row,
        BoxConstraints(
          minWidth: _fitLast && row == lastChild ? width : 0,
          maxWidth: maxWidth,
        ),
      );
      rows.add((row, size));
      width = math.max(width, size.width);
    }

    // An inline meta: after the last line of the text when there is room.
    var inline = false;
    if (!dry && _inlineMeta && _trailingLast && rows.length == 2) {
      final (body, bodySize) = rows[0];
      final (_, metaSize) = rows[1];
      final textEnd = _textEnd(body);
      if (textEnd != null) {
        final needed = textEnd.x + _inlineGap + metaSize.width;
        final lineHeight = bodySize.height - textEnd.lineTop;
        if (needed <= maxWidth && metaSize.height <= lineHeight + 0.5) {
          inline = true;
          width = math.max(width, needed);
          // Without a quote the bubble is no wider than the text and its meta.
          if (quote == null) width = math.max(bodySize.width, needed);
        }
      }
    }
    debugMetaInline = inline;

    var top = 0.0;
    if (quote != null) {
      final quoteSize = measure(
        quote,
        BoxConstraints(minWidth: math.min(width, maxWidth), maxWidth: maxWidth),
      );
      width = math.max(width, quoteSize.width);
      top = quoteSize.height;
      if (!dry) {
        (quote.parentData! as _BubbleColumnParentData).offset = Offset.zero;
      }
    }
    final gap = (_trailingLast || _fitLast) && rows.length > 1 && !inline
        ? _metaGap
        : 0.0;
    final height = inline
        ? top + rows[0].$2.height
        : rows.fold(top, (sum, row) => sum + row.$2.height) + gap;
    final size = constraints.constrain(Size(width, height));
    if (dry) return size;
    final ltr = _textDirection == TextDirection.ltr;
    if (inline) {
      final (body, bodySize) = rows[0];
      final (meta, metaSize) = rows[1];
      // The text reads from the start edge; the meta closes its last line.
      (body.parentData! as _BubbleColumnParentData).offset = Offset(0, top);
      (meta.parentData! as _BubbleColumnParentData).offset = Offset(
        size.width - metaSize.width,
        top + bodySize.height - metaSize.height,
      );
      return size;
    }
    for (var i = 0; i < rows.length; i++) {
      final (row, rowSize) = rows[i];
      final trailing = _trailingLast && i == rows.length - 1;
      if ((trailing || (_fitLast && i == rows.length - 1)) && i > 0) top += gap;
      // The end edge is the right in a left-to-right layout.
      final right = (trailing || _end) == ltr;
      (row.parentData! as _BubbleColumnParentData).offset = Offset(
        right ? size.width - rowSize.width : 0,
        top,
      );
      top += rowSize.height;
    }
    return size;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _arrange(constraints, dry: true);

  @override
  void performLayout() {
    size = _arrange(constraints, dry: false);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _total((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _total((child) => child.getMaxIntrinsicHeight(width));

  double _widest(double Function(RenderBox child) extent) {
    var result = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      result = math.max(result, extent(child));
    }
    return result;
  }

  double _total(double Function(RenderBox child) extent) {
    var result = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      result += extent(child);
    }
    return result;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
