import 'package:flutter/material.dart';

import '../primitives/flare_presence_dot.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_media_image.dart';

/// Presence state shown as a corner dot on [FlareAvatar].
///
/// The neutral spec models this as the string union
/// `'online' | 'offline' | 'busy' | 'away'`; Dart uses an enum (native idiom).
enum FlarePresence { online, offline, busy, away }

/// Where avatars find this device's lasting copy of a picture (the SDK media cache).
///
/// The app sets [resolver] once where it creates the SDK. Every [FlareAvatar]
/// given only an `http(s)` [FlareAvatar.avatarUrl] then draws that copy: the
/// first time through the resolver, afterwards from memory in the same frame,
/// so a known avatar never waits for the network.
abstract final class FlareAvatarCache {
  /// Returns the absolute path of the local copy of `url`, or null to load
  /// `url` from the network. Called once per address; an error is asked again
  /// by the next avatar.
  static Future<String?> Function(String url)? resolver;

  /// url → local path, '' for "no copy, use the network", least recent first.
  static final Map<String, String> _paths = {};
  static final Map<String, Future<String>> _pending = {};
  static const int _capacity = 512;

  static String? _known(String url) {
    final path = _paths.remove(url);
    if (path != null) _paths[url] = path;
    return path;
  }

  static Future<String> _resolve(
    String url,
    Future<String?> Function(String url) resolve,
  ) {
    final pending = _pending[url];
    if (pending != null) return pending;
    final future = _ask(url, resolve);
    _pending[url] = future;
    future.whenComplete(() => _pending.remove(url));
    return future;
  }

  static Future<String> _ask(
    String url,
    Future<String?> Function(String url) resolve,
  ) async {
    try {
      final path = (await resolve(url))?.trim() ?? '';
      _paths[url] = path;
      if (_paths.length > _capacity) _paths.remove(_paths.keys.first);
      return path;
    } catch (_) {
      return '';
    }
  }
}

/// Round user avatar (a group's is a rounded square) with an image, or
/// deterministic initials fallback, and an optional presence dot. Spec: General/Avatar (`FlareAvatar`).
///
/// The picture is decoded at its drawn size. Initials show only when there is
/// no picture or it failed; while it loads the avatar is its plain tint, and a
/// new address keeps the old picture until the new one is ready.
///
/// With [onTap] the avatar is a button named by [displayName], with a touch target of
/// at least [FlareSizes.touchTarget] however small the avatar is drawn — the way an
/// avatar opens a profile from a header.
class FlareAvatar extends StatelessWidget {
  const FlareAvatar({
    super.key,
    required this.userId,
    required this.displayName,
    this.avatarUrl,
    this.localPath,
    this.size = FlareSizes.avatarSize,
    this.presence,
    this.onTap,
    this.semanticLabel,
    this.group = false,
  });

  /// Stable identity — seeds the fallback background colour.
  final String userId;

  /// Human name — source of the initials fallback.
  final String displayName;

  /// The picture's web (or `data:`) address; never read as a file path.
  final String? avatarUrl;

  /// This device's copy of the picture (an absolute path from the SDK media
  /// cache), drawn in place of [avatarUrl], which stays the fallback if the
  /// file is gone. Only this parameter is ever read from disk.
  final String? localPath;

  /// Diameter in logical pixels. Defaults to the layout avatar token.
  final double size;

  /// Optional presence indicator.
  final FlarePresence? presence;

  /// A group's avatar: a rounded square (`radius.xl`) instead of a circle, and no
  /// presence dot (Vue `FlareAvatar` `group`).
  final bool group;

  /// Opens whatever this avatar stands for (usually the person's profile).
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final hasImage =
        (avatarUrl?.trim().isNotEmpty ?? false) ||
        (localPath?.trim().isNotEmpty ?? false);

