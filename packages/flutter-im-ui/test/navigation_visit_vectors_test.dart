import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('root visits follow the shared vectors', () {
    final fixture =
        jsonDecode(
              File(
                '../../spec/navigation-visit-vectors.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    List<String> ids(Object? list) => (list as List).cast<String>();
    final cases = fixture['cases'] as List;
    expect(cases, isNotEmpty);
    for (final v in cases.cast<Map<String, dynamic>>()) {
      final expected = v['expected'] as Map<String, dynamic>;
      final visit = resolveNavigationVisit(
        ids(v['items']),
        v['active'] as String,
        ids(v['visited']),
      );
      expect(visit.active, expected['active'], reason: v['id'] as String);
      expect(
        visit.visited,
        ids(expected['visited']),
        reason: v['id'] as String,
      );
    }
  });
}
