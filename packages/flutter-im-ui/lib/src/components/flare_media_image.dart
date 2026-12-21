import 'dart:io' show File;
import 'dart:math' as math;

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
const double flareImageFrameMaxHeight = 240.0;
const double flareImageFrameMinWidth = 96.0;
const double flareImageFrameMinHeight = 48.0;

const double _timelineDesktopMinWidth = 600.0;
const double _timelineShortViewportMaxHeight = 420.0;
const double _timelineDesktopFallbackMaxHeight = 240.0;
const double _timelineCompactFallbackMaxHeight = 220.0;
const double _timelineAdjacentMessageReserve = 72.0;
const double _timelineAlbumShrinkThreshold = 180.0;
const double _timelineAlbumShrinkMultiplier = 1.15;

typedef FlareImageFrame = ({double width, double height, bool tallCropped});

/// Resolves the timeline image maximum width (`min(290, timelineWidth * 0.75)`).
double flareTimelineImageMaxWidth(double? timelineWidth) {
  if (timelineWidth == null || !timelineWidth.isFinite || timelineWidth <= 0) {
    return flareImageFrameMaxWidth;
  }
  return math.min(flareImageFrameMaxWidth, timelineWidth * 0.75);
}

/// Resolves `effectiveMaxHeight` from the message list's visible viewport
/// dimensions (`spec/image-frame-vectors.json`):
/// - Short / phone landscape (`viewportHeight < 420`): `round(viewportHeight * 0.52)`
///   clamped to `[120, 180]`, capped by `max(48, floor(viewportHeight - 72))` so
///   ultra-short viewports keep adjacent-message headroom.
/// - Desktop (`desktop` pointer or `viewportWidth >= 600`): `round(viewportHeight * 0.38)`
///   clamped to `[180, 260]` (fallback `240`).
/// - Compact portrait (`viewportWidth < 600` & `viewportHeight >= 420`):
///   `round(viewportHeight * 0.36)` clamped to `[160, 240]` (fallback `220`).
double flareTimelineImageMaxHeight(
  double? viewportHeight,
  double? viewportWidth, {
  bool desktop = false,
}) {
  final hasWidth =
      viewportWidth != null && viewportWidth.isFinite && viewportWidth > 0;
  final isDesktop =
      desktop || (hasWidth && viewportWidth >= _timelineDesktopMinWidth);
  if (viewportHeight == null ||
      !viewportHeight.isFinite ||
      viewportHeight <= 0) {
    return hasWidth && !isDesktop
        ? _timelineCompactFallbackMaxHeight
        : _timelineDesktopFallbackMaxHeight;
  }
  if (viewportHeight < _timelineShortViewportMaxHeight) {
    final bounded = (viewportHeight * 0.52)
        .roundToDouble()
        .clamp(120.0, 180.0)
        .toDouble();
    final headroomCap = math.max(
      flareImageFrameMinHeight,
      (viewportHeight - _timelineAdjacentMessageReserve).floorToDouble(),
    );
    return math.min(bounded, headroomCap);
  }
  if (isDesktop) {
    return (viewportHeight * 0.38)
        .roundToDouble()
        .clamp(180.0, 260.0)
        .toDouble();
  }
  return (viewportHeight * 0.36)
      .roundToDouble()
      .clamp(160.0, 240.0)
      .toDouble();
}

/// Resolves the multi-image album maximum width for short viewports
/// (`effectiveMaxHeight < 180`), shrinking proportionally while preserving
/// adjacent-message space in ultra-short viewports.
double flareTimelineAlbumMaxWidth(
  double baseAlbumWidth,
  double effectiveMaxHeight, {
  double? viewportHeight,
}) {
  if (effectiveMaxHeight >= _timelineAlbumShrinkThreshold) {
    return baseAlbumWidth;
  }
  var bound = effectiveMaxHeight * _timelineAlbumShrinkMultiplier;
  if (viewportHeight != null && viewportHeight.isFinite && viewportHeight > 0) {
    final headroomCap = math.max(
      flareImageFrameMinHeight,
      (viewportHeight - _timelineAdjacentMessageReserve).floorToDouble(),
    );
    bound = math.min(bound, headroomCap);
  }
  return math.min(baseAlbumWidth, bound);
}

/// Timeline viewport measurements shared from [FlareMessageList] to its media
/// bubbles so individual rows never install their own resize observers.
@immutable
class FlareTimelineMetrics {
  const FlareTimelineMetrics({
    required this.timelineWidth,
    required this.viewportHeight,
    required this.maxWidth,
    required this.maxHeight,
  });

  final double timelineWidth;
  final double viewportHeight;
  final double maxWidth;
  final double maxHeight;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlareTimelineMetrics &&
          timelineWidth == other.timelineWidth &&
          viewportHeight == other.viewportHeight &&
          maxWidth == other.maxWidth &&
          maxHeight == other.maxHeight;

  @override
  int get hashCode =>
      Object.hash(timelineWidth, viewportHeight, maxWidth, maxHeight);
}

/// Returns true when the currently focused node is an [EditableText] or lives
/// inside one (e.g. `EditableText`'s internal [Focus] widget), safely guarding
/// against deactivated elements during teardown.
bool flareIsEditableTextFocused() {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null || !focusContext.mounted) return false;
  if (focusContext.widget is EditableText) return true;
  if (focusContext is Element) {
    var active = true;
    assert(() {
      active = focusContext.debugIsActive;
      return true;
    }());
    if (!active) return false;
  }
  return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Distinguishes transient soft-keyboard / multiline-composer compression from
