import 'dart:async';
import 'dart:math' as math;

import 'flare_avatar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/directory_data.dart' show FlareControlSize;
import '../models/message_content.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import '../emoji_sticker/emoji_sticker.dart';
import 'flare_animated_image_badge.dart';
import 'flare_button.dart';
import 'flare_image_placeholder.dart';
import 'flare_content_transition.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_media_image.dart';
import 'flare_icon.dart';
import 'flare_location_map.dart';
import 'icon_control.dart';
import 'media_issue.dart';
import 'media_source.dart';
import '../models/location.dart';

part 'flare_message_bodies_media.dart';
part 'flare_message_bodies_cards.dart';

/// Canonical content-only message bodies. MessageBubble owns chrome and metadata.
/// Standalone, presentational per-type message bodies (clean params, no SDK /
/// media coupling) — drop any single one into your own layout. Interaction is
/// surfaced as callbacks: the host owns the URLs/handlers. The SDK-driven
/// dispatcher `FlareMessageContentView` stays the batteries-included path.
///
/// Spec: Message/MessageContentView content types, decomposed into components.

const Radius _tail = Radius.circular(4);
const double _corner = 16;

BorderRadius _bubbleRadius() => const BorderRadius.only(
  topLeft: Radius.circular(_corner),
  topRight: Radius.circular(_corner),
  bottomRight: Radius.circular(_corner),
  bottomLeft: _tail,
);

/// The message picture with a placeholder fallback (host provides the URL; a
/// local file shows while the message is still uploading). Gapless: the host
/// re-resolves a picture's address (a re-signed URL, then the cached copy), and
/// the bubble must keep showing it through that rather than flash empty.
Widget _netImage(
  String? url, {
  required Widget placeholder,
  BoxFit fit = BoxFit.cover,
  bool allowLocalFile = false,
}) => flareMediaImage(
  url,
  placeholder: placeholder,
  fit: fit,
  gaplessPlayback: true,
  allowLocalFile: allowLocalFile,
);

Widget _tap(VoidCallback? onTap, Widget child) => onTap == null
    ? child
    : InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
          child: child,
        ),
      );

/// text — a plain text bubble; linkifies bare URLs and reports `onLinkTap`,
/// and draws emoji-pack tokens (`[key]`) inline as their image. A token whose
/// key the pack does not have stays as its bracket text.
///
/// [mentions] highlight "@" names (build them with `flareTextMentionSpans`):
/// in an incoming bubble a mention takes the brand text colour at weight 500,
/// and a mention of the reader or of everyone also sits on the selected
/// ground; in an outgoing bubble ([self]) it keeps the bubble colour at weight
/// 600 with no ground. Text outside a mention renders as it would without any.
class FlareTextMessage extends StatefulWidget {
  const FlareTextMessage({
    super.key,
    required this.text,
    this.self = false,
    this.selectable = false,
    this.mentions = const [],
    this.onLinkTap,
  });

  final String text;
  final bool self;
  final bool selectable;
  final List<FlareTextMentionSpan> mentions;
  final ValueChanged<String>? onLinkTap;

  @override
  State<FlareTextMessage> createState() => _FlareTextMessageState();
}

class _FlareTextMessageState extends State<FlareTextMessage> {
  final _recognizers = <TapGestureRecognizer>[];

  static final _link = RegExp(
    r'((?:https?:\/\/)?[a-z0-9.-]+\.[a-z]{2,}(?:\/\S*)?)',
    caseSensitive: false,
  );

  /// Cheap pre-check before touching the emoji catalog.
  static final _emojiToken = RegExp(r'\[[a-z][a-z0-9_]*\]');

  @override
  void initState() {
    super.initState();
    FlareEmojiStickerCatalog.instance.addListener(_emojiCatalogChanged);
    _ensureEmojiCatalog();
  }

  void _emojiCatalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(FlareTextMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _ensureEmojiCatalog();
  }

