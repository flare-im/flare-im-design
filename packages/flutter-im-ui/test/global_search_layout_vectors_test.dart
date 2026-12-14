import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// layoutGlobalSearch against spec/global-search-layout-vectors.json (the Vue,
/// SwiftUI and Compose kits read the same file).
final Map<String, dynamic> _table =
    jsonDecode(
          File(
            '../../spec/global-search-layout-vectors.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

List<String> _ids(Object? raw) => (raw as List).cast<String>();

void main() {
  test('the section order is the shared one', () {
    expect(_table['sectionOrder'], [
      for (final kind in FlareSearchSectionKind.values)
        if (kind != FlareSearchSectionKind.recentConversations) kind.name,
    ]);
  });

  final cases = (_table['cases'] as List).cast<Map<String, dynamic>>();
  test('the table has cases', () => expect(cases, isNotEmpty));
  for (final v in cases) {
    test(v['id'], () {
      final results = {
        for (final MapEntry(:key, :value)
            in (v['results'] as Map<String, dynamic>).entries)
          FlareSearchSectionKind.values.byName(key): _ids(value),
      };
      final got = layoutGlobalSearch(
        v['query'] as String,
        results,
        _ids(v['recentConversations']),
      );
      final want = v['expected'] as Map<String, dynamic>;
      expect(
        [
          for (final section in got.sections)
            {'kind': section.kind.name, 'ids': section.ids},
        ],
        [
          for (final section in (want['sections'] as List).cast<Map>())
            {'kind': section['kind'], 'ids': _ids(section['ids'])},
        ],
      );
      expect(got.quickAccess, want['quickAccess']);
      expect(got.lookup, want['lookup']);
      expect(got.localEmpty, want['localEmpty']);
    });
  }
}
