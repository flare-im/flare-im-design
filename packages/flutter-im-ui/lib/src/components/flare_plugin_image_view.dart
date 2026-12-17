part of 'flare_plugin_blocks_extra.dart';

/// A picture at its declared aspect. The view holds no address: the host's
/// [resolve] turns the asset or file id into an image; until then, or when
/// it has nothing, the frame keeps its size and says so.
class FlarePluginImageView extends StatefulWidget {
  const FlarePluginImageView({
    super.key,
    required this.block,
    this.resolve,
    this.thumbnail = false,
  });
  final FlarePluginImageBlock block;
  final FlarePluginImageResolver? resolve;

  /// In a small file tile, keep the fallback icon compact and private
  /// thumbnails out of Flutter's global image cache.
  final bool thumbnail;

  @override
  State<FlarePluginImageView> createState() => _FlarePluginImageViewState();
}

class _FlarePluginImageViewState extends State<FlarePluginImageView> {
  ImageProvider<Object>? _image;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FlarePluginImageView old) {
    super.didUpdateWidget(old);
    if (old.block.asset != widget.block.asset ||
        old.block.fileId != widget.block.fileId ||
        (old.resolve == null) != (widget.resolve == null)) {
      _load();
    }
  }

  void _load() {
    final request = ++_request;
    _image = null;
    _failed = false;
    final resolve = widget.resolve;
    final source = (asset: widget.block.asset, fileId: widget.block.fileId);
    if (resolve == null || (source.asset == null && source.fileId == null)) {
      _failed = true;
      return;
    }
    void settle(ImageProvider<Object>? image) {
      if (!mounted || request != _request) return;
      setState(() {
        _image = image;
        _failed = image == null;
      });
    }

    try {
      final answer = resolve(source);
      if (answer is Future<ImageProvider<Object>?>) {
        answer.then(settle, onError: (_) => settle(null));
      } else {
        _image = answer;
        _failed = answer == null;
      }
    } catch (_) {
      _failed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final image = _image;
    final placeholder = Semantics(
      image: true,
      label: widget.block.alt,
      child: Container(
        color: colors.bgTertiary,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlareIcon('image', size: 24, color: colors.textTertiary),
            if (_failed && !widget.thumbnail) ...[
              const SizedBox(height: FlareSizes.spacingXs),
              Text(
                strings.pluginViewImageUnavailable,
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeSm,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      child: AspectRatio(
        aspectRatio: flarePluginImageRatio(widget.block.aspect),
        child: image == null
            ? placeholder
            : widget.thumbnail && image is MemoryImage
            ? FlarePrivateMemoryImage(
                bytes: image.bytes,
                maxPixelSize:
                    (FlareSizes.componentRecordIconSize *
                            MediaQuery.devicePixelRatioOf(context))
                        .ceil(),
                fit: BoxFit.cover,
                semanticLabel: widget.block.alt,
                errorBuilder: (_) => placeholder,
              )
            : Image(
                image: image,
                fit: BoxFit.cover,
                semanticLabel: widget.block.alt,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
