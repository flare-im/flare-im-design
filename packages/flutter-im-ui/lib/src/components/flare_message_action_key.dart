import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_overlay.dart';

/// Keep InkWell's focus, semantics and gesture arena. Its ink would appear
/// underneath the quick block and wait for the tap deadline on touch.
class FlareMessageActionKey extends StatefulWidget {
  const FlareMessageActionKey({
    super.key,
    this.autofocus = false,
    required this.onTap,
    required this.borderRadius,
    required this.child,
  });

  final bool autofocus;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  State<FlareMessageActionKey> createState() => _FlareMessageActionKeyState();
}

class _FlareMessageActionKeyState extends State<FlareMessageActionKey> {
  int? _pointer;

  @override
  void didUpdateWidget(FlareMessageActionKey oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pointer = null;
  }

  void _release(PointerEvent event) {
    if (_pointer == event.pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final still = widget.onTap == null || flareReduceMotion(context);
    final pressed = _pointer != null;
    return Listener(
      onPointerDown: (event) {
        if (widget.onTap != null && !pressed)
          setState(() => _pointer = event.pointer);
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: InkWell(
        autofocus: widget.autofocus,
        onTap: widget.onTap,
        onTapCancel: () => setState(() => _pointer = null),
        borderRadius: widget.borderRadius,
        highlightColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        child: AnimatedContainer(
          key: ValueKey(still),
          duration: still || pressed ? Duration.zero : FlareMotion.fast,
          curve: FlareMotion.fastCurve,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            color: pressed
                ? FlareColors.of(context).bgHover
                : Colors.transparent,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
