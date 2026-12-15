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

/// Resolve the header's action ids before looking up a semantic icon.
String? flareActionIcon(String? name) => switch (name) {
  'audioCall' => 'phone',
  'videoCall' => 'video',
  'addMember' => 'person-add',
  'details' => 'info',
  _ => flareIconNames.contains(name) ? name : null,
};
