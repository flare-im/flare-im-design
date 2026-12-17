import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared notification check table
/// (`spec/notification-diagnostics-vectors.json`): the engine's diagnosis and
/// the host's actions in, the page's tone, level and rows out. The Vue kit runs
/// the same file.
void main() {
  final table =
      jsonDecode(
            File(
              '../../spec/notification-diagnostics-vectors.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  List<Map<String, dynamic>> rows(String key) =>
      (table[key] as List).cast<Map<String, dynamic>>();

  FlareReachDiagnosis diagnosisOf(Map<String, dynamic> raw) =>
      FlareReachDiagnosis(
        status: raw['status'] as String,
        level: raw['level'] as String,
        checks: [
          for (final check in (raw['checks'] as List).cast<Map>())
            FlareReachCheck(
              id: check['id'] as String,
              status: check['status'] as String,
              value: check['value'] as String?,
              action: check['action'] as String?,
            ),
        ],
      );

  test('statuses have the shared tones and icons', () {
    for (final row in rows('statuses')) {
      final status = row['status'] as String;
      expect(flareReachStatusTone(status)?.name, row['tone']);
      expect(flareReachStatusIcon(status), row['icon']);
    }
    expect(flareReachStatusTone('critical'), isNull);
  });

  test('levels', () {
    for (final row in rows('levels')) {
      expect(flareReachLevel(row['level'] as String?).name, row['expect']);
    }
  });

  test('texts', () {
    for (final row in rows('texts')) {
      expect(
        flareReachCheckText(
          row['id'] as String,
          row['status'] as String,
          row['value'] as String?,
        ).name,
        row['text'],
        reason: '$row',
      );
    }
  });

  for (final vector in rows('cases')) {
    test(vector['name'] as String, () {
      final model = flareNotificationDiagnostics(
        diagnosisOf(vector['diagnosis'] as Map<String, dynamic>),
        (vector['actions'] as List).cast<String>().toSet(),
      );
      final want = vector['expect'] as Map<String, dynamic>;
      expect(model.tone.name, want['tone']);
      expect(model.level.name, want['level']);
      expect([
        for (final row in model.rows)
          {
            'id': row.id,
            'tone': row.tone.name,
            'text': row.text.name,
            'action': row.action,
          },
      ], want['rows']);
    });
  }

  test('every text and level has words in both languages', () {
    for (final strings in const [FlareStrings(), flareStringsEnglish]) {
      for (final text in FlareNotificationDiagnosticsText.values) {
        expect(
          flareNotificationDiagnosticsTextLabel(text, strings),
          isNotEmpty,
        );
      }
      for (final level in FlareNotificationDiagnosticsLevel.values) {
        expect(
          flareNotificationDiagnosticsLevelLabel(level, strings),
          isNotEmpty,
        );
      }
      for (final id in flareReachCheckIds) {
        expect(flareReachCheckTitle(id, strings), isNotEmpty);
      }
      for (final action in flareReachActions) {
        expect(flareReachActionLabel(action, strings), isNotEmpty);
      }
    }
  });

  group('FlareNotificationDiagnostics', () {
    const diagnosis = FlareReachDiagnosis(
      status: 'fail',
      level: 'link',
      checks: [
        FlareReachCheck(
          id: 'notifications',
          status: 'fail',
          action: 'openNotificationSettings',
        ),
        FlareReachCheck(
          id: 'residentLink',
          status: 'warn',
          value: 'off',
          action: 'enableResidentLink',
        ),
        FlareReachCheck(id: 'link', status: 'ok', value: 'online'),
      ],
      catchUpAlerts: 3,
    );

    Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

    testWidgets('a row the host handles runs its action', (tester) async {
      final ran = <String>[];
      await pump(
        tester,
        FlareNotificationDiagnostics(
          diagnosis: diagnosis,
          actions: const {'openNotificationSettings'},
          onAction: ran.add,
        ),
      );
      expect(find.text('新消息由应用自己的连接提醒，应用要保持运行'), findsOneWidget);
      expect(find.text('已关闭，新消息不会弹出提醒'), findsOneWidget);
      await tester.tap(find.text('去设置'));
      expect(ran, ['openNotificationSettings']);
    });

    testWidgets('an action the host does not handle is not offered', (
      tester,
    ) async {
      final ran = <String>[];
      await pump(
        tester,
        FlareNotificationDiagnostics(
          diagnosis: diagnosis,
          actions: const {'openNotificationSettings'},
          onAction: ran.add,
        ),
      );
      expect(find.text('开启'), findsNothing);
      await tester.tap(find.text('已关闭，应用不在前台时收不到新消息'));
      expect(ran, isEmpty);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('本次启动后还没有'), findsOneWidget);
    });

    testWidgets('no diagnosis yet draws a skeleton', (tester) async {
      await pump(tester, const FlareNotificationDiagnostics(diagnosis: null));
      expect(find.byType(FlareSkeleton), findsOneWidget);
      expect(find.byType(FlareSettingsList), findsNothing);
    });

    testWidgets('a failed read offers retry', (tester) async {
      var retried = 0;
      await pump(
        tester,
        FlareNotificationDiagnostics(
          diagnosis: diagnosis,
          failed: true,
          onRetry: () => retried++,
        ),
      );
      expect(find.text('检测失败'), findsOneWidget);
      expect(find.byType(FlareSettingsList), findsNothing);
      await tester.tap(find.text('重试'));
      expect(retried, 1);
    });

    testWidgets('copy reports export and shows the answer', (tester) async {
      var exported = 0;
      await pump(
        tester,
        FlareNotificationDiagnostics(
          diagnosis: diagnosis,
          onExport: () => exported++,
        ),
      );
      await tester.tap(find.text('复制诊断信息'));
      expect(exported, 1);
      await pump(
        tester,
        FlareNotificationDiagnostics(
          diagnosis: diagnosis,
          exportOutcome: 'copied',
          onExport: () => exported++,
        ),
      );
      expect(find.text('诊断信息已复制'), findsOneWidget);
    });

    testWidgets('without an export handler there is no copy row', (
      tester,
    ) async {
      await pump(
        tester,
        const FlareNotificationDiagnostics(
          diagnosis: FlareReachDiagnosis(status: 'ok', level: 'push'),
        ),
      );
      expect(find.text('复制诊断信息'), findsNothing);
      expect(find.text('新消息由系统推送提醒'), findsOneWidget);
    });
  });
}
