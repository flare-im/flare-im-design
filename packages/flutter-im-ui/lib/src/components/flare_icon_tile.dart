import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';

/// The colour pairs of a tinted icon tile (`tile.<tone>.*` tokens).
enum FlareTileTone { green, blue, amber, orange, red, violet }

/// The tone the prototype gives a registry icon [name]: money and people green,
/// adding and checking blue (the ＋ panel's task tile is `check`), labels and
/// files amber, dates orange, gifts and places red, anything else violet.
FlareTileTone flareTileTone(String? name) => switch (name) {
  'wallet' || 'people' || 'group' || 'image' || 'images' => FlareTileTone.green,
  'person-add' ||
  'check' ||
  'multi-select' ||
  'admin' ||
  'camera' ||
  'chart' ||
  'poll' => FlareTileTone.blue,
  'tag' || 'tags' || 'folder' || 'file' => FlareTileTone.amber,
  'calendar' => FlareTileTone.orange,
  'gift' || 'location' || 'red-packet' => FlareTileTone.red,
  _ => FlareTileTone.violet,
};

/// A registry icon on a rounded tile of its tone: a row's leading tile at
/// [FlareSizes.componentIconTileSize] (radius `lg`, 20 glyph), a ＋ panel tile
/// at [FlareSizes.componentActionTileSize] (radius `lg`, 24 glyph), a quick
/// tile at [FlareSizes.componentQuickTileSize] (radius `xl`, 24 glyph).
/// Decorative: the row or tile around it carries the name.
class FlareIconTile extends StatelessWidget {
  const FlareIconTile({
    super.key,
    required this.icon,
    this.tone,
    this.size = FlareSizes.componentIconTileSize,
  });

  /// A semantic name from `flareIconNames`.
  final String icon;

  /// Null takes [flareTileTone] of [icon].
  final FlareTileTone? tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final (background, foreground) = switch (tone ?? flareTileTone(icon)) {
      FlareTileTone.green => (
        colors.tileGreenBackground,
        colors.tileGreenForeground,
      ),
      FlareTileTone.blue => (
        colors.tileBlueBackground,
        colors.tileBlueForeground,
      ),
      FlareTileTone.amber => (
        colors.tileAmberBackground,
        colors.tileAmberForeground,
      ),
      FlareTileTone.orange => (
        colors.tileOrangeBackground,
        colors.tileOrangeForeground,
      ),
      FlareTileTone.red => (colors.tileRedBackground, colors.tileRedForeground),
      FlareTileTone.violet => (
        colors.tileVioletBackground,
        colors.tileVioletForeground,
      ),
    };
    final quick = size >= FlareSizes.componentQuickTileSize;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(
          quick ? FlareSizes.radiusXl : FlareSizes.radiusLg,
        ),
      ),
      child: FlareIcon(
        icon,
        color: foreground,
        size: size >= FlareSizes.componentActionTileSize
            ? FlareSizes.iconSizeLg
            : FlareSizes.iconSizeMd,
      ),
    );
  }
}
