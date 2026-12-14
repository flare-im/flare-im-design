import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// flareMePage against spec/me-page-vectors.json (the Vue, SwiftUI and Compose
/// kits read the same file), and the 我 page FlareProfilePanel draws from it.
final Map<String, dynamic> _table =
    jsonDecode(File('../../spec/me-page-vectors.json').readAsStringSync())
        as Map<String, dynamic>;

final _cases = (_table['cases'] as List).cast<Map<String, dynamic>>();

Map<String, String> _strings(Object? raw) =>
    raw == null ? const {} : (raw as Map).cast<String, String>();

FlareMePage _page(Map<String, dynamic> v) => flareMePage(
  FlareMeMenu.fromJson((v['menu'] as Map).cast<String, Object?>()),
  labels: _strings(v['labels']),
  summaries: _strings(v['summaries']),
  strings: v['locale'] == 'en' ? flareStringsEnglish : const FlareStrings(),
  appStrings: v['locale'] == 'en' ? FlareAppStrings.enUS : FlareAppStrings.zhCN,
);

void _expectRow(FlareSettingsItem? got, Map<String, dynamic> want) {
  expect(got, isNotNull, reason: want['key'] as String);
  expect(got!.key, want['key']);
  expect(got.label, want['label'], reason: want['key'] as String);
  expect(got.icon, want['icon'], reason: want['key'] as String);
  expect(got.detail, want['detail'], reason: want['key'] as String);
  expect(got.tag, want['tag'], reason: want['key'] as String);
  expect(got.kind, FlareSettingKind.navigation);
}

FlareMePage _caseNamed(String id) =>
    _page(_cases.firstWhere((v) => v['id'] == id));

Widget _panel(
  FlareMePage page, {
  List<String>? picked,
  VoidCallback? onAll,
  double textScale = 1,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: SingleChildScrollView(
        child: FlareProfilePanel(
          user: const FlareUserProfile(id: 'u', name: '林夏'),
          services: page.services,
          onAllServices: onAll,
          sections: [
            FlareSettingsSection(items: page.records),
            FlareSettingsSection(items: [?page.settings]),
          ],
          onEntry: (item) => picked?.add(item.key),
        ),
      ),
    ),
  ),
);

