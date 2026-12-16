import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_emoji_sticker_catalog.dart';

final RegExp _kBracketKey = RegExp(r'^\[([a-z][a-z0-9_]*)\]$');
final RegExp _kBareKey = RegExp(r'^([a-z][a-z0-9_]*)$');

String? _resolvePackKey(String raw) {
  final t = raw.trim();
  final b = _kBracketKey.firstMatch(t);
  if (b != null) return b.group(1);
  final n = _kBareKey.firstMatch(t);
  if (n != null) return n.group(1);
  return null;
}

const _placeholderSize = Size.square(
  FlareSizes.componentMessageStickerPlaceholderSize,
);

Size _stickerMessageSize(Size pixels) {
  if (!pixels.isFinite || pixels.isEmpty) return _placeholderSize;
  return pixels *
      math.min(
        FlareSizes.componentMessageStickerPixelScale,
        FlareSizes.componentMessageStickerSize / pixels.longestSide,
      );
}

// Read the frame Image already decoded. ID-only stickers have no wire dimensions,
// and a scaled decode can break animations that depend on previous frames.
class _MessageImage extends StatefulWidget {
  const _MessageImage({
    required this.image,
    required this.fallback,
    this.initialSize = _placeholderSize,
  });

  final ImageProvider<Object> image;
  final Widget fallback;
  final Size initialSize;

  @override
  State<_MessageImage> createState() => _MessageImageState();
}

class _MessageImageState extends State<_MessageImage> {
  // A later frame that fails to decode keeps the frame already shown.
  Widget? _shown;

  @override
  void didUpdateWidget(_MessageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _shown = null;
  }

  @override
  Widget build(BuildContext context) => Image(
    image: widget.image,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    frameBuilder: (context, child, frame, synchronous) {
      final decoded = child is RawImage ? child.image : null;
      final size = decoded == null
          ? widget.initialSize
          : _stickerMessageSize(
              Size(decoded.width.toDouble(), decoded.height.toDouble()),
            );
      final framed = Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Semantics(
          image: true,
          child: SizedBox.fromSize(size: size, child: child),
        ),
      );
      // frame is null while a new image still shows the old one (gapless).
      if (decoded != null && frame != null) _shown = framed;
      return framed;
    },
    errorBuilder: (_, _, _) => _shown ?? widget.fallback,
  );
}

/// Emoji-pack message body (`[key]` / bare key / a raw unicode emoji). A known
/// pack key renders the animated webp; otherwise the localized `[label]` or a
/// large unicode glyph.
class FlareEmojiPackMessage extends StatefulWidget {
  const FlareEmojiPackMessage({
    super.key,
    required this.emoji,
    this.isSelf = false,
  });

  final String emoji;
  final bool isSelf;

  @override
  State<FlareEmojiPackMessage> createState() => _FlareEmojiPackMessageState();
}

