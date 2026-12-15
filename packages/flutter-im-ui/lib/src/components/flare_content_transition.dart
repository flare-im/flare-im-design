import 'package:flutter/widgets.dart';

import '../tokens/flare_tokens.dart';
import 'flare_overlay.dart';

enum FlareContentMotion {
  peer(FlareOpacity.peer, Offset.zero),
  thread(FlareOpacity.thread, Offset(0, FlareSizes.componentThreadOffset)),
  search(FlareOpacity.search, Offset(0, FlareSizes.componentSearchOffset)),
  push(FlareOpacity.push, Offset(FlareSizes.componentPushOffset, 0)),
  back(FlareOpacity.back, Offset(-FlareSizes.componentBackOffset, 0)),
  inspector(
    FlareOpacity.inspector,
    Offset(FlareSizes.componentInspectorOffset, 0),
  ),
  register(FlareOpacity.form, Offset(0, FlareSizes.componentRegisterOffset)),
  login(FlareOpacity.form, Offset(0, -FlareSizes.componentLoginOffset));

  const FlareContentMotion(this._opacity, this._from);

  final double _opacity;
  final Offset _from;

  (Duration, Curve) get _timing => switch (this) {
    peer || thread || search => (FlareMotion.fast, FlareMotion.fastCurve),
    push => (FlareMotion.slow, FlareMotion.slowCurve),
    back ||
    inspector ||
    register ||
    login => (FlareMotion.normal, FlareMotion.normalCurve),
  };
}

/// Animates only the incoming selection. Keep retained destinations, draft
/// controllers and other state shared across selections above this widget.
class FlareContentTransition extends StatefulWidget {
  const FlareContentTransition({
    super.key,
    required this.changeKey,
    this.motion = FlareContentMotion.peer,
    this.enter = false,
    this.retainChild = false,
    required this.child,
  });

  /// A stable parent has already observed a new target before this mount.
  final bool enter;

  /// Only for a persistent stack or list that keys and hides its own items.
  final bool retainChild;

  /// A null destination clears the previous selection without an entrance.
  final Object? changeKey;
  final FlareContentMotion motion;
  final Widget child;

  @override
  State<FlareContentTransition> createState() => _FlareContentTransitionState();
}

class _FlareContentTransitionState extends State<FlareContentTransition>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this, value: 1);
  late FlareContentMotion _motion = widget.motion;

  Size? _size;
  bool _first = true;

  bool get _enabled =>
      !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.maybeSizeOf(context);
    if ((!_enabled || size != _size) && _progress.isAnimating) {
      _progress.value = 1;
    }
    if (_first && widget.enter && widget.changeKey != null && _enabled) {
      _start();
    }
    _first = false;
    _size = size;
  }

  @override
  void didUpdateWidget(FlareContentTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.changeKey == widget.changeKey) return;
    _motion = widget.motion;
    if (widget.changeKey == null || !_enabled) {
      _progress.value = 1;
      return;
    }
    _start();
  }

  void _start() {
    final (duration, curve) = _motion._timing;
    _progress.value = 0;
    _progress.animateTo(1, duration: duration, curve: curve);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pane = FadeTransition(
      // A changed target must not inherit an in-flight tap or internal focus.
      key: widget.retainChild ? null : ValueKey(widget.changeKey),
      opacity: _progress.drive(Tween(begin: _motion._opacity, end: 1.0)),
      child: widget.child,
    );
    final from = _motion._from;
    if (from == Offset.zero) return pane;
    final offset = Directionality.of(context) == TextDirection.rtl
        ? Offset(-from.dx, from.dy)
        : from;
    return AnimatedBuilder(
      animation: _progress,
      builder: (_, child) => Transform.translate(
        offset: offset * (1 - _progress.value),
        child: child,
      ),
      child: pane,
    );
  }
}