void main() {
  group('flareMePage', () {
    test('reads every case', () => expect(_cases, isNotEmpty));
    for (final v in _cases) {
      test(v['id'] as String, () {
        final page = _page(v);
        final expected = v['expect'] as Map<String, dynamic>;
        final services = expected['services'] as Map<String, dynamic>?;
        if (services == null) {
          expect(page.services, isNull);
        } else {
          final got = page.services!;
          expect(got.heading, services['heading']);
          expect(got.all, services['all']);
          final items = (services['items'] as List)
              .cast<Map<String, dynamic>>();
          expect(got.items, hasLength(items.length));
          for (var i = 0; i < items.length; i += 1) {
            _expectRow(got.items[i], items[i]);
          }
        }
        final records = (expected['records'] as List)
            .cast<Map<String, dynamic>>();
        expect(page.records, hasLength(records.length));
        for (var i = 0; i < records.length; i += 1) {
          _expectRow(page.records[i], records[i]);
        }
        final settings = expected['settings'] as Map<String, dynamic>?;
        if (settings == null) {
          expect(page.settings, isNull);
        } else {
          _expectRow(page.settings, settings);
        }
      });
    }

    test('the 全部服务 catalog keeps every service in the SDK order', () {
      final services = _caseNamed('five-services-first-four').services!;
      expect(services.catalog.map((item) => item.label), [
        '钱包',
        '日程',
        '投票',
        '实名认证',
        '任务中心',
      ]);
      expect(services.catalog.every((item) => item.detail == null), isTrue);
    });

    test('the kit copy is the vector copy in both languages', () {
      final copy = _table['copy'] as Map<String, dynamic>;
      for (final (lang, s, app) in [
        ('zh', const FlareStrings(), FlareAppStrings.zhCN),
        ('en', flareStringsEnglish, FlareAppStrings.enUS),
      ]) {
        final c = (copy[lang] as Map).cast<String, String>();
        expect(app.meMyMoments, c['moments'], reason: lang);
        expect(s.meMenuReports, c['reports'], reason: lang);
        expect(s.meMenuInvite, c['invite'], reason: lang);
        expect(s.meMenuSettings, c['settings'], reason: lang);
        expect(s.meMenuPluginFallback, c['pluginFallback'], reason: lang);
        expect(s.pluginUpgradeBadge, c['upgrade'], reason: lang);
        expect(app.meServicesHeading, c['servicesHeading'], reason: lang);
        expect(app.meAllServices, c['allServices'], reason: lang);
      }
    });
  });

  group('the 我 page draws it', () {
    testWidgets('no services: no heading, no link, settings last', (
      tester,
    ) async {
      final picked = <String>[];
      await tester.pumpWidget(
        _panel(_caseNamed('no-services'), picked: picked),
      );
      expect(find.text('常用服务'), findsNothing);
      expect(find.text('全部服务'), findsNothing);
      final labels = [
        for (final row in tester.widgetList<FlareSettingsRow>(
          find.byType(FlareSettingsRow),
        ))
          row.item.label,
      ];
      expect(labels, ['我的动态', '我的举报', '我的邀请', '设置']);
      await tester.tap(find.text('设置'));
      expect(picked, ['settings']);
    });

    testWidgets('one service is a row with its own name and no balance', (
      tester,
    ) async {
      final picked = <String>[];
      await tester.pumpWidget(
        _panel(_caseNamed('one-service-direct-no-summary'), picked: picked),
      );
      expect(find.text('常用服务'), findsNothing);
      expect(find.text('全部服务'), findsNothing);
      expect(find.text('¥12.00'), findsNothing);
      await tester.tap(find.text('钱包'));
      expect(picked, ['plugin:plugin.wallet.entry']);
    });

    testWidgets('five services: the heading, the link and four tiles in a '
        'row', (tester) async {
      final picked = <String>[];
      var all = 0;
      await tester.pumpWidget(
        _panel(
          _caseNamed('five-services-first-four'),
          picked: picked,
          onAll: () => all++,
        ),
      );
      expect(find.text('常用服务'), findsOneWidget);
      expect(find.text('任务中心'), findsNothing);
      final y = tester.getCenter(find.text('钱包')).dy;
      expect(tester.getCenter(find.text('日程')).dy, y);
      expect(tester.getCenter(find.text('投票')).dy, y);
      expect(tester.getCenter(find.text('实名认证')).dy, y);
      expect(
        tester.getCenter(find.text('日程')).dx,
        greaterThan(tester.getCenter(find.text('钱包')).dx),
      );
      await tester.tap(find.text('投票'));
      await tester.tap(find.text('全部服务'));
      expect(picked, ['plugin:plugin.vote.entry']);
      expect(all, 1);
    });

    testWidgets('at accessibility text sizes the tiles stack as rows', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(_caseNamed('five-services-first-four'), textScale: 2),
      );
      final wallet = tester.getCenter(find.text('钱包'));
      final schedule = tester.getCenter(find.text('日程'));
      expect(schedule.dy, greaterThan(wallet.dy));
      expect(
        find.ancestor(
          of: find.text('钱包'),
          matching: find.byType(FlareSettingsRow),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a service tile is one button named by the service and its '
        'tag', (tester) async {
      final handle = tester.ensureSemantics();
      const services = FlareMeServices(
        heading: true,
        all: true,
        items: [
          FlareSettingsItem(key: 'a', label: '钱包', icon: 'wallet'),
          FlareSettingsItem(key: 'b', label: '投票', icon: 'poll', tag: '需更新'),
        ],
        catalog: [],
      );
      await tester.pumpWidget(_panel(const FlareMePage(services: services)));
      final node = tester.getSemantics(find.bySemanticsLabel('投票, 需更新'));
      expect(node, isSemantics(isButton: true, hasTapAction: true));
      expect(node.rect.height, greaterThanOrEqualTo(FlareSizes.touchTarget));
      handle.dispose();
    });
  });
}
