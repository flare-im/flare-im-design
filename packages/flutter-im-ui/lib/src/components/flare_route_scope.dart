import 'dart:async';

import 'package:flutter/widgets.dart';

/// Owns the transient routes opened for one permission or session. Revoke the
/// scope when that access ends, even if another page now covers those routes.
class FlareRouteScope {
  final _routes = <ModalRoute<dynamic>>{};
  bool _revoked = false;

  bool get revoked => _revoked;

  /// Call in the presented route's builder, never on the launching page.
  Widget guard(BuildContext context, Widget child) {
    final route = ModalRoute.of(context)!;
    if (revoked) {
      _close(route);
      return const SizedBox.shrink();
    }
    if (_routes.add(route)) {
      route.popped.then((_) => _routes.remove(route));
    }
    return child;
  }

  void revoke() {
    if (revoked) return;
    _revoked = true;
    for (final route in _routes.toList().reversed) {
      _close(route);
    }
  }

  // An owner may disappear while the navigator is rebuilding.
  void _close(ModalRoute<dynamic> route) {
    scheduleMicrotask(() {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }
}
