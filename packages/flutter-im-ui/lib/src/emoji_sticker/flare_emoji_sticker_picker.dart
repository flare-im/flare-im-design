import 'package:flutter/material.dart';

import '../components/flare_icon.dart';
import '../components/flare_search_bar.dart';
import '../components/icon_control.dart';
import '../models/directory_data.dart' show FlareControlSize;
import '../models/emoji_recent.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_emoji_sticker_catalog.dart';
import 'flare_static_asset_image.dart';

/// Composer emoji-pack + sticker picker, the prototype's lab panel: a 表情 /
/// 贴纸 switch and a close key at the top; the emoji mode searches (a filled
/// 34-high field) above 最近使用 and 全部表情 in 8 columns of 46 × 44, the
/// sticker mode names its packs and says a tap sends (P6-3). Taps emit
/// [onInsertEmoji] (a `key` to insert as `[key]`) or [onSendSticker]
/// (`packageId`, `stickerId`).
///
/// The search matches the Chinese name or the English key; the grid starts
/// with the [recentEmoji] the resource set still has.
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
  final TextEditingController _query = TextEditingController();
  bool _stickers = false;
  int _pack = 0;

  void Function(String, String)? get _sendSticker =>
      widget.stickerDisabledReason == null ? widget.onSendSticker : null;

  /// The lab's cells: 8 columns, 44 high (46 wide in a 400 panel).
  static const _emojiCells = SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 8,
    mainAxisExtent: 44,
  );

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
    _query.dispose();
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
    return SizedBox(
      height: widget.height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlareSizes.spacingLg - 2,
          FlareSizes.spacing2sm,
          FlareSizes.spacingLg - 2,
          FlareSizes.spacingLg - 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: FlareSizes.spacingSm,
          children: [
            _head(colors, hasStickers: packs.isNotEmpty, stickers: stickers),
            if (stickers) _packNames(colors, packs, pack) else _search(),
            Expanded(
              child: stickers ? _stickerGrid(packs[pack]) : _emojiBody(colors),
            ),
          ],
        ),
      ),
    );
  }

  /// 表情 / 贴纸 and the close key.
  Widget _head(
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
        const Spacer(),
        if (widget.onClose != null)
          FlareIconControl(
            label: strings.collapse,
            onTap: widget.onClose,
            minWidth: 34,
            minHeight: 34,
            child: FlareIcon(
              'close',
              size: FlareSizes.iconSizeMd,
              color: colors.textSecondary,
            ),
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

  /// The lab's filled search: the kit's 34-high field.
  Widget _search() => FlareSearchBar(
    controller: _query,
    size: FlareControlSize.sm,
    placeholder: FlareStrings.of(context).searchEmoji,
    onChanged: (_) => setState(() {}),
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
    final query = _query.text.trim();
    final keys = _catalog.emojiKeys;
    final recent = query.isEmpty
        ? flareVisibleRecentEmoji(_recent, keys)
        : const <String>[];
    final shown = query.isEmpty ? keys : _matching(keys, query);
    if (shown.isEmpty) {
      return Center(
        child: Text(
          strings.noMatchingEmoji,
          style: TextStyle(
            color: colors.textTertiary,
            fontSize: FlareSizes.fontSizeSm,
          ),
        ),
      );
    }
    return CustomScrollView(
      slivers: [
        if (recent.isNotEmpty) ...[
          _heading(colors, strings.emojiRecent),
          _emojiGrid(recent, section: 'recent'),
        ],
        _heading(
          colors,
          query.isEmpty ? strings.emojiAll : strings.emojiSearchResults,
          top: recent.isNotEmpty,
        ),
        _emojiGrid(shown, section: 'all'),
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

  /// Keys whose Chinese name or English key holds [query] (the key without
  /// regard to case).
  List<String> _matching(List<String> keys, String query) {
    final lower = query.toLowerCase();
    return [
      for (final key in keys)
        if (key.toLowerCase().contains(lower) ||
            _catalog.emojiLabel(key, locale: 'zh-Hans').contains(query))
          key,
    ];
  }

  Widget _emojiGrid(List<String> keys, {required String section}) {
    return SliverGrid.builder(
      gridDelegate: _emojiCells,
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
    String? label,
    String? hint,
  }) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      hint: hint,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        child: Center(
          child: SizedBox.square(
            dimension: size,
            child: FlareStaticImage(image: image),
          ),
        ),
      ),
    );
  }
}
