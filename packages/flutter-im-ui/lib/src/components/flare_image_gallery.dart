part of 'flare_image_preview.dart';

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
    this.retryImageAt,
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
  final Future<FlareImageContent?> Function(int index)? retryImageAt;

  @override
  State<_FlareImageGallery> createState() => _FlareImageGalleryState();
}

class _FlareImageGalleryState extends State<_FlareImageGallery> {
  late int _index = widget.initialIndex.clamp(0, widget.images.length - 1);
  int? _prefetched;

  /// Starts loading the full size of the pictures before and after [index]
  /// and no further, so paging lands on a picture already decoded.
  void _prefetch(int index) {
    if (_prefetched == index) return;
    _prefetched = index;
    for (final i in [index - 1, index + 1]) {
      if (i < 0 || i >= widget.images.length) continue;
      final picture = flarePictureSource(
        widget.images[i],
        preferThumbnail: false,
      );
      final provider = flareMediaImageProvider(
        picture.src,
        allowLocalFile: picture.local,
      );
      if (provider != null) {
        precacheImage(provider, context, onError: (_, _) {}).ignore();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prefetch(_index);
    });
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
    final thumbnail = flarePictureSource(image);
    final download = state?.isUnavailable == true ? null : widget.onDownload;
    final reveal = state?.isUnavailable == true ? null : widget.onReveal;
    return FlareImagePreview(
      show: true,
      imageSrc: picture.src,
      thumbnailOnly: !flareHasFullSize(image),
      thumbnailUrl: thumbnail.src,
      allowLocalThumbnail: thumbnail.local,
      blurhash: image.blurhash,
      aspectRatio: flareImageAspect(image),
      fileName: state?.fileName ?? flareLocalFileName(image.localPath),
      onCancel: state?.onCancel,
      retryImage: widget.retryImageAt == null
          ? null
          : () => widget.retryImageAt!(index),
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
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (flareReduceMotion(context) && _scroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow(false));
    }
  }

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
    final reduceMotion = flareReduceMotion(context);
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
              final image = widget.images[i];
              final picture = flarePictureSource(image);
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
                          cacheWidth: flareDecodeWidth(
                            context,
                            _tile * flareSquareCoverScale(image),
                          ),
                          placeholder: flareImagePlaceholder(
                            image.blurhash,
                            ColoredBox(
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
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
