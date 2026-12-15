part of 'flare_plugin_view.dart';

Color _toneInk(FlareColors colors, FlarePluginTone? tone) =>
    switch (tone ?? FlarePluginTone.neutral) {
      FlarePluginTone.neutral => colors.textSecondary,
      FlarePluginTone.info => colors.infoText,
      FlarePluginTone.success => colors.successText,
      FlarePluginTone.warning => colors.warningText,
      FlarePluginTone.danger => colors.errorText,
    };

Color _toneSurface(FlareColors colors, FlarePluginTone? tone) => switch (tone ??
    FlarePluginTone.neutral) {
  FlarePluginTone.neutral => colors.bgTertiary,
  FlarePluginTone.info => Color.lerp(colors.bgPrimary, colors.info, 0.06)!,
  FlarePluginTone.success => Color.lerp(
    colors.bgPrimary,
    colors.success,
    0.06,
  )!,
  FlarePluginTone.warning => Color.lerp(
    colors.bgPrimary,
    colors.warning,
    0.06,
  )!,
  FlarePluginTone.danger => Color.lerp(colors.bgPrimary, colors.error, 0.06)!,
};

class _StatusBlock extends StatelessWidget {
  const _StatusBlock({required this.block});
  final FlarePluginStatusBlock block;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final label = block.label;
    final card = context.findAncestorWidgetOfExactType<FlareMessageBubble>();
    final labelStyle = TextStyle(
      fontSize: FlareSizes.fontSizeMd,
      color: colors.textSecondary,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        var wraps = false;
        if (constraints.hasBoundedWidth) {
          final padding =
              FlareSizes.spacing2xs * 2 +
              (label == null ? 0 : FlareSizes.spacingSm);
          final text =
              TextPainter(
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style,
                  children: [
                    if (label != null) TextSpan(text: label, style: labelStyle),
                    TextSpan(
                      text: block.text,
                      style: const TextStyle(
                        fontSize: FlareSizes.fontSizeSm,
                        fontWeight: FontWeight.w500,
                        height: FlareSizes.lineHeightNormal,
                      ),
                    ),
                  ],
                ),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
                maxLines: 1,
              )..layout(
                maxWidth: (constraints.maxWidth - padding)
                    .clamp(0.0, double.infinity)
                    .toDouble(),
              );
          wraps = text.didExceedMaxLines;
          text.dispose();
        }
        const key = ValueKey('flare-plugin-status');
        final status = wraps
            ? FlareStatusBanner(
                key: key,
                text: flarePluginStatusText(
                  block.text,
                  unmapped: block.unmapped,
                  strings: FlareStrings.of(context),
                  where: label ?? 'status',
                ),
                tone: block.unmapped
                    ? FlareStatusTone.neutral
                    : FlareStatusTone.values.byName(block.tone.name),
                dot: false,
              )
            : _ToneTag(
                key: key,
                text: block.text,
                tone: block.tone,
                unmapped: block.unmapped,
              );
        return Flex(
          direction: wraps ? Axis.vertical : Axis.horizontal,
          mainAxisSize: wraps ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: wraps
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          spacing: FlareSizes.spacingSm,
          children: [
            if (label != null) Text(label, style: labelStyle),
            if (card == null || block.unmapped)
              status
            else
              FlareMessageChange(
                key: ValueKey(label),
                value: (block.text, block.tone),
                child: status,
              ),
          ],
        );
      },
    );
  }
}

/// The kit tag in a plugin tone — a status block's badge and an entry's or a
/// row's badge (rules.badge): the tone's ink on a 6% tint of the tone in the
/// primary surface (neutral: secondary text on the tertiary background) with
/// a hairline of the ink, caption size, one line, never a control.
class _ToneTag extends StatelessWidget {
  const _ToneTag({
    super.key,
    required this.text,
    required this.tone,
    this.maxWidth,
    this.unmapped = false,
  });
  final String text;
  final FlarePluginTone tone;

  /// Cut with an ellipsis past this width (a badge beside other words).
  final double? maxWidth;

  /// Outside the declared values: pluginView.unknownStatus, neutral, never
  /// the raw value (rules.statusValues).
  final bool unmapped;

  @override
  Widget build(BuildContext context) {
    final tag = FlareTag(
      label: flarePluginStatusText(
        text,
        unmapped: unmapped,
        strings: FlareStrings.of(context),
      ),
      tone: unmapped
          ? FlareStatusTone.neutral
          : FlareStatusTone.values.byName(tone.name),
    );
    final max = maxWidth;
    return max == null
        ? tag
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: max),
            child: tag,
          );
  }
}

