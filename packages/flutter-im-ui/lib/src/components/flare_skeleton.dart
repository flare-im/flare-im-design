import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_conversation_row.dart' show FlareConversationRow;
import 'flare_overlay.dart' show flareReduceMotion;

/// [card]: one 160-high card (then [FlareSkeleton.rows] list rows), [list]:
/// rows of list height, [form]: labelled field placeholders — the plugin page
/// archetype skeletons (R8 of docs/plugin-experience.md); [tile]: one square
/// block filling its box (a composer panel item while plugin items load).
enum FlareSkeletonVariant {
  conversation,
  message,
  profile,
  text,
  card,
  list,
  form,
  tile,
}

double _rowPadding(bool dense) => dense ? 11 : 12.5;

double _rowAvatar(bool dense) => dense
    ? FlareSizes.avatarSize
    : FlareSizes.componentConversationAvatarMobileSize;

/// Fill just the visible box, including the last partially visible row.
class FlareInboxPlaceholder extends StatelessWidget {
  const FlareInboxPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final dense = FlareConversationRow.denseIn(context);
    final extent =
        _rowAvatar(dense).clamp(40.0, double.infinity) + 2 * _rowPadding(dense);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: FlareSkeleton(
            rows: (constraints.maxHeight / extent).ceil(),
            still: true,
          ),
        ),
      ),
    );
  }
}

/// Loading skeleton — shimmering placeholder blocks for lists, bubbles and
/// profiles. Spec: General/Skeleton (`FlareSkeleton`).
class FlareSkeleton extends StatefulWidget {
  const FlareSkeleton({
    super.key,
    this.variant = FlareSkeletonVariant.conversation,
    this.rows = 4,
    this.still = false,
  });

  final FlareSkeletonVariant variant;
  final int rows;
  final bool still;

  @override
  State<FlareSkeleton> createState() => _FlareSkeletonState();
}

class _FlareSkeletonState extends State<FlareSkeleton>
    with SingleTickerProviderStateMixin {
  // Made on first use: a still skeleton never builds one, and dispose must
  // not create it (no ancestor lookups once deactivated).
  AnimationController? _controller;
  AppLifecycleListener? _lifecycle;
  bool _animate = false;

  void _syncAnimation(AppLifecycleState? state) {
    final loop = _controller;
    if (loop == null) return;
    if (!_animate || (state != null && state != AppLifecycleState.resumed)) {
      loop.stop();
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    _animate =
        !widget.still &&
        !flareReduceMotion(context) &&
        TickerMode.valuesOf(context).enabled;
    if (_animate) {
      _controller ??= AnimationController(
        vsync: this,
        duration: FlareMotion.refreshLoop,
      );
      _lifecycle ??= AppLifecycleListener(onStateChange: _syncAnimation);
    }
    _syncAnimation(WidgetsBinding.instance.lifecycleState);
    final content = switch (widget.variant) {
      FlareSkeletonVariant.conversation => _conversation(context, colors),
      FlareSkeletonVariant.message => _message(colors),
      FlareSkeletonVariant.profile => _profile(colors),
      FlareSkeletonVariant.text => _text(colors),
      FlareSkeletonVariant.card => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _block(
            colors,
            height: FlareSizes.componentSkeletonCardHeight,
            radius: FlareSizes.radiusCard,
          ),
          const SizedBox(height: FlareSizes.spacingLg),
          _list(colors),
        ],
      ),
      FlareSkeletonVariant.list => _list(colors),
      FlareSkeletonVariant.form => _form(colors),
      FlareSkeletonVariant.tile => _block(
        colors,
        height: double.infinity,
        width: double.infinity,
        radius: FlareSizes.radiusLg,
      ),
    };
    if (!_animate) return content;
    final loop = _controller!;
    return AnimatedBuilder(
      animation: loop,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            colors.bgPrimary.withValues(alpha: 0.55),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
          transform: _SweepTransform(loop.value),
        ).createShader(rect),
        child: child,
      ),
      child: content,
    );
  }

  Widget _block(
    FlareColors colors, {
    double? width,
    required double height,
    double radius = 5,
    bool circle = false,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.bgTertiary,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }

  Widget _line(FlareColors colors, double widthFactor, double height) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: _block(colors, height: height),
    );
  }

  /// Prototype `.ghostRow`: the row's own avatar (48 on a phone, 44 in a
  /// list pane) beside a 12px and a 10px bar.
  Widget _conversation(BuildContext context, FlareColors colors) {
    final dense = FlareConversationRow.denseIn(context);
    final avatar = _rowAvatar(dense);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.rows; i++)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: dense ? FlareSizes.spacing2md : FlareSizes.spacingLg,
              vertical: _rowPadding(dense),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(colors, width: avatar, height: avatar, circle: true),
                SizedBox(width: dense ? 11 : FlareSizes.spacing2md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 7),
                      _line(colors, 0.42, 12),
                      const SizedBox(height: 11),
                      _line(colors, 0.68, 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _message(FlareColors colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.rows; i++)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingLg,
              vertical: FlareSizes.spacingSm,
            ),
            child: i.isEven
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _block(colors, width: 32, height: 32, circle: true),
                      const SizedBox(width: FlareSizes.spacingSm),
                      Expanded(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (45 + (i * 13) % 40) / 100,
                          child: _block(
                            colors,
                            height: 40,
                            radius: FlareSizes.radiusLg,
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerRight,
                          widthFactor: (45 + (i * 13) % 40) / 100,
                          child: _block(
                            colors,
                            height: 40,
                            radius: FlareSizes.radiusLg,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }

  Widget _profile(FlareColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacing2xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _block(colors, width: 72, height: 72, circle: true),
          const SizedBox(height: FlareSizes.spacingMd),
          FractionallySizedBox(
            widthFactor: 0.4,
            child: _block(colors, height: 15),
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          FractionallySizedBox(
            widthFactor: 0.6,
            child: _block(colors, height: 11),
          ),
        ],
      ),
    );
  }

  Widget _text(FlareColors colors) {
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < widget.rows; i++) ...[
            if (i > 0) const SizedBox(height: FlareSizes.spacingMd),
            _line(colors, (100 - (i * 17) % 45) / 100, 11),
          ],
        ],
      ),
    );
  }

  Widget _list(FlareColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < widget.rows; i++)
        SizedBox(
          height: FlareSizes.touchTarget + FlareSizes.spacingMd,
          child: Row(
            children: [
              _block(colors, width: 36, height: 36, circle: true),
              const SizedBox(width: FlareSizes.spacingMd),
              Expanded(child: _line(colors, (90 - (i * 17) % 40) / 100, 11)),
              const SizedBox(width: FlareSizes.spacingMd),
              _block(colors, width: 56, height: 13),
            ],
          ),
        ),
    ],
  );

  Widget _form(FlareColors colors) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < widget.rows; i++) ...[
        if (i > 0) const SizedBox(height: FlareSizes.spacingLg),
        _line(colors, 0.3, 11),
        const SizedBox(height: FlareSizes.spacingSm),
        _block(
          colors,
          height: FlareSizes.controlHeightLg,
          radius: FlareSizes.radiusLg,
        ),
      ],
    ],
  );
}

class _SweepTransform extends GradientTransform {
  const _SweepTransform(this.t);
  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final dx = (t * 2 - 1) * bounds.width;
    return Matrix4.translationValues(dx, 0, 0);
  }
}
