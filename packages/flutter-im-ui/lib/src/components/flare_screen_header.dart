import 'package:flutter/material.dart';

import '../models/connection_notice.dart';
import '../models/workspace_layout.dart';
import '../tokens/flare_tokens.dart';
import 'flare_connection_label.dart';
import 'flare_icon_button.dart';
import 'flare_shell_scope.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_icon.dart';

/// Screen-level large-title header — the quiet top bar for a tab surface
/// (inbox / directory / me). Distinct from the chat header (conversation
/// chrome). Spec: Layout/ScreenHeader.
///
/// The prototype's `.head`: on a phone 56 high with the 24/600 title, in a
/// pane 60 high with the 19/600 title. [syncLabel] puts the sync ring and its
/// words before the actions; [connection] puts the connection label there.
class FlareScreenHeader extends StatelessWidget {
  const FlareScreenHeader({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
    this.syncLabel,
    this.connection,
  });

  final String title;

  /// Drawn before the title — an avatar that opens the profile, a back control on a
  /// pushed surface.
  final Widget? leading;
  final List<Widget> actions;

  /// While the first sync runs: a [FlareSyncIndicator] with these words.
  final String? syncLabel;

  /// The latest `connection://status`: a [FlareConnectionLabel] in the same
  /// place (连接中… / 等待网络… / 收取中… once an outage or a catch-up lasts two
  /// seconds), showing [syncLabel] while quiet. It never moves the header.
  final FlareConnectionStatus? connection;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final mode = FlareShellScope.responsiveModeOf(context);
    final phone = mode == null
        ? FlareHeaderIconScope.phoneWidth(context)
        : mode == FlareApplicationResponsiveMode.mobile;
    final role = phone
        ? FlareTextRoles.screenTitleMobile
        : FlareTextRoles.screenTitle;
    return Container(
      width: double.infinity,
      color: colors.bgPrimary,
      constraints: BoxConstraints(
        minHeight: phone
            ? FlareSizes.headerHeightMobile
            : FlareSizes.headerHeight,
      ),
      padding: phone
          ? const EdgeInsetsDirectional.fromSTEB(19, 4, 12, 4)
          : const EdgeInsetsDirectional.fromSTEB(18, 6, 10, 6),
      child: Row(
        children: [
          if (leading != null) ...[
            if (phone) FlareHeaderIconScope(child: leading!) else leading!,
            const SizedBox(width: FlareSizes.spacingMd),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: role.fontSize,
                fontWeight: FontWeight.w600,
                height: role.lineHeight,
                letterSpacing: role.fontSize * .01,
              ),
            ),
          ),
          if (syncLabel != null || connection != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                end: FlareSizes.spacing2xs,
              ),
              child: FlareConnectionLabel(
                status: connection,
                child: syncLabel == null
                    ? null
                    : FlareSyncIndicator(label: syncLabel!),
              ),
            ),
          for (final action in actions) ...[
            const SizedBox(width: 3),
            FlareHeaderIconScope(child: action),
          ],
        ],
      ),
    );
  }
}

/// The sync status: a 14px ring turning in the brand colour and its words in
/// 13px secondary text, announced politely. Inline it sits in a header;
/// [strip] draws the prototype's `.railSync` row at the top of a list pane.
class FlareSyncIndicator extends StatelessWidget {
  const FlareSyncIndicator({
    super.key,
    required this.label,
    this.strip = false,
  });

  final String label;
  final bool strip;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final still = flareReduceMotion(context);
    final row = Row(
      mainAxisSize: strip ? MainAxisSize.max : MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: FlareSizes.iconSizeXs,
          child: still
              ? FlareIcon(
                  'refresh',
                  size: FlareSizes.iconSizeXs,
                  color: colors.primaryText,
                )
              : CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.primary,
                  backgroundColor: colors.bgSelected,
                ),
        ),
        SizedBox(width: strip ? FlareSizes.spacing2xs : FlareSizes.spacingSm),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeMd,
              height: 20 / FlareSizes.fontSizeMd,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      liveRegion: true,
      container: true,
      label: label,
      excludeSemantics: true,
      child: strip
          ? ColoredBox(
              color: colors.bgSecondary,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingLg,
                  vertical: FlareSizes.spacing2xs,
                ),
                child: row,
              ),
            )
          : row,
    );
  }
}
