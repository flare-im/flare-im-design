import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_stroke_glyph.dart';

/// The semantic icon names exposed by [FlareIcon], in canonical order.
///
/// Kept in lock-step with the cross-platform icon-library contract so every
/// platform ships the same fixed vocabulary of glyphs.
const List<String> flareIconNames = <String>[
  'search',
  'send',
  'more',
  'back',
  'close',
  'check',
  'add',
  'remove',
  'edit',
  'delete',
  'heart',
  'comment',
  'chats',
  'moments',
  'share',
  'camera',
  'image',
  'location',
  'mic',
  'phone',
  'video',
  'settings',
  'person',
  'people',
  'person-add',
  'star',
  'download',
  'link',
  'emoji',
  'file',
  'folder',
  'notification',
  'mute',
  'copy',
  'forward',
  'reply',
  'refresh',
  'chevron-down',
  'chevron-right',
  'arrow-down',
  'warning',
  'info',
  'success',
  'error',
  'calendar',
  'clock',
  'eye',
  'eye-off',
  'lock',
  'qr',
  'block',
  'tag',
  'announcement',
  'theme',
  'language',
  'devices',
  'logout',
  'pin',
  'poll',
  'recall',
  'unpin',
  'merge-forward',
  'multi-select',
  'quote',
  'reaction',
  'translate',
  'mention',
  'read',
  'mark',
  'rich-text',
  'attachment',
  'mark-unread',
  'archive',
  'unarchive',
  'clear-history',
  'mic-off',
  'camera-off',
  'speaker',
  'speaker-off',
  'end-call',
  'switch-camera',
  'screen-share',
  'play',
  'pause',
  'expand',
  'collapse',
  'zoom-in',
  'zoom-out',
  'rotate',
  'group',
  'admin',
  'remove-member',
  'transfer-owner',
  'silence',
  'report',
  // My report records (the 我的举报 row); `report` is the flag that files one.
  'reports',
  'chevron-up',
  'chevron-left',
  'keyboard',
  'mini-app',
  'pin-self',
  'diagnostics',
  'card',
  'id',
  'join-request',
  'storage',
  // Kit-drawn glyphs: concepts no icon library has.
  'red-packet',
  // The generic plugin glyph: a plugin's "+" tile whose icon is not a registry
  // name falls back to it.
  'plugin',
  // The location picker's "use current location" key: a crosshair, not the
  // map pin `location` draws.
  'locate',
  // The wallet entry of the 我 page (the red packet plugin's account entry).
  'wallet',
  'scan',
  'flashlight',
  'chart',
  'gift',
  // Prototype-fidelity glyphs (Lucide names in ICON-LIBRARY.md).
  'images',
  'key',
  'sliders',
  'help',
  'tags',
  'compose',
  'cloud-off',
  'message-circle-plus',
  'globe',
  'flag',
  'user-round',
  'smile',
  'list-filter',
  'pencil-line',
  'layers',
  'list-tree',
  'calendar-check',
  'circle',
  'sun',
  'receipt',
  'waveform',
];

/// The registry name an icon [name] from data (a plugin, the SDK, host
/// configuration) draws: the name trimmed when it is in [flareIconNames]; null
/// for an empty name (no icon); any other name → `plugin`, the neutral
/// extension glyph — never a question mark, never a blank, never the name as
/// text. A debug build says so once per name on the console.
String? flareIconNameOrFallback(String? name) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  if (flareIconNames.contains(trimmed)) return trimmed;
  assert(() {
    if (_flareIconWarned.add(trimmed)) {
      debugPrint(
        'FlareIcon: "$trimmed" is not one of the ${flareIconNames.length} '
        'semantic icon names; drawing the plugin glyph.',
      );
    }
    return true;
  }());
  return 'plugin';
}

/// Names already warned about, so a name in a rebuilt list warns once.
final Set<String> _flareIconWarned = <String>{};

/// A cross-platform icon rendered from a fixed semantic [name].
///
/// The name goes through [flareIconNameOrFallback]: an unknown name draws the
/// `plugin` glyph (and says so once on the debug console), an empty name draws
/// nothing. When [color] is omitted the icon uses the kit's secondary text
/// colour for the current brightness.
class FlareIcon extends StatelessWidget {
  const FlareIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
    this.filled = false,
  }) : _themed = false;

  /// Inherit the enclosing control's icon size and tint, including disabled states.
  const FlareIcon.themed(
    this.name, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.filled = false,
  }) : _themed = true;

  final bool _themed;

  /// One of the semantic names in [flareIconNames].
  final String name;

  /// Rendered glyph size in logical pixels.
  final double? size;

  /// Optional override colour; defaults to the token secondary text colour.
  final Color? color;

  /// The icon's own accessible name. Leave it null for a decorative icon inside
  /// an already-labelled control: it stays out of the semantics tree instead of
  /// being announced on top of that label.
  final String? semanticLabel;

  /// Use the foreground fill of the corresponding solid Vue variant.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final resolved = flareIconNameOrFallback(name);
    if (resolved == null) return const SizedBox.shrink();
    final tint =
        color ?? (_themed ? null : FlareColors.of(context).textSecondary);
    final theme = IconTheme.of(context);
    final ink = tint ?? theme.color!;
    final opacity = theme.opacity ?? 1;
    final glyph = Center(
      widthFactor: 1,
      heightFactor: 1,
      child: CustomPaint(
        size: Size.square(size ?? theme.size!),
        painter: FlareStrokeGlyph(
          resolved,
          opacity == 1 ? ink : ink.withValues(alpha: ink.a * opacity),
          filled: filled,
        ),
      ),
    );
    return semanticLabel == null
        ? glyph
        : Semantics(label: semanticLabel, child: glyph);
  }
}
