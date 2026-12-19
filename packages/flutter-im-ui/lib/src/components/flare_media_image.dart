import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../models/message_content.dart';

/// Where a message picture comes from: the web (`http(s)`), inline bytes
/// (`data:`), or — only with [allowLocalFile] — the file on this device
/// (`file://` or an absolute path). Anything else, or a local file on the web,
/// has no picture: the caller shows its placeholder.
///
/// A local file is drawn only for this device's own message while its upload
/// is still running (the bubble passes [allowLocalFile] then), or for the copy
/// the host resolved through the SDK cache ([flarePictureSource]). Message content
/// is written by someone else, and a `file:` reference in a received message
/// must not have the reader's app open local data — the same rule as the
/// kit's players (`flarePlayableMediaUri`).
ImageProvider? flareMediaImageProvider(
  String? url, {
  bool allowLocalFile = false,
}) {
  final value = url?.trim() ?? '';
  if (value.isEmpty) return null;
  final lower = value.toLowerCase();
  if (lower.startsWith('https://') || lower.startsWith('http://')) {
    return NetworkImage(value);
  }
  if (lower.startsWith('data:')) {
    try {
      return MemoryImage(UriData.parse(value).contentAsBytes());
    } on FormatException {
      return null;
    }
  }
  if (kIsWeb || !allowLocalFile) return null;
  if (lower.startsWith('file://')) {
    return FileImage(File(Uri.parse(value).toFilePath()));
  }
  final windowsDrive = RegExp(r'^[a-zA-Z]:[\\/]');
  if (value.startsWith('/') || windowsDrive.hasMatch(value)) {
    return FileImage(File(value));
  }
  return null;
}

/// Where to draw [image] from, `local` saying the source is a copy the host
/// resolved through the SDK cache (never on the web). Preferring the thumbnail
/// (the bubble, album tiles, the gallery strip): [FlareImageContent.thumbnailLocalPath],
/// [FlareImageContent.localPath], the thumbnail address, the full-size address.
/// Otherwise (the full-screen view): the local copy, the full-size address,
/// then the thumbnail's local copy and address. A copy on this device always
/// beats the network.
({String src, bool local}) flarePictureSource(
  FlareImageContent image, {
  bool preferThumbnail = true,
}) {
  String clean(String? value) => value?.trim() ?? '';
  final thumbLocal = kIsWeb ? '' : clean(image.thumbnailLocalPath);
  final local = kIsWeb ? '' : clean(image.localPath);
  final thumb = clean(image.thumbnailUrl);
  final full = image.url.trim();
  final order = preferThumbnail
      ? [(thumbLocal, true), (local, true), (thumb, false), (full, false)]
      : [(local, true), (full, false), (thumbLocal, true), (thumb, false)];
  for (final (src, isLocal) in order) {
    if (src.isNotEmpty) return (src: src, local: isLocal);
  }
  return (src: '', local: false);
}

/// [image] has its full-size picture to show (its local copy or address), not
/// only its thumbnail.
bool flareHasFullSize(FlareImageContent image) =>
    (!kIsWeb && image.localPath?.trim().isNotEmpty == true) ||
    image.url.trim().isNotEmpty;

const double flareImageFrameMaxWidth = 290.0;
const double flareImageFrameMaxHeight = 340.0;
const double flareImageFrameMinWidth = 96.0;
const double flareImageFrameMinHeight = 48.0;

typedef FlareImageFrame = ({double width, double height, bool tallCropped});

/// The proportional frame a timeline picture reserves before it loads
/// (`spec/image-frame-vectors.json`). Portrait screenshots scale up to
/// [maxHeight] (340) without cropping; only ultra-tall stitched pictures
/// narrower than [minWidth] (96) clamp to [minWidth] × [maxHeight] and align
/// to the top edge (`tallCropped: true`).
FlareImageFrame flareImageFrameSize(
  double maxWidth,
  double? width,
  double? height, {
  double maxHeight = flareImageFrameMaxHeight,
  double minWidth = flareImageFrameMinWidth,
  double minHeight = flareImageFrameMinHeight,
}) {
  if (maxWidth <= 0) return (width: 0.0, height: 0.0, tallCropped: false);
  if (maxWidth < minHeight) {
    return (width: maxWidth, height: maxWidth, tallCropped: false);
  }
  if (width == null || height == null || width <= 0 || height <= 0) {
    final h = maxWidth * 3 / 4;
    return (
      width: maxWidth,
      height: h > maxHeight ? maxHeight : h,
      tallCropped: false,
    );
  }
  final idealHeight = maxWidth * height / width;
  if (idealHeight <= maxHeight) {
    return (
      width: maxWidth,
      height: idealHeight < minHeight ? minHeight : idealHeight,
      tallCropped: false,
    );
  }
  final floorWidth = minWidth < maxWidth ? minWidth : maxWidth;
  final scaledWidth = maxHeight * width / height;
  if (scaledWidth >= floorWidth) {
    return (width: scaledWidth, height: maxHeight, tallCropped: false);
  }
  return (width: floorWidth, height: maxHeight, tallCropped: true);
}