/// genuine window resize or orientation change so timeline pictures never jump
/// while the reader is typing.
class FlareTimelineViewportStability {
  double? _stableViewportHeight;
  double? _lastTimelineWidth;
  Size? _lastWindowSize;
  double? _lastObservedChrome;

  bool _didLayoutShrinkForInset({
    required double height,
    required double inset,
    required double windowHeight,
    required bool resizesForBottomInset,
  }) {
    if (inset <= 0 || !resizesForBottomInset) return false;
    if (windowHeight > 0) {
      if (height > windowHeight - inset) return false;
      if (height + inset > windowHeight) return false;
      if (_lastObservedChrome != null) {
        final minChrome = math.min(_lastObservedChrome! * 0.5, 80.0);
        if (windowHeight - (height + inset) < minChrome) return false;
      }
    }
    return true;
  }

  FlareTimelineMetrics resolve({
    required double timelineWidth,
    required double viewportHeight,
    required Size windowSize,
    required double bottomInset,
    required bool desktop,
    required bool editableFocused,
    bool resizesForBottomInset = true,
  }) {
    final width = timelineWidth.isFinite && timelineWidth > 0
        ? timelineWidth
        : 0.0;
    final height = viewportHeight.isFinite && viewportHeight > 0
        ? viewportHeight
        : 0.0;
    final inset = bottomInset.isFinite && bottomInset > 0 ? bottomInset : 0.0;

    final widthUnchanged =
        _lastTimelineWidth != null && (width - _lastTimelineWidth!).abs() <= 1.0;
    final windowUnchanged =
        _lastWindowSize != null &&
        (windowSize.width - _lastWindowSize!.width).abs() <= 1.0 &&
        (windowSize.height - _lastWindowSize!.height).abs() <= 1.0;

    final keyboardOpen = inset > 0;
    final composerExpandShrink =
        windowUnchanged &&
        widthUnchanged &&
        editableFocused &&
        _stableViewportHeight != null &&
        height > 0 &&
        height < _stableViewportHeight!;

    if (height > 0) {
      if (!keyboardOpen && windowSize.height > height) {
        _lastObservedChrome = windowSize.height - height;
      }
      if ((keyboardOpen &&
              windowUnchanged &&
              widthUnchanged &&
              _stableViewportHeight != null) ||
          composerExpandShrink) {
        // Keep baseline viewport height locked during transient keyboard/input shrink.
      } else {
        final layoutShrank = _didLayoutShrinkForInset(
          height: height,
          inset: inset,
          windowHeight: windowSize.height,
          resizesForBottomInset: resizesForBottomInset,
        );
        _stableViewportHeight = layoutShrank ? height + inset : height;
        _lastTimelineWidth = width;
        if (windowSize.width > 0 && windowSize.height > 0) {
          _lastWindowSize = windowSize;
        }
      }
    }

    final stableH = _stableViewportHeight ?? 0.0;
    return FlareTimelineMetrics(
      timelineWidth: width,
      viewportHeight: stableH,
      maxWidth: flareTimelineImageMaxWidth(width > 0 ? width : null),
      maxHeight: flareTimelineImageMaxHeight(
        stableH > 0 ? stableH : null,
        width > 0 ? width : null,
        desktop: desktop,
      ),
    );
  }
}

/// Provides [FlareTimelineMetrics] down a [FlareMessageList] subtree.
class FlareTimelineMetricsScope extends InheritedWidget {
  const FlareTimelineMetricsScope({
    super.key,
    required this.metrics,
    required super.child,
  });

  final FlareTimelineMetrics metrics;

  static FlareTimelineMetrics? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FlareTimelineMetricsScope>()
      ?.metrics;

  @override
  bool updateShouldNotify(FlareTimelineMetricsScope oldWidget) =>
      metrics != oldWidget.metrics;
}

/// The proportional frame a timeline picture reserves before it loads
/// (`spec/image-frame-vectors.json`). Portrait screenshots scale up to
/// [maxHeight] without cropping when `scaledWidth >= minWidth`; taller images
/// clamp to `min(minWidth, maxWidth)` × [maxHeight] and align to the top edge
/// (`tallCropped: true`).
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
double flareImageFrameHeight(
  double frameWidth,
  double? width,
  double? height, {
  double maxHeight = flareImageFrameMaxHeight,
}) => flareImageFrameSize(frameWidth, width, height, maxHeight: maxHeight).height;

/// The frame builder for a picture that keeps its last frame: until the
/// first frame of a new source arrives the old one stays drawn (the image's
/// `gaplessPlayback`), over [placeholder], which only shows while nothing has
/// ever been drawn. When [loadedOverlay] is provided, it decorates the loaded
/// picture only after at least one frame has rendered.
ImageFrameBuilder flareKeepFrame(
  Widget placeholder, {
  Widget Function(Widget child)? loadedOverlay,
}) => (_, child, frame, wasSynchronouslyLoaded) {
  final ready = wasSynchronouslyLoaded || frame != null;
  if (ready) return loadedOverlay == null ? child : loadedOverlay(child);
  return Stack(fit: StackFit.expand, children: [placeholder, child]);
};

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
  AlignmentGeometry alignment = Alignment.center,
  bool gaplessPlayback = false,
  bool allowLocalFile = false,
  int? cacheWidth,
  int? cacheHeight,
  Widget Function(Widget child)? loadedOverlay,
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
    alignment: alignment,
    gaplessPlayback: gaplessPlayback,
    frameBuilder: gaplessPlayback
        ? flareKeepFrame(placeholder, loadedOverlay: loadedOverlay)
        : (_, child, frame, wasSynchronouslyLoaded) {
            final ready = wasSynchronouslyLoaded || frame != null;
            if (!ready) return placeholder;
            return loadedOverlay == null ? child : loadedOverlay(child);
          },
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
