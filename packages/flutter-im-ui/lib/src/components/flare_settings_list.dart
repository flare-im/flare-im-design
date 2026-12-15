import 'package:flutter/material.dart';

import '../models/count_badge.dart';
import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'flare_icon_tile.dart';
import 'flare_section_title.dart';
import 'flare_status_banner.dart';
import 'flare_switch.dart';
import 'flare_tag.dart';

/// Settings list — grouped toggle / navigation / value rows. A generic settings
/// container. Spec: Profile/SettingsList (`FlareSettingsList`).
///
/// Rows run full-bleed on `bg.primary` with no divider between them; a group
/// after another is set off by an 8 high `bg.secondary` band
/// ([FlareSettingsSection.separated]) and its title ([FlareSectionTitle]).
class FlareSettingsList extends StatelessWidget {
  const FlareSettingsList({
    super.key,
    required this.sections,
    this.subtitles = const {},
    this.onToggle,
    this.onSelect,
    this.shrinkWrap = false,
  });

  final List<FlareSettingsSection> sections;

  /// Stable per-snapshot loaders. A failed or pending read keeps the row usable.
  final Map<String, Future<String?> Function()> subtitles;
  final void Function(FlareSettingsItem item, bool value)? onToggle;
  final ValueChanged<FlareSettingsItem>? onSelect;

  /// When true, sizes to its content and disables its own scrolling — so it can
  /// be embedded inside another scroll view (e.g. a profile / contact page).
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return ColoredBox(
      color: colors.bgPrimary,
      child: ListView(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        padding: EdgeInsets.zero,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0 && sections[i].separated) ...[
              const FlareSectionBand(),
              const SizedBox(height: FlareSizes.spacingXs),
            ],
            if (sections[i].title != null)
              FlareSectionTitle(sections[i].title!),
            for (final item in sections[i].items)
              FlareSettingsRow(
                loadSubtitle: subtitles[item.key],
                item: item,
                onToggle: onToggle,
                onSelect: onSelect,
              ),
            if (_hasFooter(sections[i]))
              _SectionFooter(text: sections[i].footer!),
          ],
        ],
      ),
    );
  }

  static bool _hasFooter(FlareSettingsSection section) =>
      section.footer?.isNotEmpty ?? false;
}

class _DeferredSubtitle extends StatefulWidget {
  const _DeferredSubtitle({
    required super.key,
    required this.load,
    required this.builder,
  });

  final Future<String?> Function() load;
  final Widget Function(String) builder;

  @override
  State<_DeferredSubtitle> createState() => _DeferredSubtitleState();
}

class _DeferredSubtitleState extends State<_DeferredSubtitle> {
  late final _read = Future.sync(widget.load);

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _read,
    builder: (context, snapshot) => widget.builder(snapshot.data?.trim() ?? ''),
  );
}

/// The note under a settings section, in the section title's quiet colour.
class _SectionFooter extends StatelessWidget {
  const _SectionFooter({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      flarePageInset,
      FlareSizes.spacingXs,
      flarePageInset,
      FlareSizes.spacingMd,
    ),
    child: Text(
      text,
      style: TextStyle(
        color: FlareColors.of(context).textSecondary,
        fontSize: FlareSizes.fontSizeSm,
        height: FlareSizes.lineHeightNormal,
      ),
    ),
  );
}

/// One settings row — the single source of truth for how a [FlareSettingsItem]
/// renders (toggle / value / navigation). Shared by [FlareSettingsList] and
/// [FlareProfilePanel] so the two can't drift apart.
///
/// A full-bleed row at least [FlareSizes.componentListRowMinHeight] high, 18
/// inset: a 20 ink glyph (or its tinted tile, [FlareSettingsItem.tile]), the
/// label at `textRole.listRowMobile` on a phone and `textRole.listRow` wider,
/// an optional second line ([FlareSettingsItem.sub]), then the end: a value,
/// a count, a switch or the chevron.
///
/// A value longer than [stackAfterCharacters] characters (a group
/// announcement, a signature) goes on up to three lines under the label in the
/// secondary text colour; beside the label it would squeeze the label to a
/// character per line. A shorter value stays at the end of the row on one line,
/// truncated when it runs out of room. Toggles never stack.
class FlareSettingsRow extends StatelessWidget {
  const FlareSettingsRow({
    super.key,
    required this.item,
    this.loadSubtitle,
    this.onToggle,
    this.onSelect,
  });

  final FlareSettingsItem item;
  final Future<String?> Function()? loadSubtitle;
  final void Function(FlareSettingsItem item, bool value)? onToggle;
  final ValueChanged<FlareSettingsItem>? onSelect;

  /// Values longer than this many characters go under the label.
  static const stackAfterCharacters = 16;

