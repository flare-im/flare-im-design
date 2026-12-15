import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_overlay.dart';
import 'flare_route_scope.dart';

/// A root dialog can cover a tab whose own Navigator still reports its
/// top route as current. Check every enclosing route before claiming a source.
bool canShowMediaDialog(BuildContext context) {
  BuildContext? origin = context;
  while (origin != null) {
    if (!origin.mounted || ModalRoute.isCurrentOf(origin) == false)
      return false;
    origin = origin.findAncestorStateOfType<NavigatorState>()?.context;
  }
  return true;
}

Future<void> showMediaDialog(
  BuildContext context,
  WidgetBuilder builder, {
  FlareRouteScope? scope,
}) async {
  if (!canShowMediaDialog(context)) return;
  final route = _MediaDialog(
    builder,
    flareReduceMotion(context),
    scope ?? context.findAncestorStateOfType<MediaDialogOwner>()?.activeVideo,
  );
  await Navigator.of(context, rootNavigator: true).push(route);
  // A pop starts the exit. Keep watching the source until its last frame.
  await route.completed;
}

/// The timeline outlives its visible cells and their download-key rebuilds.
abstract class MediaDialogOwner<T extends StatefulWidget> extends State<T> {
  FlareRouteScope? activeVideo;
}

class _MediaDialog extends RawDialogRoute<void> with FlareOverlayMotion<void> {
  _MediaDialog(WidgetBuilder builder, this.reduceMotion, FlareRouteScope? scope)
    : super(
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: FlareMotion.normal,
        pageBuilder: (context, _, _) => builder(context),
        transitionBuilder: (context, animation, _, child) => IgnorePointer(
          ignoring: animation.status == AnimationStatus.reverse,
          child: FadeTransition(
            opacity: animation.drive(
              CurveTween(curve: FlareMotion.normalCurve),
            ),
            // Guard the transition itself, including a pre-frame revocation
            // or a pop in progress, without rebuilding the media on each tick.
            child: scope?.guard(context, child) ?? child,
          ),
        ),
      );

  @override
  final bool reduceMotion;

  @override
  Duration get reverseTransitionDuration => FlareMotion.fast;
}
