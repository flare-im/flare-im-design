import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_icon.dart';

/// Shared trigger for the select, time and date sheets.
class FlarePickerField extends StatelessWidget {
  const FlarePickerField({
    required this.value,
    required this.placeholder,
    required this.size,
    required this.minWidth,
    required this.disabled,
    required this.open,
    required this.onOpen,
    this.icon,
  });

  final String? value;
  final String? placeholder;
  final FlareControlSize size;
  final double minWidth;
  final bool disabled;
  final bool open;
  final VoidCallback onOpen;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final duration = MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? Duration.zero
        : FlareMotion.fast;
    final height = switch (size) {
      FlareControlSize.sm => FlareSizes.controlHeightSm,
      FlareControlSize.md => FlareSizes.controlHeightMd,
      FlareControlSize.lg => FlareSizes.controlHeightLg,
    };
    final padding = switch (size) {
      FlareControlSize.sm => FlareSizes.spacing2sm,
      FlareControlSize.md => FlareSizes.spacingMd,
      FlareControlSize.lg => FlareSizes.spacing2md,
    };
    return Semantics(
      button: true,
      enabled: !disabled,
      child: Opacity(
        opacity: disabled ? FlareOpacity.disabled : 1,
        child: MouseRegion(
          cursor: disabled
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: disabled ? null : onOpen,
            child: AnimatedContainer(
              duration: duration,
              padding: EdgeInsets.symmetric(horizontal: padding),
              constraints: BoxConstraints(
                minWidth: minWidth,
                minHeight: height,
              ),
              decoration: BoxDecoration(
                color: colors.bgSecondary,
                borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
                border: Border.all(
                  color: open ? colors.borderSelected : colors.borderPrimary,
                ),
                boxShadow: open
                    ? [
                        BoxShadow(
                          color: colors.focusRing,
                          spreadRadius: FlareSizes.componentFocusRingWidth,
                        ),
                      ]
                    : null,
              ),
              child: _label(colors, duration),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(FlareColors colors, Duration duration) {
    final font = switch (size) {
      FlareControlSize.sm => FlareSizes.fontSizeMd,
      FlareControlSize.md => FlareSizes.fontSizeLg,
      FlareControlSize.lg => FlareSizes.fontSizeXl,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: FlareSizes.spacingSm,
      children: [
        if (icon != null)
          FlareIcon(
            icon!,
            size: FlareSizes.iconSizeSm,
            color: colors.textTertiary,
          ),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: Text(
              value ?? placeholder ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: font,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: value == null ? colors.textTertiary : colors.textPrimary,
              ),
            ),
          ),
        ),
        if (icon == null)
          AnimatedRotation(
            duration: duration,
            turns: open ? 0.5 : 0,
            child: FlareIcon(
              'chevron-down',
              size: FlareSizes.iconSizeSm,
              color: colors.textTertiary,
            ),
          ),
      ],
    );
  }
}

/// Date and time both offer cancellation first and confirmation last.
class FlarePickerActions extends StatelessWidget {
  const FlarePickerActions({
    required this.cancelLabel,
    required this.actionLabel,
    required this.onAction,
  });

  final String cancelLabel;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Row(
    spacing: FlareSizes.spacingSm,
    children: [
      Expanded(
        child: FlareButton(
          label: cancelLabel,
          block: true,
          maintainTouchTarget: true,
          variant: FlareButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      Expanded(
        child: FlareButton(
          label: actionLabel,
          block: true,
          maintainTouchTarget: true,
          onPressed: onAction,
        ),
      ),
    ],
  );
}
