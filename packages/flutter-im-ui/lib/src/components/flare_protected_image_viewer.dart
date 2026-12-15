import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'flare_image_preview.dart';

/// Presents an owned image without creating an image provider or a media URL.
abstract final class FlareProtectedImageViewer {
  /// Takes ownership of [image] through route removal and disposal.
  static Future<void> show(
    BuildContext context, {
    required ui.Image image,
    required VoidCallback onOpened,
    required ValueChanged<ModalRoute<Object?>?> onRoute,
  }) async {
    try {
      final navigator = Navigator.of(context, rootNavigator: true);
      final route = RawDialogRoute<void>(
        barrierColor: Colors.black,
        barrierDismissible: false,
        transitionDuration: Duration.zero,
        pageBuilder: (inner, _, _) => FlareImagePreview(
          show: true,
          imageSrc: '',
          showZoomButton: false,
          onClose: () => Navigator.of(inner).maybePop(),
          imageBuilder: (_, _) => RawImage(image: image, fit: BoxFit.contain),
        ),
      );
      final popped = navigator.push(route);
      onRoute(route);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isCurrent) onOpened();
      });
      await popped;
      await route.completed;
    } finally {
      image.dispose();
      onRoute(null);
    }
  }
}
