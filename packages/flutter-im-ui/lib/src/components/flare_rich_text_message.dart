import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../emoji_sticker/flare_emoji_sticker_catalog.dart';
import '../emoji_sticker/flare_emoji_sticker_message_views.dart';
import '../emoji_sticker/flare_static_asset_image.dart';
import '../models/directory_data.dart';
import '../models/rich_doc.dart';
import '../models/url_safety.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_button.dart';
import 'flare_link_mismatch.dart';

/// rich text — the RichDoc v2 document the core stores for a rich-text message
/// ([docJson]), drawn as headings, paragraphs, quotes, code, lists
/// and rules with their marks, links, mentions and emoji
/// (`spec/rich-doc-vectors.json`), under the message's [title] when it has
/// one. A document that is not drawable shows [plainText], the core's own flat
/// text; a message with neither shows the rich-text term.
///
/// A link reaches [onLinkTap] only when `safeExternalUrl` accepts it; a
/// refused link keeps its words. A spoiler stays covered — named for assistive
/// technology — until the reader taps it, and can be covered again.
/// Colours follow [FlareTextMessage]:
/// the bubble's foreground, links in the brand colour when incoming, mentions
/// at weight 500 in the brand text colour (600 in the bubble colour when
/// outgoing).
class FlareRichTextMessage extends StatefulWidget {
  const FlareRichTextMessage({
    super.key,
    required this.docJson,
    this.plainText = '',
    this.title = '',
    this.self = false,
    this.selectable = false,
    this.canCopy = false,
    this.onLinkTap,
  });

  final String docJson;
  final String plainText;
  final String title;
  final bool self;
  final bool selectable;

  /// Enable independent selection of code blocks when copying is allowed.
  final bool canCopy;
  final ValueChanged<String>? onLinkTap;

  @override
  State<FlareRichTextMessage> createState() => _FlareRichTextMessageState();
}

