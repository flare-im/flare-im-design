import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/action_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The semantic icon registry: one fixed vocabulary, the same names in the same
// order on Vue / Flutter / SwiftUI / Compose, each name drawn by one glyph.
void main() {
  test('the registry holds 128 unique names, each with a glyph, in order', () {
    expect(flareIconNames, hasLength(128));
    expect(flareIconNames.toSet(), hasLength(128));
    // Stable positions precede the scanner controls added to all four kits.
    expect(flareIconNames.sublist(108, 114), [
      'locate',
      'wallet',
      'scan',
      'flashlight',
      'chart',
      'gift',
    ]);
    expect(flareIconMap['chart'], Icons.bar_chart_outlined);
    expect(flareIconMap['gift'], Icons.card_giftcard_outlined);
    expect(flareIconMap['wallet'], Icons.account_balance_wallet_outlined);
    expect(flareIconMap.keys.toList(), flareIconNames);
    // The shared prefix of the contract order: chats and moments follow comment.
    expect(flareIconNames.sublist(0, 15), [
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
    ]);
  });

  test('the prototype-fidelity names follow gift, with their glyphs', () {
    const added = <String, IconData>{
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
    expect(flareIconNames.sublist(114), added.keys.toList());
    added.forEach(
      (name, glyph) => expect(flareIconMap[name], glyph, reason: name),
    );
  });

  testWidgets('FlareIcon leans the pin to the trailing edge', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FlareIcon('pin'))),
    );
    final rotation = tester.widget<Transform>(
      find
          .ancestor(
            of: find.byIcon(Icons.push_pin_outlined),
            matching: find.byType(Transform),
          )
          .first,
    );
    expect(rotation.transform.getRotation().entry(0, 1), isNot(0));
  });

  test('removed names are gone', () {
    for (final name in ['heart-filled', 'bookmark']) {
      expect(flareIconNames, isNot(contains(name)));
      expect(flareIconMap.containsKey(name), isFalse);
    }
  });

  test('remapped names draw their new glyph', () {
    // An x-circle reads as cancel; error is the exclamation circle.
    expect(flareIconMap['error'], Icons.error_outline);
    // The outlined paper plane the composer's send key draws.
    expect(flareIconMap['send'], Icons.send_outlined);
  });

  test('the 41 added names, in contract order, and their glyphs', () {
    const added = <String, IconData>{
      'recall': Icons.undo_outlined,
      'unpin': Icons.push_pin,
      'merge-forward': Icons.merge_outlined,
      'multi-select': Icons.checklist_outlined,
      'quote': Icons.format_quote_outlined,
      // D4: a plain smiley, like smile.
      'reaction': Icons.sentiment_satisfied_outlined,
      'translate': Icons.translate_outlined,
      'mention': Icons.alternate_email_outlined,
      'read': Icons.done_all_outlined,
      // D4: the flag is report's; mark is a bookmark with a plus, unlike
      // pin-self's plain bookmark.
      'mark': Icons.bookmark_add_outlined,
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
      // D6: my report records, unlike the flag that files one.
      'reports': Icons.report_outlined,
      'chevron-up': Icons.expand_less_outlined,
      'chevron-left': Icons.chevron_left_outlined,
      'keyboard': Icons.keyboard_outlined,
      'mini-app': Icons.apps_outlined,
    };
    expect(added, hasLength(41));
    expect(flareIconNames.sublist(59, 100), added.keys.toList());
    added.forEach(
      (name, glyph) => expect(flareIconMap[name], glyph, reason: name),
    );
  });

  test('concepts drawn under another name got their own, and their glyphs', () {
    const added = <String, IconData>{
      'pin-self': Icons.bookmark_border,
      'diagnostics': Icons.bug_report_outlined,
      'card': Icons.contact_page_outlined,
      'id': Icons.tag,
      'join-request': Icons.move_to_inbox_outlined,
      'storage': Icons.storage_outlined,
    };
    expect(flareIconNames.sublist(100, 106), added.keys.toList());
    added.forEach(
      (name, glyph) => expect(flareIconMap[name], glyph, reason: name),
    );
  });

  test("red-packet is the kit's own glyph, from its icon font", () {
    expect(flareIconNames[106], 'red-packet');
    final glyph = flareIconMap['red-packet']!;
    expect(glyph, flareKitRedPacket);
    expect(glyph.fontFamily, 'FlareKitIcons');
    expect(glyph.fontPackage, 'flare_im_design');
    expect(flareIconGlyph('red-packet'), glyph);
  });

  test(
    "rich-text is Lucide Type from the kit's icon font, not Material title",
    () {
      final glyph = flareIconMap['rich-text']!;
      expect(glyph, flareKitRichText);
      expect(glyph, isNot(Icons.title));
      expect(glyph.codePoint, 0xE001);
      expect(glyph.fontFamily, 'FlareKitIcons');
      expect(glyph.fontPackage, 'flare_im_design');
    },
  );

  test('plugin, the generic plugin glyph, comes before locate', () {
    expect(flareIconNames[107], 'plugin');
    expect(flareIconMap['plugin'], Icons.extension_outlined);
    expect(flareIconGlyph('plugin'), Icons.extension_outlined);
  });

  test('locate, the picker\'s current-location key, precedes wallet', () {
    expect(flareIconNames[108], 'locate');
    expect(flareIconMap['locate'], Icons.my_location_outlined);
    expect(flareIconMap['locate'], isNot(flareIconMap['location']));
  });

  test('names that used to share a glyph now draw different ones', () {
    IconData glyph(String name) => flareIconMap[name]!;
    expect(glyph('unpin'), isNot(glyph('pin')));
    expect(glyph('recall'), isNot(glyph('reply')));
    expect(glyph('remove-member'), isNot(glyph('logout')));
    expect(glyph('transfer-owner'), isNot(glyph('star')));
    expect(glyph('silence'), isNot(glyph('mute')));
    expect(glyph('silence'), isNot(glyph('notification')));
    // Each concept below was drawn under the second name, which means something else.
    expect(glyph('pin-self'), isNot(glyph('pin')));
    expect(glyph('card'), isNot(glyph('person')));
    expect(glyph('id'), isNot(glyph('info')));
    expect(glyph('id'), isNot(glyph('tag')));
    expect(glyph('join-request'), isNot(glyph('person-add')));
    expect(glyph('join-request'), isNot(glyph('notification')));
    expect(glyph('storage'), isNot(glyph('folder')));
    expect(glyph('diagnostics'), isNot(glyph('info')));
    expect(glyph('error'), isNot(Icons.cancel_outlined));
  });

  test('header action ids resolve to the glyph of the name they stand for', () {
    expect(flareActionIcon('audioCall'), flareActionIcon('phone'));
    expect(flareActionIcon('videoCall'), flareActionIcon('video'));
    expect(flareActionIcon('addMember'), flareActionIcon('person-add'));
    expect(flareActionIcon('details'), flareActionIcon('info'));
    for (final id in ['audioCall', 'videoCall', 'addMember', 'details']) {
      expect(flareActionIcon(id), isNotNull, reason: id);
    }
    expect(flareActionIcon('no-such-action'), isNull);
  });

  test(
    'a registry lookup draws the name, an unknown name the plugin glyph',
    () {
      for (final name in flareIconNames) {
        expect(flareIconGlyph(name), flareIconMap[name], reason: name);
      }
      expect(flareIconGlyph('no-such-icon'), flareIconMap['plugin']);
      expect(flareIconGlyph(''), flareIconMap['plugin']);
    },
  );

  testWidgets('FlareIcon draws the registry glyph for a new name', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FlareIcon('end-call'))),
    );
    expect(find.byIcon(Icons.call_end_outlined), findsOneWidget);
  });
}
