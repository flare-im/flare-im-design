import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_section_title.dart';

/// Group members — a section heading (群成员, the count and a chevron that
/// opens the roster) over one line of member keys, the add-member key last.
/// With [onOpenMembers] the whole heading is one tap target of at least
/// [FlareSizes.touchTargetMin] that opens the roster.
/// Spec: Contacts/GroupMemberGrid (`FlareGroupMemberGrid`).
///
/// A key is [cellWidth] wide: the [FlareSizes.componentListAvatarSize] avatar
/// over the name in 13 secondary text. [members] may be longer than one line
/// holds; the keys that fit are drawn.
class FlareGroupMemberGrid extends StatelessWidget {
  const FlareGroupMemberGrid({
    super.key,
    required this.members,
    this.showAdd = true,
    this.onSelect,
    this.onAddMember,
    this.onOpenMembers,
    this.title = '群成员',
    this.addLabel = '加成员',
    this.memberCountText,
    this.total,
  });

  final List<FlareContact> members;
  final bool showAdd;
  final void Function(String id)? onSelect;
  final VoidCallback? onAddMember;
  final VoidCallback? onOpenMembers;
  final String title;
  final String addLabel;

  /// Formats the right-side member count (defaults to "N 名成员").
  final String Function(int count)? memberCountText;

  /// Members in the group when [members] is a preview of the first few; the
  /// count shows this instead of the preview's length.
  final int? total;

  /// One member key's width (prototype 55).
  static const double cellWidth = 55;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final count = total ?? members.length;
    final openMembers = onOpenMembers;
    final countText =
        memberCountText?.call(count) ??
        FlareStrings.of(context).memberCount(count);
    final header = FlareSectionTitle(
      title,
      trailing: countText.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  countText,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: FlareSizes.fontSizeMd,
                  ),
                ),
                if (openMembers != null)
                  Icon(
                    Icons.chevron_right,
                    color: colors.textSecondary,
                    size: FlareSizes.iconSizeSm,
                  ),
              ],
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (openMembers == null)
          header
        else
          MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: openMembers,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: FlareSizes.touchTargetMin,
                  ),
                  child: header,
                ),
              ),
            ),
          ),
        if (members.isNotEmpty || showAdd)
          LayoutBuilder(
            builder: (context, constraints) {
              final fit =
                  ((constraints.maxWidth - flarePageInset * 2) / cellWidth)
                      .floor()
                      .clamp(1, 1 << 20);
              final shown = members
                  .take(showAdd ? fit - 1 : fit)
                  .map((m) => _cell(colors, m));
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  flarePageInset,
                  0,
                  flarePageInset,
                  FlareSizes.spacingSm,
                ),
                child: Row(children: [...shown, if (showAdd) _addCell(colors)]),
              );
            },
          ),
      ],
    );
  }

  Widget _cell(FlareColors colors, FlareContact m) => _key(
    onTap: () => onSelect?.call(m.id),
    label: m.name,
    colors: colors,
    child: FlareAvatar(
      userId: m.id,
      displayName: m.name,
      avatarUrl: m.avatarUrl,
      size: FlareSizes.componentListAvatarSize,
    ),
  );

  Widget _addCell(FlareColors colors) => _key(
    onTap: onAddMember,
    label: addLabel,
    colors: colors,
    // Dashed ring (1px, 4/4 dash) — same as iOS/Android.
    child: CustomPaint(
      painter: _DashedCirclePainter(colors.borderHover),
      child: SizedBox.square(
        dimension: FlareSizes.componentListAvatarSize,
        child: Icon(
          Icons.add,
          color: colors.textTertiary,
          size: FlareSizes.iconSizeMd,
        ),
      ),
    ),
  );

  Widget _key({
    required VoidCallback? onTap,
    required String label,
    required FlareColors colors,
    required Widget child,
  }) => GestureDetector(
    onTap: onTap,
    child: SizedBox(
      width: cellWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          const SizedBox(height: FlareSizes.spacingXs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Paints a 1px dashed circle (4px dash / 4px gap) inside the child's bounds.
class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1);
    final circle = Path()..addOval(rect);
    const dash = 4.0;
    const gap = 4.0;
    for (final metric in circle.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final end = (d + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}
