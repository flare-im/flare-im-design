import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';

/// Group member grid — avatars + owner / admin badges + an add-member tile.
/// Spec: Contacts/GroupMemberGrid (`FlareGroupMemberGrid`).
class FlareGroupMemberGrid extends StatelessWidget {
  const FlareGroupMemberGrid({
    super.key,
    required this.members,
    this.ownerId,
    this.adminIds = const [],
    this.showAdd = true,
    this.columns = 5,
    this.onSelect,
    this.onAddMember,
    this.onOpenMembers,
    this.title = '群成员',
    this.ownerLabel = '群主',
    this.adminLabel = '管理员',
    this.addLabel = '加成员',
    this.memberCountText,
    this.total,
  });

  final List<FlareContact> members;
  final String? ownerId;
  final List<String> adminIds;
  final bool showAdd;
  final int columns;
  final void Function(String id)? onSelect;
  final VoidCallback? onAddMember;
  final VoidCallback? onOpenMembers;
  final String title;
  final String ownerLabel;
  final String adminLabel;
  final String addLabel;

  /// Formats the right-side member count (defaults to "N 名成员").
  final String Function(int count)? memberCountText;

  /// Members in the group when [members] is a preview of the first few; the
  /// count shows this instead of the preview's length.
  final int? total;

  String? _role(FlareContact m) {
    if (m.id == ownerId) return ownerLabel;
    if (adminIds.contains(m.id)) return adminLabel;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final count = total ?? members.length;
    final openMembers = onOpenMembers;
    final header = Row(
      children: [
        // Reads as a section title like 群信息 / 我在本群 (the settings list's
        // titles); the count and chevron make it the roster's entry.
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Flexible(
          child: Text(
            memberCountText?.call(count) ??
                FlareStrings.of(context).memberCount(count),
            textAlign: TextAlign.end,
            style: TextStyle(
              color: colors.textTertiary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
        ),
        if (openMembers != null)
          Icon(Icons.chevron_right, color: colors.textTertiary),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                      minHeight: FlareSizes.touchTarget,
                    ),
                    child: header,
                  ),
                ),
              ),
            ),
          if (members.isNotEmpty || showAdd) ...[
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 14,
              crossAxisSpacing: 10,
              childAspectRatio: 0.82,
              children: [
                ...members.map((m) => _cell(colors, m)),
                if (showAdd) _addCell(colors),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _cell(FlareColors colors, FlareContact m) {
    final role = _role(m);
    return GestureDetector(
      onTap: () => onSelect?.call(m.id),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              FlareAvatar(
                userId: m.id,
                displayName: m.name,
                avatarUrl: m.avatarUrl,
                size: 48,
              ),
              if (role != null)
                Positioned(
                  bottom: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: m.id == ownerId
                          ? colors.warning
                          : colors.textTertiary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      role,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: FlareSizes.fontSize2xs,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            m.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
        ],
      ),
    );
  }

  Widget _addCell(FlareColors colors) {
    return GestureDetector(
      onTap: onAddMember,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Dashed ring (1px, 4/4 dash) — same as iOS/Android.
          CustomPaint(
            painter: _DashedCirclePainter(colors.borderHover),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.add, color: colors.textTertiary, size: 22),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            addLabel,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
        ],
      ),
    );
  }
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
