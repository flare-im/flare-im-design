import 'package:flutter/widgets.dart';

import '../tokens/flare_tokens.dart';
import 'flare_message_motion_scope.dart';
import 'flare_overlay.dart';

/// Only the current value is mounted. A null target clears immediately.
/// History and unchanged rows never allocate an animation controller.
class FlareMessageChange extends StatefulWidget {
  const FlareMessageChange({
    super.key,
    required this.value,
    required this.child,
    this.inserted = false,
  });

  final Object? value;
  final Widget child;

  /// An existing parent observed the insertion of a single new item.
  final bool inserted;

  @override
  State<FlareMessageChange> createState() => _FlareMessageChangeState();
}

class _FlareMessageChangeState extends State<FlareMessageChange>
    with TickerProviderStateMixin {
  AnimationController? _fade;
  late bool _inserted = widget.inserted;

  bool get _enabled =>
      !flareReduceMotion(context) &&
      TickerMode.valuesOf(context).enabled &&
      !FlareMessageMotionScope.bulkOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inserted) {
      _inserted = false;
      _start();
    } else if (_fade != null && !_enabled) {
      _stop();
    }
  }

  @override
  void didUpdateWidget(FlareMessageChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _start();
  }

  void _start() {
    if (widget.value == null || !_enabled) {
      _stop();
      return;
    }
    final fade = _fade ??= AnimationController(vsync: this);
    fade.value = FlareOpacity.peer;
    fade
        .animateTo(1, duration: FlareMotion.fast, curve: FlareMotion.fastCurve)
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
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.value == null
      ? widget.child
      : FadeTransition(
          opacity: _fade ?? kAlwaysCompleteAnimation,
          child: widget.child,
        );
}
