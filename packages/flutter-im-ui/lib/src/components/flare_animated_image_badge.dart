import 'package:flutter/widgets.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';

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
