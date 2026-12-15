part of '../flare_composer.dart';

/// The Scaffold already paid for the IME. Only the uncovered fraction of
/// the measured tray belongs in the chat column. The editor stays mounted.
class _ComposerTray extends StatefulWidget {
  const _ComposerTray({
    required this.keyboard,
    required this.panel,
    required this.resume,
    required this.scope,
    required this.revision,
    required this.disabled,
    required this.editor,
    required this.content,
  });

  final double keyboard;
  final _ComposerPanel? panel;
  final bool resume;
  final (TextEditingController, String) scope;
  final int revision;
  final bool disabled;
  final Widget editor;
  final Widget? content;

  @override
  State<_ComposerTray> createState() => _ComposerTrayState();
}

class _ComposerTrayState extends State<_ComposerTray>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, value: 1);
  double _keyboardHeight = 0;
  double? _fromKeyboard;
  bool _returning = false;
  bool _switching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((flareReduceMotion(context) || !TickerMode.valuesOf(context).enabled) &&
        _clock.value != 1) {
      _clock.value = 1;
    }
  }

  @override
  void didUpdateWidget(_ComposerTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ime = widget.keyboard;
    final changed = oldWidget.panel != widget.panel;
    final visible = widget.panel != null;
    final reset =
        widget.disabled ||
        oldWidget.scope != widget.scope ||
        (!changed && oldWidget.revision != widget.revision);
    if (reset) {
      _fromKeyboard = null;
      _returning = false;
      _keyboardHeight = 0;
    }
    if (changed) {
      if (oldWidget.panel == null) {
        _fromKeyboard = _returning
            ? _keyboardHeight
            : math.max(ime, oldWidget.keyboard);
      }
      _returning =
          !reset &&
          !visible &&
          widget.resume &&
          (oldWidget.keyboard == 0 || _fromKeyboard != null);
    }
    if (ime == 0) _fromKeyboard = null;
    if (_returning && (changed || ime != oldWidget.keyboard)) {
      _releaseAfterMetricsSettle();
    }
    if (!visible && !_returning && ime > 0) _keyboardHeight = ime;
    if (reset ||
        ime > 0 ||
        oldWidget.keyboard > 0 ||
        _returning ||
        flareReduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      if (_clock.value != 1) _clock.value = 1;
    } else if (changed) {
      _switching = visible && oldWidget.panel != null;
      final opening = visible && !_switching;
      _clock.value = 0;
      _clock.animateTo(
        1,
        duration: opening ? FlareMotion.normal : FlareMotion.fast,
        curve: opening ? FlareMotion.normalCurve : FlareMotion.fastCurve,
      );
    }
  }

  // A display frame can repeat between IME updates. Confirm the pause once
  // before releasing the slot, including when no software keyboard arrives.
  void _releaseAfterMetricsSettle({bool confirming = false}) {
    final inset = widget.keyboard;
    final revision = widget.revision;
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_returning ||
            widget.revision != revision ||
            widget.keyboard != inset) {
          return;
        }
        if (!confirming) {
          _releaseAfterMetricsSettle(confirming: true);
          return;
        }
        setState(() {
          _returning = false;
          _keyboardHeight = inset;
        });
      });
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.panel != null;
    // Only the mention picker has its own input. Late editor insets still
    // count towards the measured height of the emoji and action trays.
    final keyboard = open
        ? _fromKeyboard ?? (widget.panel == _ComposerPanel.mention ? null : 0.0)
        : _returning
        ? _keyboardHeight
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _clock,
          child: widget.editor,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0,
              _switching
                  ? 0
                  : (open ? 1 : -1) *
                        FlareSizes.componentTrayMaxOffset *
                        (1 - _clock.value),
            ),
            child: child,
          ),
        ),
        Flexible(
          child: ClipRect(
            child: _TraySlot(
              inset: keyboard != null ? widget.keyboard : 0,
              target: keyboard,
              child: open ? _panel() : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _panel() {
    final actions = widget.panel == _ComposerPanel.more;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxHeight;
        // Preserve the paging grid and the search field even on a short window.
        final content = actions
            ? SingleChildScrollView(child: widget.content)
            : room < FlareComposerActionPanel.rowExtent * 2
            ? SingleChildScrollView(child: widget.content)
            : widget.content;
        final travel = room.clamp(
          FlareSizes.componentTrayMinOffset,
          FlareSizes.componentTrayMaxOffset,
        );
        return AnimatedBuilder(
          animation: _clock,
          child: content,
          builder: (context, child) {
            final remaining = 1 - _clock.value;
            return Transform.translate(
              offset: Offset(0, _switching ? 0 : remaining * travel),
              child: Opacity(
                opacity: 1 - remaining * (1 - FlareOpacity.tray),
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}

/// Measure once at the full available height. Clipping the already laid out
/// panel avoids relaying out the grid and the IME fighting over a shrinking
/// constraint. During the reverse handoff retain only its height, never UI.
class _TraySlot extends SingleChildRenderObjectWidget {
  const _TraySlot({required this.inset, required this.target, super.child});
  final double inset;
  final double? target;

  @override
  _RenderTraySlot createRenderObject(BuildContext context) =>
      _RenderTraySlot(inset, target);

  @override
  void updateRenderObject(BuildContext context, _RenderTraySlot renderObject) {
    if (renderObject.inset == inset && renderObject.target == target) return;
    renderObject
      ..inset = inset
      ..target = target
      ..markNeedsLayout();
  }
}

class _RenderTraySlot extends RenderProxyBox {
  _RenderTraySlot(this.inset, this.target);

  double inset;
  double? target;
  double _height = 0;

  @override
  void performLayout() {
    if (child case final panel?) {
      panel.layout(
        constraints.copyWith(maxHeight: constraints.maxHeight + inset),
        parentUsesSize: true,
      );
      _height = panel.size.height;
    }
    // With no previous IME measurement, hold the original total height as
    // a floor. On later swaps interpolate that total along the system inset.
    final extra = switch (target) {
      null => child == null ? 0.0 : _height,
      0 => _height - inset,
      final ime => _height * (1 - inset / ime),
    };
    size = constraints.constrain(
      Size(constraints.maxWidth, math.max(0, extra)),
    );
  }
}
