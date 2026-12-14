import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/message_content.dart';
import 'flare_media_image.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import 'media_issue.dart' show flareMediaIssueLabel;

/// Full-screen image viewer — zoom/pan, download with progress. Spec:
/// Media/ImagePreviewModal (`FlareImagePreview`). Renders nothing when [show]
/// is false, so it can sit in a `Stack`; or use [present] for a route.
///
/// Pinch zooms between [zoomMin] and [zoomMax]; a tap or, at normal size, a
/// swipe down closes it, and so does the platform back gesture when it is a
/// route. The key at the top right is a download ([onDownload]) until the
/// picture is [saved], then a folder that shows it in its folder ([onReveal]);
/// while [downloading] it shows [progressPct] instead. A key with nothing to
/// call is not drawn.
///
/// In a gallery ([presentGallery]) the preview shows where it is
/// ([galleryIndex] of [galleryCount]) and pages with [onPrevious] and [onNext]:
/// their keys at the sides, ← and →, or a sideways swipe at normal size. A key
/// with no callback (the first or the last image) is disabled. Esc closes it.
/// The top names who sent the picture and when ([author], [timeLabel]); a
/// gallery puts its thumbnail strip in [footer]. While [downloadIssue] says the
/// last save went wrong, the download key is named after it.
class FlareImagePreview extends StatefulWidget {
  const FlareImagePreview({
    super.key,
    required this.show,
    required this.imageSrc,
    this.loading = false,
    this.alt,
    this.downloading = false,
    this.progressPct = 0,
    this.saved = false,
    this.zoomMin = 1.0,
    this.zoomMax = 4.0,
    this.onClose,
    this.onDownload,
    this.onReveal,
    this.imageBuilder,
    this.galleryIndex,
    this.galleryCount,
    this.onPrevious,
    this.onNext,
    this.allowLocalFile = false,
    this.author,
    this.timeLabel,
    this.footer,
    this.downloadIssue,
  });

  final bool show;
  final String imageSrc;

  /// [imageSrc] may be a file on this device: the copy the host resolved
  /// through the SDK cache (`FlareImageContent.localPath`).
  final bool allowLocalFile;
  final bool loading;
  final String? alt;
  final bool downloading;
  final int progressPct;

  /// The picture is saved on this device: the key shows it in its folder.
  final bool saved;
  final double zoomMin;
  final double zoomMax;
  final VoidCallback? onClose;
  final VoidCallback? onDownload;

  /// Shows the saved picture in its folder (the key while [saved]).
  final VoidCallback? onReveal;

  /// Optional host image loader for local files, authenticated media, or a
  /// product cache. The kit continues to own viewer chrome and gestures.
  final Widget Function(BuildContext context, String imageSrc)? imageBuilder;

  /// This image's place in a gallery (0-based) and the gallery's size; the
  /// paging chrome shows only when both are given and there is more than one.
  final int? galleryIndex;
  final int? galleryCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Who sent the picture and when, at the top beside the close key.
  final String? author;
  final String? timeLabel;

  /// Under the picture: a gallery's thumbnail strip.
  final Widget? footer;

  /// Why the last save did not stick (a failed download, a moved file),
  /// already worded: the download key is named after it and saves again.
  final String? downloadIssue;

