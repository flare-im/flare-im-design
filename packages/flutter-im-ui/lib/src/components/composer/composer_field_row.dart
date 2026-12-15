import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../tokens/flare_tokens.dart';
import '../flare_overlay.dart' show flareReduceMotion;

/// Interpolate only the spare writing space. The field can always grow past
/// that minimum in the same frame as a paste, line break or IME update.
class ComposerDraftSpace extends StatefulWidget {
  const ComposerDraftSpace({
    super.key,
    required this.target,
    required this.compact,
    required this.builder,
  });

  final bool? target;
  final bool compact;
  final Widget Function(int minLines) builder;

  @override
  State<ComposerDraftSpace> createState() => _ComposerDraftSpaceState();
}

class _ComposerDraftSpaceState extends State<ComposerDraftSpace>
    with SingleTickerProviderStateMixin {
  static const _lines = 6;
  double get _end => widget.target == true && !widget.compact ? 1 : 0;
  late final _progress = AnimationController(vsync: this, value: _end);

  bool get _enabled =>
      !flareReduceMotion(context) &&
      TickerMode.valuesOf(context).enabled &&
      View.of(context).viewInsets.bottom == 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_enabled) _finish();
  }

  void _finish() {
    if (_progress.isAnimating || _progress.value != _end) {
      _progress.value = _end;
    }
  }

  @override
  void didUpdateWidget(ComposerDraftSpace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.compact != oldWidget.compact ||
        widget.target == null ||
        !_enabled) {
      _finish();
    } else if (oldWidget.target != widget.target) {
      final opening = _end > 0;
      final duration = opening ? FlareMotion.normal : FlareMotion.fast;
      _progress.animateTo(
        _end,
        duration: duration * (_progress.value - _end).abs(),
        curve: opening
            ? FlareMotion.normalCurve
            : FlareMotion.fastCurve.flipped,
      );
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line =
        MediaQuery.textScalerOf(context).scale(FlareSizes.fontSize2xl) *
        FlareSizes.lineHeightNormal;
    return AnimatedBuilder(
      animation: _progress,
      builder: (_, _) => ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: _progress.isAnimating
              ? line * (1 + (_lines - 1) * _progress.value)
              : 0,
        ),
        child: widget.builder(_progress.value == 1 ? _lines : 1),
      ),
    );
  }
}

/// Whether a wide composer moves its keys to a row of their own below the
/// field (P6-1). Only the text's one-line width, the width the field and the
/// keys share, the keys' width and a line break decide it — never the layout
/// already on screen — so the bar cannot flip back and forth. Text that fits
/// exactly stays beside the keys.
bool flareComposerNeedsTwoRows({
  required double textWidth,
  required double containerWidth,
  required double buttonWidth,
  required bool hasLineBreak,
}) => hasLineBreak || textWidth > containerWidth - buttonWidth;

/// The composer's field and its keys. The field is always the first child and
/// the keys the second, so moving the keys never rebuilds the field: focus,
/// selection, the input method's composition and the draft stay.
///
/// [measure] (a wide composer): the keys sit beside the field, at its end,
/// while the field's one-line width fits; below it at the end otherwise
/// ([flareComposerNeedsTwoRows]). Without it (a phone) the keys stay beside
/// the field, at the top.
class ComposerFieldRow extends MultiChildRenderObjectWidget {
  ComposerFieldRow({
    super.key,
    required this.measure,
    required this.hasText,
    required this.hasLineBreak,
    required this.keysAtBottom,
    required Widget field,
    required Widget keys,
  }) : super(children: [field, keys]);

  final bool measure;

  /// An empty field is one row: only the placeholder would be measured.
  final bool hasText;
  final bool hasLineBreak;

  /// Beside a field taller than one line (the expanded editor) the keys sit
  /// at its bottom instead of its middle.
  final bool keysAtBottom;

  @override
  RenderComposerFieldRow createRenderObject(BuildContext context) =>
      RenderComposerFieldRow(
        measure: measure,
        hasText: hasText,
        hasLineBreak: hasLineBreak,
        keysAtBottom: keysAtBottom,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderComposerFieldRow renderObject,
  ) {
    renderObject
      ..measure = measure
      ..hasText = hasText
      ..hasLineBreak = hasLineBreak
      ..keysAtBottom = keysAtBottom
      ..textDirection = Directionality.of(context);
  }
}

class _FieldRowParentData extends ContainerBoxParentData<RenderBox> {}

class RenderComposerFieldRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FieldRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FieldRowParentData> {
  RenderComposerFieldRow({
    required bool measure,
    required bool hasText,
    required bool hasLineBreak,
    required bool keysAtBottom,
    required TextDirection textDirection,
  }) : _measure = measure,
       _hasText = hasText,
       _hasLineBreak = hasLineBreak,
       _keysAtBottom = keysAtBottom,
       _textDirection = textDirection;

  bool _measure;
  set measure(bool value) {
    if (value == _measure) return;
    _measure = value;
    markNeedsLayout();
  }

  bool _hasText;
  set hasText(bool value) {
    if (value == _hasText) return;
    _hasText = value;
    markNeedsLayout();
  }

  bool _hasLineBreak;
  set hasLineBreak(bool value) {
    if (value == _hasLineBreak) return;
    _hasLineBreak = value;
    markNeedsLayout();
  }

  bool _keysAtBottom;
  set keysAtBottom(bool value) {
    if (value == _keysAtBottom) return;
    _keysAtBottom = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// Whether the last layout put the keys on a row of their own (tests).
  bool get twoRows => _twoRows;
  bool _twoRows = false;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FieldRowParentData) {
      child.parentData = _FieldRowParentData();
    }
  }

  @override
  void performLayout() {
    final field = firstChild!;
    final keys = childAfter(field)!;
    final width = constraints.maxWidth;
    keys.layout(BoxConstraints(maxWidth: width), parentUsesSize: true);
    final keySize = keys.size;
    // The field's max intrinsic width is its text on one line, with the
    // field's padding and caret room (RenderEditable), at the current size.
    _twoRows =
        _measure &&
        _hasText &&
        flareComposerNeedsTwoRows(
          textWidth: _hasLineBreak
              ? 0
              : field.getMaxIntrinsicWidth(double.infinity),
          containerWidth: width,
          buttonWidth: keySize.width,
          hasLineBreak: _hasLineBreak,
        );
    final fieldWidth = _twoRows ? width : math.max(0.0, width - keySize.width);
    field.layout(
      BoxConstraints.tightFor(width: fieldWidth),
      parentUsesSize: true,
    );
    final fieldSize = field.size;
    final rtl = _textDirection == TextDirection.rtl;
    final keysX = rtl ? 0.0 : width - keySize.width;
    final fieldData = field.parentData! as _FieldRowParentData;
    final keysData = keys.parentData! as _FieldRowParentData;
    if (_twoRows) {
      fieldData.offset = Offset.zero;
      keysData.offset = Offset(keysX, fieldSize.height);
      size = constraints.constrain(
        Size(width, fieldSize.height + keySize.height),
      );
      return;
    }
    final height = math.max(fieldSize.height, keySize.height);
    final centered = _measure && !_keysAtBottom;
    fieldData.offset = Offset(
      rtl ? keySize.width : 0,
      _measure ? (height - fieldSize.height) / 2 : 0,
    );
    keysData.offset = Offset(
      keysX,
      centered
          ? (height - keySize.height) / 2
          : _measure
          ? height - keySize.height
          : 0,
    );
    size = constraints.constrain(Size(width, height));
  }

  // No intrinsic or dry sizes: the composer above is a LayoutBuilder, which
  // has none either.

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