class _FlareEmojiPackMessageState extends State<FlareEmojiPackMessage> {
  @override
  void initState() {
    super.initState();
    FlareEmojiStickerCatalog.instance.addListener(_catalogChanged);
    // Load labels/locales in the background; a raw key shows until then.
    FlareEmojiStickerCatalog.instance.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _catalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    FlareEmojiStickerCatalog.instance.removeListener(_catalogChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
    final packKey = _resolvePackKey(widget.emoji);

    if (packKey != null) {
      final label = FlareEmojiStickerCatalog.instance.emojiBracketLabel(
        packKey,
        locale: locale,
      );
      return _MessageImage(
        image: FlareEmojiStickerCatalog.instance.emojiImageProvider(packKey),
        fallback: SizedBox.fromSize(
          size: _placeholderSize,
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Text(widget.emoji, style: const TextStyle(fontSize: 48));
  }
}

/// Sticker message body — resolves a bundled pack sticker by `packageId` +
/// `stickerId`, falling back to a network url, then a placeholder.
class FlareStickerPackMessage extends StatelessWidget {
  const FlareStickerPackMessage({
    super.key,
    required this.stickerId,
    this.packageId,
    this.url,
    this.width,
    this.height,
    this.isSelf = false,
  });

  final String stickerId;
  final String? packageId;
  final String? url;
  final double? width;
  final double? height;
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FlareEmojiStickerCatalog.instance,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final colors = FlareColors.of(context);
    final size = _stickerMessageSize(Size(width ?? 0, height ?? 0));
    final net = url?.trim() ?? '';
    final hasNet = net.startsWith('http://') || net.startsWith('https://');
    final placeholder = _placeholder(
      colors,
      size,
      FlareStrings.of(context).stickerLoadFailed,
    );
    final fallback = hasNet
        ? _MessageImage(
            image: NetworkImage(net),
            initialSize: size,
            fallback: placeholder,
          )
        : placeholder;
    if (stickerId.trim().isEmpty) return fallback;
    return _MessageImage(
      image: FlareEmojiStickerCatalog.instance.stickerImageProvider(
        stickerId: stickerId,
        packageId: packageId,
      ),
      initialSize: size,
      fallback: fallback,
    );
  }

  Widget _placeholder(FlareColors colors, Size size, String label) => Semantics(
    image: true,
    label: label,
    excludeSemantics: true,
    child: Container(
      width: math.max(size.width, _placeholderSize.width),
      constraints: BoxConstraints(minHeight: size.height),
      padding: const EdgeInsets.all(FlareSizes.spacingXs),
      decoration: BoxDecoration(
        color: colors.bgHover,
        borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
        border: Border.all(color: colors.borderPrimary),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: FlareSizes.spacingXs,
        children: [
          Icon(
            Icons.insert_emoticon_outlined,
            size: 32,
            color: colors.textSecondary,
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
        ],
      ),
    ),
  );
}

// --- inline `[key]` emoji inside plain text -------------------------------

sealed class FlarePlainTextEmojiSegment {
  const FlarePlainTextEmojiSegment();
}

class FlarePlainTextRun extends FlarePlainTextEmojiSegment {
  FlarePlainTextRun(this.text);
  String text;
}

/// `[key]` with a bundled webp.
class FlarePlainEmojiPack extends FlarePlainTextEmojiSegment {
  const FlarePlainEmojiPack(this.key);
  final String key;
}

/// `[key]` with no bundled webp (renders as its localized label).
class FlarePlainEmojiUnknown extends FlarePlainTextEmojiSegment {
  const FlarePlainEmojiUnknown(this.key);
  final String key;
}

final RegExp _kEmojiToken = RegExp(r'\[([a-z][a-z0-9_]*)\]');

/// Splits plain text into runs + `[pack_key]` tokens. Call only after excluding
/// Markdown. A key is "pack" only if the catalog has the webp (else "unknown").
List<FlarePlainTextEmojiSegment> splitPlainTextForEmojiDisplay(String text) {
  if (text.isEmpty) return const [];
  final catalog = FlareEmojiStickerCatalog.instance;
  final out = <FlarePlainTextEmojiSegment>[];
  var cursor = 0;
  for (final m in _kEmojiToken.allMatches(text)) {
    if (m.start > cursor) _appendRun(out, text.substring(cursor, m.start));
    final key = m.group(1)!;
    out.add(
      catalog.hasEmojiKey(key)
          ? FlarePlainEmojiPack(key)
          : FlarePlainEmojiUnknown(key),
    );
    cursor = m.end;
  }
  if (cursor < text.length) _appendRun(out, text.substring(cursor));
  return out;
}

void _appendRun(List<FlarePlainTextEmojiSegment> out, String chunk) {
  if (chunk.isEmpty) return;
  if (out.isNotEmpty && out.last is FlarePlainTextRun) {
    (out.last as FlarePlainTextRun).text += chunk;
  } else {
    out.add(FlarePlainTextRun(chunk));
  }
}

/// Whole trimmed text is a single known `[key]` → its pack key, else null.
String? resolveLoneEmojiPackInText(String text) {
  final t = text.trim();
  final m = _kBracketKey.firstMatch(t);
  if (m == null) return null;
  final key = m.group(1)!;
  return FlareEmojiStickerCatalog.instance.hasEmojiKey(key) ? key : null;
}