  /// Whether [item]'s value goes under its label.
  static bool stacks(FlareSettingsItem item) =>
      (item.kind == FlareSettingKind.value ||
          item.kind == FlareSettingKind.action ||
          item.kind == FlareSettingKind.navigation) &&
      (item.detail?.runes.length ?? 0) > stackAfterCharacters;

  /// Whether [item] draws its red dot: every kind but a toggle, whose end is
  /// the switch.
  static bool drawsBadge(FlareSettingsItem item) =>
      item.badge && item.kind != FlareSettingKind.toggle;

  /// Whether [item] draws its count badge (which takes the dot's place): every
  /// kind but a toggle, when [flareCountBadgeDrawn] says so.
  static bool drawsCountBadge(FlareSettingsItem item) =>
      item.kind != FlareSettingKind.toggle &&
      flareCountBadgeDrawn(item.badgeCount, more: item.badgeMore);

  /// [item]'s tag when it draws one: every kind but a toggle, and only
  /// non-blank words.
  static String? tagText(FlareSettingsItem item) {
    final tag = item.tag?.trim() ?? '';
    return tag.isEmpty || item.kind == FlareSettingKind.toggle ? null : tag;
  }

  /// The label size of a list row: 16 on a phone, 15 wider.
  static double labelSize(BuildContext context) =>
      FlareHeaderIconScope.phoneWidth(context)
      ? FlareTextRoles.listRowMobile.fontSize
      : FlareTextRoles.listRow.fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final isToggle = item.kind == FlareSettingKind.toggle;
    // Read-only information is not a control: no button role, no pressed
    // state, no focus stop, and a tap does nothing. Announcing it as a button
    // promises an action the row does not have.
    final readOnly = item.kind == FlareSettingKind.value;
    final enabled =
        !item.disabled &&
        !item.busy &&
        !readOnly &&
        (isToggle ? onToggle != null : onSelect != null);
    final stacked = stacks(item);
    // A name outside the registry draws the plugin glyph; an empty one none.
    final icon = flareIconNameOrFallback(item.icon);
    final label = Text(
      item.label,
      style: TextStyle(
        color: item.danger ? colors.error : colors.textPrimary,
        fontSize: labelSize(context),
        height: 1.48,
        fontWeight: item.centered
            ? FontWeight.w500
            : item.kind == FlareSettingKind.select && item.value
            ? FontWeight.w700
            : FontWeight.w400,
      ),
    );
    Widget withSubtitle(String sub) => sub.isEmpty
        ? label
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              label,
              Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: FlareSizes.fontSizeLg,
                  height: FlareSizes.lineHeightNormal,
                ),
              ),
            ],
          );
    final labelBlock = switch (loadSubtitle) {
      final load? => _DeferredSubtitle(
        key: ObjectKey(load),
        load: load,
        builder: withSubtitle,
      ),
      null => withSubtitle(item.sub?.trim() ?? ''),
    };
    final leading = icon == null
        ? null
        : item.tile
        ? FlareIconTile(icon: icon)
        : FlareIcon(
            icon,
            color: colors.textPrimary,
            size: FlareSizes.iconSizeMd,
          );
    const gap = SizedBox(width: FlareSizes.spacing2sm);
    // §12.3: every list row ends in the kit's chevron-right 16.
    final chevron = FlareIcon(
      'chevron-right',
      color: colors.textSecondary,
      size: FlareSizes.iconSizeSm,
    );
    final detail = item.detail;
    final toggleDescription = isToggle && (detail?.trim().isNotEmpty ?? false)
        ? detail!.trim()
        : null;
    final badge = drawsCountBadge(item)
        ? _CountBadge(
            text: flareCountBadgeText(item.badgeCount, more: item.badgeMore),
          )
        : drawsBadge(item)
        ? const _Dot()
        : null;
    final tagLabel = tagText(item);
    final tag = tagLabel == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: FlareSizes.spacingXs),
            child: FlareTag(
              key: const ValueKey('flare-settings-row-tag'),
              label: tagLabel,
              tone: FlareStatusTone.warning,
            ),
          );
    Widget wrap(Widget body) {
      if (readOnly) {
        // "label, detail" as one element, with no control semantics at all.
        return MergeSemantics(
          child: Opacity(
            opacity: item.disabled ? FlareOpacity.disabled : 1,
            child: body,
          ),
        );
      }
      // R11: a row that does something reads "label, button"; a toggle is a
      // switch (its toggled state) instead.
      return Semantics(
        button: !isToggle,
        enabled: enabled,
        toggled: isToggle ? item.value : null,
        selected: item.current ? true : null,
        child: Opacity(
          opacity: item.disabled ? FlareOpacity.disabled : 1,
          child: InkWell(
            onTap: !enabled
                ? null
                : () {
                    if (isToggle) {
                      onToggle?.call(item, !item.value);
                    } else {
                      onSelect?.call(item);
                    }
                  },
            child: body,
          ),
        ),
      );
    }

    final spinner = item.busy
        ? const SizedBox.square(
            key: ValueKey('flare-settings-row-busy'),
            dimension: FlareSizes.iconSizeSm,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null;
    if (item.centered) {
      // Sign out: a centred text key after its band, no icon.
      return wrap(
        Container(
          constraints: const BoxConstraints(
            minHeight: FlareSizes.touchTargetMin,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: flarePageInset,
            vertical: FlareSizes.spacingXs,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: label),
              if (spinner != null) ...[
                const SizedBox(width: FlareSizes.spacingSm),
                spinner,
              ],
            ],
          ),
        ),
      );
    }
    return wrap(
      Container(
        constraints: const BoxConstraints(
          minHeight: FlareSizes.componentListRowMinHeight,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: flarePageInset,
          vertical: FlareSizes.spacingMd,
        ),
        // The current row of an entry rail: its pane is the one beside the
        // list.
        decoration: item.current
            ? BoxDecoration(color: colors.bgSelected)
            : null,
        child: stacked
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (leading != null) ...[leading, gap],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(child: labelBlock),
                            ?tag,
                            ?badge,
                            if (item.kind == FlareSettingKind.navigation)
                              chevron,
                          ],
                        ),
                        const SizedBox(height: FlareSizes.spacingXs),
                        Text(
                          detail!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: FlareSizes.fontSizeMd,
                            height: FlareSizes.lineHeightNormal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            // A toggle's detail is its description under the label, the
            // switch centred beside both and the icon at the top (Vue
            // `.has-toggle-description`).
            : toggleDescription != null
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (leading != null) ...[
                      Align(alignment: Alignment.topCenter, child: leading),
                      gap,
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          label,
                          const SizedBox(height: FlareSizes.spacingXs),
                          Text(
                            toggleDescription,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: FlareSizes.fontSizeSm,
                              height: FlareSizes.lineHeightNormal,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: FlareSizes.spacingMd),
                    Center(
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: FlareSwitch(
                            value: item.value,
                            size: FlareControlSize.sm,
                            disabled: !enabled,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            // A short value keeps its own width up to 60% of the row, so the
            // label keeps the rest.
            : LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    if (leading != null) ...[leading, gap],
                    Expanded(child: labelBlock),
                    switch (item.kind) {
                      FlareSettingKind.toggle => ExcludeSemantics(
                        child: IgnorePointer(
                          child: FlareSwitch(
                            value: item.value,
                            size: FlareControlSize.sm,
                            disabled: !enabled,
                          ),
                        ),
                      ),
                      // Read-only information, and an action that runs in
                      // place: a detail with no chevron.
                      FlareSettingKind.value ||
                      FlareSettingKind.action => _EndValue(
                        detail ?? '',
                        maxWidth: constraints.maxWidth * 0.6,
                      ),
                      // Pick-one row: a trailing check when this item is the selected one.
                      FlareSettingKind.select =>
                        item.value
                            ? Icon(
                                Icons.check_circle,
                                color: colors.primaryText,
                              )
                            : const SizedBox.shrink(),
                      FlareSettingKind.navigation => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (detail != null)
                            _EndValue(
                              detail,
                              maxWidth: constraints.maxWidth * 0.6,
                            ),
                          ?tag,
                          ?badge,
                          spinner ?? chevron,
                        ],
                      ),
                    },
                    if (item.kind != FlareSettingKind.navigation) ?spinner,
                    if (item.kind != FlareSettingKind.navigation) ?tag,
                    if (item.kind != FlareSettingKind.navigation) ?badge,
                  ],
                ),
              ),
      ),
    );
  }
}

