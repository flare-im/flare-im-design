import 'package:flutter/widgets.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';

/// Decorates a loaded tall-cropped picture with a subtle bottom fade and an
/// optional Long-image corner badge (suppressed when an animated badge wins).
Widget flareLongImageOverlay({
  required Widget child,
  required FlareColors colors,
  required FlareStrings strings,
  required bool showBadge,
  Key? fadeKey,
  Key? badgeKey,
}) => Stack(
  fit: StackFit.expand,
  children: [
    child,
    Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: FlareSizes.spacing2xl,
      child: IgnorePointer(
        child: DecoratedBox(
          key: fadeKey,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.mediaStage.withValues(alpha: 0.0),
                colors.mediaStage.withValues(alpha: 0.22),
              ],
            ),
          ),
        ),
      ),
    ),
    if (showBadge)
      FlareAnimatedImageBadge(key: badgeKey, label: strings.imageLong),
  ],
);

/// An image and its album tile announce motion with their own label.
class FlareAnimatedImageBadge extends StatelessWidget {
  const FlareAnimatedImageBadge({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return PositionedDirectional(
      bottom: FlareSizes.spacing2xs,
      end: FlareSizes.spacing2xs,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacing2xs,
          ),
          decoration: BoxDecoration(
            color: colors.mediaStage,
            borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
          ),
          child: Text(
            label ?? FlareStrings.of(context).imageAnimated,
            style: TextStyle(
              color: colors.mediaOnStage,
              fontSize: FlareSizes.fontSizeXs,
            ),
          ),
        ),
      ),
    );
  }
}
