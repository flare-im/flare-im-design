part of 'flare_plugin_blocks_extra.dart';

enum FlarePluginStepsVariant { numbered, bar }

/// Two to six steps with the position and state of each read aloud.
/// [FlarePluginStepsVariant.bar] places one equal segment above each label.
class FlarePluginStepsView extends StatelessWidget {
  const FlarePluginStepsView({
    super.key,
    required this.block,
    this.variant = FlarePluginStepsVariant.numbered,
  });

  final FlarePluginStepsBlock block;
  final FlarePluginStepsVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final bar = variant == FlarePluginStepsVariant.bar;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: bar ? FlareSizes.spacing2xs : 0,
      children: [
        for (final (i, step) in block.items.indexed)
          Expanded(
            child: Semantics(
              key: ValueKey('flare-plugin-step-${step.state.name}'),
              label:
                  '${strings.pluginViewStepPosition.replaceAll('{index}', '${i + 1}').replaceAll('{count}', '${block.items.length}')}: '
                  '${step.label}, ${_stepText(strings, step.state)}',
              excludeSemantics: true,
              child: Column(
                mainAxisSize: bar ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  if (bar)
                    ColoredBox(
                      color: switch (step.state) {
                        FlarePluginStepState.done ||
                        FlarePluginStepState.current => colors.primary,
                        FlarePluginStepState.pending => colors.borderPrimary,
                        FlarePluginStepState.failed => colors.error,
                      },
                      child: const SizedBox(width: double.infinity, height: 3),
                    )
                  else
                    _marker(colors, i),
                  SizedBox(
                    height: bar ? FlareSizes.spacingSm : FlareSizes.spacingXs,
                  ),
                  Text(
                    step.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: bar
                          ? FlareSizes.fontSizeMd
                          : FlareSizes.fontSizeSm,
                      fontWeight: step.state == FlarePluginStepState.current
                          ? (bar ? FontWeight.w600 : FontWeight.w500)
                          : (bar ? FontWeight.w500 : FontWeight.w400),
                      color: switch (step.state) {
                        FlarePluginStepState.current =>
                          bar ? colors.primaryText : colors.textPrimary,
                        FlarePluginStepState.failed => colors.errorText,
                        _ => colors.textSecondary,
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _connector(AlignmentDirectional alignment, Color color) => Positioned(
    left: 0,
    right: 0,
    child: FractionallySizedBox(
      alignment: alignment,
      widthFactor: 0.5,
      child: Container(height: 2, color: color),
    ),
  );

  Widget _marker(FlareColors colors, int index) {
    const size = FlareSizes.spacingXl;
    final state = block.items[index].state;
    final complete = state == FlarePluginStepState.done;
    final current = state == FlarePluginStepState.current;
    final failed = state == FlarePluginStepState.failed;
    final fill = switch (state) {
      FlarePluginStepState.failed => colors.error,
      FlarePluginStepState.done => colors.primary,
      _ => colors.bgPrimary,
    };
    final outline = switch (state) {
      FlarePluginStepState.current => colors.primary,
      FlarePluginStepState.pending => colors.borderSecondary,
      _ => fill,
    };
    Color track(int i) => block.items[i].state == FlarePluginStepState.done
        ? colors.primary
        : colors.borderSecondary;
    return SizedBox(
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (index > 0)
            _connector(AlignmentDirectional.centerStart, track(index - 1)),
          if (index < block.items.length - 1)
            _connector(AlignmentDirectional.centerEnd, track(index)),
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: Border.all(width: 2, color: outline),
            ),
            child: complete || failed
                ? FlareIcon(
                    complete ? 'check' : 'close',
                    size: 12,
                    color: colors.bgPrimary,
                  )
                : Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeXs,
                      color: current ? colors.primaryText : colors.textTertiary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _stepText(FlareStrings strings, FlarePluginStepState state) =>
    switch (state) {
      FlarePluginStepState.pending => strings.pluginViewStepPending,
      FlarePluginStepState.current => strings.pluginViewStepCurrent,
      FlarePluginStepState.done => strings.pluginViewStepDone,
      FlarePluginStepState.failed => strings.pluginViewStepFailed,
    };
