import 'package:flare_im_design/src/generated/icon_glyphs.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/action_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

// The semantic icon registry: one fixed vocabulary, the same names in the same
// order on Vue / Flutter / SwiftUI / Compose, each name drawn by one glyph.
void main() {
  test('the registry holds 135 unique names, each with a glyph, in order', () {
    expect(flareIconNames, hasLength(135));
    expect(flareIconNames.toSet(), hasLength(135));
    // Stable positions precede the scanner controls added to all four kits.
    expect(flareIconNames.sublist(108, 114), [
      'locate',
      'wallet',
      'scan',
      'flashlight',
      'chart',
      'gift',
    ]);
    expect(flareGlyphPaths.keys, unorderedEquals(flareIconNames));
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

  test('the prototype-fidelity names follow gift', () {
    const added = <String>[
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
    expect(flareIconNames.sublist(114), added);
  });

  test('the pin leans 45 degrees to the trailing edge', () {
    final stem = flareGlyphPaths['pin']!(1).computeMetrics().first;
    final direction = stem.getTangentForOffset(0)!.vector;
    expect(direction.dx, closeTo(-0.707107, 1e-5));
    expect(direction.dy, closeTo(0.707107, 1e-5));
  });

  test('removed names are gone', () {
    for (final name in ['heart-filled', 'bookmark']) {
      expect(flareIconNames, isNot(contains(name)));
      expect(flareGlyphPaths.containsKey(name), isFalse);
    }
  });

  test('the 41 added names, in contract order', () {
    const added = <String>[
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
      'reports',
      'chevron-up',
      'chevron-left',
      'keyboard',
      'mini-app',
    ];
    expect(added, hasLength(41));
    expect(flareIconNames.sublist(59, 100), added);
  });

  test('concepts drawn under another name got their own', () {
    const added = <String>[
      'pin-self',
      'diagnostics',
      'card',
      'id',
      'join-request',
      'storage',
    ];
    expect(flareIconNames.sublist(100, 106), added);
  });

  test('red packet, plugin and locate precede wallet', () {
    expect(flareIconNames.sublist(106, 109), [
      'red-packet',
      'plugin',
      'locate',
    ]);
    expect(flareGlyphPaths['locate'], isNot(flareGlyphPaths['location']));
  });

  test('names that used to share a glyph now draw different ones', () {
    Path Function(double) glyph(String name) => flareGlyphPaths[name]!;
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
    expect(glyph('error'), isNot(glyph('close')));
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

  test('data names resolve before drawing', () {
    for (final name in flareIconNames) {
      expect(flareIconNameOrFallback(' $name '), name);
    }
    expect(flareIconNameOrFallback('no-such-icon'), 'plugin');
    expect(flareIconNameOrFallback(''), isNull);
  });

  testWidgets('FlareIcon draws the registry glyph for a new name', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FlareIcon('end-call'))),
    );
    expect(strokeGlyph('end-call'), findsOneWidget);
  });
}
