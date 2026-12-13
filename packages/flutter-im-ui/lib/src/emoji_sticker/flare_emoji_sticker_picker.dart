import 'package:flutter/material.dart';

import '../components/flare_search_bar.dart';
import '../models/emoji_recent.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_emoji_sticker_catalog.dart';
import 'flare_static_asset_image.dart';

/// Composer emoji-pack + sticker picker. One tab for the emoji pack plus one
/// per sticker pack; taps emit [onInsertEmoji] (a `key` to insert as `[key]`)
/// or [onSendSticker] (`packageId`, `stickerId`).
///
/// The emoji tab searches by Chinese name or English key and starts with the
/// [recentEmoji] the resource set still has; a sticker tab always says a tap
/// sends (P6-3).
class FlareEmojiStickerPicker extends StatefulWidget {
  const FlareEmojiStickerPicker({
    super.key,
    this.onInsertEmoji,
    this.onSendSticker,
    this.emojiLabel,
    this.height = FlareSizes.componentEmojiPanelHeight,
    this.recentEmoji = const [],
  });

  final ValueChanged<String>? onInsertEmoji;

  /// Null leaves the sticker keys disabled.
  final void Function(String packageId, String stickerId)? onSendSticker;

  /// The emoji tab's name; null takes it from [FlareStrings].
  final String? emojiLabel;

  /// The content height; less room shrinks it.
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
  int _tab = 0;

  static const _emojiCells = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 48,
    mainAxisSpacing: 6,
    crossAxisSpacing: 6,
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
    final tabCount = 1 + packs.length;
    final tab = _tab.clamp(0, tabCount - 1);

    return SizedBox(
      height: widget.height,
      child: Column(
        children: [
          Expanded(
            child: tab == 0
                ? _emojiTab(colors)
                : _stickerTab(colors, packs[tab - 1]),
          ),
          _tabBar(colors, packs, tab),
        ],
      ),
    );
  }

  Widget _tabBar(
    FlareColors colors,
    List<FlareStickerManifestPack> packs,
    int tab,
  ) {
    final labels = <String>[
      widget.emojiLabel ?? FlareStrings.of(context).emojiPickerEmoji,
      ...packs.map((p) => p.title),
    ];
    return Container(
      height: 44,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.borderPrimary)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final selected = i == tab;
          return InkWell(
            onTap: () => setState(() => _tab = i),
            borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? colors.bgHover : Colors.transparent,
                borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: FlareSizes.fontSizeSm,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _emojiTab(FlareColors colors) {
    final strings = FlareStrings.of(context);
    final query = _query.text.trim();
    final keys = _catalog.emojiKeys;
    final recent = query.isEmpty
        ? flareVisibleRecentEmoji(_recent, keys)
        : const <String>[];
    final shown = query.isEmpty ? keys : _matching(keys, query);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FlareSizes.spacing2sm,
            FlareSizes.spacing2sm,
            FlareSizes.spacing2sm,
            0,
          ),
          child: FlareSearchBar(
            controller: _query,
            placeholder: strings.searchEmoji,
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    strings.noMatchingEmoji,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
                )
              : CustomScrollView(
                  slivers: [
                    if (recent.isNotEmpty) ...[
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          FlareSizes.spacing2sm,
                          FlareSizes.spacing2sm,
                          FlareSizes.spacing2sm,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _caption(colors, strings.emojiRecent),
                        ),
                      ),
                      _emojiGrid(recent, section: 'recent'),
                    ],
                    _emojiGrid(shown, section: 'all'),
                  ],
                ),
        ),
      ],
    );
  }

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
    return SliverPadding(
      padding: const EdgeInsets.all(FlareSizes.spacing2sm),
      sliver: SliverGrid.builder(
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
              label: _catalog.emojiLabel(
                key,
                locale: Localizations.maybeLocaleOf(context)?.toLanguageTag(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _caption(FlareColors colors, String text) => Text(
    text,
    style: TextStyle(
      color: colors.textTertiary,
      fontSize: FlareSizes.fontSizeXs,
    ),
  );

  Widget _stickerTab(FlareColors colors, FlareStickerManifestPack pack) {
    final hint = FlareStrings.of(context).stickerTapToSend;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FlareSizes.spacing2sm,
            FlareSizes.spacing2sm,
            FlareSizes.spacing2sm,
            0,
          ),
          child: ExcludeSemantics(child: _caption(colors, hint)),
        ),
        Expanded(child: _stickerGrid(pack, hint)),
      ],
    );
  }

  Widget _stickerGrid(FlareStickerManifestPack pack, String hint) {
    final send = widget.onSendSticker;
    return GridView.builder(
      padding: const EdgeInsets.all(FlareSizes.spacing2sm),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 84,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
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
          hint: hint,
        );
      },
    );
  }

  Widget _cell(
    ImageProvider<Object> image,
    VoidCallback? onTap, {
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
        child: Padding(
          padding: const EdgeInsets.all(FlareSizes.spacingXs),
          child: FlareStaticImage(image: image),
        ),
      ),
    );
  }
}
