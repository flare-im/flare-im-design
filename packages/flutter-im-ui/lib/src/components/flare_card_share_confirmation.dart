import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/forward_record.dart';
import '../models/message_content.dart';
import '../models/message_preview.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_button.dart';
import 'flare_screen_header.dart';

/// Preview inline forwards as the card shown in the timeline. A merged
/// history stays a record. The host still forwards the original messages.
List<FlareMessageContent> flareCardShareItems(
  Iterable<FlareMessageContent> selection,
) {
  final items = <FlareMessageContent>[];
  var hasCard = false;
  for (var item in selection) {
    while (item is FlareForwardContent &&
        item.mode != FlareForwardMode.merged &&
        item.items.length == 1) {
      item = flareForwardItemContent(item.items.single);
    }
    if (item is FlareCardContent && item.kind != FlareCardKind.generic) {
      hasCard = true;
    }
    items.add(item);
  }
  return hasCard ? items : const [];
}

/// Review the chosen card or forwarded selection in the current picker sheet.
/// The host supplies the same display names and recipients it will send to.
class FlareCardShareConfirmation extends StatelessWidget {
  const FlareCardShareConfirmation({
    super.key,
    required this.items,
    required this.recipients,
    required this.onSend,
    required this.onReselect,
    required this.onCancel,
    this.busy = false,
    this.blockedReason,
  });

  final List<FlareMessageContent> items;
  final List<FlareForwardTarget> recipients;
  final VoidCallback? onSend;
  final VoidCallback onReselect;
  final VoidCallback? onCancel;
  final bool busy;
  final String? blockedReason;

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    return SingleChildScrollView(
      child: Column(
        children: [
          FlareScreenHeader(
            title: strings.cardShareConfirm,
            actions: [
              FlareButton(
                variant: FlareButtonVariant.text,
                label: strings.cancel,
                onPressed: busy ? null : onCancel,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(FlareSizes.spacingLg),
            child: Column(
              children: [
                for (final item in items) _preview(item, strings, colors),
                Text(
                  strings.cardShareTo,
                  style: TextStyle(color: colors.textSecondary),
                ),
                for (final target in recipients)
                  Text(
                    target.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSize2xl,
                    ),
                  ),
                const SizedBox(height: FlareSizes.spacingXl),
                if (blockedReason case final reason?)
                  Semantics(
                    liveRegion: true,
                    child: Text(reason, textAlign: TextAlign.center),
                  ),
                FlareButton(
                  label: strings.send,
                  block: true,
                  size: FlareControlSize.lg,
                  loading: busy,
                  disabled:
                      blockedReason != null ||
                      items.isEmpty ||
                      recipients.isEmpty,
                  onPressed: onSend,
                ),
                const SizedBox(height: FlareSizes.spacingSm),
                FlareButton(
                  label: strings.cardShareReselect,
                  block: true,
                  size: FlareControlSize.lg,
                  variant: FlareButtonVariant.secondary,
                  onPressed: busy ? null : onReselect,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(
    FlareMessageContent item,
    FlareStrings strings,
    FlareColors colors,
  ) {
    if (item is! FlareCardContent) {
      return Padding(
        padding: const EdgeInsets.only(bottom: FlareSizes.spacingMd),
        child: Text(
          flareMessagePreviewText(item, strings),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return Column(
      children: [
        ExcludeSemantics(
          child: FlareAvatar(
            userId: item.userId ?? item.title,
            displayName: item.title,
            avatarUrl: item.imageUrl,
            group: item.kind == FlareCardKind.group,
            size: FlareSizes.controlHeightLg,
          ),
        ),
        const SizedBox(height: FlareSizes.spacingSm),
        Text(
          item.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: FlareSizes.fontSize3xl,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(switch (item.kind) {
          FlareCardKind.personal => strings.cardPersonal,
          FlareCardKind.group => strings.cardGroupReadOnly,
          FlareCardKind.generic => strings.actionCard,
        }, style: TextStyle(color: colors.textSecondary)),
        const SizedBox(height: FlareSizes.spacingLg),
      ],
    );
  }
}
