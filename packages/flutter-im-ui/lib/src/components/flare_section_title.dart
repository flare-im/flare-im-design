import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// The inline inset of full-bleed list rows, titles and notices (prototype
/// `.row` padding: 18).
const double flarePageInset = FlareSizes.spacingLg + FlareSizes.spacing3xs;

/// A group heading over full-bleed rows (常用服务, 已允许, a contact letter):
/// `textRole.section` in the secondary text colour, 8 above, 5 below, at least
/// 34 high. Announced as a heading. [trailing] sits at the end (a link).
class FlareSectionTitle extends StatelessWidget {
  const FlareSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  /// The prototype's heading height (8 + 19 + 5, rounded up).
  static const double minHeight = 34;

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: FlareColors.of(context).textSecondary,
          fontSize: FlareTextRoles.section.fontSize,
          fontWeight: FontWeight.w500,
          height: 1.48,
        ),
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          flarePageInset,
          FlareSizes.spacingSm,
          flarePageInset,
          5,
        ),
        child: trailing == null
            ? Align(alignment: AlignmentDirectional.bottomStart, child: title)
            : Row(
                children: [
                  Expanded(child: title),
                  trailing!,
                ],
              ),
      ),
    );
  }
}

/// The 8 high `bg.secondary` band between groups of full-bleed rows.
class FlareSectionBand extends StatelessWidget {
  const FlareSectionBand({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: FlareColors.of(context).bgSecondary,
    child: const SizedBox(height: FlareSizes.spacingSm, width: double.infinity),
  );
}

/// A full-width note above a list (what the page manages, what happens next):
/// a `bg.secondary` band with 14/1.55 primary text, shown on the list's
/// loading and empty states too.
class FlareSettingsNotice extends StatelessWidget {
  const FlareSettingsNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Container(
      width: double.infinity,
      color: colors.bgSecondary,
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingLg,
        vertical: 9,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: FlareSizes.fontSizeLg,
          height: 1.55,
        ),
      ),
    );
  }
}