  /// Present as a full-screen dialog route. With [downloadState] the key
  /// follows the picture's download while the preview is open: pressing
  /// download turns it into progress and then the folder without closing.
  static Future<void> present(
    BuildContext context, {
    required String imageSrc,
    String? alt,
    VoidCallback? onDownload,
    VoidCallback? onReveal,
    ValueListenable<FlareMediaDownloadState?>? downloadState,
    Widget Function(BuildContext context, String imageSrc)? imageBuilder,
    bool allowLocalFile = false,
  }) {
    Widget preview(BuildContext ctx, FlareMediaDownloadState? state) =>
        FlareImagePreview(
          show: true,
          imageSrc: imageSrc,
          allowLocalFile: allowLocalFile,
          alt: alt,
          downloading: state?.isDownloading ?? false,
          progressPct: state?.progressPct ?? 0,
          saved: state?.isSaved ?? false,
          downloadIssue: flareMediaIssueLabel(state, FlareStrings.of(ctx)),
          onClose: () => Navigator.of(ctx).maybePop(),
          onDownload: state?.isUnavailable == true ? null : onDownload,
          onReveal: state?.isUnavailable == true ? null : onReveal,
          imageBuilder: imageBuilder,
        );
    return showGeneralDialog(
      context: context,
      // The viewer paints its own black, which fades while the image is
      // pulled down to close, showing the screen underneath.
      barrierColor: Colors.transparent,
      pageBuilder: (ctx, _, __) => downloadState == null
          ? preview(ctx, null)
          : ValueListenableBuilder<FlareMediaDownloadState?>(
              valueListenable: downloadState,
              builder: (ctx, state, _) => preview(ctx, state),
            ),
    );
  }

  /// Present [images] as a gallery — one at a time, starting at [initialIndex],
  /// paging to the neighbours with the side keys or a sideways swipe — in a
  /// full-screen dialog route. [onDownload] and [onReveal], when given, are
  /// told the index of the image on screen; [downloadStateAt] gives that
  /// image's live download state, which its key follows. [authorAt] and
  /// [timeLabelAt] name who sent each image and when. More than one image adds
  /// a strip of thumbnails at the bottom, the one on screen marked.
  static Future<void> presentGallery(
    BuildContext context, {
    required List<FlareImageContent> images,
    int initialIndex = 0,
    ValueChanged<int>? onDownload,
    ValueChanged<int>? onReveal,
    ValueListenable<FlareMediaDownloadState?>? Function(int index)?
    downloadStateAt,
    String? Function(int index)? authorAt,
    String? Function(int index)? timeLabelAt,
  }) {
    return showGeneralDialog(
      context: context,
      barrierColor: Colors.transparent,
      pageBuilder: (ctx, _, __) => _FlareImageGallery(
        images: images,
        initialIndex: initialIndex,
        onClose: () => Navigator.of(ctx).maybePop(),
        onDownload: onDownload,
        onReveal: onReveal,
        downloadStateAt: downloadStateAt,
        authorAt: authorAt,
        timeLabelAt: timeLabelAt,
      ),
    );
  }

  @override
  State<FlareImagePreview> createState() => _FlareImagePreviewState();
}

class _FlareImagePreviewState extends State<FlareImagePreview> {
  final _transform = TransformationController();

  /// How far a one-finger swipe at normal size has pulled the image down, and
  /// how far it has moved sideways (a sideways swipe pages a gallery).
  double _drag = 0;
  double _sideways = 0;
  bool _dragging = false;

  bool get _pages => (widget.galleryCount ?? 0) > 1;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  bool get _atNormalSize => _transform.value.getMaxScaleOnAxis() <= 1.01;

  void _onStart(ScaleStartDetails details) {
    _dragging = details.pointerCount == 1 && _atNormalSize;
    _sideways = 0;
  }

  void _onUpdate(ScaleUpdateDetails details) {
    if (!_dragging || details.pointerCount != 1) return;
    _sideways += details.focalPointDelta.dx;
    final next = (_drag + details.focalPointDelta.dy).clamp(
      0.0,
      double.infinity,
    );
    if (next != _drag) setState(() => _drag = next);
  }

