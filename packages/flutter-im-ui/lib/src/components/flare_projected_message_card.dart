import 'package:flutter/material.dart';

import '../models/message_data.dart';
import '../models/message_intent.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_media_image.dart';
import 'flare_message_card_shell.dart';

class FlareMessageCardActions extends InheritedWidget {
  const FlareMessageCardActions({
    super.key,
    required this.available,
    required this.invoke,
    required super.child,
  });

  final Set<FlareMessageIntentAction> available;
  final ValueChanged<FlareMessageIntent> invoke;

  static FlareMessageCardActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareMessageCardActions>();

  @override
  bool updateShouldNotify(FlareMessageCardActions oldWidget) =>
      available != oldWidget.available || invoke != oldWidget.invoke;
}

class FlareProjectedMessageCard extends StatelessWidget {
  const FlareProjectedMessageCard({
    super.key,
    required this.message,
    required this.selecting,
  });

  final FlareMessageData message;
  final bool selecting;

  @override
  Widget build(BuildContext context) {
    final card = message.cardPresentation!;
    final controls = FlareMessageCardActions.maybeOf(context);
    final colors = FlareColors.of(context);
    final actions = [
      for (final item in card.actions)
        if (!selecting && controls?.available.contains(item.action) == true)
          item,
    ];
    final preview = flareMediaImageProvider(card.previewUrl);
    return FlareMessageCardShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: FlareSizes.spacingSm,
        children: [
          Text(
            card.label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
          Text(
            card.title,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareSizes.fontSizeLg,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (preview != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
              child: Image(
                image: preview,
                width: double.infinity,
                height: 128,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          if (card.body.isNotEmpty)
            Text(card.body, style: TextStyle(color: colors.textPrimary)),
          for (final detail in card.details)
            Wrap(
              spacing: FlareSizes.spacingSm,
              children: [
                Text(
                  detail.label,
                  style: TextStyle(color: colors.textSecondary),
                ),
                Text(detail.value, style: TextStyle(color: colors.textPrimary)),
              ],
            ),
          if (card.status.isNotEmpty)
            Text(
              card.status,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: FlareSizes.fontSizeSm,
              ),
            ),
          if (actions.isNotEmpty)
            Wrap(
              spacing: FlareSizes.spacingSm,
              runSpacing: FlareSizes.spacingXs,
              children: [
                for (final item in actions)
                  FlareButton(
                    label: item.label,
                    block: actions.length == 1,
                    maintainTouchTarget: true,
                    onPressed: () =>
                        controls!.invoke(FlareRowIntent(item.action, message)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
