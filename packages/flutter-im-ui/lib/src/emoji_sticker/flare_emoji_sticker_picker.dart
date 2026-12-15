import 'package:flutter/material.dart';

import '../components/composer/flare_composer_picker_panel.dart';
import '../models/emoji_recent.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_emoji_sticker_catalog.dart';
import 'flare_static_asset_image.dart';

/// Composer emoji-pack + sticker picker, the prototype's lab panel: a 表情 /
/// 贴纸 switch and a close key at the top; the emoji mode shows 最近使用 and
/// 全部表情 in 8 columns of 46 × 44 (no search until the set is complete), the
/// sticker mode names its packs and says a tap sends (P6-3). Taps emit
/// [onInsertEmoji] (a `key` to insert as `[key]`) or [onSendSticker]
/// (`packageId`, `stickerId`).
///
/// The grid starts with the [recentEmoji] the resource set still has.
class FlareEmojiStickerPicker extends StatefulWidget {
  const FlareEmojiStickerPicker({
    super.key,
    this.onInsertEmoji,
    this.onSendSticker,
    this.stickerDisabledReason,
    this.onClose,
    this.emojiLabel,
    this.height = FlareSizes.componentEmojiPanelHeight,
    this.recentEmoji = const [],
  });

  final ValueChanged<String>? onInsertEmoji;

  /// Null leaves the sticker keys disabled.
  final void Function(String packageId, String stickerId)? onSendSticker;

  /// Disables sticker sends and explains why to screen readers. The composer
  /// shows the same reason by the field. Emoji and pack tabs remain available.
  final String? stickerDisabledReason;

  /// The close key (收起); none without it.
  final VoidCallback? onClose;

  /// The emoji mode's name; null takes it from [FlareStrings].
  final String? emojiLabel;

  /// The panel height; less room shrinks it.
  final double height;

  /// The recently used emoji keys, most recent first (the host stores them
  /// per app and account). Read when the picker opens, so the row never
  /// moves under the pointer while the person keeps inserting.
  final List<String> recentEmoji;

  @override
  State<FlareEmojiStickerPicker> createState() =>
      _FlareEmojiStickerPickerState();
}

class _FlareEmojiStickerPickerState extends State<FlareEmojiStickerPicker> {
  final FlareEmojiStickerCatalog _catalog = FlareEmojiStickerCatalog.instance;
  late final List<String> _recent = widget.recentEmoji;
  bool _stickers = false;
  int _pack = 0;

  void Function(String, String)? get _sendSticker =>
      widget.stickerDisabledReason == null ? widget.onSendSticker : null;

  static const _rowHeight = 44.0;

