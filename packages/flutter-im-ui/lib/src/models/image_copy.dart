import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show ImageProvider;

enum FlareCopyImagePart { body, quote }

enum FlareImageCopyState { available, preparing, unavailable }

/// Canonical message and zero-based index within its body or quoted content.
typedef FlareCopyImageTarget = ({
  String messageId,
  FlareCopyImagePart part,
  int imageIndex,
});

@immutable
class FlareImageCopySource {
  const FlareImageCopySource({
    this.targetForBody,
    required this.state,
    required this.onCopyImage,
    this.onOpenQuotedImage,
    this.onSaveQuotedImage,
    this.updates,
  });

  /// A visible row may have a presentation id different from its canonical id.
  final FlareCopyImageTarget? Function(String rowId, int imageIndex)?
  targetForBody;
  final FlareImageCopyState Function(FlareCopyImageTarget) state;
  final ValueChanged<FlareCopyImageTarget> onCopyImage;
  final ValueChanged<FlareCopyImageTarget>? onOpenQuotedImage;
  final ValueChanged<FlareCopyImageTarget>? onSaveQuotedImage;

  /// Notify a viewer already on screen when the host's state changes.
  final Listenable? updates;

  FlareCopyImageTarget? bodyTarget(String rowId, int imageIndex) {
    final target = targetForBody?.call(rowId, imageIndex);
    return target?.part == FlareCopyImagePart.body &&
            target?.imageIndex == imageIndex
        ? target
        : null;
  }

  FlareImageCopyState stateFor(FlareCopyImageTarget? target) =>
      target == null || target.messageId.trim().isEmpty || target.imageIndex < 0
      ? FlareImageCopyState.unavailable
      : state(target);
}

@immutable
class FlareQuotedImagePreview {
  const FlareQuotedImagePreview({
    required this.target,
    this.preview,
    this.additionalImages = 0,
  });

  /// The reply carrying the quote, independent of the source's locate id.
  final FlareCopyImageTarget target;
  final ImageProvider? preview;
  final int additionalImages;
}
