import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:async';

import '../models/image_group_layout.dart';
import '../models/message_content.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_animated_image_badge.dart';
import 'flare_image_placeholder.dart';
import 'flare_icon.dart';
import 'flare_media_controller.dart' show FlareAlbumPressScope;
import 'flare_media_image.dart';

/// Tiles use the single-picture frame, or a square if the size is unknown.
/// The column count and last tile's `+N` follow the shared layout rule
/// (`spec/image-group-layout-vectors.json`). The [description] sits below.
///
/// Presentational: a tile calls [onOpen] with its image's index — the covered
/// tile opens its own image — and the host decides what opens (one image, or
/// the conversation's gallery). Every tile is a button named with its position
/// in the album; without [onOpen] the tiles are pictures only.
class FlareImageGroupMessage extends StatelessWidget {
  const FlareImageGroupMessage({
    super.key,
    required this.images,
    this.description = '',
    this.self = false,
    this.width = 240,
    this.onOpen,
    this.allowLocalFile = false,
  });

  final List<FlareImageContent> images;
  final String description;
  final bool self;
  final double width;
  final ValueChanged<int>? onOpen;

  /// The pictures may be files on this device: only for the sender's own
  /// album while it uploads (see `flareMediaImageProvider`).
  final bool allowLocalFile;

  @override
  Widget build(BuildContext context) {
    final count = images.length;
    if (count == 0) return const SizedBox.shrink();
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final layout = flareImageGroupLayout(count);
    final press = FlareAlbumPressScope.maybeOf(context);
    const gap = FlareSizes.spacingXs;
    final featured = count == 3;
    final columns = featured ? 2 : layout.columns;
    final tileWidth = (width - gap * (columns - 1)) / columns;
    final rows = <Widget>[
      if (featured)
        _tile(
          context,
          0,
          width,
          layout,
          colors,
          strings,
          press,
          height: width / 2.5,
        ),
    ];
    for (
      var start = featured ? 1 : 0;
      start < layout.visible;
      start += columns
    ) {
      final end = (start + columns).clamp(0, layout.visible);
      rows.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            for (var index = start; index < end; index++)
              _tile(
                context,
                index,
                tileWidth,
                layout,
                colors,
                strings,
                press,
                height: count > 1 ? tileWidth : null,
              ),
          ],
        ),
      );
    }
    final text = description.trim();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: strings.messageImageGroupLabel(count),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: FlareSizes.spacing2xs,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: gap,
                children: rows,
              ),
            ),
            if (text.isNotEmpty)
              Text(
                text,
                style: TextStyle(
                  color: self
                      ? colors.messageOutgoingForeground
                      : colors.messageIncomingForeground,
                  fontSize: FlareSizes.fontSizeMd,
                  height: 1.45,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    int index,
    double tileWidth,
    FlareImageGroupLayout layout,
    FlareColors colors,
    FlareStrings strings,
    FlareAlbumPressScope? press, {
    double? height,
  }) {
    final image = images[index];
    final covered = layout.covers(index);
    final open = onOpen;
    final openMenu = open == null ? null : press?.openMenu;
    final label = covered
        ? strings.messageImageGroupItemMore(
            index + 1,
            images.length,
            layout.more,
          )
        : strings.messageImageGroupItem(index + 1, images.length);
    final picture = _picture(
      context,
      image,
      tileWidth,
      colors,
      covered ? layout.more : 0,
    );
    final tile = openMenu == null
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: open == null ? null : () => open(index),
            child: picture,
          )
        : CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.contextMenu): () =>
                  openMenu(index),
              const SingleActivator(LogicalKeyboardKey.f10, shift: true): () =>
                  openMenu(index),
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                picture,
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () => open!(index),
                    focusColor: colors.focusRing,
                  ),
                ),
              ],
            ),
          );
    return SizedBox(
      width: tileWidth,
      height:
          height ??
          (flareImageAspect(image) == null
              ? tileWidth
              : flareImageFrameHeight(tileWidth, image.width, image.height)),
      child: Semantics(
        container: true,
        button: open != null,
        label: image.animated ? '$label\n${strings.imageAnimated}' : label,
        excludeSemantics: true,
        onTap: open == null ? null : () => open(index),
        child: _pressReport(press?.onPress, index, tile),
      ),
    );
  }

  Widget _picture(
    BuildContext context,
    FlareImageContent image,
    double tileWidth,
    FlareColors colors,
    int more,
  ) {
    final pixels = flareDecodeWidth(context, tileWidth);

    final placeholder = flareImagePlaceholder(
      image.placeholderDataUrl,
      ColoredBox(
        color: colors.bgTertiary,
        child: Center(child: FlareIcon('image', color: colors.textTertiary)),
      ),
    );
    Widget picture(String? url, String? localPath, [Widget? fallback]) {
      final path = kIsWeb ? '' : localPath?.trim() ?? '';
      final remote = flareMediaImage(
        url,
        placeholder: placeholder,
        fallback: fallback,
        gaplessPlayback: true,
        allowLocalFile: allowLocalFile,
        cacheWidth: pixels,
        cacheHeight: pixels,
      );
      if (path.isEmpty) return remote;
      return flareMediaImage(
        path,
        placeholder: placeholder,
        fallback: remote,
        gaplessPlayback: true,
        allowLocalFile: true,
        cacheWidth: pixels,
        cacheHeight: pixels,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        picture(
          image.thumbnailUrl,
          image.thumbnailLocalPath,
          picture(image.url, image.localPath),
        ),
        if (image.animated) const FlareAnimatedImageBadge(),
        if (more > 0)
          ColoredBox(
            color: const Color(0x73000000),
            child: Center(
              child: Text(
                '+$more',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: FlareSizes.fontSize2xl,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Tells the timeline a press is on picture [index] while it lasts, so the
  /// message menu it opens saves that picture only. The end is reported after
  /// the gesture that ended it has run.
  static Widget _pressReport(
    ValueChanged<int?>? press,
    int index,
    Widget child,
  ) => press == null
      ? child
      : Listener(
          onPointerDown: (_) => press(index),
          onPointerUp: (_) => scheduleMicrotask(() => press(null)),
          onPointerCancel: (_) => scheduleMicrotask(() => press(null)),
          child: child,
        );
}