    // Seed by the stable display name (not the id, which varies by surface — peer
    // id vs conversation id vs sender id) so a person is one colour everywhere:
    // list, chat header, message bubbles.
    final tint = seedTint(
      displayName.isNotEmpty ? displayName : userId,
      colors,
    );
    final initials = Center(
      child: Text(
        _initials(displayName),
        style: TextStyle(
          color: tint.$2,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.$1,
        // A group is a rounded square, a person a circle (no corner mark).
        shape: group ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: group ? BorderRadius.circular(FlareSizes.radiusXl) : null,
      ),
      clipBehavior: hasImage ? Clip.antiAlias : Clip.none,
      child: hasImage
          ? _AvatarPicture(
              url: avatarUrl?.trim() ?? '',
              localPath: localPath?.trim() ?? '',
              size: size,
              initials: initials,
            )
          : initials,
    );

    // The square says "group" to the eye; this says it to a screen reader.
    if (group) {
      return _tappable(
        Semantics(
          label: FlareStrings.of(context).displayNameGroup,
          child: avatar,
        ),
      );
    }
    if (presence == null) return _tappable(avatar);

    final dot = size * 0.28;
    return _tappable(
      SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            avatar,
            Positioned(
              right: 0,
              bottom: 0,
              child: FlarePresenceDot(
                color: flarePresenceColor(colors, presence!),
                size: dot,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The avatar as a named button when the host gave it something to open, with a
  /// target that reaches past a small avatar; otherwise exactly what it was.
  Widget _tappable(Widget child) {
    if (onTap == null) return child;
    return Semantics(
      button: true,
      container: true,
      // The initials are decoration once the avatar is a control: it is named by the person.
      excludeSemantics: true,
      label: semanticLabel ?? displayName,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: FlareSizes.touchTarget,
            minHeight: FlareSizes.touchTarget,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    );
  }

  /// The name's first character, as the Vue `FlareAvatar` draws it ("Lab Bob"
  /// → "L", "群签到" → "群").
  static String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  /// Soft pastel identity — matches the reference app (avatarPastelForKey): a
  /// tinted surface + dark initials reads more premium than a saturated solid
  /// and stays legible in both themes. Returns (background, foreground).
  /// 身份色板来自 token 真源(`colors.avatarTint.*`),四端同值**并且有暗色**。
  /// 原来是六组写死的浅色:暗色下头像会当作一块浅色马卡龙糊在深色表面上。
  /// 顺序是契约的一部分(按种子哈希取模选色),按真源里的插入序。
  static (Color, Color) seedTint(String seed, FlareColors colors) {
    final pairs = <(Color, Color)>[
      (colors.avatarTintBlueBg, colors.avatarTintBlueFg),
      (colors.avatarTintPurpleBg, colors.avatarTintPurpleFg),
      (colors.avatarTintPinkBg, colors.avatarTintPinkFg),
      (colors.avatarTintGreenBg, colors.avatarTintGreenFg),
      (colors.avatarTintAmberBg, colors.avatarTintAmberFg),
      (colors.avatarTintSlateBg, colors.avatarTintSlateFg),
    ];
    return pairs[flareAvatarTintIndex(seed)];
  }
}

/// The avatar's picture over its tint: [localPath], else the
/// [FlareAvatarCache] copy of [url], else [url]; [initials] only on failure.
class _AvatarPicture extends StatefulWidget {
  const _AvatarPicture({
    required this.url,
    required this.localPath,
    required this.size,
    required this.initials,
  });

  final String url;
  final String localPath;
  final double size;
  final Widget initials;

  @override
  State<_AvatarPicture> createState() => _AvatarPictureState();
}

class _AvatarPictureState extends State<_AvatarPicture> {
  /// What is drawn; null (tint only) until the first source is known.
  ({String url, String path})? _shown;

  @override
  void initState() {
    super.initState();
    _pick();
  }

  @override
  void didUpdateWidget(_AvatarPicture old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.localPath != widget.localPath) _pick();
  }

  void _pick() {
    final url = widget.url;
    final resolver = FlareAvatarCache.resolver;
    final web = RegExp(r'^https?://', caseSensitive: false).hasMatch(url);
    if (widget.localPath.isNotEmpty || resolver == null || !web) {
      _shown = (url: url, path: widget.localPath);
      return;
    }
    final known = FlareAvatarCache._known(url);
    if (known != null) {
      _shown = (url: url, path: known);
      return;
    }
    // Until the copy is found the previous picture (or the bare tint) stays.
    FlareAvatarCache._resolve(url, resolver).then((path) {
      if (!mounted || widget.url != url || widget.localPath.isNotEmpty) return;
      setState(() => _shown = (url: url, path: path));
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.expand();
    final px =
        (widget.size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1))
            .round();
    Widget picture(ImageProvider? provider, Widget fallback) => provider == null
        ? fallback
        : Image(
            // shortcut: `fit` keeps a non-square picture's shape but decodes its
            // short side under px (slightly soft); add a cover policy if that shows.
            image: ResizeImage(
              provider,
              width: px,
              height: px,
              policy: ResizeImagePolicy.fit,
            ),
            fit: BoxFit.cover,
            // No frameBuilder: while loading the tint shows through, and a new
            // source keeps the last frame instead of dropping to a placeholder.
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback,
          );
    return picture(
      flareMediaImageProvider(shown.path, allowLocalFile: true),
      picture(flareMediaImageProvider(shown.url), widget.initials),
    );
  }
}

/// The palette slot for [seed], the Vue kit's `avatarTint`
/// (`shared/avatar-tint.ts`) to the bit, so one name is one colour on every
/// kit: JS `hash = code + ((hash << 5) - hash)` over the seed's code points
/// (each one's first UTF-16 unit), the shift on `ToInt32(hash)` while the sum
/// stays a double; a blank seed hashes `"user"`; slot `abs(hash) % 6`.
int flareAvatarTintIndex(String seed) {
  var hash = 0.0;
  for (final rune in (seed.trim().isEmpty ? 'user' : seed).runes) {
    final unit = rune > 0xFFFF ? 0xD800 + ((rune - 0x10000) >> 10) : rune;
    final int32 = (hash.truncate() & 0xFFFFFFFF).toSigned(32);
    hash = unit + (((int32 << 5) & 0xFFFFFFFF).toSigned(32) - hash);
  }
  return (hash.abs() % 6).toInt();
}

/// Maps a presence to its token colour. Public so rows/cards can drive a
/// [FlarePresenceDot] with the same semantics as the avatar.
Color flarePresenceColor(FlareColors colors, FlarePresence presence) {
  switch (presence) {
    case FlarePresence.online:
      return colors.success;
    case FlarePresence.busy:
      return colors.error;
    case FlarePresence.away:
      return colors.warning;
    case FlarePresence.offline:
      return colors.textTertiary;
  }
}