  /// `[key]` tokens need the pack manifest to tell an emoji from plain
  /// brackets; until it is there every token renders as its bracket text.
  void _ensureEmojiCatalog() {
    final catalog = FlareEmojiStickerCatalog.instance;
    if (catalog.isLoaded || !_emojiToken.hasMatch(widget.text)) return;
    catalog.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    FlareEmojiStickerCatalog.instance.removeListener(_emojiCatalogChanged);
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  /// The mentions that fit [FlareTextMessage.text], in order, none overlapping
  /// and none splitting a surrogate pair.
  List<FlareTextMentionSpan> _validMentions() {
    final text = widget.text;
    bool boundary(int index) =>
        index == 0 ||
        index == text.length ||
        !(text.codeUnitAt(index) >= 0xDC00 && text.codeUnitAt(index) <= 0xDFFF);
    final sorted =
        widget.mentions
            .where(
              (m) =>
                  m.start >= 0 &&
                  m.length > 0 &&
                  m.end <= text.length &&
                  boundary(m.start) &&
                  boundary(m.end),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final kept = <FlareTextMentionSpan>[];
    for (final mention in sorted) {
      if (kept.isEmpty || mention.start >= kept.last.end) kept.add(mention);
    }
    return kept;
  }

  /// Plain text between mentions: emoji-pack tokens become inline images, the
  /// rest keeps its bare URLs as links.
  void _addPlain(
    List<InlineSpan> spans,
    String text,
    Color linkColor,
    double fontSize,
  ) {
    // A WidgetSpan copies as U+FFFC. Keep the original emoji token selectable.
    if (widget.selectable) {
      _addLinked(spans, text, linkColor);
      return;
    }
    for (final segment in splitPlainTextForEmojiDisplay(text)) {
      switch (segment) {
        case FlarePlainTextRun(text: final run):
          _addLinked(spans, run, linkColor);
        case FlarePlainEmojiPack(:final key):
          spans.add(_inlineEmoji(key, fontSize));
        case FlarePlainEmojiUnknown(:final key):
          // Not an emoji the pack knows: it is just text in brackets.
          _addLinked(spans, '[$key]', linkColor);
      }
    }
  }

  /// One `[key]` emoji, drawn at the line's size so it sits in the sentence.
  InlineSpan _inlineEmoji(String key, double fontSize) {
    final side = fontSize * 1.25;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: FlareStaticImage(
        image: FlareEmojiStickerCatalog.instance.emojiImageProvider(
          key,
          staticPreview: true,
        ),
        width: side,
        height: side,
        error: Text('[$key]', textScaler: TextScaler.noScaling),
      ),
    );
  }

  /// Bare URLs as links.
  void _addLinked(List<InlineSpan> spans, String text, Color linkColor) {
    var last = 0;
    for (final m in _link.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      final href = m.group(0)!;
      final rec = TapGestureRecognizer()
        ..onTap = () => widget.onLinkTap?.call(href);
      _recognizers.add(rec);
      spans.add(
        TextSpan(
          text: href,
          style: TextStyle(
            color: linkColor,
            decoration: TextDecoration.underline,
          ),
          recognizer: rec,
        ),
      );
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  }

  InlineSpan _mention(
    String text,
    FlareTextMentionSpan mention,
    TextStyle base,
    FlareColors c,
  ) {
    if (widget.self) {
      return TextSpan(
        text: text,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }
    final style = TextStyle(
      color: c.primaryText,
      fontWeight: mention.self || mention.all
          ? FontWeight.w600
          : FontWeight.w500,
    );
    if (!mention.self && !mention.all)
      return TextSpan(text: text, style: style);
    // A selectable body keeps the mention as text so it copies; the ground
    // there has no padding or radius.
    if (widget.selectable) {
      return TextSpan(
        text: text,
        style: style.copyWith(backgroundColor: c.bgSelected),
      );
    }
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: c.bgSelected,
          borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
        ),
        // The paragraph already scales its inline widgets with the text.
        child: Text(
          text,
          style: base.merge(style),
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }

  List<InlineSpan> _spans(
    TextStyle base,
    Color linkColor,
    FlareColors c,
    double fontSize,
  ) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final spans = <InlineSpan>[];
    final text = widget.text;
    var cursor = 0;
    for (final mention in _validMentions()) {
      if (mention.start > cursor) {
        _addPlain(
          spans,
          text.substring(cursor, mention.start),
          linkColor,
          fontSize,
        );
      }
      spans.add(
        _mention(text.substring(mention.start, mention.end), mention, base, c),
      );
      cursor = mention.end;
    }
    if (cursor < text.length) {
      _addPlain(spans, text.substring(cursor), linkColor, fontSize);
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final loneEmoji = widget.selectable
        ? null
        : resolveLoneEmojiPackInText(widget.text);
    if (loneEmoji != null) {
      return FlareEmojiPackMessage(emoji: loneEmoji, isSelf: widget.self);
    }
    final c = FlareColors.of(context);
    // 消息正文取 message 角色 —— 四端同一个出处：手机 16、宽屏 15，行高 1.55。
    final role =
        (MediaQuery.maybeSizeOf(context)?.width ?? double.infinity) <
            FlareSizes.navigationRailMinWidth
        ? FlareTextRoles.messageMobile
        : FlareTextRoles.message;
    final base = TextStyle(
      color: widget.self
          ? c.messageOutgoingForeground
          : c.messageIncomingForeground,
      fontSize: role.fontSize,
      height: role.lineHeight,
    );
    final linkColor = widget.self ? c.messageOutgoingForeground : c.primary;
    final span = TextSpan(
      style: base,
      children: _spans(base, linkColor, c, role.fontSize),
    );
    return widget.selectable ? SelectableText.rich(span) : Text.rich(span);
  }
}
