part of 'flare_plugin_view.dart';

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.title, this.icon, this.menu, this.detail});
  final String title;
  final String? icon;

  /// The ⋯ key of the menu actions, at the end of the row.
  final Widget? menu;
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final glyph = icon;
    return Row(
      children: [
        if (glyph != null && flareIconNames.contains(glyph)) ...[
          FlareIcon(
            glyph,
            key: const ValueKey('flare-plugin-icon'),
            size: FlareSizes.iconSizeSm,
            color: colors.primaryText,
          ),
          const SizedBox(width: FlareSizes.spacingXs),
        ],
        Expanded(
          // R5: the title takes the rest of the row on one line.
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FlareSizes.fontSizeSm,
              fontWeight: FontWeight.w500,
              height: FlareSizes.lineHeightSnug,
              color: colors.textSecondary,
            ),
          ),
        ),
        if (detail != null) ...[
          const SizedBox(width: FlareSizes.spacingSm),
          detail!,
        ],
        if (menu != null) ...[
          const SizedBox(width: FlareSizes.spacingXs),
          menu!,
        ],
      ],
    );
  }
}

class _FieldsList extends StatelessWidget {
  const _FieldsList({required this.fields});
  final List<FlarePluginField> fields;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    // R3: order and proof ids fold under References with a copy key each.
    final (:main, :references) = flarePluginReferenceSplit(fields);
    Widget row(FlarePluginField field, int index, {bool copy = false}) {
      final text = flarePluginFormatText(field.value, field.format, strings);
      return Padding(
        padding: EdgeInsets.only(top: index == 0 ? 0 : FlareSizes.spacingXs),
        child: Row(
          crossAxisAlignment: copy
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                field.label,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  color: colors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: FlareSizes.spacingMd),
            Expanded(
              flex: 2,
              child: field.tone != null || field.unmapped
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _ToneTag(
                        key: ValueKey('flare-plugin-field-tag-${field.label}'),
                        text: text,
                        tone: field.tone ?? FlarePluginTone.neutral,
                        unmapped: field.unmapped,
                      ),
                    )
                  : Text(
                      text,
                      style: TextStyle(
                        fontSize: FlareSizes.fontSizeMd,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
            if (copy)
              FlareIconButton(
                key: ValueKey('flare-plugin-copy-${field.label}'),
                icon: 'copy',
                size: FlareControlSize.sm,
                semanticLabel: strings.pluginViewCopyReference.replaceAll(
                  '{label}',
                  field.label,
                ),
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: field.value)),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, field) in main.indexed) row(field, index),
        if (references.isNotEmpty)
          _ReferencesGroup(
            title: strings.pluginViewReferences,
            children: [
              for (final (index, field) in references.indexed)
                row(field, index, copy: true),
            ],
          ),
      ],
    );
  }
}

/// The folded "单号与凭据" group (R3): a kit text key that opens the rows.
class _ReferencesGroup extends StatefulWidget {
  const _ReferencesGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  State<_ReferencesGroup> createState() => _ReferencesGroupState();
}

class _ReferencesGroupState extends State<_ReferencesGroup> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('flare-plugin-references'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _TextKey(
        key: const ValueKey('flare-plugin-references-toggle'),
        label: widget.title,
        expanded: _open,
        onTap: () => setState(() => _open = !_open),
      ),
      if (_open) ...widget.children,
    ],
  );
}

/// A text-sized key whose touch target reaches the kit's minimum.
class _TextKey extends StatelessWidget {
  const _TextKey({super.key, required this.label, this.onTap, this.expanded});
  final String label;
  final VoidCallback? onTap;
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Semantics(
      button: true,
      expanded: expanded,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: FlareSizes.touchTarget,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  color: colors.primaryText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TextBlock extends StatefulWidget {
  const _TextBlock({required this.block});
  final FlarePluginTextBlock block;

  @override
  State<_TextBlock> createState() => _TextBlockState();
}

class _TextBlockState extends State<_TextBlock> {
  bool _expanded = false;

  @override
  void didUpdateWidget(_TextBlock old) {
    super.didUpdateWidget(old);
    if (old.block.text != widget.block.text) _expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final block = widget.block;
    final style = switch (block.style) {
      FlarePluginTextStyle.title => TextStyle(
        fontSize: FlareSizes.fontSize2xl,
        fontWeight: FontWeight.w600,
        height: FlareSizes.lineHeightSnug,
        color: colors.textPrimary,
      ),
      FlarePluginTextStyle.secondary => TextStyle(
        fontSize: FlareSizes.fontSizeMd,
        color: colors.textSecondary,
      ),
      FlarePluginTextStyle.body => TextStyle(
        fontSize: FlareSizes.fontSizeLg,
        height: FlareSizes.lineHeightNormal,
        color: colors.textPrimary,
      ),
    };
    final maxLines = block.maxLines;
    return LayoutBuilder(
      builder: (context, constraints) {
        var overflows = false;
        if (maxLines != null) {
          final painter =
              TextPainter(
                text: TextSpan(text: block.text, style: style),
                maxLines: maxLines,
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              )..layout(
                maxWidth: constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : double.infinity,
              );
          overflows = painter.didExceedMaxLines;
          painter.dispose();
        }
        final clamp = maxLines != null && !_expanded;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              block.text,
              key: const ValueKey('flare-plugin-text'),
              style: style,
              maxLines: clamp ? maxLines : null,
              overflow: clamp ? TextOverflow.ellipsis : null,
            ),
            if (overflows)
              _TextKey(
                key: const ValueKey('flare-plugin-text-toggle'),
                label: _expanded ? strings.collapse : strings.expand,
                expanded: _expanded,
                onTap: () => setState(() => _expanded = !_expanded),
              ),
          ],
        );
      },
    );
  }
}
