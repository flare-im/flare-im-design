import 'package:flutter/widgets.dart';

import 'flare_route_scope.dart';

/// Page actions may open independent routes above the page's navigator.
class FlarePluginActionScope extends InheritedWidget {
  const FlarePluginActionScope({
    super.key,
    required this.routes,
    required super.child,
  });

  final FlareRouteScope routes;

  static FlareRouteScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FlarePluginActionScope>()?.routes;

  @override
  bool updateShouldNotify(FlarePluginActionScope oldWidget) =>
      routes != oldWidget.routes;
}
