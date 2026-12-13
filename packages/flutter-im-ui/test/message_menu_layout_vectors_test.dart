import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// layoutMessageMenu against spec/message-menu-layout-vectors.json (the Vue,
/// SwiftUI and Compose kits read the same file).
final Map<String, dynamic> _table =
    jsonDecode(
          File(
            '../../spec/message-menu-layout-vectors.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

List<String> _ids(Object? raw) => (raw as List).cast<String>();

void main() {
  final cases = (_table['cases'] as List).cast<Map<String, dynamic>>();
  test('the table has its eleven cases', () => expect(cases, hasLength(11)));
  for (final v in cases) {
    test(v['id'], () {
      final got = layoutMessageMenu(_ids(v['actions']));
      final expected = v['expected'] as Map<String, dynamic>;
      expect(got.quick, _ids(expected['quick']), reason: 'quick');
      expect(got.list, _ids(expected['list']), reason: 'list');
      expect(got.danger, _ids(expected['danger']), reason: 'danger');
    });
  }
}
