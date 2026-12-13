import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'flare_icon.dart';
import 'picker_field.dart';

/// A custom select — a token-styled trigger (bgSecondary, borderPrimary, pill)
/// that, because a native app is always mobile, presents its [options] as a
/// **modal bottom sheet**. The selected row shows the brand primary + a check;
/// disabled rows are non-tappable. Custom-built from Flare tokens.
/// Spec: Form/Select.
class FlareSelect extends StatefulWidget {
  const FlareSelect({
    super.key,
    required this.options,
    required this.value,
    this.placeholder,
    this.title,
    this.size = FlareControlSize.md,
    this.disabled = false,
    this.onChanged,
  });

  final List<FlareSelectOption> options;
  final String value;
  final String? placeholder;

  /// Sheet header title (defaults to [placeholder]). Matches the Vue `title`
  /// prop.
  final String? title;
  final FlareControlSize size;
  final bool disabled;
  final void Function(String)? onChanged;

  @override
  State<FlareSelect> createState() => _FlareSelectState();
}

class _FlareSelectState extends State<FlareSelect> {
  bool _open = false;

  Future<void> _openSheet() async {
    if (widget.disabled) return;
    setState(() => _open = true);
    final colors = FlareColors.of(context);
    final picked = await FlareBottomSheet.show<String>(
      context,
      presentation: FlareSheetPresentation.sheet,
      title: widget.title ?? widget.placeholder,
      builder: (ctx) => _OptionsSheet(
        options: widget.options,
        value: widget.value,
        colors: colors,
      ),
    );
    if (mounted) setState(() => _open = false);
    if (picked != null) widget.onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) => FlarePickerField(
    value: widget.options
        .where((o) => o.value == widget.value)
        .firstOrNull
        ?.label,
    placeholder: widget.placeholder,
    size: widget.size,
    minWidth: FlareSizes.componentSelectFieldMinWidth,
    disabled: widget.disabled,
    open: _open,
    onOpen: _openSheet,
  );
}

/// Selected rows use the primary check. Disabled rows stay visible and inert.
class _OptionsSheet extends StatelessWidget {
  const _OptionsSheet({
    required this.options,
    required this.value,
    required this.colors,
  });

  final List<FlareSelectOption> options;
  final String value;
  final FlareColors colors;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingMd,
        vertical: FlareSizes.spacingSm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final option in options) _option(context, option)],
      ),
    );
  }

  Widget _option(BuildContext context, FlareSelectOption o) {
    final selected = o.value == value;
    return Opacity(
      opacity: o.disabled ? FlareOpacity.disabled : 1,
      child: MouseRegion(
        cursor: o.disabled
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: o.disabled ? null : () => Navigator.of(context).pop(o.value),
          behavior: HitTestBehavior.opaque,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: FlareSizes.touchTarget + 2 * FlareSizes.spacing3xs,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingLg,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    o.label,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSize2xl,
                      color: selected ? colors.primaryText : colors.textPrimary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (selected)
                  FlareIcon(
                    'check',
                    size: FlareSizes.iconSizeMd,
                    color: colors.primaryText,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
