import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens/flare_tokens.dart';

/// Local to one row. The list spends the occurrence and owns its only clock.
class FlareMessageMotionScope extends InheritedWidget {
  const FlareMessageMotionScope({
    super.key,
    required this.bulk,
    required this.entry,
    required super.child,
  });

  final bool bulk;
  final FlareMessageEntry? entry;

  static FlareMessageMotionScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareMessageMotionScope>();

  static bool bulkOf(BuildContext context) => _of(context)?.bulk ?? false;

  static Widget body(BuildContext context, Widget child) {
    final scope = _of(context);
    return scope == null ? child : _Body(scope.entry, child);
  }

  @override
  bool updateShouldNotify(FlareMessageMotionScope oldWidget) =>
      bulk != oldWidget.bulk || entry != oldWidget.entry;
}

class FlareMessageEntry {
  FlareMessageEntry(this.rowId, TickerProvider vsync)
    : clock = AnimationController(vsync: vsync, duration: FlareMotion.fast);

  final String rowId;
  final AnimationController clock;
  bool painted = false;
  bool finished = false;

  void finish() {
    finished = true;
    if (!clock.isCompleted) clock.value = 1;
    clock.dispose();
  }
}

class _Body extends SingleChildRenderObjectWidget {
  const _Body(this.entry, Widget child) : super(child: child);
  final FlareMessageEntry? entry;

  @override
  _RenderBody createRenderObject(BuildContext context) =>
      _RenderBody()..entry = entry;

  @override
  void updateRenderObject(BuildContext context, _RenderBody renderObject) {
    renderObject.entry = entry;
  }
}

/// Paint only. Inline text metrics, hit testing and semantics keep the final
/// coordinates. Sliver cache children can lay out without ever painting.
class _RenderBody extends RenderProxyBox {
  FlareMessageEntry? _entry;

  set entry(FlareMessageEntry? value) {
    if (value == _entry) return;
    _entry?.clock.removeListener(_tick);
    _entry = (value?.finished ?? true) ? null : value;
    _entry?.clock.addListener(_tick);
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  void _tick() {
    if (_entry?.clock.value == 1) {
      _entry?.clock.removeListener(_tick);
      _entry = null;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _entry != null;

  @override
  void dispose() {
    _entry?.clock.removeListener(_tick);
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final entry = _entry;
    if (entry == null || entry.finished) {
      super.paint(context, offset);
      return;
    }
    if (!entry.painted) {
      final view = RenderAbstractViewport.maybeOf(this);
      if (view == null ||
          size.isEmpty ||
          view.paintBounds.isEmpty ||
          !MatrixUtils.transformRect(
            getTransformTo(view),
            paintBounds,
          ).overlaps(view.paintBounds)) {
        super.paint(context, offset);
        return;
      }
      entry.painted = true;
    }
    final remaining = 1 - FlareMotion.fastCurve.transform(entry.clock.value);
    context.pushOpacity(
      offset + Offset(0, FlareSizes.componentSentOffset * remaining),
      (255 * (1 - (1 - FlareOpacity.sent) * remaining)).round(),
      super.paint,
    );
  }
}
