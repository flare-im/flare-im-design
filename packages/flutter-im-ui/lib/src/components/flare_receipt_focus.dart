import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// A keyboard stop for a receipt action: Enter or Space activates it,
/// with the focus ring drawn while the keyboard is in use.
class FlareReceiptFocus extends StatefulWidget {
  const FlareReceiptFocus({required this.onActivate, required this.glyph});

  final VoidCallback onActivate;
  final Widget Function(Key) glyph;

  @override
  State<FlareReceiptFocus> createState() => _FlareReceiptFocusState();
}

class _FlareReceiptFocusState extends State<FlareReceiptFocus> {
  bool _focused = false;
  var _tooltip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    onShowFocusHighlight: (value) => setState(() => _focused = value),
    onFocusChange: (focused) {
      if (focused) {
        _tooltip.currentState?.ensureTooltipVisible();
      } else {
        // Retire this tooltip only. Another control may already have focus.
        setState(() => _tooltip = GlobalKey<TooltipState>());
      }
    },
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onActivate();
          return null;
        },
      ),
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: _focused
            ? Border.all(color: FlareColors.of(context).focusRing, width: 2)
            : null,
      ),
      child: widget.glyph(_tooltip),
    ),
  );
}
