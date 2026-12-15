import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// A diagnostics section, optionally collapsed until the user opens it.
class FlareAccessSection extends StatelessWidget {
  const FlareAccessSection({
    super.key,
    required this.title,
    required this.children,
    this.collapsible = false,
  });

  final String title;
  final List<Widget> children;
  final bool collapsible;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (collapsible) {
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
        side: BorderSide(color: colors.borderSecondary),
      );
      return ExpansionTile(
        title: Text(
          title,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: FlareTextRoles.body.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        shape: shape,
        collapsedShape: shape,
        backgroundColor: colors.bgElevated,
        collapsedBackgroundColor: colors.bgElevated,
        childrenPadding: const EdgeInsets.fromLTRB(
          FlareSizes.spacingMd,
          0,
          FlareSizes.spacingMd,
          FlareSizes.spacingMd,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: FlareSizes.spacingMd,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FlareSizes.spacingMd,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareTextRoles.body.fontSize,
              fontWeight: FontWeight.w600,
              height: FlareTextRoles.body.lineHeight,
            ),
          ),
        ),
        ...children,
      ],
    );
  }
}
