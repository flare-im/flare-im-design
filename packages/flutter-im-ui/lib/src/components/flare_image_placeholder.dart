import 'dart:collection';

import 'package:flutter/widgets.dart';

// A picture's placeholder is the small picture the core made for it
// (`FlareImageContent.placeholderDataUrl`, a `data:` URL whose long side is
// 16 px in the picture's aspect), stretched over the picture's frame.

const _memoLimit = 64;
final _memo = LinkedHashMap<String, MemoryImage>();

/// The placeholder picture of [dataUrl], the same provider for the same URL
/// (so the image cache keeps one decode of it); null for a missing URL or one
/// that is not a `data:` URL.
ImageProvider? flarePlaceholderImage(String? dataUrl) {
  if (dataUrl == null || dataUrl.isEmpty) return null;
  var image = _memo.remove(dataUrl);
  if (image == null) {
    try {
      image = MemoryImage(UriData.parse(dataUrl).contentAsBytes());
    } on FormatException {
      return null;
    }
    if (_memo.length >= _memoLimit) _memo.remove(_memo.keys.first);
  }
  return _memo[dataUrl] = image;
}

/// [fallback] with the [dataUrl] placeholder stretched over it once decoded:
/// what a picture's frame shows until the picture has loaded.
Widget flareImagePlaceholder(String? dataUrl, Widget fallback) {
  final image = flarePlaceholderImage(dataUrl);
  if (image == null) return fallback;
  return Image(
    image: image,
    fit: BoxFit.cover,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    frameBuilder: (_, child, frame, sync) =>
        frame != null || sync ? child : fallback,
    errorBuilder: (_, _, _) => fallback,
  );
}