/// The red dot of a [FlareSettingsItem.badge]. A screen reader hears it with
/// the row.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Semantics(
    label: FlareStrings.of(context).settingsRowBadge,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: FlareSizes.spacingSm),
      child: SizedBox.square(
        dimension: FlareSizes.spacingSm,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: FlareColors.of(context).error,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );
}

/// The count of a [FlareSettingsItem.badgeCount]: the same red as the dot,
/// with the count written as every count badge writes it. A screen reader
/// hears the number with the row.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Padding(
      key: const ValueKey('flare-settings-row-count'),
      padding: const EdgeInsetsDirectional.only(start: FlareSizes.spacingSm),
      child: Container(
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: FlareSizes.spacingXs),
        decoration: BoxDecoration(
          color: colors.error,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.messageOutgoingForeground,
            fontSize: FlareSizes.fontSizeSm,
            fontWeight: FontWeight.w600,
            height: 1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// A short value at the end of a row: one line, truncated when the row runs
/// out of room, never pushing the label into a column of single characters.
class _EndValue extends StatelessWidget {
  const _EndValue(this.text, {required this.maxWidth});

  final String text;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsetsDirectional.only(start: FlareSizes.spacingSm),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: FlareSizes.fontSizeMd,
        ),
      ),
    );
  }
}
