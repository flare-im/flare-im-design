import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// spec/restore-screen-vectors.json, read as the other kits read it.

void main() {
  final spec =
      jsonDecode(
            File('../../spec/restore-screen-vectors.json').readAsStringSync(),
          )
          as Map<String, Object?>;

  T byName<T extends Enum>(List<T> values, Object? name) =>
      values.firstWhere((value) => value.name == name);

  test('slowAfterMs is the kit constant', () {
    expect(flareRestoreSlowAfter.inMilliseconds, spec['slowAfterMs']);
  });

  for (final raw in spec['cases']! as List) {
    final item = raw as Map<String, Object?>;
    final expected = item['expected']! as Map<String, Object?>;
    test(item['id']! as String, () {
      final screen = flareResolveRestoreScreen(
        byName(FlareRestoreState.values, item['state']),
        Duration(milliseconds: item['elapsedMs']! as int),
      );
      expect(screen.kind.name, expected['screen']);
      expect(screen.status?.name, expected['status']);
      expect(screen.action?.name, expected['action']);
    });
  }

  final copy = spec['copy']! as Map<String, Object?>;
  for (final (language, app, kit) in [
    ('zh', FlareAppStrings.zhCN, const FlareStrings()),
    ('en', FlareAppStrings.enUS, flareStringsEnglish),
  ]) {
    test('the $language copy is the app and kit copy', () {
      final table = copy[language]! as Map<String, Object?>;
      for (final status in FlareRestoreStatus.values) {
        expect(flareRestoreStatusText(status, app), table[status.name]);
      }
      expect(kit.retry, table['retry']);
      expect(app.restoreSignInAgain, table['signIn']);
    });
  }
}
