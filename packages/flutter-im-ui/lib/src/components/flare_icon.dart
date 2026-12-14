import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// The 128 semantic icon names exposed by [FlareIcon], in canonical order.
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
  // Kit-drawn glyphs (fonts/FlareKitIcons.ttf): concepts no icon library has.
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
];

/// Maps each semantic name in [flareIconNames] to the closest Material glyph.
///
/// Outlined variants are preferred where a good one exists, matching the
/// kit's light, considered visual language; otherwise a filled glyph is used.
/// `unpin` is the one deliberate filled glyph: Material has no slashed pin, so
/// the filled pin stands apart from the outlined `pin`.
const Map<String, IconData> flareIconMap = <String, IconData>{
  'search': Icons.search,
  'send': Icons.send_outlined,
  'more': Icons.more_horiz,
  'back': Icons.arrow_back,
  'close': Icons.close,
  'check': Icons.check,
  'add': Icons.add,
  'remove': Icons.remove,
  'edit': Icons.edit_outlined,
  'delete': Icons.delete_outline,
  'heart': Icons.favorite_border,
  'comment': Icons.chat_bubble_outline,
  'chats': Icons.forum_outlined,
  'moments': Icons.explore_outlined,
  'share': Icons.share_outlined,
  'camera': Icons.photo_camera_outlined,
  'image': Icons.image_outlined,
  'location': Icons.location_on_outlined,
  'mic': Icons.mic_none_outlined,
  'phone': Icons.phone_outlined,
  'video': Icons.videocam_outlined,
  'settings': Icons.settings_outlined,
  'person': Icons.person_outline,
  'people': Icons.people_outline,
  'person-add': Icons.person_add_alt_1_outlined,
  'star': Icons.star_border,
  'download': Icons.download_outlined,
  'link': Icons.link,
  'emoji': Icons.emoji_emotions_outlined,
  'file': Icons.insert_drive_file_outlined,
  'folder': Icons.folder_outlined,
  'notification': Icons.notifications_outlined,
  'mute': Icons.notifications_off_outlined,
  'copy': Icons.copy_outlined,
  'forward': Icons.forward,
  'reply': Icons.reply,
  'refresh': Icons.refresh,
  'chevron-down': Icons.keyboard_arrow_down,
  'chevron-right': Icons.chevron_right,
  'arrow-down': Icons.arrow_downward,
  'warning': Icons.warning_amber_outlined,
  'info': Icons.info_outline,
  'success': Icons.check_circle_outline,
  'error': Icons.error_outline,
  'calendar': Icons.calendar_today_outlined,
  'clock': Icons.access_time,
  'eye': Icons.visibility_outlined,
  'eye-off': Icons.visibility_off_outlined,
  'lock': Icons.lock_outline,
  'qr': Icons.qr_code,
  'block': Icons.block,
  'tag': Icons.label_outline,
  'announcement': Icons.campaign_outlined,
  'theme': Icons.dark_mode_outlined,
  'language': Icons.language,
  'devices': Icons.devices_outlined,
  'logout': Icons.logout,
  'pin': Icons.push_pin_outlined,
  'poll': Icons.poll_outlined,
  'recall': Icons.undo_outlined,
  'unpin': Icons.push_pin,
  'merge-forward': Icons.merge_outlined,
  'multi-select': Icons.checklist_outlined,
  'quote': Icons.format_quote_outlined,
  'reaction': Icons.sentiment_satisfied_outlined,
  'translate': Icons.translate_outlined,
  'mention': Icons.alternate_email_outlined,
  'read': Icons.done_all_outlined,
  'mark': Icons.bookmark_add_outlined,
  // Web uses a single T glyph for the rich-composer toggle. `text_format`
  // renders as an underlined A, which made the Flutter footer look like a
  // font-color action instead of the same rich-text entry point.
  'rich-text': flareKitRichText,
  'attachment': Icons.attach_file_outlined,
  'mark-unread': Icons.mark_chat_unread_outlined,
  'archive': Icons.archive_outlined,
  'unarchive': Icons.unarchive_outlined,
  'clear-history': Icons.delete_sweep_outlined,
  'mic-off': Icons.mic_off_outlined,
  'camera-off': Icons.videocam_off_outlined,
  'speaker': Icons.volume_up_outlined,
  'speaker-off': Icons.volume_off_outlined,
  'end-call': Icons.call_end_outlined,
  'switch-camera': Icons.cameraswitch_outlined,
  'screen-share': Icons.screen_share_outlined,
  'play': Icons.play_arrow_outlined,
  'pause': Icons.pause_outlined,
  'expand': Icons.open_in_full_outlined,
  'collapse': Icons.close_fullscreen_outlined,
  'zoom-in': Icons.zoom_in_outlined,
  'zoom-out': Icons.zoom_out_outlined,
  'rotate': Icons.rotate_right_outlined,
  'group': Icons.groups_outlined,
  'admin': Icons.admin_panel_settings_outlined,
  'remove-member': Icons.person_remove_outlined,
  'transfer-owner': Icons.key_outlined,
  'silence': Icons.comments_disabled_outlined,
  'report': Icons.flag_outlined,
  'reports': Icons.report_outlined,
  'chevron-up': Icons.expand_less_outlined,
  'chevron-left': Icons.chevron_left_outlined,
  'keyboard': Icons.keyboard_outlined,
  'mini-app': Icons.apps_outlined,
  // Round 9: concepts every kit drew under a name that meant something else.
  'pin-self': Icons.bookmark_border,
  'diagnostics': Icons.bug_report_outlined,
  'card': Icons.contact_page_outlined,
  'id': Icons.tag,
  'join-request': Icons.move_to_inbox_outlined,
  'storage': Icons.storage_outlined,
  'red-packet': flareKitRedPacket,
  'plugin': Icons.extension_outlined,
  'locate': Icons.my_location_outlined,
  'wallet': Icons.account_balance_wallet_outlined,
  'scan': Icons.qr_code_scanner,
  'flashlight': Icons.flashlight_on_outlined,
  'chart': Icons.bar_chart_outlined,
  'gift': Icons.card_giftcard_outlined,
  'images': Icons.photo_library_outlined,
  'key': Icons.key_outlined,
  'sliders': Icons.tune,
  'help': Icons.help_outline,
  'tags': Icons.sell_outlined,
  'compose': Icons.edit_square,
  'cloud-off': Icons.cloud_off_outlined,
  'message-circle-plus': Icons.add_comment_outlined,
  'globe': Icons.language,
  'flag': Icons.flag_outlined,
  'user-round': Icons.person_outline,
  'smile': Icons.sentiment_satisfied_outlined,
  'list-filter': Icons.filter_list,
  'pencil-line': Icons.border_color_outlined,
};