class _FlareRichTextMessageState extends State<FlareRichTextMessage> {
  final _recognizers = <TapGestureRecognizer>[];
  List<FlareRichBlock>? _blocks;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(FlareRichTextMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.docJson != widget.docJson) {
      _revealed = false;
      _read();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _read() {
    _blocks = flareParseRichDoc(widget.docJson);
    final catalog = FlareEmojiStickerCatalog.instance;
    if (!catalog.isLoaded && _holdsEmoji(_blocks ?? const [])) {
      catalog.ensureLoaded().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  static final RegExp _emojiToken = RegExp(r'\[[a-z][a-z0-9_]*\]');

  /// Whether the document can draw an emoji at all — an emoji run, or a
  /// `[key]` token inside a text run (code never tokenises; a covered spoiler
  /// does once revealed). Only then is the catalog worth loading.
  static bool _holdsEmoji(List<FlareRichBlock> blocks) => blocks.any(
    (block) => switch (block) {
      FlareRichParagraph(:final runs) ||
      FlareRichHeading(:final runs) => runs.any(
        (run) =>
            run.emoji != null || (!run.code && _emojiToken.hasMatch(run.text)),
      ),
      FlareRichQuote(:final blocks) => _holdsEmoji(blocks),
      FlareRichList(:final items) => items.any(_holdsEmoji),
      _ => false,
    },
  );

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  static bool _hasSpoiler(FlareRichBlock block) => switch (block) {
    FlareRichParagraph(:final runs) || FlareRichHeading(:final runs) =>
      runs.any((run) => run.has(FlareRichMark.spoiler)),
    FlareRichQuote(:final blocks) => blocks.any(_hasSpoiler),
    FlareRichList(:final items) => items.any((item) => item.any(_hasSpoiler)),
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final foreground = widget.self
        ? colors.messageOutgoingForeground
        : colors.messageIncomingForeground;
    final base = TextStyle(
      color: foreground,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      fontFamilyFallback: Theme.of(
        context,
      ).textTheme.bodyMedium?.fontFamilyFallback,
      fontSize: FlareSizes.fontSizeXl,
      height: 1.45,
    );
    final paint = _Paint(
      colors: colors,
      strings: strings,
      foreground: foreground,
      link: widget.self ? foreground : colors.primaryText,
    );
    final blocks = _blocks;
    final title = widget.title.trim();
    if (blocks == null || blocks.isEmpty) {
      final fallback = widget.plainText.trim().isEmpty
          ? strings.previewRichText
          : widget.plainText.trim();
      return _column([
        if (title.isNotEmpty) _title(title, base),
        widget.selectable
            ? SelectableText(fallback, style: base)
            : Text(fallback, style: base),
      ]);
    }
    return _column([
      if (title.isNotEmpty) _title(title, base),
      for (final block in blocks)
        if (_revealed ||
            block is! FlareRichParagraph ||
            !block.runs.every((run) => run.has(FlareRichMark.spoiler)))
          _block(block, base, paint),
      if (blocks.any(_hasSpoiler))
        Semantics(
          container: true,
          expanded: _revealed,
          child: FlareTheme(
            colors: widget.self
                ? colors.copyWith(
                    bgSecondary: Color.alphaBlend(
                      foreground.withValues(alpha: .18),
                      colors.messageOutgoingBackground,
                    ),
                    textPrimary: foreground,
                    borderPrimary: Colors.transparent,
                  )
                : colors,
            child: FlareButton(
              label: _revealed
                  ? strings.messageSpoilerHide
                  : strings.messageSpoilerShow,
              icon: _revealed ? 'eye' : 'eye-off',
              variant: FlareButtonVariant.secondary,
              size: FlareControlSize.sm,
              onPressed: () => setState(() => _revealed = !_revealed),
            ),
          ),
        ),
    ]);
  }

  Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: FlareSizes.spacing2xs,
    children: children,
  );

  Widget _title(String title, TextStyle base) => Text(
    title,
    style: base.copyWith(
      fontSize: FlareSizes.fontSizeXl * 1.12,
      fontWeight: FontWeight.w700,
      height: 1.28,
    ),
  );

  Widget _block(FlareRichBlock block, TextStyle base, _Paint paint) {
    switch (block) {
      case FlareRichParagraph(:final runs):
        return _text(runs, base, paint);
      case FlareRichHeading(:final level, :final runs):
        final scale = level == 1
            ? 1.18
            : level == 2
            ? 1.12
            : 1.04;
        return _text(
          runs,
          base.copyWith(
            fontSize: FlareSizes.fontSizeXl * scale,
            fontWeight: FontWeight.w700,
            height: 1.28,
          ),
          paint,
        );
      case FlareRichQuote(:final blocks):
        final quoted = base.copyWith(
          color: paint.foreground.withValues(alpha: 0.82),
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            color: paint.foreground.withValues(alpha: 0.08),
            border: Border(
              left: BorderSide(
                color: paint.foreground.withValues(alpha: 0.42),
                width: 3,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingSm,
              vertical: FlareSizes.spacingXs,
            ),
            child: _column([
              for (final inner in blocks) _block(inner, quoted, paint),
            ]),
          ),
        );
      case FlareRichCode(:final text, :final language):
        return _CodeBlock(
          text: text,
          language: language,
          canCopy: widget.canCopy && text.trim().isNotEmpty,
          style: base.copyWith(
            fontFamily: 'monospace',
            fontFamilyFallback: [
              if (base.fontFamily case final family?) family,
              ...?base.fontFamilyFallback,
            ],
            fontSize: FlareSizes.fontSizeXl * 0.92,
          ),
        );
      case FlareRichList(:final ordered, :final items):
        return _column([
          for (var index = 0; index < items.length; index++)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: FlareSizes.spacingXs),
                  child: Text(ordered ? '${index + 1}.' : '•', style: base),
                ),
                Flexible(
                  child: _column([
                    for (final inner in items[index])
                      _block(inner, base, paint),
                  ]),
                ),
              ],
            ),
        ]);
      case FlareRichDivider():
        return SizedBox(
          width: double.infinity,
          height: 1,
          child: ColoredBox(color: paint.foreground.withValues(alpha: 0.18)),
        );
    }
  }

  Widget _text(List<FlareRichRun> runs, TextStyle base, _Paint paint) {
    final span = TextSpan(
      style: base,
      children: [for (final run in runs) _run(run, runs, base, paint)],
    );
    return widget.selectable ? SelectableText.rich(span) : Text.rich(span);
  }

  // A change of emphasis can split a single displayed address across runs.
  void _openLink(String url, FlareRichRun run, List<FlareRichRun> runs) {
    var start = runs.indexOf(run);
    var end = start + 1;
    while (start > 0 && runs[start - 1].link == run.link) {
      start--;
    }
    while (end < runs.length && runs[end].link == run.link) {
      end++;
    }
    final label = runs
        .getRange(start, end)
        .where((part) => _revealed || !part.has(FlareRichMark.spoiler))
        .map((part) => part.text)
        .join();
    final mismatch = FlareLinkMismatch.check(url, [label]);
    if (mismatch != null) {
      mismatch.show(context);
      return;
    }
    widget.onLinkTap?.call(url);
  }

  InlineSpan _run(
    FlareRichRun run,
    List<FlareRichRun> runs,
    TextStyle base,
    _Paint paint,
  ) {
    final fontSize = base.fontSize ?? FlareSizes.fontSizeXl;
    if (run.has(FlareRichMark.spoiler) && !_revealed) {
      final reveal = TapGestureRecognizer()
        ..onTap = () => setState(() => _revealed = true);
      _recognizers.add(reveal);
      // The words are not drawn at all while covered: blank space as wide as
      // them, on a ground in the text colour.
      return TextSpan(
        text: flareRichSpoilerCover(run.text),
        semanticsLabel: paint.strings.messageSpoilerReveal,
        style: TextStyle(backgroundColor: paint.foreground),
        recognizer: reveal,
      );
    }
    final key = run.emoji;
    if (key != null &&
        key.isNotEmpty &&
        FlareEmojiStickerCatalog.instance.hasEmojiKey(key)) {
      return _emoji(key, run.text, fontSize);
    }
    final decorations = [
      if (run.has(FlareRichMark.underline) || run.link != null)
        TextDecoration.underline,
      if (run.has(FlareRichMark.strike)) TextDecoration.lineThrough,
    ];
    var style = TextStyle(
      fontWeight: run.has(FlareRichMark.bold) ? FontWeight.w700 : null,
      fontStyle: run.has(FlareRichMark.italic) ? FontStyle.italic : null,
      decoration: decorations.isEmpty
          ? null
          : TextDecoration.combine(decorations),
    );
    if (run.code) {
      style = style.copyWith(
        fontFamily: 'monospace',
        fontSize: fontSize * 0.92,
        backgroundColor: paint.foreground.withValues(alpha: 0.10),
      );
    }
    if (run.mention != null) {
      style = widget.self
          ? style.copyWith(fontWeight: FontWeight.w600)
          : style.copyWith(
              color: paint.colors.primaryText,
              fontWeight: FontWeight.w500,
            );
    }
    TapGestureRecognizer? open;
    final href = run.link;
    if (href != null) {
      style = style.copyWith(color: paint.link);
      final url = safeExternalUrl(href);
      if (url != null && widget.onLinkTap != null) {
        open = TapGestureRecognizer()..onTap = () => _openLink(url, run, runs);
        _recognizers.add(open);
      }
    }
    // A text run's `[key]` emoji-pack tokens draw inline, as a plain text body's
    // do: the core's Markdown normaliser stores the composer's token as literal
    // text, not as an emoji run. Unknown keys and code stay the words they are.
    final parts = run.code || !run.text.contains('[')
        ? const <FlarePlainTextEmojiSegment>[]
        : splitPlainTextForEmojiDisplay(run.text);
    if (parts.any((part) => part is FlarePlainEmojiPack)) {
      return TextSpan(
        style: style,
        children: [
          for (final part in parts)
            switch (part) {
              FlarePlainEmojiPack(:final key) => _emoji(
                key,
                '[$key]',
                fontSize,
              ),
              FlarePlainEmojiUnknown(:final key) => TextSpan(
                text: '[$key]',
                recognizer: open,
              ),
              FlarePlainTextRun(:final text) => TextSpan(
                text: text,
                recognizer: open,
              ),
            },
        ],
      );
    }
    return TextSpan(text: run.text, style: style, recognizer: open);
  }

  /// [key]'s pack image at text size, read as [label].
  InlineSpan _emoji(String key, String label, double fontSize) {
    final side = fontSize * 1.25;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Semantics(
        image: true,
        label: label,
        child: FlareStaticImage(
          image: FlareEmojiStickerCatalog.instance.emojiImageProvider(
            key,
            staticPreview: true,
          ),
          width: side,
          height: side,
          error: Text(label, textScaler: TextScaler.noScaling),
        ),
      ),
    );
  }
}

