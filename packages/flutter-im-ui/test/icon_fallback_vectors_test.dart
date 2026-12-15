import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

/// flareIconNameOrFallback against spec/icon-fallback-vectors.json (the Vue,
/// SwiftUI and Compose kits read the same file).
final Map<String, dynamic> _table =
    jsonDecode(File('../../spec/icon-fallback-vectors.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  group('flareIconNameOrFallback', () {
    final cases = (_table['cases'] as List).cast<Map<String, dynamic>>();
    test('reads every case', () => expect(cases, isNotEmpty));
    for (final v in cases) {
      test('"${v['name']}"', () {
        expect(flareIconNameOrFallback(v['name'] as String), v['expect']);
      });
    }

    testWidgets('FlareIcon draws the plugin glyph for an unknown name, '
        'nothing for an empty one', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(children: [FlareIcon('coins-stack'), FlareIcon('')]),
          ),
        ),
      );
      expect(strokeGlyph('plugin'), findsOneWidget);
      expect(strokeGlyph('help'), findsNothing);
      expect(find.byType(Icon), findsNothing);
      final empty = find.byWidgetPredicate(
        (widget) => widget is FlareIcon && widget.name.isEmpty,
      );
      expect(tester.getSize(empty), Size.zero);
    });

    testWidgets('a settings row with an unknown icon draws the plugin glyph', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FlareSettingsList(
              sections: [
                FlareSettingsSection(
                  items: [
                    FlareSettingsItem(key: 'a', label: '积分', icon: 'coins'),
                    FlareSettingsItem(key: 'b', label: '钱包', icon: 'wallet'),
                    FlareSettingsItem(key: 'c', label: '空', icon: ' '),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(strokeGlyph('plugin'), findsOneWidget);
      expect(strokeGlyph('wallet'), findsOneWidget);
      expect(strokeGlyph('help'), findsNothing);
    });
  });
}
