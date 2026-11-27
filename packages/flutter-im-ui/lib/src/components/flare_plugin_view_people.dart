part of 'flare_plugin_view.dart';

/// The users [FlarePluginViewState] resolves.
extension _FlarePluginViewUsers on FlarePluginViewState {
  Iterable<String> _userIds() sync* {
    for (final (:block, section: _) in flarePluginFlatBlocks(
      widget.view.blocks,
    )) {
      if (block is FlarePluginPeopleBlock) {
        for (final group in block.groups) {
          yield* group.userIds;
        }
      } else if (block is FlarePluginEntriesBlock) {
        for (final entry in block.items) {
          if (entry.userId != null && entry.name == null) yield entry.userId!;
        }
      } else if (block is FlarePluginRowsBlock) {
        // A person cell reads as the person's name (rules.rowsIcon).
        for (final row in block.rows) {
          for (final cell in row.cells) {
            if (cell.userId case final id?) yield id;
          }
        }
      }
    }
  }

  FlarePluginUser _userOf(String userId) =>
      _users[userId] ?? FlarePluginUser(name: flarePluginFallbackName(userId));
}

class _EntriesBlock extends StatelessWidget {
  const _EntriesBlock({
    required this.block,
    required this.userOf,
    this.viewerId,
    this.onSeeAll,
  });
  final FlarePluginEntriesBlock block;
  final FlarePluginUser Function(String userId) userOf;
  final String? viewerId;
  final VoidCallback? onSeeAll;

  String? _name(FlarePluginEntry entry) {
    if (entry.name != null && entry.name!.isNotEmpty) return entry.name;
    final id = entry.userId;
    return id == null ? null : userOf(id).name;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final empty = block.emptyText;
    final viewer = viewerId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < block.items.length; i++) ...[
          if (block.grouped && block.items[i].group != null)
            Padding(
              key: ValueKey('flare-plugin-entry-group-$i'),
              padding: EdgeInsets.only(
                top: i == 0 ? 0 : FlareSizes.spacingSm,
                bottom: FlareSizes.spacingXs,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  flarePluginEntryGroupHeader(
                    block.items[i].group!,
                    strings,
                    locale: flareCopyLocaleOf(context),
                  ),
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeSm,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
          _row(
            context,
            colors,
            strings,
            block.items[i],
            i,
            me:
                viewer != null &&
                viewer.isNotEmpty &&
                block.items[i].userId == viewer,
          ),
        ],
        if (block.items.isEmpty && empty != null)
          Text(
            empty,
            style: TextStyle(
              fontSize: FlareSizes.fontSizeMd,
              color: colors.textTertiary,
            ),
          ),
        if (block.more)
          _TextKey(
            key: const ValueKey('flare-plugin-see-all'),
            label: strings.pluginViewSeeAll.replaceAll(
              '{count}',
              '${block.total}',
            ),
            onTap: onSeeAll,
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    FlareColors colors,
    FlareStrings strings,
    FlarePluginEntry entry,
    int position, {
    required bool me,
  }) {
    final name = _name(entry);
    return Padding(
      // A grouped list numbers within each group, so the position keys it.
      key: ValueKey(
        block.grouped
            ? 'flare-plugin-entry-row-$position'
            : 'flare-plugin-entry-${entry.index}',
      ),
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: Row(
        children: [
          if (block.numbered)
            SizedBox(
              width: FlareSizes.spacing2xl,
              child: Text(
                '${entry.index}.',
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  color: colors.textTertiary,
                ),
              ),
            ),
          if (entry.userId != null) ...[
            FlareAvatar(
              userId: entry.userId!,
              displayName: name ?? '',
              avatarUrl: userOf(entry.userId!).avatarUrl,
              size: FlareSizes.iconSizeLg,
            ),
            const SizedBox(width: FlareSizes.spacingSm),
          ],
          if (name != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: FlareSizes.componentRichCardCompactWidth / 2,
              ),
              child: Text(
                name,
                key: ValueKey('flare-plugin-entry-name-$position'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeMd,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: FlareSizes.spacingXs),
          ],
          if (me) ...[
            Container(
              key: ValueKey('flare-plugin-entry-me-$position'),
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingXs,
              ),
              decoration: BoxDecoration(
                color: colors.bgSelected,
                borderRadius: BorderRadius.circular(FlareSizes.radiusXs),
              ),
              child: Text(
                strings.pluginViewMe,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeXs,
                  fontWeight: FontWeight.w500,
                  color: colors.primaryText,
                ),
              ),
            ),
            const SizedBox(width: FlareSizes.spacingXs),
          ],
          if (entry.badge case final badge?) ...[
            _ToneTag(
              key: ValueKey('flare-plugin-entry-badge-$position'),
              text: badge.text,
              tone: badge.tone,
              unmapped: badge.unmapped,
              maxWidth: FlareSizes.componentRichCardCompactWidth / 2,
            ),
            const SizedBox(width: FlareSizes.spacingXs),
          ],
          Expanded(
            child: Text(
              entry.text,
              key: ValueKey('flare-plugin-entry-text-$position'),
              style: TextStyle(
                fontSize: FlareSizes.fontSizeMd,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (entry.timeMs case final timeMs?) ...[
            const SizedBox(width: FlareSizes.spacingXs),
            Text(
              flarePluginDateTime(timeMs, flarePluginNowMs(), strings),
              key: ValueKey('flare-plugin-entry-time-$position'),
              style: TextStyle(
                fontSize: FlareSizes.fontSizeSm,
                color: colors.textTertiary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeopleBlock extends StatelessWidget {
  const _PeopleBlock({required this.block, required this.userOf});
  final FlarePluginPeopleBlock block;
  final FlarePluginUser Function(String userId) userOf;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var g = 0; g < block.groups.length; g += 1)
          Padding(
            key: ValueKey('flare-plugin-people-$g'),
            padding: EdgeInsets.only(top: g == 0 ? 0 : FlareSizes.spacingXs),
            child: Row(
              children: [
                for (var i = 0; i < block.groups[g].userIds.length; i += 1)
                  Align(
                    widthFactor: i == block.groups[g].userIds.length - 1
                        ? 1
                        : 0.67,
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.bgPrimary, width: 2),
                      ),
                      child: FlareAvatar(
                        key: ValueKey(
                          'flare-plugin-person-${block.groups[g].userIds[i]}',
                        ),
                        userId: block.groups[g].userIds[i],
                        displayName: userOf(block.groups[g].userIds[i]).name,
                        avatarUrl: userOf(block.groups[g].userIds[i]).avatarUrl,
                        size: FlareSizes.iconSizeLg,
                      ),
                    ),
                  ),
                if (block.groups[g].userIds.isNotEmpty)
                  const SizedBox(width: FlareSizes.spacingSm),
                Flexible(
                  child: Text(
                    block.groups[g].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeMd,
                      color: _toneInk(colors, block.groups[g].tone),
                    ),
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingSm),
                Text(
                  '${block.groups[g].count}',
                  style: TextStyle(
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w600,
                    color: _toneInk(colors, block.groups[g].tone),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
