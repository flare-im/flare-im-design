import 'package:flutter/material.dart';

import '../platform/flare_platform.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';

/// A narrow window on a fine pointer keeps the desktop controls.
bool flarePhoneControls(BuildContext context) =>
    (MediaQuery.maybeSizeOf(context)?.width ?? double.infinity) <
        FlareSizes.navigationRailMinWidth &&
    flareCapabilitiesOf(context).pointer != FlarePointerKind.fine;

double flareControlIconSize(
  BuildContext context, {
  double desktop = FlareSizes.iconSizeMd,
  bool compact = false,
}) => !compact && flarePhoneControls(context) ? FlareSizes.iconSizeLg : desktop;

/// The registry glyph for a semantic icon [name] — how a kit component that
/// builds or hands on an [IconData] (an icon table, an `IconButton`, a menu
/// entry) draws a name from [flareIconNames] instead of naming a Material glyph.
/// The name goes through [flareIconNameOrFallback]: an unknown (or empty) name
/// draws the `plugin` glyph, as [FlareIcon] does, and a debug build says so
/// once on the console. Callers that may hold an empty name and must then draw
/// nothing resolve it with [flareIconNameOrFallback] first. Internal: not
/// exported from the package.
IconData flareIconGlyph(String name) =>
    flareIconMap[flareIconNameOrFallback(name) ?? 'plugin']!;

/// Default action glyphs used by the conversation header and menu rows.
/// Anchored launchers use [flareLauncherIcon]. The header's own names
/// (including the call and details ids it resolves when an action has no
/// icon: `audioCall` → phone, `videoCall` → video, `addMember` → person-add,
/// `details` → info) come first, then the kit vocabulary in [flareIconMap].
/// Null when the name is unknown. Internal: not exported from the package.
IconData? flareActionIcon(String? name) => switch (name) {
  null => null,
  'search' => Icons.search_rounded,
  'phone' || 'audioCall' => Icons.call_outlined,
  'video' || 'videoCall' => Icons.videocam_outlined,
  'person-add' || 'addMember' => Icons.person_add_alt_1_outlined,
  'share' => Icons.share_outlined,
  'info' || 'details' => Icons.info_outline_rounded,
  'devices' => Icons.devices_outlined,
  _ => flareIconMap[name],
};

/// Outline variants from the kit's icon font for anchored launcher rows.
/// All other action surfaces retain their registry glyphs.
IconData? flareLauncherIcon(String? name) =>
    _launcherGlyphs[name] ?? flareActionIcon(name);

const _launcherGlyphs = {
  'comment': IconData(
    0xe002,
    fontFamily: 'FlareKitIcons',
    fontPackage: 'flare_im_design',
  ),
  'person-add': IconData(
    0xe003,
    fontFamily: 'FlareKitIcons',
    fontPackage: 'flare_im_design',
  ),
  'people': IconData(
    0xe004,
    fontFamily: 'FlareKitIcons',
    fontPackage: 'flare_im_design',
  ),
  'scan': IconData(
    0xe005,
    fontFamily: 'FlareKitIcons',
    fontPackage: 'flare_im_design',
  ),
};
