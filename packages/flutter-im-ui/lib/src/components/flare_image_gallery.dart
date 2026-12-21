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
  void _scrollLongBy(double delta) {
    if (!_longScroll.hasClients) return;
    final pos = _longScroll.position;
    final next = (pos.pixels + delta).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    _longScroll.jumpTo(next);
  }

  ({Size? size, bool isLong}) _phoneImageFit(Size viewport) {
    final vw = viewport.width;
    final vh = viewport.height;
    if (vw <= 0 || vh <= 0) return (size: null, isLong: false);
    final rotated = _turns % 2 != 0;
    final natural = _naturalSize;
    if (natural != null && natural.width > 0 && natural.height > 0) {
      if (rotated) {
        final fitScale = math.min(
          1.0,
          math.min(vw / natural.height, vh / natural.width),
        );
        return (
          size: Size(natural.width * fitScale, natural.height * fitScale),
          isLong: false,
        );
      }
      if (natural.width <= vw && natural.height <= vh) {
        return (size: natural, isLong: false);
      }
      final fitW = math.min(natural.width, vw);
      final fitH = fitW * (natural.height / natural.width);
      if (natural.height >= natural.width * 2.2 && fitH > vh * 1.12) {
        return (size: Size(fitW, fitH), isLong: true);
      }
      final fitScale = math.min(
        1.0,
        math.min(vw / natural.width, vh / natural.height),
      );
      return (
        size: Size(natural.width * fitScale, natural.height * fitScale),
        isLong: false,
      );
    }
    // Only infer scrollable long-image height from aspectRatio when a custom
    // imageBuilder owns rendering; _PreviewOriginal must stay viewport-bounded
    // while loading or showing its failure/retry overlay so the retry control
    // stays centered and hit-testable inside the visible viewport.
    final aspect = widget.aspectRatio;
    if (widget.imageBuilder != null && !rotated && aspect != null && aspect > 0) {
      final fitH = vw / aspect;
      if ((1.0 / aspect) >= 2.2 && fitH > vh * 1.12) {
        return (size: Size(vw, fitH), isLong: true);
      }
    }
    return (size: null, isLong: false);
  }

  Widget _phoneBackdrop(BuildContext context, double fade) {
    final colors = FlareColors.of(context);
    final protectedPreview = !widget.showZoomButton;
    final ImageProvider? backdropProvider;
    if (protectedPreview) {
      // Protected / view-once images never leak unauthorized pixels into a backdrop layer.
      backdropProvider = null;
    } else if ((widget.thumbnailUrl ?? '').trim().isNotEmpty) {
      backdropProvider = flareMediaImageProvider(
        widget.thumbnailUrl!,
        allowLocalFile: widget.allowLocalThumbnail,
      );
    } else if (widget.imageBuilder == null &&
        !widget.thumbnailOnly &&
        widget.imageSrc.trim().isNotEmpty) {
      backdropProvider = flareMediaImageProvider(
        widget.imageSrc,
        allowLocalFile: widget.allowLocalFile,
      );
    } else {
      backdropProvider = null;
    }

    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: (1 - fade).clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.15),
                radius: 0.95,
                colors: [
                  Color.alphaBlend(
                    colors.mediaOnStage.withValues(alpha: 0.14),
                    colors.mediaStage,
                  ),
                  colors.mediaStage,
                ],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (backdropProvider != null)
                  ClipRect(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Transform.scale(
                        scale: 1.16,
                        child: Opacity(
                          opacity: 0.55,
                          child: Image(
                            image: backdropProvider,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x3D000000),
                        Color(0x0F000000),
                        Color(0x0F000000),
                        Color(0x52000000),
                      ],
                      stops: [0.0, 0.26, 0.72, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _phoneStage(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.biggest;
      final fit = _phoneImageFit(viewport);
      final bottomClearance =
          MediaQuery.paddingOf(context).bottom +
          FlareSizes.touchTarget +
          FlareSizes.spacingSm * 2 +
          FlareSizes.spacingLg;

      Widget content;
      if (widget.loading) {
        content = Center(
          child: Semantics(
            container: true,
            liveRegion: true,
            label: FlareStrings.of(context).loading,
            excludeSemantics: true,
            child: flareReduceMotion(context)
                ? const FlareIcon('image', color: Colors.white)
                : const CircularProgressIndicator(color: Colors.white),
          ),
        );
      } else if (fit.isLong && _atNormalSize && _turns % 2 == 0) {
        final target = fit.size!;
        content = ListenableBuilder(
          listenable: _transform,
          builder: (context, _) {
            if (!_atNormalSize) {
              return Center(child: _zoomableImage());
            }
            return InteractiveViewer(
              key: _viewer,
              transformationController: _transform,
              minScale: widget.zoomMin,
              maxScale: widget.zoomMax,
              panEnabled: false,
              onInteractionStart: _onStart,
              onInteractionUpdate: (details) {
                if (_longScroll.hasClients &&
                    _longScroll.offset > 0 &&
                    details.focalPointDelta.dy.abs() >=
                        details.focalPointDelta.dx.abs()) {
                  return;
                }
                _onUpdate(details);
              },
              onInteractionEnd: _onEnd,
              child: SingleChildScrollView(
                controller: _longScroll,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomClearance),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: target.width,
                    height: target.height,
                    child: _rawImageChild(),
                  ),
                ),
              ),
            );
          },
        );
      } else {
        content = Center(
          child: InteractiveViewer(
            key: _viewer,
            transformationController: _transform,
            minScale: widget.zoomMin,
            maxScale: widget.zoomMax,
            onInteractionStart: _onStart,
            onInteractionUpdate: _onUpdate,
            onInteractionEnd: _onEnd,
            child: RotatedBox(
              quarterTurns: _turns,
              child: fit.size != null
                  ? SizedBox(
                      width: fit.size!.width,
                      height: fit.size!.height,
                      child: _rawImageChild(),
                    )
                  : ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: viewport.width,
                        maxHeight: viewport.height,
                      ),
                      child: _rawImageChild(),
                    ),
            ),
          ),
        );
      }

      return Listener(
        onPointerDown: _down,
        onPointerUp: (event) => _pointers.remove(event.pointer),
        onPointerCancel: (event) {
          _pointers.remove(event.pointer);
          _dragging = false;
          _settle();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: _pull == Offset.zero ? widget.onClose : _settle,
          onDoubleTapDown: _canZoom
              ? (details) => _tap = details.globalPosition
              : null,
          onDoubleTap: _canZoom ? () => _toggleZoom(_tap) : null,
          child: Transform.translate(offset: _pull, child: content),
        ),
      );
    },
  );

  Widget _buildPhoneViewer(
    BuildContext context,
    FlareStrings strings,
    List<Widget> controls,
    double fade,
  ) {
    final protectedPreview = !widget.showZoomButton;
    final hasTopOverlay =
        !protectedPreview && ((widget.author ?? '').isNotEmpty || _pages);
    return Material(
      color: Colors.transparent,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: _phoneBackdrop(context, fade)),
            Positioned.fill(
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(child: _phoneStage(context)),
                    if (_pull.dx != 0) Positioned.fill(child: _neighbor()),
                  ],
                ),
              ),
            ),
            if (hasTopOverlay)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: FlareHeaderIconScope(child: _phoneHeader(strings)),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: FlareHeaderIconScope(
                    child: _phoneBottomOverlay(
                      strings,
                      protectedPreview ? const [] : controls,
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
                child: SafeArea(
                  child: Center(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: _phonePageControl(
                        icon: 'chevron-left',
                        label: strings.imagePreviewPrevious,
                        onTap: widget.onPrevious,
                        focused: _prevFocused,
                        onFocusChange: _setPrevFocused,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: FlareSizes.spacingSm,
                top: 0,
                bottom: 0,
                child: SafeArea(
                  child: Center(
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(3),
                      child: _phonePageControl(
                        icon: 'chevron-right',
                        label: strings.imagePreviewNext,
                        onTap: widget.onNext,
                        focused: _nextFocused,
                        onFocusChange: _setNextFocused,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _phonePill(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.44),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: child,
    ),
  );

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
        horizontal: FlareSizes.spacingMd,
        vertical: FlareSizes.spacingSm,
      ),
      child: Row(
        children: [
          if (author.isNotEmpty)
            Flexible(
              child: _phonePill(
                Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.mediaOnStage,
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const Spacer(),
          if (position != null)
            Semantics(
              container: true,
              label: strings.imagePreviewPosition(
                widget.galleryIndex! + 1,
                widget.galleryCount!,
              ),
              excludeSemantics: true,
              child: _phonePill(Text(position, style: positionStyle)),
            ),
        ],
      ),
    );
  }

  Widget _phoneBottomOverlay(FlareStrings strings, List<Widget> controls) {
    final closeButton = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.58),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: _circleButton('close', strings.closePreview, widget.onClose),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingMd,
        vertical: FlareSizes.spacingSm,
      ),
      child: Row(
        children: [
          if (controls.isNotEmpty)
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < controls.length; i++) ...[
                      if (i > 0) const SizedBox(width: FlareSizes.spacingXs),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.48),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: controls[i],
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: FlareSizes.spacingSm),
          closeButton,
        ],
      ),
    );
  }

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