/// The status card of a verification page (§6.1): the tone icon 48, the
/// status field's words as the title (20/700), the description, the steps
/// across and the page's primary key.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    this.field,
    this.description,
    this.steps,
    this.primary,
    this.caption,
  });
  final FlarePluginField? field;
  final String? description;
  final FlarePluginStepsBlock? steps;
  final Widget? primary;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final field = this.field;
    final tone = field == null || field.unmapped
        ? FlarePluginTone.neutral
        : field.tone ?? FlarePluginTone.neutral;
    return Container(
      key: const ValueKey('flare-plugin-status-card'),
      padding: const EdgeInsets.all(FlareSizes.spacingLg),
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
        border: Border.all(color: colors.borderSecondary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              FlarePluginToneIcon(tone: tone, size: 48),
              const SizedBox(width: FlareSizes.spacingMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (field != null)
                      Semantics(
                        header: true,
                        child: Text(
                          flarePluginStatusText(
                            flarePluginFormatText(
                              field.value,
                              field.format,
                              strings,
                            ),
                            unmapped: field.unmapped,
                            strings: strings,
                            where: field.label,
                          ),
                          style: TextStyle(
                            fontSize: FlareTextRoles.title.fontSize,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    if (description?.isNotEmpty ?? false) ...[
                      const SizedBox(height: FlareSizes.spacingXs),
                      Text(
                        description!,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeLg,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (steps case final steps?) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            FlarePluginStepsView(block: steps),
          ],
          if (primary case final primary?) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            primary,
          ],
          if (caption case final caption?)
            Padding(
              padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
              child: Text(
                caption,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: FlareTextRoles.caption.fontSize,
                  color: colors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProgressBlock extends StatelessWidget {
  const _ProgressBlock({required this.block});
  final FlarePluginProgressBlock block;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final label = block.label;
    final text = '${block.value}/${block.total}';
    return Semantics(
      label: label,
      value: text,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (label != null)
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeMd,
                      color: colors.textSecondary,
                    ),
                  ),
                )
              else
                const Spacer(),
              Text(
                text,
                key: const ValueKey('flare-plugin-progress-text'),
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: FlareSizes.spacingXs),
          ClipRRect(
            borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
            child: SizedBox(
              height: FlareSizes.spacing2xs,
              child: ColoredBox(
                color: colors.bgTertiary,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    key: const ValueKey('flare-plugin-progress-fill'),
                    widthFactor: block.percent.clamp(0, 100) / 100,
                    heightFactor: 1,
                    child: ColoredBox(color: colors.primary),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteBlock extends StatelessWidget {
  const _NoteBlock({required this.block, this.plain = false});
  final FlarePluginNoteBlock block;

  /// A section's info note (R1): a caption in secondary text, no tint.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (plain) {
      return Text(
        block.text,
        key: const ValueKey('flare-plugin-note'),
        style: TextStyle(
          fontSize: FlareTextRoles.caption.fontSize,
          color: colors.textSecondary,
        ),
      );
    }
    return DecoratedBox(
      key: const ValueKey('flare-plugin-note'),
      decoration: BoxDecoration(
        color: _toneSurface(colors, block.tone),
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingSm,
          vertical: FlareSizes.spacingXs,
        ),
        child: Text(
          block.text,
          style: TextStyle(
            fontSize: FlareSizes.fontSizeMd,
            color: _toneInk(colors, block.tone),
          ),
        ),
      ),
    );
  }
}

extension _CountdownRange on FlarePluginTimeBlock {
  int? get _rangeEnd => countdown && (endMs ?? atMs) > atMs ? endMs : null;
}

extension _ReplyWindow on FlarePluginViewState {
  // Recheck at tap time too, even if the application slept through the timer.
  bool get _replyEnded =>
      widget.view.blocks.whereType<FlarePluginTimeBlock>().any(
        (time) =>
            time._rangeEnd != null && flarePluginNowMs() >= time._rangeEnd!,
      );
}

/// A countdown range marks a start and an end. An instant is a deadline.
class _TimeBlock extends StatefulWidget {
  const _TimeBlock({required this.block, required this.onEnd});
  final FlarePluginTimeBlock block;
  final VoidCallback onEnd;

  @override
  State<_TimeBlock> createState() => _TimeBlockState();
}

class _TimeBlockState extends State<_TimeBlock> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(int? refreshMs, int? end) {
    _timer?.cancel();
    if (refreshMs == null) return;
    _timer = Timer(Duration(milliseconds: refreshMs), () {
      if (!mounted) return;
      if (end != null && flarePluginNowMs() >= end) {
        widget.onEnd();
      } else {
        setState(() {});
      }
    });
  }

  ({String text, int? refreshMs})? _countdown(int now, FlareStrings strings) {
    final block = widget.block;
    if (!block.countdown) return null;
    final end = block._rangeEnd;
    if (end == null) return flarePluginCountdown(block.atMs, now, strings);
    if (now >= end) return (text: strings.pluginViewEnded, refreshMs: null);
    if (now >= block.atMs) {
      return (text: strings.pluginViewStepCurrent, refreshMs: end - now);
    }
    final before = flarePluginCountdown(
      block.atMs,
      now,
      strings,
      untilStart: true,
    );
    return (
      text: before.text,
      refreshMs: (block.atMs - now).clamp(1, before.refreshMs!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final block = widget.block;
    final now = flarePluginNowMs();
    final countdown = _countdown(now, strings);
    _schedule(countdown?.refreshMs, block._rangeEnd);
    final label = block.label;
    return Wrap(
      spacing: FlareSizes.spacingSm,
      runSpacing: FlareSizes.spacing3xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (label != null)
          Text(
            label,
            style: TextStyle(
              fontSize: FlareSizes.fontSizeMd,
              color: colors.textSecondary,
            ),
          ),
        Text(
          flarePluginTimeText(block.atMs, block.endMs, now, strings),
          key: const ValueKey('flare-plugin-time'),
          style: TextStyle(
            fontSize: FlareSizes.fontSizeMd,
            color: colors.textPrimary,
          ),
        ),
        if (countdown != null)
          Text(
            countdown.text,
            key: const ValueKey('flare-plugin-countdown'),
            style: TextStyle(
              fontSize: FlareSizes.fontSizeMd,
              color: countdown.refreshMs == null
                  ? colors.textTertiary
                  : colors.warningText,
            ),
          ),
      ],
    );
  }
}
