import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The emoji panel's recent row against spec/emoji-recent-vectors.json (the
/// Vue, SwiftUI and Compose kits read the same file).
final Map<String, dynamic> _table =
    jsonDecode(File('../../spec/emoji-recent-vectors.json').readAsStringSync())
        as Map<String, dynamic>;

List<String> _keys(Object? raw) => (raw as List).cast<String>();

void main() {
  test('the cap is the table max', () {
    expect(flareEmojiRecentMax, _table['max']);
  });
  final cases = (_table['cases'] as List).cast<Map<String, dynamic>>();
  final visible = (_table['visibleCases'] as List).cast<Map<String, dynamic>>();
  test('the table has its cases', () {
    expect(cases, hasLength(5));
    expect(visible, hasLength(2));
  });
  for (final v in cases) {
    test('record ${v['id']}', () {
      expect(
        flareRecordEmojiUse(_keys(v['recent']), v['key'] as String),
        _keys(v['expected']),
      );
    });
  }
  for (final v in visible) {
    test('visible ${v['id']}', () {
      expect(
        flareVisibleRecentEmoji(_keys(v['recent']), _keys(v['available'])),
        _keys(v['expected']),
      );
    });
  }
}
