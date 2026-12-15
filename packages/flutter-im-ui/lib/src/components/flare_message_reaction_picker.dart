import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_message_action_key.dart';
import 'flare_action_menu.dart';
import 'flare_route_scope.dart';

/// Quick reactions the sheet offers when the host passes none; the same set on
/// every platform.
const flareQuickReactions = <String>['👍', '❤️', '😂', '😮', '😢', '🎉'];

/// The quick reactions in one row: each emoji at
/// `sizes.component.messageReactionSize` on a key at least `touchTargetMin`
/// wide and `messageReactionHitHeight` tall, with no fill; the ones in
/// [selected] (the viewer's own reactions) are outlined. Picking one again is
/// the host's toggle. Too narrow, the row scrolls sideways; with [fill] the keys
/// share the width they are given instead (the pointer picker).
class FlareMessageReactionStrip extends StatelessWidget {
  const FlareMessageReactionStrip({
    super.key,
    this.reactions = flareQuickReactions,
    this.selected = const {},
    this.fill = false,
    this.autofocus = false,
    this.onReact,
  });

  final List<String> reactions;
  final Set<String> selected;
  final bool fill;

  /// Focus the first key when the strip appears (the pointer picker).
  final bool autofocus;
  final ValueChanged<String>? onReact;

  /// Locates the key of [emoji] (tests).
  static Key keyOf(String emoji) => ValueKey('flare-message-reaction:$emoji');

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    Widget key(int index) {
      final emoji = reactions[index];
      final chosen = selected.contains(emoji);
      final tap = onReact == null ? null : () => onReact!(emoji);
      // The prototype's sheet cells: r14, 58 × 44 (S3).
      final shape = BorderRadius.circular(FlareSizes.radiusXl);
      return Semantics(
        key: keyOf(emoji),
        button: true,
        selected: chosen,
        enabled: tap != null,
        onTap: tap,
        label: emoji,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: FlareMessageActionKey(
            autofocus: autofocus && index == 0,
            onTap: tap,
            borderRadius: shape,
            child: Container(
              // Filling a picker the keys share its width; on a sheet each is
              // a touch target.
              constraints: BoxConstraints(
                minWidth: fill ? 0 : 58,
                minHeight: fill
                    ? FlareSizes.componentMessageReactionHitHeight
                    : FlareSizes.touchTargetMin,
              ),
              decoration: BoxDecoration(
                borderRadius: shape,
                border: chosen
                    ? Border.all(color: colors.borderSelected, width: 1.5)
                    : null,
              ),
              // heightFactor keeps a key its own height where the anchored
              // picker's panel offers the whole screen height.
              child: Center(
                heightFactor: 1,
                child: Text(
                  emoji,
                  style: const TextStyle(
                    fontSize: FlareSizes.componentMessageReactionSize,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (fill) {
      return Row(
        children: [
          for (var i = 0; i < reactions.length; i++) Expanded(child: key(i)),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [for (var i = 0; i < reactions.length; i++) key(i)],
          ),
        ),
      ),
    );
  }
}

/// The pointer reaction picker: [flareQuickReactions] in one row,
/// `sizes.component.messageReactionPickerWidth` wide (grown with the text
/// scale), anchored like a menu. The hover toolbar's ☺ opens it in one step and
/// the message menu's reactions row opens it in place of the menu. The arrow
/// keys move between the reactions; Escape closes it with [escaped], so a
/// caller that came from the menu returns there.
class FlareMessageReactionPicker extends StatelessWidget {
  const FlareMessageReactionPicker({
    super.key,
    this.reactions = flareQuickReactions,
    this.selected = const {},
    this.submenu = false,
  });

  final List<String> reactions;

  /// The viewer's own reactions, outlined.
  final Set<String> selected;

  /// Escape returns to the parent menu without leaving this surface behind.
  final bool submenu;

  /// What [show] completes with when Escape closed the picker.
  static const String escaped = '';

  /// Shows the picker at [anchor] (a global rect, or the point of a secondary
  /// click as an empty one) and completes with the picked emoji, [escaped]
  /// after Escape, or null when dismissed otherwise.
  static Future<String?> show(
    BuildContext context, {
    Rect? anchor,
    FlareRouteScope? scope,
    bool submenu = false,
    List<String> reactions = flareQuickReactions,
    Set<String> selected = const {},
  }) => FlareAnchoredMenu.show<String>(
    context,
    menu: true,
    anchor: anchor,
    builder: (route) {
      final picker = FlareMessageReactionPicker(
        reactions: reactions,
        selected: selected,
        submenu: submenu,
      );
      return scope?.guard(route, picker) ?? picker;
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final radius = BorderRadius.circular(FlareSizes.radiusLg);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            FlareAnchoredMenu.close(context, escaped, replacing: submenu),
      },
      child: Semantics(
        container: true,
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: FlareStrings.of(context).messageActionReactions,
        child: SizedBox(
          width: MediaQuery.textScalerOf(
            context,
          ).scale(FlareSizes.componentMessageReactionPickerWidth),
          child: Material(
            type: MaterialType.transparency,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.bgElevated,
                border: Border.all(color: colors.borderPrimary),
                borderRadius: radius,
                boxShadow: FlareShadows.of(Theme.of(context).brightness).lg,
              ),
              child: Padding(
                padding: const EdgeInsets.all(FlareSizes.spacingXs),
                child: FlareAnchoredMenu.label(
                  context,
                  FocusTraversalGroup(
                    child: FlareMessageReactionStrip(
                      reactions: reactions,
                      selected: selected,
                      fill: true,
                      autofocus: true,
                      onReact: (emoji) =>
                          FlareAnchoredMenu.close(context, emoji),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
