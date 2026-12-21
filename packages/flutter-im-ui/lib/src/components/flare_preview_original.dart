part of 'flare_image_preview.dart';

class _PreviewOriginal extends StatefulWidget {
  const _PreviewOriginal({
    super.key,
    required this.original,
    required this.local,
    required this.thumbnail,
    required this.localThumbnail,
    required this.placeholderDataUrl,
    required this.aspectRatio,
    required this.alt,
    required this.turns,
    required this.retryImage,
    this.onImageSize,
  });

  final String original;
  final bool local;
  final String? thumbnail;
  final bool localThumbnail;
  final String? placeholderDataUrl;
  final double? aspectRatio;
  final String? alt;
  final int turns;
  final Future<FlareImageContent?> Function()? retryImage;
  final ValueChanged<Size>? onImageSize;

  @override
  State<_PreviewOriginal> createState() => _PreviewOriginalState();
}

class _PreviewOriginalState extends State<_PreviewOriginal> {
  late ImageProvider? _provider = flareMediaImageProvider(
    widget.original,
    allowLocalFile: widget.local,
  );
  bool _loading = false;
  int _attempt = 0;
  int _loadGeneration = 0;

  ImageStream? _sizeStream;
  ImageStreamListener? _sizeListener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loading && _sizeStream == null) _resolveNaturalSize();
  }

  @override
  void didUpdateWidget(_PreviewOriginal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.original != widget.original ||
        oldWidget.local != widget.local) {
      _loading = false;
      _provider = flareMediaImageProvider(
        widget.original,
        allowLocalFile: widget.local,
      );
      _resolveNaturalSize();
    }
  }

  @override
  void dispose() {
    _invalidateLoad();
    super.dispose();
  }

  void _clearSizeStream() {
    if (_sizeStream != null && _sizeListener != null) {
      _sizeStream!.removeListener(_sizeListener!);
    }
    _sizeStream = null;
    _sizeListener = null;
  }

  void _invalidateLoad() {
    _loadGeneration++;
    _clearSizeStream();
  }

  void _notifySize(Size size, int generation) {
    final callback = widget.onImageSize;
    if (callback == null || !mounted || generation != _loadGeneration) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _loadGeneration) return;
      widget.onImageSize?.call(size);
    });
  }

  void _resolveNaturalSize() {
    _invalidateLoad();
    final generation = _loadGeneration;
    final provider = _provider;
    final callback = widget.onImageSize;
    if (callback == null) return;
    if (provider == null) {
      _notifySize(Size.zero, generation);
      return;
    }
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted || generation != _loadGeneration) return;
        final scale = info.scale <= 0 ? 1.0 : info.scale;
        _notifySize(
          Size(info.image.width / scale, info.image.height / scale),
          generation,
        );
      },
      onError: (_, _) {
        if (!mounted || generation != _loadGeneration) return;
        _notifySize(Size.zero, generation);
      },
    );
    _sizeStream = stream;
    _sizeListener = listener;
    stream.addListener(listener);
  }

  Future<void> _retry() async {
    if (_loading) return;
    // Retry leaves the tree while loading. Keep its keyboard focus in the viewer.
    Focus.of(context).requestFocus();
    _invalidateLoad();
    final retryGeneration = _loadGeneration;
    _notifySize(Size.zero, retryGeneration);
    setState(() => _loading = true);
    ImageProvider? nextProvider = _provider;
    try {
      await _provider?.evict();
      if (!mounted || retryGeneration != _loadGeneration) return;
      final refresh = widget.retryImage;
      if (refresh != null) {
        final updated = await refresh();
        if (!mounted || retryGeneration != _loadGeneration) return;
        final picture = updated == null
            ? null
            : flarePictureSource(updated, preferThumbnail: false);
        nextProvider = picture == null
            ? null
            : flareMediaImageProvider(
                picture.src,
                allowLocalFile: picture.local,
              );
      }
    } catch (_) {
      if (!mounted || retryGeneration != _loadGeneration) return;
      nextProvider = null;
    }
    if (!mounted || retryGeneration != _loadGeneration) return;
    setState(() {
      _provider = nextProvider;
      _attempt++;
      _loading = false;
    });
    _resolveNaturalSize();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (_loading || provider == null) return _placeholder(_loading);
    return Image(
      key: ValueKey(_attempt),
      image: provider,
      fit: BoxFit.contain,
      semanticLabel: widget.alt,
      frameBuilder: (_, child, frame, _) =>
          frame == null ? _placeholder(true) : child,
      errorBuilder: (_, _, _) => _placeholder(false),
    );
  }

  Widget _placeholder(bool loading) {
    final strings = FlareStrings.of(context);
    final thumbnail = flareMediaImageProvider(
      widget.thumbnail,
      allowLocalFile: widget.localThumbnail,
    );
    final aspect = widget.aspectRatio;
    final blur = aspect == null || aspect <= 0
        ? const SizedBox.shrink()
        : Center(
            child: AspectRatio(
              aspectRatio: aspect,
              child: flareImagePlaceholder(
                widget.placeholderDataUrl,
                const SizedBox.shrink(),
              ),
            ),
          );
    return Stack(
      alignment: Alignment.center,
      fit: StackFit.expand,
      children: [
        if (thumbnail != null)
          Image(
            image: thumbnail,
            excludeFromSemantics: true,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            frameBuilder: flareKeepFrame(blur),
            errorBuilder: (_, _, _) => blur,
          )
        else
          blur,
        Center(
          child: RotatedBox(
            quarterTurns: -widget.turns,
            child: loading
                ? Semantics(
                    container: true,
                    liveRegion: true,
                    label: strings.loading,
                    excludeSemantics: true,
                    child: const Icon(
                      Icons.image_outlined,
                      color: Colors.white54,
                    ),
                  )
                : ColoredBox(
                    color: Colors.black87,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          container: true,
                          liveRegion: true,
                          child: Text(
                            strings.imageLoadFailed,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: FlareSizes.fontSizeLg,
                            ),
                          ),
                        ),
                        FlareIconControl(
                          label: strings.retry,
                          onTap: _retry,
                          child: Builder(
                            builder: (context) => Container(
                              width: FlareSizes.touchTarget,
                              height: FlareSizes.touchTarget,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Focus.of(context).hasPrimaryFocus
                                    ? Border.all(color: Colors.white, width: 2)
                                    : null,
                              ),
                              child: const FlareIcon(
                                'refresh',
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
