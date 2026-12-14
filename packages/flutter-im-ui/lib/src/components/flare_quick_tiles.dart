import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon_tile.dart';

/// A line of up to four quick tiles (常用服务 on 我, 我的常用 in 服务中心):
/// each a [FlareSizes.componentQuickTileSize] tinted [FlareIconTile] over its
/// 14px label and, when set, its tag. Fewer than four keep a quarter of the
/// width each. Spec: Profile/QuickTiles (`FlareQuickTiles`).
class FlareQuickTiles extends StatelessWidget {
  const FlareQuickTiles({super.key, required this.items, this.onSelect});

  /// The first four are drawn.
  final List<FlareSettingsItem> items;
  final ValueChanged<FlareSettingsItem>? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final shown = items.take(FlareMeServices.maxTiles).toList();
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: FlareSizes.componentFormColumnWidth,
        ),
        padding: const EdgeInsets.only(bottom: FlareSizes.spacingSm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in shown) Expanded(child: _tile(colors, item)),
            for (var i = shown.length; i < FlareMeServices.maxTiles; i++)
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ),
    );
  }

  Widget _tile(FlareColors colors, FlareSettingsItem item) {
    final tag = item.tag;
    final select = onSelect;
    return Semantics(
      container: true,
      button: true,
      label: tag == null ? item.label : '${item.label}, $tag',
      onTap: select == null ? null : () => select(item),
      excludeSemantics: true,
      child: InkWell(
        onTap: select == null ? null : () => select(item),
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacingXs,
            vertical: FlareSizes.spacing2xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FlareIconTile(
                icon: item.icon ?? 'plugin',
                size: FlareSizes.componentQuickTileSize,
              ),
              const SizedBox(height: FlareSizes.spacingSm),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.fontSizeLg,
                  height: FlareSizes.lineHeightNormal,
                ),
              ),
              if (tag != null)
                Text(
                  tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: FlareSizes.fontSizeXs,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
