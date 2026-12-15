import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderFlex;

import '../models/count_badge.dart';
import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon_button.dart' show FlareHeaderIconScope;
import 'flare_overlay.dart' show flareReduceMotion;

/// Visual treatment for a filter row. [quiet] is the persistent inbox style:
/// text plus an underline, without a row of competing filled pills.
enum FlareFilterTabsAppearance { filled, quiet }

/// A single option in a [FlareFilterTabs] row.
class FlareFilterTabOption {
  const FlareFilterTabOption({
    required this.value,
    required this.label,
    this.badge,
    this.badgeMore = false,
  });

  final String value;
  final String label;

  /// Drawn when it is above 0 or [badgeMore] says there are more than it (the
  /// server had more than it counted); reads 99+ above 99 or with [badgeMore]
  /// (spec/count-badge-vectors.json).
  final int? badge;
  final bool badgeMore;
}

/// A horizontal, scrollable tablist for filtering (conversations, search
/// kinds…). Replaces per-app bespoke conversation-filter rows. Spec:
/// General/FilterTabs (`FlareFilterTabs`).
///
/// A filled pill keeps the size it is drawn at and sits centred in a cell at
/// least [FlareSizes.touchTarget] square that takes the taps.
///
/// The quiet strip is the prototype's `.filterBar`: text tabs with a short
/// underline under the selected one, over one full-width rule, with an
/// optional [trailing] control at its end. Its [size] picks the strip:
/// [FlareControlSize.md] the list filters (14px, 44-high tabs under a 4px
/// inset), [FlareControlSize.lg] the desktop list header (15px, 60 high) and
/// [FlareControlSize.sm] a search's scope row (14px, a full-width underline).
class FlareFilterTabs extends StatelessWidget {
  const FlareFilterTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.padding = const EdgeInsets.all(2),
    this.appearance = FlareFilterTabsAppearance.filled,
    this.enabled = true,
    this.size = FlareControlSize.md,
    this.trailing,
  });

  final List<FlareFilterTabOption> options;
  final String selected;
  final ValueChanged<String> onSelect;

  /// Content padding for the filled row's scroll viewport (tabs scroll under
  /// it). The quiet strip keeps its own gutters.
  final EdgeInsetsGeometry padding;
  final FlareFilterTabsAppearance appearance;

  /// False while what the tabs filter is loading: the row dims to the
  /// disabled opacity and taps do nothing until it is enabled again.
  final bool enabled;

  /// Filled: [FlareControlSize.sm] is the compact pill for a secondary
  /// condition (30 high, 12px type, 8px inset; its hit cell keeps the touch
  /// target). Quiet: which strip it is (see the class notes).
  final FlareControlSize size;

  /// A control at the quiet strip's end (the list's scope filter key).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final quiet = appearance == FlareFilterTabsAppearance.quiet;
    final header = quiet && size == FlareControlSize.lg;
    final scope = quiet && size == FlareControlSize.sm;
    final wide = !FlareHeaderIconScope.phoneWidth(context);
    final gap = !quiet
        ? 6.0
        : header
        ? 21.0
        : scope
        ? (wide ? 23.0 : 14.0)
        : 20.0;
    final labels = Row(
      spacing: gap,
      children: [
        for (final option in options)
          _FilterTab(
            option: option,
            active: option.value == selected,
            appearance: appearance,
            enabled: enabled,
            size: size,
            onTap: () => onSelect(option.value),
          ),
      ],
    );
    final tabs = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: quiet
          ? EdgeInsetsDirectional.only(
              start: scope && wide ? FlareSizes.spacingXl : 18,
              end: scope ? FlareSizes.spacing2md : 0,
            )
          : padding,
      child: quiet ? _QuietStrip(this, labels) : labels,
    );
    final Widget row = !quiet
        ? tabs
        // A Container, not a DecoratedBox: the 1px rule adds to the height, as
        // the prototype's `border-bottom` does (49 on a phone, 60 as a header).
        : Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.borderPrimary)),
            ),
            child: Padding(
              // A phone scope bar keeps 5 under its tabs (prototype
              // `.searchtabs`, 50 high); the palette's is 44.
              padding: EdgeInsetsDirectional.only(
                top: header || scope ? 0 : FlareSizes.spacingXs,
                bottom: scope && !wide ? 5 : 0,
                end: trailing == null
                    ? 0
                    : header
                    ? FlareSizes.spacingMd
                    : FlareSizes.spacing2sm,
              ),
              child: Row(
                children: [
                  Expanded(child: tabs),
                  if (trailing case final trailing?)
                    // The scope key is a header key in the bar's grey (R4).
                    FlareHeaderIconScope(muted: true, child: trailing),
                ],
              ),
            ),
          );
    return enabled ? row : Opacity(opacity: FlareOpacity.disabled, child: row);
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.option,
    required this.active,
    required this.appearance,
    required this.enabled,
    required this.size,
    required this.onTap,
  });

  final FlareFilterTabOption option;
  final bool active;
  final FlareFilterTabsAppearance appearance;
  final bool enabled;
  final FlareControlSize size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final quiet = appearance == FlareFilterTabsAppearance.quiet;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onTap : null,
          splashFactory: quiet ? null : NoSplash.splashFactory,
          borderRadius: quiet
              ? null
              : BorderRadius.circular(FlareSizes.radiusFull),
          child: quiet ? _quiet(context, colors) : _pill(context, colors),
        ),
      ),
    );
  }

  /// A quiet tab: the label and its count.
  Widget _quiet(BuildContext context, FlareColors colors) {
    final header = size == FlareControlSize.lg;
    final scope = size == FlareControlSize.sm;
    final drawn = flareCountBadgeDrawn(option.badge, more: option.badgeMore);
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          option.label,
          style: TextStyle(
            color: active ? colors.primaryText : colors.textSecondary,
            fontSize: header ? FlareSizes.fontSizeXl : FlareSizes.fontSizeLg,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            height: 1.2,
          ),
        ),
        // The count is a footnote, not a badge: 12px, secondary (C6).
        if (drawn) ...[
          const SizedBox(width: FlareSizes.spacingXs),
          Text(
            flareCountBadgeText(option.badge, more: option.badgeMore),
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
              fontWeight: FontWeight.w500,
              height: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: header
            ? 59
            : scope && !FlareHeaderIconScope.phoneWidth(context)
            ? 43
            : FlareSizes.touchTargetMin,
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: label,
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, FlareColors colors) {
    final compact = size == FlareControlSize.sm;
    final drawn = flareCountBadgeDrawn(option.badge, more: option.badgeMore);
    final reduced =
        flareReduceMotion(context) || !TickerMode.valuesOf(context).enabled;
    final pill = AnimatedContainer(
      key: ValueKey((
        option.value,
        colors.bgSecondary,
        reduced ? active : null,
      )),
      duration: reduced ? Duration.zero : FlareMotion.fast,
      curve: FlareMotion.fastCurve,
      constraints: compact ? const BoxConstraints(minHeight: 30) : null,
      alignment: compact ? Alignment.center : null,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? FlareSizes.spacingSm : FlareSizes.spacing2md,
        vertical: compact ? 0 : 6,
      ),
      decoration: BoxDecoration(
        color: active
            ? colors.primary.withValues(alpha: 0.12)
            : colors.bgSecondary,
        borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
        border: Border.all(
          color: active
              ? colors.primary.withValues(alpha: 0.26)
              : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            option.label,
            style: TextStyle(
              color: active ? colors.primaryText : colors.textSecondary,
              fontSize: compact ? FlareSizes.fontSizeSm : FlareSizes.fontSizeMd,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              height: 1.2,
            ),
          ),
          if (drawn) ...[
            const SizedBox(width: 6),
            Container(
              constraints: const BoxConstraints(minWidth: 16),
              height: 16,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
              ),
              child: Text(
                flareCountBadgeText(option.badge, more: option.badgeMore),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: FlareSizes.fontSizeXs,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: FlareSizes.touchTarget,
        minHeight: FlareSizes.touchTarget,
      ),
      child: Align(widthFactor: 1, heightFactor: 1, child: pill),
    );
  }
}

/// The scrollable row lays out the labels at their natural widths. Paint a
/// single non-interactive line after layout, without moving the tap targets.
class _QuietStrip extends StatefulWidget {
  const _QuietStrip(this.tabs, this.row);
  final FlareFilterTabs tabs;
  final Row row;

  @override
  State<_QuietStrip> createState() => _QuietStripState();
}

class _QuietStripState extends State<_QuietStrip>
    with SingleTickerProviderStateMixin {
  final _row = GlobalKey();
  late final _slide = AnimationController(
    vsync: this,
    duration: FlareMotion.normal,
    value: 1,
  );
  double? _from, _painted;
  String? _selected;

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.tabs;
    final index = tabs.options.indexWhere((o) => o.value == tabs.selected);
    final scope = tabs.size == FlareControlSize.sm;
    if (index < 0 ||
        flareReduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _painted = null;
      if (!_slide.isCompleted) _slide.value = 1;
    } else if (_selected != tabs.selected && _painted != null) {
      _from = _painted;
      _slide.forward(from: 0);
    }
    _selected = tabs.selected;
    return Stack(
      children: [
        KeyedSubtree(key: _row, child: widget.row),
        if (index >= 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Flow(
                delegate: _Underline(this, index, scope),
                children: [
                  Container(
                    key: const ValueKey('flare-filter-indicator'),
                    width: scope
                        ? 1
                        : (tabs.size == FlareControlSize.lg ? 24 : 22),
                    height: scope ? 2 : 3,
                    decoration: BoxDecoration(
                      color: FlareColors.of(context).primary,
                      borderRadius: BorderRadius.circular(scope ? 0 : 2),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Underline extends FlowDelegate {
  _Underline(this.strip, this.index, this.scope) : super(repaint: strip._slide);

  final _QuietStripState strip;
  final int index;
  final bool scope;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      constraints.loosen();

  @override
  void paintChildren(FlowPaintingContext context) {
    final row = strip._row.currentContext!.findRenderObject()! as RenderFlex;
    final tab = row.getChildrenAsList()[index];
    final target = tab
        .localToGlobal(tab.size.center(Offset.zero), ancestor: row)
        .dx;
    final t = FlareMotion.normalCurve.transform(strip._slide.value);
    final x = target + ((strip._from ?? target) - target) * (1 - t);
    strip._painted = x;
    final line = context.getChildSize(0)!;
    final width = scope ? tab.size.width : line.width;
    context.paintChild(
      0,
      transform: Matrix4.identity()
        ..translateByDouble(
          x - width / 2,
          context.size.height - line.height,
          0,
          1,
        )
        ..scaleByDouble(width / line.width, 1, 1, 1),
    );
  }

  @override
  bool shouldRepaint(_Underline oldDelegate) => true;
}
