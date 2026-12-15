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

/// Font-only lookup for fixed icons outside the stroke set. Controls that
/// accept semantic names use [FlareIcon.themed] so both sets resolve.
IconData flareIconGlyph(String name) =>
    flareIconMap[flareIconNameOrFallback(name) ?? 'plugin']!;

/// Resolve the header's action ids before looking up a semantic icon.
String? flareActionIcon(String? name) => switch (name) {
  'audioCall' => 'phone',
  'videoCall' => 'video',
  'addMember' => 'person-add',
  'details' => 'info',
  _ => flareIconNames.contains(name) ? name : null,
};

/// Launcher-specific font variants. Other names use the ordinary registry.
IconData? flareLauncherIcon(String? name) => _launcherGlyphs[name];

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
