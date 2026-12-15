part of 'flare_image_preview.dart';

class _PreviewOriginal extends StatefulWidget {
  const _PreviewOriginal({
    super.key,
    required this.original,
    required this.local,
    required this.thumbnail,
    required this.alt,
    required this.turns,
    required this.retryImage,
  });

  final String original;
  final bool local;
  final String? thumbnail;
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
        _provider = updated == null
            ? null
            : flareMediaImageProvider(
                updated.localPath ?? updated.url,
                allowLocalFile: updated.localPath != null,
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
    final thumbnail = flareMediaImageProvider(widget.thumbnail);
    return Stack(
      alignment: Alignment.center,
      fit: StackFit.expand,
      children: [
        if (thumbnail != null)
          Image(
            image: thumbnail,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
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
