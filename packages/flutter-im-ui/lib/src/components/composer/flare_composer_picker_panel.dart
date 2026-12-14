import 'package:flutter/material.dart';

import '../../tokens/flare_strings.dart';
import '../../tokens/flare_tokens.dart';
import '../flare_icon.dart';
import '../icon_control.dart';

/// Shared surface for emoji, stickers and the phone mention picker.
class FlareComposerPickerPanel extends StatelessWidget {
  const FlareComposerPickerPanel({
    super.key,
    required this.heading,
    required this.filter,
    required this.body,
    required this.onClose,
    this.height = FlareSizes.componentEmojiPanelHeight,
  });

  final Widget heading;
  final Widget filter;
  final Widget body;
  final VoidCallback? onClose;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlareSizes.spacingLg - 2,
          FlareSizes.spacing2sm,
          FlareSizes.spacingLg - 2,
          FlareSizes.spacingLg - 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlareSizes.spacingSm,
          children: [
            Row(
              spacing: FlareSizes.spacingXs,
              children: [
                Expanded(child: heading),
                if (onClose != null)
                  FlareIconControl(
                    label: FlareStrings.of(context).collapse,
                    onTap: onClose,
                    minWidth: 34,
                    minHeight: 34,
                    child: FlareIcon(
                      'close',
                      size: FlareSizes.iconSizeMd,
                      color: FlareColors.of(context).textSecondary,
                    ),
                  ),
              ],
            ),
            filter,
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
