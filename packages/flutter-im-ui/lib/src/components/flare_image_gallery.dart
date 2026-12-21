part of 'flare_image_preview.dart';

/// A conversation's image gallery: the kit preview of one of [images] at a
/// time, starting at [initialIndex], paging to its neighbours with the side
/// keys or a sideways swipe, and saying where it is. Each image opens fresh at
/// normal size. The download key appears only with [onDownload] and the folder
/// key only with [onReveal], each told the index of the image on screen; the
/// key follows that image's live state from [downloadStateAt]. [onShow] is
/// told the index of the image on screen when the gallery opens and each time
/// it pages to another image.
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
    this.onShow,
    this.copyTargetAt,
    this.copySource,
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
  final ValueChanged<int>? onShow;
  final FlareCopyImageTarget? Function(int index)? copyTargetAt;
  final FlareImageCopySource? copySource;

  @override
  State<_FlareImageGallery> createState() => _FlareImageGalleryState();
}

class _FlareImageGalleryState extends State<_FlareImageGallery> {
  late int _index = widget.initialIndex.clamp(0, widget.images.length - 1);

  @override
  void initState() {
    super.initState();
    final onShow = widget.onShow;
    if (onShow != null && widget.images.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onShow(_index);
      });
    }
  }

  /// Pages to [index] and tells the host, once per picture shown.
  void _go(int index) {
    if (index == _index || index < 0 || index >= widget.images.length) {
      return;
    }
    setState(() => _index = index);
    widget.onShow?.call(index);
  }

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
    final thumbnail = flarePictureSource(image);
    final download = state?.isUnavailable == true ? null : widget.onDownload;
    final reveal = state?.isUnavailable == true ? null : widget.onReveal;
    return FlareImagePreview(
      show: true,
      imageSrc: picture.src,
      thumbnailOnly: !flareHasFullSize(image),
      thumbnailUrl: thumbnail.src,
      allowLocalThumbnail: thumbnail.local,
      placeholderDataUrl: image.placeholderDataUrl,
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
      footer: !_isPhonePreview(context) && widget.images.length > 1
          ? _GalleryStrip(images: widget.images, selected: index, onSelect: _go)
          : null,
      onClose: widget.onClose,
      copyTarget: widget.copyTargetAt?.call(index),
      copySource: widget.copySource,
      onDownload: download == null ? null : () => download(index),
      onReveal: reveal == null ? null : () => reveal(index),
      onPrevious: index > 0 ? () => _go(_index - 1) : null,
      onNext: index < widget.images.length - 1 ? () => _go(_index + 1) : null,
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
                            image.placeholderDataUrl,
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

extension _FlareImagePreviewPhoneChrome on _FlareImagePreviewState {
  Widget _phoneHeader(FlareStrings strings) {
    final colors = FlareColors.of(context);
    final author = widget.author ?? '';
    final position = _pages
        ? '${widget.galleryIndex! + 1} / ${widget.galleryCount}'
        : null;
    const positionStyle = TextStyle(
      color: Colors.white,
      fontSize: FlareSizes.fontSizeLg,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingSm,
        vertical: FlareSizes.spacingXs,
      ),
      child: Row(
        children: [
          _circleButton('close', strings.closePreview, widget.onClose),
          const SizedBox(width: FlareSizes.spacingSm),
          Expanded(
            child: author.isEmpty
                ? const SizedBox.shrink()
                : Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.mediaOnStage,
                      fontSize: FlareSizes.fontSizeLg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          if (position != null) ...[
            const SizedBox(width: FlareSizes.spacingSm),
            Semantics(
              container: true,
              label: strings.imagePreviewPosition(
                widget.galleryIndex! + 1,
                widget.galleryCount!,
              ),
              excludeSemantics: true,
              child: Text(position, style: positionStyle),
            ),
          ],
        ],
      ),
    );
  }

  Widget _phoneActionBar(List<Widget> controls) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacingMd,
      vertical: FlareSizes.spacingXs,
    ),
    child: Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: FlareSizes.spacingSm,
        runSpacing: FlareSizes.spacingSm,
        children: controls,
      ),
    ),
  );

  Widget _phonePageControl({
    required String icon,
    required String label,
    required VoidCallback? onTap,
    required bool focused,
    required ValueChanged<bool> onFocusChange,
  }) => Focus(
    includeSemantics: false,
    skipTraversal: onTap == null,
    onFocusChange: onFocusChange,
    onKeyEvent: (_, event) {
      if (onTap == null ||
          event is! KeyDownEvent ||
          (event.logicalKey != LogicalKeyboardKey.enter &&
              event.logicalKey != LogicalKeyboardKey.space)) {
        return KeyEventResult.ignored;
      }
      onTap();
      return KeyEventResult.handled;
    },
    child: Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: IgnorePointer(
        ignoring: !focused,
        child: Opacity(
          opacity: focused ? 1 : 0,
          alwaysIncludeSemantics: false,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: focused
                  ? Border.all(
                      color: FlareColors.of(context).mediaOnStage,
                      width: FlareSizes.componentFocusRingWidth,
                    )
                  : null,
            ),
            child: _circleButton(icon, label, onTap),
          ),
        ),
      ),
    ),
  );
}