/// The red packet as a line glyph — the card's small envelope (rounded body,
/// flap curve, solid seal) — from the kit's own icon font,
/// `fonts/FlareKitIcons.ttf` (`scripts/build-icon-font.mjs`). It is ordinary
/// [IconData], so it takes the tint wherever a name resolves to a glyph.
const IconData flareKitRedPacket = IconData(
  0xE000,
  fontFamily: 'FlareKitIcons',
  fontPackage: 'flare_im_design',
);

/// The rich-text key's "T" — Lucide `Type`, the same geometry the Vue,
/// SwiftUI and Compose kits draw (top bar 4 to 20 turning down to 7, stem
/// 4 to 20, foot 9 to 15) — from the kit's icon font. Material's `title` is a
/// different letterform, so the format key would look unlike the other kits.
const IconData flareKitRichText = IconData(
  0xE001,
  fontFamily: 'FlareKitIcons',
  fontPackage: 'flare_im_design',
);

/// The registry name an icon [name] from data (a plugin, the SDK, host
/// configuration) draws: the name trimmed when it is in [flareIconNames]; null
/// for an empty name (no icon); any other name → `plugin`, the neutral
/// extension glyph — never a question mark, never a blank, never the name as
/// text. A debug build says so once per name on the console.
String? flareIconNameOrFallback(String? name) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  if (flareIconMap.containsKey(trimmed)) return trimmed;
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
  });

  /// One of the semantic names in [flareIconNames].
  final String name;

  /// Rendered glyph size in logical pixels.
  final double size;

  /// Optional override colour; defaults to the token secondary text colour.
  final Color? color;

  /// The icon's own accessible name. Leave it null for a decorative icon inside
  /// an already-labelled control: it stays out of the semantics tree instead of
  /// being announced on top of that label.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolved = flareIconNameOrFallback(name);
    if (resolved == null) return const SizedBox.shrink();
    final icon = Icon(
      flareIconMap[resolved],
      size: size,
      color: color ?? FlareColors.of(context).textSecondary,
      semanticLabel: semanticLabel,
    );
    // Material's pin stands upright; the prototype's pin leans to the trailing edge.
    return resolved == 'pin'
        ? Transform.rotate(angle: math.pi / 4, child: icon)
        : icon;
  }
}
