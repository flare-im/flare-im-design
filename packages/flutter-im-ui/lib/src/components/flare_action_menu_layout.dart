part of 'flare_action_menu.dart';

/// Shared route and foreground treatment for menu items and reaction keys.
@internal
abstract final class FlareAnchoredMenu {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required bool menu,
    Rect? anchor,
    Size? size,
  }) {
    final navigator = Navigator.of(context);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final themed = FlareActionMenu._themeOf(context);
    return navigator.push<T>(
      _ActionMenuRoute<T>(
        menu: menu,
        // A framed search panel at a point has no trigger bounds to grow from.
        pointPanel: size != null && anchor?.size == Size.zero,
        anchor: FlareActionMenu._overlayRect(
          navigator,
          anchor ?? FlareActionMenu._globalRect(context),
        ),
        barrierLabel: FlareStrings.of(context).close,
        reduceMotion: flareReduceMotion(context),
        builder: (routeContext) => themes.wrap(
          themed(
            size == null
                ? builder(routeContext)
                : _FramedPanel(size: size, child: builder(routeContext)),
          ),
        ),
      ),
    );
  }

  static void close(
    BuildContext context,
    String result, {
    bool replacing = false,
  }) {
    final route = ModalRoute.of(context);
    if (route?.isCurrent != true) return;
    if (replacing && route is _ActionMenuRoute) route.skipExit();
    Navigator.of(context).pop(result);
  }

  static Widget label(BuildContext context, Widget child) {
    final route = ModalRoute.of(context);
    if (route is! _ActionMenuRoute || !route.menu) return child;
    return FadeTransition(opacity: route._labelOpacity, child: child);
  }
}

/// The anchored presentation: no scrim, closed by a tap outside, Escape or
/// system back; focus stays inside while it is open.
class _ActionMenuRoute<T> extends PopupRoute<T> with FlareOverlayMotion<T> {
  _ActionMenuRoute({
    required this.anchor,
    required this.menu,
    required this.pointPanel,
    required this.barrierLabel,
    required this.reduceMotion,
    required this.builder,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  final Rect? anchor;
  final bool menu;
  final bool pointPanel;

  double get _alpha {
    if (menu) return FlareOpacity.menu;
    return pointPanel ? FlareOpacity.search : FlareOpacity.toolPanel;
  }

  @override
  final bool reduceMotion;
  final WidgetBuilder builder;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => FlareMotion.fast;

  double? _exitFrom;
  late final _labelOpacity = animation!.drive(
    Animatable<double>.fromCallback(
      (value) => _exitFrom == null
          ? FlareOpacity.menu +
                (1 - FlareOpacity.menu) * FlareMotion.fastCurve.transform(value)
          : _exitOpacity,
    ),
  );

  // A smaller submenu may not cover this route. Remove the old backing
  // with its labels in the same frame, keeping normal pop and focus handling.
  void skipExit() => controller!.reverseDuration = Duration.zero;

  @override
  bool didPop(T? result) {
    if (!willHandlePopInternally) _exitFrom = animation!.value;
    return super.didPop(result);
  }

  Widget _transition(BuildContext context, Widget? child) {
    final t = FlareMotion.fastCurve.transform(_exitFrom ?? animation!.value);
    if (menu) {
      // The overlay and the anchor use the same coordinates. Even a menu
      // placed above its trigger grows from the original click.
      final origin = Directionality.of(context) == TextDirection.rtl
          ? anchor?.centerLeft
          : anchor?.centerRight;
      return Transform.scale(
        scale:
            FlareSizes.componentMenuScale +
            (1 - FlareSizes.componentMenuScale) * t,
        alignment: origin == null ? Alignment.center : Alignment.topLeft,
        origin: origin,
        child: child,
      );
    }
    final scale = pointPanel ? 1.0 : FlareSizes.componentToolPanelScale;
    final offset = pointPanel
        ? FlareSizes.componentSearchOffset
        : FlareSizes.componentToolPanelOffset;
    final alpha = _alpha;
    return Transform.translate(
      offset: Offset(0, offset * (1 - t)),
      child: Transform.scale(
        scale: scale + (1 - scale) * t,
        child: Opacity(
          opacity: _exitFrom == null ? alpha + (1 - alpha) * t : _exitOpacity,
          child: child,
        ),
      ),
    );
  }

  double get _exitOpacity {
    final from = _exitFrom!;
    if (from == 0) return 0;
    final start = _alpha;
    final alpha = start + (1 - start) * FlareMotion.fastCurve.transform(from);
    return alpha *
        FlareMotion.fastCurve.flipped.transform(animation!.value / from);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final padding = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    Widget animate(Widget child) => AnimatedBuilder(
      animation: animation,
      builder: _transition,
      child: child,
    );
    final panel = Builder(builder: builder);
    final layout = CustomSingleChildLayout(
      delegate: _AnchoredMenuLayout(
        anchor: anchor,
        safe: EdgeInsets.fromLTRB(
          padding.left,
          padding.top,
          padding.right,
          math.max(padding.bottom, keyboard),
        ),
        textDirection: Directionality.of(context),
      ),
      child: menu ? panel : animate(panel),
    );
    return menu ? animate(layout) : layout;
  }
}

/// Places the menu at its trigger: aligned to the trigger's end edge, below it,
/// or above it when only there it fits; always inside the safe area.
class _AnchoredMenuLayout extends SingleChildLayoutDelegate {
  _AnchoredMenuLayout({
    required this.anchor,
    required this.safe,
    required this.textDirection,
    this.rail = false,
  });

  final bool rail;
  final Rect? anchor;
  final EdgeInsets safe;
  final TextDirection textDirection;

  static const double _margin = FlareSizes.spacingSm;
  static const double _gap = FlareSizes.spacingXs;

  Rect _bounds(Size size) {
    final left = safe.left + _margin;
    final top = safe.top + _margin;
    return Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - safe.right - _margin),
      math.max(top, size.height - safe.bottom - _margin),
    );
  }

