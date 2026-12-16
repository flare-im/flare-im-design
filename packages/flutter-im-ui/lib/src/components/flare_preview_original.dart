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

  Future<void> _retry() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await _provider?.evict();
      final refresh = widget.retryImage;
      if (refresh != null && mounted) {
        final updated = await refresh();
        final picture = updated == null
            ? null
            : flarePictureSource(updated, preferThumbnail: false);
        _provider = picture == null
            ? null
            : flareMediaImageProvider(
                picture.src,
                allowLocalFile: picture.local,
              );
      }
    } catch (_) {
      _provider = null;
    } finally {
      if (mounted)
        setState(() {
          _attempt++;
          _loading = false;
        });
    }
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
                ? const Icon(Icons.image_outlined, color: Colors.white54)
                : ColoredBox(
                    color: Colors.black87,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.imageLoadFailed,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: FlareSizes.fontSizeLg,
                          ),
                        ),
                        FlareIconButton(
                          icon: 'refresh',
                          semanticLabel: strings.retry,
                          tintColor: Colors.white,
                          onPressed: _retry,
                          customSize: FlareSizes.touchTarget,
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
