part of 'flare_bottom_sheet.dart';

class _SheetRoute<T> extends ModalBottomSheetRoute<T>
    with FlareOverlayMotion<T> {
  _SheetRoute({
    required BuildContext context,
    required this.responsive,
    required this.drag,
    required bool asModal,
    required super.builder,
    required super.isDismissible,
    required super.enableDrag,
    required super.modalBarrierColor,
    required super.constraints,
  }) : reduceMotion = flareReduceMotion(context),
       _scopes = flareOverlayScopes(context),
       super(
         isScrollControlled: true,
         useSafeArea: true,
         backgroundColor: Colors.transparent,
         elevation: 0,
         barrierLabel: MaterialLocalizations.of(context).scrimLabel,
         barrierOnTapHint: MaterialLocalizations.of(
           context,
         ).scrimOnTapHint(MaterialLocalizations.of(context).bottomSheetLabel),
         sheetAnimationStyle: AnimationStyle(
           duration: asModal ? FlareMotion.fast : FlareMotion.slow,
           reverseDuration: FlareMotion.fast,
           curve: drag == null
               ? FlareMotion.slowCurve
               : _MessageSheetCurve(drag),
           reverseCurve: FlareMotion.fastCurve.flipped,
         ),
       );

  @override
  final bool reduceMotion;
  final bool responsive;
  final _MessageSheetDrag? drag;
  final Widget Function(Widget) _scopes;

  // Keep one route across resize. On phones Material owns the drag and
  // settles the very same clock as the scrim, even for responsive prompts.
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _scopes(
    Builder(
      builder: (inner) {
        if (!responsive || flareCapabilitiesOf(inner).bottomSheet) {
          final page = super.buildPage(inner, animation, secondaryAnimation);
          return drag?.listen(this, controller!, page) ?? page;
        }
        return SafeArea(
          child: FadeTransition(
            opacity: animation.drive(CurveTween(curve: FlareMotion.fastCurve)),
            child: Material(
              type: MaterialType.transparency,
              child: Builder(builder: builder),
            ),
          ),
        );
      },
    ),
  );

  @override
  Curve get barrierCurve {
    final enter = Interval(
      0,
      FlareMotion.fast.inMilliseconds / transitionDuration.inMilliseconds,
      curve: FlareMotion.fastCurve,
    );
    return drag == null ? enter : _MessageSheetCurve(drag!, scrim: enter);
  }
}

/// Blocks the scrim, Escape and back while the sheet is not dismissible or
/// while the host's busy flag is up. Material routes the scrim through
/// `Navigator.maybePop`, so this guard holds for it too.
class _PopGuard extends StatelessWidget {
  const _PopGuard({
    required this.dismissible,
    required this.busy,
    required this.child,
  });

  final bool dismissible;
  final ValueListenable<bool>? busy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final busy = this.busy;
    if (busy == null) return PopScope(canPop: dismissible, child: child);
    return ValueListenableBuilder<bool>(
      valueListenable: busy,
      builder: (_, isBusy, child) =>
          PopScope(canPop: dismissible && !isBusy, child: child!),
      child: child,
    );
  }
}

/// Material switches its position animation to the raw route clock when it
/// wins a drag. Freeze that clock on contact and put the painted position in
/// it first, so grabbing a partially entered sheet never changes its height.
class _MessageSheetDrag {
  int? _pointer;
  ({double position, double scrim})? origin;

  Widget listen(_SheetRoute route, AnimationController clock, Widget child) {
    void release(PointerEvent event) {
      if (_pointer != event.pointer) return;
      _pointer = null;
      // Material resolves the gesture arena and the native close threshold
      // on this very up. Only a still-visible sheet needs a return curve.
      scheduleMicrotask(() {
        if (_pointer != null || !route.isCurrent || clock.isCompleted) return;
        clock.animateTo(
          1,
          duration: clock.reverseDuration! * (1 - clock.value),
          curve: FlareMotion.fastCurve,
        );
      });
    }

    return Listener(
      onPointerDown: (event) {
        if (_pointer != null || !route.isCurrent) return;
        _pointer = event.pointer;
        final position = route.sheetAnimationStyle!.curve!.transform(
          clock.value,
        );
        origin = (
          position: position,
          scrim: route.barrierCurve.transform(clock.value),
        );
        clock.value = position;
      },
      onPointerUp: release,
      onPointerCancel: release,
      child: child,
    );
  }
}

/// Keep the faster opening scrim continuous at the grab point. Below that
/// position it follows the fraction of the sheet still on screen.
class _MessageSheetCurve extends Curve {
  const _MessageSheetCurve(this.drag, {this.scrim});
  final _MessageSheetDrag drag;
  final Curve? scrim;

  @override
  double transformInternal(double t) {
    final from = drag.origin;
    if (from == null) return (scrim ?? FlareMotion.slowCurve).transform(t);
    if (scrim == null) return t;
    if (t <= from.position) return from.scrim * t / from.position;
    return from.scrim +
        (1 - from.scrim) * (t - from.position) / (1 - from.position);
  }
}
