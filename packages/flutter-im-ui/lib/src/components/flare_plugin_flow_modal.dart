import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';

enum FlarePluginFlowDismissal { cancelled, finished, unavailable }

/// Owns the modal routes in one signed-in host. Ordinary page navigation
/// remains inside a modal's body.
class FlarePluginFlowStack {
  static const depthLimit = 3;
  final _routes = <String, DialogRoute<FlarePluginFlowDismissal>>{};

  bool contains(String id) => _routes.containsKey(id);

  Future<FlarePluginFlowDismissal>? open(
    BuildContext context, {
    required String id,
    required String? parentId,
    required WidgetBuilder builder,
  }) {
    if (contains(id) ||
        _routes.length >= depthLimit ||
        parentId != _routes.keys.lastOrNull) {
      return null;
    }
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    if (navigator == null) return null;
    final route = DialogRoute<FlarePluginFlowDismissal>(
      context: context,
      barrierDismissible: false,
      builder: builder,
    );
    _routes[id] = route;
    return navigator.push(route).then((result) async {
      if (identical(_routes[id], route)) _routes.remove(id);
      await route.completed;
      return result ?? FlarePluginFlowDismissal.cancelled;
    });
  }

  void close(String id, FlarePluginFlowDismissal dismissal) {
    final branch = _routes.keys.skipWhile((key) => key != id).toList();
    for (final key in branch.reversed) {
      final route = _routes.remove(key);
      if (route != null && route.isActive) {
        route.navigator?.removeRoute(
          route,
          key == id ? dismissal : FlarePluginFlowDismissal.finished,
        );
      }
    }
  }

  void reset() {
    final first = _routes.keys.firstOrNull;
    if (first != null) close(first, FlarePluginFlowDismissal.finished);
  }
}

/// Shared modal frame. Its provider identity remains visible throughout
/// navigation in the content.
class FlarePluginFlowModal extends StatelessWidget {
  const FlarePluginFlowModal({
    super.key,
    required this.providerName,
    this.providerIcon,
    required this.onClose,
    required this.child,
  });

  final String providerName;
  final String? providerIcon;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final icon = providerIcon;
    final compact =
        MediaQuery.sizeOf(context).width < FlareSizes.appShellCompactMinWidth;
    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(FlareSizes.spacingMd),
          child: Row(
            spacing: FlareSizes.spacingSm,
            children: [
              FlareIcon(
                icon != null && flareIconMap.containsKey(icon)
                    ? icon
                    : 'plugin',
              ),
              Expanded(
                child: Text(
                  providerName,
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeLg,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              FlareIconButton(
                icon: 'close',
                semanticLabel: MaterialLocalizations.of(
                  context,
                ).closeButtonTooltip,
                onPressed: onClose,
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
    return compact
        ? Dialog.fullscreen(backgroundColor: colors.bgPrimary, child: body)
        : Dialog(
            backgroundColor: colors.bgPrimary,
            clipBehavior: Clip.antiAlias,
            constraints: const BoxConstraints(maxWidth: 720),
            child: body,
          );
  }
}
