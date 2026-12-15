part of 'application_composition.dart';

/// A stable slot at the trailing edge, independent of the width reserved by
/// the row. Changing the owning content drops any closing panel immediately.
class _WorkspaceInspector extends StatefulWidget {
  const _WorkspaceInspector({
    super.key,
    required this.panel,
    required this.width,
    required this.overlay,
    required this.availableWidth,
  });

  final Widget? panel;
  final double width;
  final bool overlay;
  final double? availableWidth;

  @override
  State<_WorkspaceInspector> createState() => _WorkspaceInspectorState();
}

class _WorkspaceInspectorState extends State<_WorkspaceInspector>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: FlareMotion.normal,
    reverseDuration: FlareMotion.fast,
    value: 0,
  );
  late final _t = _progress.drive(CurveTween(curve: FlareMotion.normalCurve));
  late Widget? _panel = widget.panel;
  late double _width = widget.width;
  late bool _overlay = widget.overlay;

  @override
  void initState() {
    super.initState();
    _settle();
  }

  bool get _animate =>
      !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;

  void _settle() {
    _panel = widget.panel;
    _progress.value = _panel == null ? 0 : 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animate) _settle();
  }

  @override
  void didUpdateWidget(_WorkspaceInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.panel != null) {
      _width = widget.width;
      _overlay = widget.overlay;
    }
    if (!_animate || oldWidget.availableWidth != widget.availableWidth) {
      _settle();
    } else if (widget.panel != null) {
      final changed = _panel != null && _panel!.key != widget.panel!.key;
      _panel = widget.panel;
      if (changed) {
        _progress.value = 1;
      } else if (oldWidget.panel == null) {
        _progress.forward();
      }
    } else if (oldWidget.panel != null) {
      if (_progress.isDismissed) {
        _panel = null;
      } else {
        _progress.reverse().then((_) {
          if (mounted && widget.panel == null) setState(() => _panel = null);
        });
      }
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final panel = _panel;
    if (panel == null) return const SizedBox.shrink();
    final closing = widget.panel == null;
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final body = FlareContentTransition(
      changeKey: panel.key ?? panel.runtimeType,
      child: panel,
    );
    return IgnorePointer(
      ignoring: closing,
      child: ExcludeSemantics(
        excluding: closing,
        child: ExcludeFocus(
          excluding: closing,
          child: TickerMode(
            enabled: !closing,
            child: AnimatedBuilder(
              animation: _t,
              builder: (_, child) => Transform.translate(
                offset: Offset(
                  direction *
                      FlareSizes.componentInspectorOffset *
                      (1 - _t.value),
                  0,
                ),
                child: child,
              ),
              child: FadeTransition(
                opacity: _t.drive(
                  Tween(begin: FlareOpacity.inspector, end: 1.0),
                ),
                child: SizedBox(
                  width: _width,
                  child: _overlay
                      ? Material(elevation: FlareSizes.spacingSm, child: body)
                      : body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
