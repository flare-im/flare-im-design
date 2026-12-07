import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/widgets.dart';

import 'host.dart';
import 'request.dart';

/// How a bundle sheet ended: [fellBack] (the caller opens the declarative
/// variant instead), or closed by the viewer or the bundle's `ui.close`
/// ([result], a composer form's operation result).
typedef FlarePluginBundleSheetOutcome = ({
  bool fellBack,
  Map<String, Object?>? result,
});

/// A sheet bundle (a card's detail, a "+" form) in the kit bottom sheet: it
/// opens at [initialHeight] and `ui.resize` moves it, bounded by [maxHeight].
/// The same sizes as Compose (`FLARE_PLUGIN_BUNDLE_SHEET_HEIGHT`,
/// `FLARE_PLUGIN_BUNDLE_SHEET_MAX`).
abstract final class FlarePluginBundleSheet {
  /// A sheet bundle's first height (logical pixels), until it asks for
  /// another with `ui.resize`.
  static const double initialHeight = 480;

  /// The tallest a sheet bundle grows.
  static const double maxHeight = 720;

  /// A sheet's height after `ui.resize`, bounded.
  static double heightOf(double requested) =>
      requested.clamp(1, maxHeight).toDouble();

  /// Shows [request] in the sheet. A fallback ([onFallback] with its reason)
  /// closes the sheet and answers `fellBack`; the host decides what a reason
  /// means for the next opening.
  static Future<FlarePluginBundleSheetOutcome> show(
    BuildContext context, {
    required FlarePluginBundleOpenRequest request,
    required String title,
    required ValueChanged<String> onFallback,
    bool Function(FlarePluginBundleNavigation target)? onNavigate,
  }) async {
    final height = ValueNotifier<double>(initialHeight);
    var fellBack = false;
    Map<String, Object?>? result;
    try {
      await FlareBottomSheet.show<void>(
        context,
        title: title,
        builder: (sheet) => ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (_, value, _) => SizedBox(
            height: value,
            child: FlarePluginBundleHost(
              request: request,
              title: title,
              onNavigate: onNavigate,
              onHeightChange: (next) => height.value = heightOf(next),
              onFallback: (reason) {
                fellBack = true;
                onFallback(reason);
                if (sheet.mounted) Navigator.of(sheet).pop();
              },
              onClose: (value) {
                result = value;
                if (sheet.mounted) Navigator.of(sheet).pop();
              },
            ),
          ),
        ),
      );
    } finally {
      height.dispose();
    }
    return (fellBack: fellBack, result: result);
  }
}