// Keep each button a distinct reading stop inside the message.
Widget _richAction(String label, VoidCallback onPressed, {String? icon}) =>
    Semantics(
      container: true,
      child: FlareButton(
        label: label,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w400)),
        icon: icon,
        appearance: FlareButtonAppearance.text,
        variant: FlareButtonVariant.secondary,
        size: FlareControlSize.sm,
        onPressed: onPressed,
      ),
    );

class _CodeBlock extends StatefulWidget {
  const _CodeBlock({
    required this.text,
    this.language,
    required this.canCopy,
    required this.style,
  });

  final String text;
  final String? language;
  final bool canCopy;
  final TextStyle style;

  @override
  State<_CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<_CodeBlock> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _selectAll() {
    _focus.requestFocus();
    final editor = _focus.context?.findAncestorStateOfType<EditableTextState>();
    editor?.selectAll(SelectionChangedCause.toolbar);
    editor?.showToolbar();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final neutral = FlareColors.of(Theme.of(context).brightness);
    final style = widget.style.copyWith(color: neutral.textPrimary);
    final language = widget.language;
    return Container(
      padding: const EdgeInsets.all(FlareSizes.spacingXs),
      decoration: BoxDecoration(
        color: colors.bgTertiary,
        borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (language != null || widget.canCopy)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    language ?? '',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
                ),
                if (widget.canCopy)
                  _richAction(
                    FlareStrings.of(context).messageSelectCode,
                    _selectAll,
                    icon: 'copy',
                  ),
              ],
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bgPrimary,
              borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingSm,
                vertical: FlareSizes.spacingXs,
              ),
              child: widget.canCopy
                  ? SelectableText(widget.text, style: style, focusNode: _focus)
                  : Text(widget.text, softWrap: false, style: style),
            ),
          ),
        ],
      ),
    );
  }
}

class _Paint {
  const _Paint({
    required this.colors,
    required this.strings,
    required this.foreground,
    required this.link,
  });

  final FlareColors colors;
  final FlareStrings strings;
  final Color foreground;
  final Color link;
}