/// The height a timeline picture [frameWidth] wide reserves before it loads
/// (`spec/image-frame-vectors.json`).
double flareImageFrameHeight(double frameWidth, double? width, double? height) =>
    flareImageFrameSize(frameWidth, width, height).height;

/// The frame builder for a picture that keeps its last frame: until the
/// first frame of a new source arrives the old one stays drawn (the image's
/// `gaplessPlayback`), over [placeholder], which only shows while nothing has
/// ever been drawn.
ImageFrameBuilder flareKeepFrame(Widget placeholder) =>
    (_, child, frame, wasSynchronouslyLoaded) =>
        wasSynchronouslyLoaded || frame != null
        ? child
        : Stack(fit: StackFit.expand, children: [placeholder, child]);

/// [flareMediaImageProvider] drawn, or [placeholder] when there is no picture,
/// while the first picture is still loading. A missing or failed source draws
/// [fallback] if supplied, else [placeholder].
/// [allowLocalFile]: see [flareMediaImageProvider]. [cacheWidth] and
/// [cacheHeight] bound the decode in physical pixels, preserving the aspect
/// ratio. Set both to cap the long edge even for a picture of unknown size.
///
/// Until the first frame arrives the [placeholder] shows: a picture on a slow
/// link used to be an empty hole the size of the bubble for as long as the
/// download took. With [gaplessPlayback] a new address for the same picture
/// (a re-signed URL, or the local copy replacing the remote one) keeps the
/// frame on screen until the new one is ready instead of blanking first.
Widget flareMediaImage(
  String? url, {
  required Widget placeholder,
  Widget? fallback,
  BoxFit fit = BoxFit.cover,
  bool gaplessPlayback = false,
  bool allowLocalFile = false,
  int? cacheWidth,
  int? cacheHeight,
}) {
  final provider = flareMediaImageProvider(url, allowLocalFile: allowLocalFile);
  if (provider == null) return fallback ?? placeholder;
  return Image(
    image: cacheHeight == null
        ? ResizeImage.resizeIfNeeded(cacheWidth, null, provider)
        : ResizeImage(
            provider,
            width: cacheWidth,
            height: cacheHeight,
            policy: ResizeImagePolicy.fit,
          ),
    fit: fit,
    gaplessPlayback: gaplessPlayback,
    frameBuilder: gaplessPlayback
        ? flareKeepFrame(placeholder)
        : (_, child, frame, wasSynchronouslyLoaded) =>
              wasSynchronouslyLoaded || frame != null ? child : placeholder,
    errorBuilder: (_, __, ___) => fallback ?? placeholder,
  );
}

/// [logicalWidth] in physical pixels for this screen: the `cacheWidth` that
/// decodes a picture at the size it is drawn.
int flareDecodeWidth(BuildContext context, double logicalWidth) =>
    (logicalWidth * MediaQuery.devicePixelRatioOf(context)).ceil();

/// [image]'s width / height; null when its size is unknown.
double? flareImageAspect(FlareImageContent image) {
  final width = image.width, height = image.height;
  return width == null || height == null || width <= 0 || height <= 0
      ? null
      : width / height;
}

/// How much wider than a square frame [image] is decoded so it still covers
/// the square: its own aspect when wider than tall, 4:3 (a camera picture)
/// when its size is unknown.
double flareSquareCoverScale(FlareImageContent image) {
  final aspect = flareImageAspect(image) ?? 4 / 3;
  return aspect > 1 ? aspect : 1;
}