  @override
  void initState() {
    super.initState();
    _catalog.addListener(_catalogChanged);
    _catalog.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _catalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _catalog.removeListener(_catalogChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (!_catalog.isLoaded) {
      return SizedBox(
        height: widget.height,
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final packs = _catalog.stickerPacks;
    final stickers = _stickers && packs.isNotEmpty;
    final pack = _pack.clamp(0, packs.isEmpty ? 0 : packs.length - 1);
    return FlareComposerPickerPanel(
      height: widget.height,
      onClose: widget.onClose,
      heading: _tabs(colors, hasStickers: packs.isNotEmpty, stickers: stickers),
      filter: stickers ? _packNames(colors, packs, pack) : null,
      body: stickers ? _stickerGrid(packs[pack]) : _emojiBody(colors),
    );
  }

  Widget _tabs(
    FlareColors colors, {
    required bool hasStickers,
    required bool stickers,
  }) {
    final strings = FlareStrings.of(context);
    return Row(
      spacing: FlareSizes.spacingXs,
      children: [
        _tab(
          colors,
          widget.emojiLabel ?? strings.emojiPickerEmoji,
          selected: !stickers,
          onTap: () => setState(() => _stickers = false),
        ),
        if (hasStickers)
          _tab(
            colors,
            strings.sticker,
            selected: stickers,
            onTap: () => setState(() => _stickers = true),
          ),
      ],
    );
  }

  /// A lab `.tab`: 34 high, 13/500 mute; chosen, the brand on the selected
  /// tint.
  Widget _tab(
    FlareColors colors,
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: FlareSizes.spacingMd),
        decoration: BoxDecoration(
          color: selected ? colors.bgSelected : null,
          borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: FlareSizes.fontSizeMd,
            fontWeight: FontWeight.w500,
            color: selected ? colors.primaryText : colors.textSecondary,
          ),
        ),
      ),
    ),
  );

  /// The sticker packs as tabs, and the hint that a tap sends.
  Widget _packNames(
    FlareColors colors,
    List<FlareStickerManifestPack> packs,
    int pack,
  ) => Row(
    spacing: FlareSizes.spacingXs,
    children: [
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: FlareSizes.spacingXs,
            children: [
              for (var i = 0; i < packs.length; i++)
                _tab(
                  colors,
                  packs[i].title,
                  selected: i == pack,
                  onTap: () => setState(() => _pack = i),
                ),
            ],
          ),
        ),
      ),
      if (_sendSticker != null)
        ExcludeSemantics(
          child: _caption(colors, FlareStrings.of(context).stickerTapToSend),
        ),
    ],
  );

  Widget _emojiBody(FlareColors colors) {
    final strings = FlareStrings.of(context);
    final keys = _catalog.emojiKeys;
    final recent = flareVisibleRecentEmoji(_recent, keys);
    return CustomScrollView(
      slivers: [
        if (recent.isNotEmpty) ...[
          _heading(colors, strings.emojiRecent),
          _emojiGrid(recent, section: 'recent'),
        ],
        _heading(colors, strings.emojiAll, top: recent.isNotEmpty),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            // Use the measured headings and recent row so the viewport opens
            // on whole rows, even when the user scales the text.
            final available =
                constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent;
            final rows = available ~/ _rowHeight;
            final extra = rows > 0 ? available % _rowHeight : 0.0;
            final grid = _emojiGrid(
              keys,
              section: 'all',
              spacing: rows > 1 ? extra / (rows - 1) : extra,
            );
            if (available <= 0 || rows > 0) return grid;
            return SliverPadding(
              padding: EdgeInsets.only(top: available),
              sliver: grid,
            );
          },
        ),
      ],
    );
  }

  /// A lab `h4`: 12/500 mute, 5 above the cells, 10 below the cells before it.
  Widget _heading(FlareColors colors, String text, {bool top = false}) =>
      SliverPadding(
        padding: EdgeInsets.only(
          top: top ? FlareSizes.spacing2sm : 0,
          bottom: 5,
        ),
        sliver: SliverToBoxAdapter(
          child: Semantics(header: true, child: _caption(colors, text)),
        ),
      );

  Widget _emojiGrid(
    List<String> keys, {
    required String section,
    double spacing = 0,
  }) {
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 8,
        mainAxisExtent: _rowHeight,
        mainAxisSpacing: spacing,
      ),
      itemCount: keys.length,
      itemBuilder: (context, i) {
        final key = keys[i];
        return KeyedSubtree(
          key: ValueKey('flare-emoji-$section:$key'),
          child: _cell(
            _catalog.emojiImageProvider(key, staticPreview: true),
            widget.onInsertEmoji == null
                ? null
                : () => widget.onInsertEmoji!(key),
            size: 31,
            label: _catalog.emojiLabel(
              key,
              locale: Localizations.maybeLocaleOf(context)?.toLanguageTag(),
            ),
          ),
        );
      },
    );
  }

  Widget _caption(FlareColors colors, String text) => Text(
    text,
    style: TextStyle(
      color: colors.textSecondary,
      fontSize: FlareSizes.fontSizeSm,
      fontWeight: FontWeight.w500,
    ),
  );

  /// The lab's sticker tiles: 4 across a 400 panel, 78 high, 72 images.
  Widget _stickerGrid(FlareStickerManifestPack pack) {
    final send = _sendSticker;
    final hint = send == null
        ? widget.stickerDisabledReason
        : FlareStrings.of(context).stickerTapToSend;
    final grid = GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 96,
        mainAxisExtent: 78,
        mainAxisSpacing: FlareSizes.spacing2xs,
      ),
      itemCount: pack.stickerIds.length,
      itemBuilder: (context, i) {
        final id = pack.stickerIds[i];
        return _cell(
          _catalog.stickerImageProvider(
            stickerId: id,
            packageId: pack.id,
            staticPreview: true,
          ),
          send == null ? null : () => send(pack.id, id),
          size: 72,
          requireFrame: true,
          label: '${pack.title} ${i + 1}',
          hint: hint,
        );
      },
    );
    return Opacity(
      opacity: widget.stickerDisabledReason == null ? 1 : FlareOpacity.disabled,
      child: grid,
    );
  }

  Widget _cell(
    ImageProvider<Object> image,
    VoidCallback? onTap, {
    required double size,
    bool requireFrame = false,
    String? label,
    String? hint,
  }) {
    return FlareStaticImage(
      image: image,
      frameBuilder: (child, ready) {
        final enabled = onTap != null && (ready || !requireFrame);
        return Semantics(
          button: true,
          enabled: enabled,
          label: label,
          hint: enabled || onTap == null ? hint : null,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
            child: Center(
              child: SizedBox.square(dimension: size, child: child),
            ),
          ),
        );
      },
    );
  }
}