  void _onEnd(ScaleEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final velocity = details.velocity.pixelsPerSecond;
    if (_pages &&
        _drag < FlareSizes.touchTarget &&
        (_sideways.abs() > FlareSizes.touchTarget * 1.5 ||
            velocity.dx.abs() > 700) &&
        (_sideways.abs() > _drag || velocity.dx.abs() > velocity.dy.abs())) {
      // Sideways, not down: a swipe to the left shows the next image.
      final page = (_sideways < 0 || velocity.dx < -700)
          ? widget.onNext
          : widget.onPrevious;
      if (_drag != 0) setState(() => _drag = 0);
      page?.call();
      return;
    }
    final height = MediaQuery.sizeOf(context).height;
    final flung = details.velocity.pixelsPerSecond.dy > 700;
    final close = widget.onClose;
    if (close != null && (_drag > height * 0.12 || (flung && _drag > 0))) {
      // The image leaves from where it was let go.
      close();
      return;
    }
    // Not far enough: it settles back.
    if (_drag != 0) setState(() => _drag = 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.show) return const SizedBox.shrink();
    final strings = FlareStrings.of(context);
    final height = MediaQuery.sizeOf(context).height;
    // The backdrop fades as the image is pulled down.
    final fade = height <= 0 ? 0.0 : (_drag / height).clamp(0.0, 0.6);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final mediaKey = _mediaKey(strings);
    final colors = FlareColors.of(context);
    final author = widget.author ?? '';
    final time = widget.timeLabel ?? '';
    final close = widget.onClose;
    final previous = widget.onPrevious;
    final next = widget.onNext;
    final view = Material(
      color: Colors.black.withValues(alpha: 1 - fade),
      child: SafeArea(
        child: Column(
          children: [
            ColoredBox(
              color: Colors.black,
              child: Padding(
                padding: const EdgeInsets.all(FlareSizes.spacingSm),
                child: SizedBox(
                  height: FlareSizes.touchTarget,
                  child: Row(
                    children: [
                      _circleButton('close', strings.closePreview, close),
                      const SizedBox(width: FlareSizes.spacingSm),
                      Expanded(
                        child: Semantics(
                          container: true,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (author.isNotEmpty)
                                Text(
                                  author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.mediaOnStage,
                                    fontSize: FlareSizes.fontSizeLg,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (time.isNotEmpty)
                                Text(
                                  time,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.mediaOnStage,
                                    fontSize: FlareSizes.fontSizeSm,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (_pages)
                        Semantics(
                          container: true,
                          label: strings.imagePreviewPosition(
                            widget.galleryIndex! + 1,
                            widget.galleryCount!,
                          ),
                          excludeSemantics: true,
                          child: Text(
                            '${widget.galleryIndex! + 1} / ${widget.galleryCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: FlareSizes.fontSizeLg,
                            ),
                          ),
                        ),
                      if (mediaKey != null) ...[
                        const SizedBox(width: FlareSizes.spacingSm),
                        mediaKey,
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: widget.onClose,
                        child: AnimatedContainer(
                          duration: _dragging || reduceMotion
                              ? Duration.zero
                              : FlareMotion.fast,
                          curve: FlareMotion.fastCurve,
                          transform: Matrix4.translationValues(0, _drag, 0),
                          child: Center(
                            child: widget.loading
                                ? const CircularProgressIndicator(
                                    color: Colors.white,
                                  )
                                : InteractiveViewer(
                                    transformationController: _transform,
                                    minScale: widget.zoomMin,
                                    maxScale: widget.zoomMax,
                                    onInteractionStart: _onStart,
                                    onInteractionUpdate: _onUpdate,
                                    onInteractionEnd: _onEnd,
                                    child:
                                        widget.imageBuilder?.call(
                                          context,
                                          widget.imageSrc,
                                        ) ??
                                        Image(
                                          image:
                                              flareMediaImageProvider(
                                                widget.imageSrc,
                                                allowLocalFile:
                                                    widget.allowLocalFile,
                                              ) ??
                                              NetworkImage(widget.imageSrc),
                                          fit: BoxFit.contain,
                                          // A picture that cannot load says so, instead
                                          // of leaving a dark screen with a glyph.
                                          errorBuilder: (_, __, ___) => Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.broken_image_outlined,
                                                color: Colors.white54,
                                                size: 64,
                                                semanticLabel: widget.alt,
                                              ),
                                              const SizedBox(
                                                height: FlareSizes.spacingSm,
                                              ),
                                              Text(
                                                strings.imageLoadFailed,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize:
                                                      FlareSizes.fontSizeLg,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    if (_pages) ...[
                      Positioned(
                        left: FlareSizes.spacingSm,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _circleButton(
                            'chevron-left',
                            strings.imagePreviewPrevious,
                            widget.onPrevious,
                          ),
                        ),
                      ),
                      Positioned(
                        right: FlareSizes.spacingSm,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _circleButton(
                            'chevron-right',
                            strings.imagePreviewNext,
                            widget.onNext,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            ?widget.footer,
          ],
        ),
      ),
    );
    // Esc closes; ← and → page like the side keys.
    return CallbackShortcuts(
      bindings: {
        if (close != null)
          const SingleActivator(LogicalKeyboardKey.escape): close,
        if (_pages && previous != null)
          const SingleActivator(LogicalKeyboardKey.arrowLeft): previous,
        if (_pages && next != null)
          const SingleActivator(LogicalKeyboardKey.arrowRight): next,
      },
      // Focus only takes the keys: a node of its own would merge the labels
      // under it.
      child: Focus(autofocus: true, includeSemantics: false, child: view),
    );
  }

  /// The key at the top right: progress while downloading, the folder once
  /// saved, else the download — or nothing when there is nothing to call.
  Widget? _mediaKey(FlareStrings strings) {
    final download = widget.onDownload;
    final reveal = widget.onReveal;
    if (widget.downloading) {
      return download == null && reveal == null
          ? null
          : _progress(widget.progressPct.clamp(0, 100));
    }
    if (widget.saved) {
      return reveal == null
          ? null
          : _circleButton('folder', strings.showInFolder, reveal);
    }
    return download == null
        ? null
        : _circleButton(
            'download',
            widget.downloadIssue ?? strings.download,
            download,
          );
  }

  /// The same labelled control as the video player's close: a full touch
  /// target on the dark viewer.
  Widget _circleButton(String icon, String label, VoidCallback? onTap) {
    return FlareIconButton(
      icon: icon,
      semanticLabel: label,
      disabled: onTap == null,
      onPressed: onTap,
      tintColor: Colors.white,
      backgroundColor: Colors.white24,
      customSize: FlareSizes.touchTarget,
    );
  }

  /// Progress in the key's place: not a control, but named for a screen
  /// reader.
  Widget _progress(int pct) {
    final strings = FlareStrings.of(context);
    return Semantics(
      label: '${strings.downloading} $pct%',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: FlareSizes.touchTarget,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                value: pct > 0 ? pct / 100 : null,
                color: Colors.white,
                strokeWidth: 2,
              ),
            ),
            Text(
              '$pct',
              style: const TextStyle(
                color: Colors.white,
                fontSize: FlareSizes.fontSize2xs,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A conversation's image gallery: the kit preview of one of [images] at a
/// time, starting at [initialIndex], paging to its neighbours with the side
/// keys or a sideways swipe, and saying where it is. Each image opens fresh at
/// normal size. The download key appears only with [onDownload] and the folder
/// key only with [onReveal], each told the index of the image on screen; the
/// key follows that image's live state from [downloadStateAt].
class _FlareImageGallery extends StatefulWidget {
  const _FlareImageGallery({
    required this.images,
    this.initialIndex = 0,
    this.onClose,
    this.onDownload,
    this.onReveal,
    this.downloadStateAt,
    this.authorAt,
    this.timeLabelAt,
  });

  final List<FlareImageContent> images;
  final int initialIndex;
  final VoidCallback? onClose;
  final ValueChanged<int>? onDownload;
  final ValueChanged<int>? onReveal;
  final ValueListenable<FlareMediaDownloadState?>? Function(int index)?
  downloadStateAt;
  final String? Function(int index)? authorAt;
  final String? Function(int index)? timeLabelAt;

  @override
  State<_FlareImageGallery> createState() => _FlareImageGalleryState();
}

class _FlareImageGalleryState extends State<_FlareImageGallery> {
  late int _index = widget.initialIndex.clamp(0, widget.images.length - 1);

  /// The strip outlives the page: each image is a new preview, the strip
  /// keeps its scroll and follows the image on screen.
  final _strip = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();
    final state = widget.downloadStateAt?.call(_index);
    if (state == null) return _page(null);
    return ValueListenableBuilder<FlareMediaDownloadState?>(
      valueListenable: state,
      builder: (_, value, __) => _page(value),
    );
  }

  Widget _page(FlareMediaDownloadState? state) {
    final index = _index;
    final image = widget.images[index];
    final picture = flarePictureSource(image, preferThumbnail: false);
    final download = state?.isUnavailable == true ? null : widget.onDownload;
    final reveal = state?.isUnavailable == true ? null : widget.onReveal;
    return FlareImagePreview(
      // A new image starts at normal size.
      key: ValueKey(index),
      show: true,
      imageSrc: picture.src,
      allowLocalFile: picture.local,
      alt: image.alt,
      galleryIndex: index,
      galleryCount: widget.images.length,
      downloading: state?.isDownloading ?? false,
      progressPct: state?.progressPct ?? 0,
      saved: state?.isSaved ?? false,
      downloadIssue: flareMediaIssueLabel(state, FlareStrings.of(context)),
      author: widget.authorAt?.call(index),
      timeLabel: widget.timeLabelAt?.call(index),
      footer: widget.images.length > 1
          ? _GalleryStrip(
              key: _strip,
              images: widget.images,
              selected: index,
              onSelect: (i) => setState(() => _index = i),
            )
          : null,
      onClose: widget.onClose,
      onDownload: download == null ? null : () => download(index),
      onReveal: reveal == null ? null : () => reveal(index),
      onPrevious: index > 0 ? () => setState(() => _index -= 1) : null,
      onNext: index < widget.images.length - 1
          ? () => setState(() => _index += 1)
          : null,
    );
  }
}

/// The gallery's thumbnails along the bottom: each a touch-target square that
/// shows its image, the one on screen outlined and the others shaded; the
/// strip scrolls the one on screen to its middle.
class _GalleryStrip extends StatefulWidget {
  const _GalleryStrip({
    super.key,
    required this.images,
    required this.selected,
    required this.onSelect,
  });

  final List<FlareImageContent> images;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<_GalleryStrip> createState() => _GalleryStripState();
}

class _GalleryStripState extends State<_GalleryStrip> {
  final _scroll = ScrollController();
  static const _tile = FlareSizes.touchTarget;
  static const _gap = FlareSizes.spacingSm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow(false));
  }

  @override
  void didUpdateWidget(_GalleryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow(true));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls the selected thumbnail to the middle of the strip.
  void _follow(bool animate) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final centre = _gap + widget.selected * (_tile + _gap) + _tile / 2;
    final target = (centre - position.viewportDimension / 2).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (animate && !reduceMotion) {
      _scroll.animateTo(
        target,
        duration: FlareMotion.fast,
        curve: FlareMotion.fastCurve,
      );
    } else {
      _scroll.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final count = widget.images.length;
    return ColoredBox(
      color: colors.mediaStage,
      child: SizedBox(
        height: _tile + 2 * _gap,
        child: Center(
          child: ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            shrinkWrap: true,
            padding: const EdgeInsets.all(_gap),
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: _gap),
            itemBuilder: (context, i) {
              final selected = i == widget.selected;
              final picture = flarePictureSource(widget.images[i]);
              return Semantics(
                button: true,
                selected: selected,
                label: strings.imagePreviewPosition(i + 1, count),
                excludeSemantics: true,
                onTap: () => widget.onSelect(i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onSelect(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
                    child: SizedBox.square(
                      dimension: _tile,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          color: selected ? null : colors.mediaStageShade,
                          border: selected
                              ? Border.all(color: colors.mediaOnStage, width: 1)
                              : null,
                          borderRadius: BorderRadius.circular(
                            FlareSizes.radiusMd,
                          ),
                        ),
                        child: flareMediaImage(
                          picture.src,
                          allowLocalFile: picture.local,
                          gaplessPlayback: true,
                          placeholder: ColoredBox(
                            color: colors.mediaStageShade,
                            child: Center(
                              child: FlareIcon(
                                'image',
                                size: FlareSizes.iconSizeMd,
                                color: colors.mediaOnStage,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
