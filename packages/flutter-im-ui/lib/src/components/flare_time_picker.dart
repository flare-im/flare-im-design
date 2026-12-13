import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'picker_field.dart';

/// A token-styled time picker — a pill trigger (bgSecondary, borderPrimary) with
/// a clock leading icon and an `HH:mm` value, styled identically to [FlareSelect].
/// Because a native app is always mobile, tapping the trigger opens a **modal
/// bottom sheet** (the app form of the Vue component's H5 sheet branch) with two
/// scrollable columns — hours 00–23 and minutes 00, [minuteStep], … — plus a
/// 取消 / 确定 footer. Custom-built from Flare tokens.
/// Spec: Form/TimePicker.
class FlareTimePicker extends StatefulWidget {
  const FlareTimePicker({
    super.key,
    this.value = '',
    this.placeholder,
    this.title,
    this.size = FlareControlSize.md,
    this.minuteStep = 5,
    this.disabled = false,
    this.cancelLabel,
    this.confirmLabel,
    this.onChanged,
  });

  /// Current time as `"HH:mm"` (empty shows the placeholder).
  final String value;
  final String? placeholder;

  /// Sheet header title (defaults to [placeholder]). Matches the Vue `title`
  /// prop.
  final String? title;
  final FlareControlSize size;

  /// Minute granularity. Clamped to 1–30. Matches the Vue `minuteStep` prop.
  final int minuteStep;
  final bool disabled;

  /// Footer button labels; override to localize (default Chinese 取消 / 确定).
  final String? cancelLabel;
  final String? confirmLabel;

  /// Flutter idiom replacing the Vue v-model; emits the chosen `"HH:mm"`.
  final void Function(String)? onChanged;

  /// Presents the hour and minute sheet without the field, starting from
  /// [value] (`"HH:mm"`), and resolves to the picked `"HH:mm"`, or null when it
  /// was cancelled. A settings row that shows a time opens its picker through
  /// this (NotificationAlertSettings' Starts and Ends).
  static Future<String?> show(
    BuildContext context, {
    required String value,
    String? title,
    int minuteStep = 5,
    String? cancelLabel,
    String? confirmLabel,
  }) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    return FlareBottomSheet.show<String>(
      context,
      presentation: FlareSheetPresentation.sheet,
      title: title,
      builder: (ctx) => _TimeSheet(
        value: value,
        minuteStep: minuteStep,
        cancelLabel: cancelLabel ?? strings.cancel,
        confirmLabel: confirmLabel ?? strings.confirm,
        colors: colors,
      ),
    );
  }

  @override
  State<FlareTimePicker> createState() => _FlareTimePickerState();
}

class _FlareTimePickerState extends State<FlareTimePicker> {
  String get _cancelLabel =>
      widget.cancelLabel ?? FlareStrings.of(context).cancel;
  String get _confirmLabel =>
      widget.confirmLabel ?? FlareStrings.of(context).confirm;
  bool _open = false;

  Future<void> _openSheet() async {
    if (widget.disabled) return;
    setState(() => _open = true);
    final picked = await FlareTimePicker.show(
      context,
      value: widget.value,
      title: widget.title ?? widget.placeholder,
      minuteStep: widget.minuteStep,
      cancelLabel: _cancelLabel,
      confirmLabel: _confirmLabel,
    );
    if (mounted) setState(() => _open = false);
    if (picked != null) widget.onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) => FlarePickerField(
    value: widget.value.isEmpty ? null : widget.value,
    placeholder: widget.placeholder,
    size: widget.size,
    minWidth: FlareSizes.componentTimeFieldMinWidth,
    disabled: widget.disabled,
    open: _open,
    icon: 'clock',
    onOpen: _openSheet,
  );
}

/// The body of a kit bottom sheet: two scrollable columns (hours / minutes) separated by a `:`,
/// and a 取消 / 确定 footer. Selected cell = [FlareColors.bgSelected] bg +
/// [FlareColors.primary] bold text. Manages its own temporary selection,
/// initialised from [value]; 确定 pops the chosen `"HH:mm"`, 取消 pops null.
class _TimeSheet extends StatefulWidget {
  const _TimeSheet({
    required this.value,
    required this.minuteStep,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.colors,
  });

  final String value;
  final int minuteStep;
  final String cancelLabel;
  final String confirmLabel;
  final FlareColors colors;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  static const _visibleRows = 5;
  static const _rowExtent = FlareSizes.touchTarget;
  static const _viewportHeight = _visibleRows * _rowExtent;

  late int _hour;
  late int _minute;
  late final List<int> _hours;
  late final List<int> _minutes;
  late final ScrollController _hourCtrl;
  late final ScrollController _minCtrl;

  @override
  void initState() {
    super.initState();
    final step = widget.minuteStep.clamp(1, 30);
    _hours = List<int>.generate(24, (i) => i);
    _minutes = List<int>.generate((60 / step).ceil(), (i) => i * step);

    final parts = widget.value.split(':');
    _hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
    _minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;

    // Snap the initial minute to the nearest available step so the column has a
    // real selection to highlight and centre.
    if (!_minutes.contains(_minute)) {
      _minute = _minutes.reduce(
        (a, b) => (a - _minute).abs() <= (b - _minute).abs() ? a : b,
      );
    }

    _hourCtrl = ScrollController(
      initialScrollOffset: _centerOffset(_hours.indexOf(_hour)),
    );
    _minCtrl = ScrollController(
      initialScrollOffset: _centerOffset(_minutes.indexOf(_minute)),
    );
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  /// Centres the initial selection whenever the list has enough rows.
  double _centerOffset(int index) {
    if (index <= 0) return 0;
    return (index * _rowExtent - (_viewportHeight - _rowExtent) / 2).clamp(
      0,
      double.infinity,
    );
  }

  String _pad(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FlareSizes.spacingMd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SizedBox(
              height: _viewportHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FlareSizes.spacing2xs,
                children: [
                  _column(
                    controller: _hourCtrl,
                    items: _hours,
                    selected: _hour,
                    onTap: (v) => setState(() => _hour = v),
                  ),
                  Center(
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontSize: FlareSizes.fontSize3xl,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                  _column(
                    controller: _minCtrl,
                    items: _minutes,
                    selected: _minute,
                    onTap: (v) => setState(() => _minute = v),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: FlareSizes.spacing2sm,
            ),
            child: FlarePickerActions(
              cancelLabel: widget.cancelLabel,
              actionLabel: widget.confirmLabel,
              onAction: () =>
                  Navigator.of(context).pop('${_pad(_hour)}:${_pad(_minute)}'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _column({
    required ScrollController controller,
    required List<int> items,
    required int selected,
    required void Function(int) onTap,
  }) {
    final colors = widget.colors;
    return SizedBox(
      width: FlareSizes.touchTarget * 2,
      child: ListView.builder(
        controller: controller,
        padding: EdgeInsets.zero,
        itemExtent: _rowExtent,
        itemCount: items.length,
        itemBuilder: (ctx, i) {
          final v = items[i];
          final isSel = v == selected;
          return Padding(
            padding: const EdgeInsets.symmetric(
              vertical: FlareSizes.spacing3xs,
            ),
            child: GestureDetector(
              onTap: () => onTap(v),
              behavior: HitTestBehavior.opaque,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSel ? colors.bgSelected : Colors.transparent,
                  borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
                ),
                child: Text(
                  _pad(v),
                  style: TextStyle(
                    fontSize: FlareSizes.fontSize2xl,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                    color: isSel ? colors.primaryText : colors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