  static double _below(Rect bounds, Rect anchor) =>
      bounds.bottom - anchor.bottom - _gap;

  static double _above(Rect bounds, Rect anchor) =>
      anchor.top - _gap - bounds.top;

  static double _clamp(double value, double low, double high) =>
      value < low ? low : (value > high ? math.max(low, high) : value);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final bounds = _bounds(constraints.biggest);
    var height = bounds.height;
    final anchor = this.anchor;
    if (anchor != null && !rail) {
      final side = math.max(_below(bounds, anchor), _above(bounds, anchor));
      // Beside the trigger whenever a row fits there; over it otherwise.
      if (side >= FlareSizes.touchTarget) height = math.min(height, side);
    }
    return BoxConstraints.loose(Size(bounds.width, height));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final bounds = _bounds(size);
    final anchor = this.anchor;
    if (anchor == null) {
      return Offset(
        _clamp(
          bounds.center.dx - childSize.width / 2,
          bounds.left,
          bounds.right - childSize.width,
        ),
        _clamp(
          bounds.center.dy - childSize.height / 2,
          bounds.top,
          bounds.bottom - childSize.height,
        ),
      );
    }
    final rtl = textDirection == TextDirection.rtl;
    if (rail) {
      // Keep the menu eight pixels outside the rail, even as its key
      // scrolls vertically in a short window.
      const inset = FlareSizes.navigationRailWidth / 2 + _margin;
      final x = anchor.center.dx + (rtl ? -inset - childSize.width : inset);
      return Offset(
        _clamp(x, bounds.left, bounds.right - childSize.width),
        _clamp(anchor.top + _gap, bounds.top, bounds.bottom - childSize.height),
      );
    }
    final below = _below(bounds, anchor);
    final above = _above(bounds, anchor);
    final placeBelow =
        childSize.height <= below ||
        (childSize.height > above && below >= above);
    // A trigger's menu lines up with the trigger's end edge; a point (a
    // secondary click) opens from it towards the end, as the Vue menu at x/y.
    final point = anchor.width == 0;
    final x = point
        ? (rtl ? anchor.left - childSize.width : anchor.left)
        : (rtl ? anchor.left : anchor.right - childSize.width);
    final y = placeBelow
        ? anchor.bottom + _gap
        : anchor.top - _gap - childSize.height;
    return Offset(
      _clamp(x, bounds.left, bounds.right - childSize.width),
      _clamp(y, bounds.top, bounds.bottom - childSize.height),
    );
  }

  @override
  bool shouldRelayout(_AnchoredMenuLayout oldDelegate) =>
      rail != oldDelegate.rail ||
      anchor != oldDelegate.anchor ||
      safe != oldDelegate.safe ||
      textDirection != oldDelegate.textDirection;
}

/// The raised box [FlareActionMenu.showPanel] draws around a sized panel.
class _FramedPanel extends StatelessWidget {
  const _FramedPanel({required this.size, required this.child});

  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final radius = BorderRadius.circular(FlareSizes.radiusXl);
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: colors.bgElevated,
        borderRadius: radius,
        border: Border.all(color: colors.borderPrimary),
        boxShadow: FlareShadows.of(Theme.of(context).brightness).lg,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}
