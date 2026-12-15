import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'message_entry_fixture.dart';

part 'plugin_view_interactions.dart';
part 'plugin_view_rules.dart';
part 'message_entry_cases.dart';

/// PluginView v2, PluginForm and PluginDetailSheet against the shared
/// spec/plugin-view-vectors.json (the Vue, SwiftUI and Compose kits read the
/// same file).
final Map<String, dynamic> vectors =
    jsonDecode(
          File(
            '${Directory.current.path}/../../spec/plugin-view-vectors.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;
final int nowMs = vectors['nowMs'] as int;
final Map<String, dynamic> users = vectors['users'] as Map<String, dynamic>;
final List<Map<String, dynamic>> views = [
  for (final v in vectors['views'] as List) v as Map<String, dynamic>,
];

Map<String, Object?> viewJson(String id) =>
    (views.firstWhere((v) => v['id'] == id)['view'] as Map)
        .cast<String, Object?>();
FlarePluginViewModel viewOf(String id) =>
    FlarePluginViewModel.fromJson(viewJson(id));

/// The vectors' users without their avatar URLs: the test binding answers
/// every HTTP request with 400.
FlarePluginUser? resolveUser(String id) {
  final user = users[id] as Map<String, dynamic>?;
  return user == null ? null : FlarePluginUser(name: user['name'] as String);
}

const zh = FlareStrings();

Widget host(Widget child) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(child: Center(child: child)),
  ),
);

List<FlarePluginInput> formInputs() => [
  for (final i in (vectors['form'] as Map)['inputs'] as List)
    FlarePluginInput.fromJson((i as Map).cast<String, Object?>())!,
];

/// The views this kit draws: every one but the Vue console's tables
/// (rules.rows); a rows block elsewhere is a page's list (plugin_page_test).
bool drawnHere(Map<String, dynamic> vector) =>
    !((vector['expect'] as Map)['blocks'] as List).any(
      (b) => (b as Map)['kind'] == 'rows',
    );

/// The kit tag's ink of a tone (rules.badge), in the light theme.
Color toneInk(String tone) => switch (tone) {
  'info' => FlareColors.light.infoText,
  'success' => FlareColors.light.successText,
  'warning' => FlareColors.light.warningText,
  'danger' => FlareColors.light.errorText,
  _ => FlareColors.light.textSecondary,
};

/// The words and the ink of the tag under [scope].
(String, Color?) tagOf(WidgetTester tester, Finder scope) {
  final text = tester.widget<Text>(
    find.descendant(of: scope, matching: find.byType(Text)),
  );
  return (text.data!, text.style?.color);
}

/// The option indices a choices block draws as chosen: the ticked boxes of
/// an interactive multiple choice, the check marks otherwise.
List<int> shownOptions(WidgetTester tester, FlarePluginChoicesBlock choices) {
  final multi =
      choices.multiple &&
      find
          .byKey(const ValueKey('flare-plugin-choices-submit'))
          .evaluate()
          .isNotEmpty;
  bool ticked(int index) {
    final row = find.byKey(ValueKey('flare-plugin-option-$index'));
    if (!multi) {
      return find
          .descendant(
            of: row,
            matching: find.byKey(const ValueKey('flare-plugin-option-check')),
          )
          .evaluate()
          .isNotEmpty;
    }
    final box = tester.widget<Container>(
      find.descendant(of: row, matching: find.byType(Container)).first,
    );
    return (box.decoration as BoxDecoration).color != null;
  }

  return [
    for (final o in choices.options)
      if (ticked(o.index)) o.index,
  ];
}

/// Whether option [index] takes a tap.
bool optionTappable(WidgetTester tester, int index) => find
    .descendant(
      of: find.byKey(ValueKey('flare-plugin-option-$index')),
      matching: find.byType(InkWell),
    )
    .evaluate()
    .isNotEmpty;

/// Texts under a finder, in order.
List<String> textsIn(WidgetTester tester, Finder scope) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: scope, matching: find.byType(Text)),
  ))
    t.data ?? t.textSpan?.toPlainText() ?? '',
];

void main() {
  setUp(() => flarePluginNowMs = () => nowMs);
  tearDown(
    () => flarePluginNowMs = () => DateTime.now().millisecondsSinceEpoch,
  );

  _pluginRules();
  _staticMessageEntryTests();
  _pluginInteractionTests();

  testWidgets(
    'names people from a late answer, or the id\'s last 4 characters',
    (tester) async {
      await tester.pumpWidget(
        host(
          FlarePluginView(
            view: viewOf('task'),
            resolveUser: (id) async =>
                id == 'u_bob0002' ? const FlarePluginUser(name: 'Bobby') : null,
          ),
        ),
      );
      expect(
        tester
            .widget<FlareAvatar>(
              find.byKey(const ValueKey('flare-plugin-person-u_dave9876')),
            )
            .displayName,
        '9876',
      );
      await tester.pump();
      expect(
        tester
            .widget<FlareAvatar>(
              find.byKey(const ValueKey('flare-plugin-person-u_bob0002')),
            )
            .displayName,
        'Bobby',
      );
    },
  );

  testWidgets(
    'counts down every second in the last hour and stops when closed',
    (tester) async {
      var now = nowMs;
      flarePluginNowMs = () => now;
      final view = FlarePluginViewModel.fromJson({
        'available': true,
        'title': 't',
        'fields': <Object?>[],
        'actions': <Object?>[],
        'blocks': [
          {'kind': 'time', 'atMs': nowMs + 3600000 + 30000, 'countdown': true},
        ],
      });
      await tester.pumpWidget(host(FlarePluginView(view: view)));
      String countdown() => tester
          .widget<Text>(find.byKey(const ValueKey('flare-plugin-countdown')))
          .data!;
      expect(countdown(), '剩余 1 小时');
      now += 60000;
      await tester.pump(const Duration(seconds: 60));
      expect(countdown(), '剩余 59:30');
      now += 1000;
      await tester.pump(const Duration(seconds: 1));
      expect(countdown(), '剩余 59:29');
      now += 3569000;
      await tester.pump(const Duration(seconds: 1));
      expect(countdown(), '已截止');
      await tester.pump(const Duration(minutes: 5));
      expect(countdown(), '已截止');
    },
  );

  testWidgets('expands collapsed text', (tester) async {
    await tester.pumpWidget(
      host(FlarePluginView(view: viewOf('announcement'))),
    );
    expect(find.text('展开'), findsOneWidget);
    await tester.tap(find.text('展开'));
    await tester.pump();
    expect(find.text('收起'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('flare-plugin-text')))
          .maxLines,
      isNull,
    );
  });

  testWidgets('pads an embedded view with the sheet insets only when asked', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(FlarePluginView(view: viewOf('task'), embedded: true)),
    );
    expect(
      find.byKey(const ValueKey('flare-plugin-inset-sheet')),
      findsNothing,
    );
    await tester.pumpWidget(
      host(
        FlarePluginView(
          view: viewOf('task'),
          embedded: true,
          inset: FlarePluginViewInset.sheet,
        ),
      ),
    );
    final inset = tester.widget<Padding>(
      find.byKey(const ValueKey('flare-plugin-inset-sheet')),
    );
    expect(
      inset.padding,
      const EdgeInsets.fromLTRB(
        FlareSizes.spacingLg,
        FlareSizes.spacingMd,
        FlareSizes.spacingLg,
        FlareSizes.spacingXl,
      ),
    );
    // A card shell kept in a sheet: the insets go around it, and the shell
    // keeps its own padding.
    await tester.pumpWidget(
      host(
        FlarePluginView(
          view: viewOf('task'),
          inset: FlarePluginViewInset.sheet,
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('flare-plugin-inset-sheet')),
        matching: find.byKey(const ValueKey('flare-plugin-card')),
      ),
      findsOneWidget,
    );
  });

  test('inset paddings follow the table (insets)', () {
    double side(Object? token) => switch (token) {
      'md' => FlareSizes.spacingMd,
      'lg' => FlareSizes.spacingLg,
      'xl' => FlareSizes.spacingXl,
      null => 0,
      _ => throw ArgumentError('$token'),
    };
    final table = (vectors['insets'] as Map).cast<String, Object?>();
    expect(table.keys.toSet(), {
      for (final v in FlarePluginViewInset.values) v.name,
    });
    for (final value in FlarePluginViewInset.values) {
      final sides = (table[value.name] as Map).cast<String, Object?>();
      expect(
        flarePluginViewInsetPadding(value),
        EdgeInsets.fromLTRB(
          side(sides['sides']),
          side(sides['top']),
          side(sides['sides']),
          side(sides['bottom']),
        ),
        reason: value.name,
      );
    }
  });

  testWidgets(
    'keeps the inset on an unavailable view, embedded (its title as a line) '
    'or in its shell',
    (tester) async {
      for (final inset in [
        FlarePluginViewInset.sheet,
        FlarePluginViewInset.sheetTop,
      ]) {
        await tester.pumpWidget(
          host(
            FlarePluginView(
              view: viewOf('unavailable'),
              embedded: true,
              inset: inset,
            ),
          ),
        );
        final padding = find.byKey(
          ValueKey('flare-plugin-inset-${inset.name}'),
        );
        expect(
          tester.widget<Padding>(padding).padding,
          flarePluginViewInsetPadding(inset),
        );
        final line = find.descendant(
          of: padding,
          matching: find.byKey(
            const ValueKey('flare-plugin-unavailable-title'),
          ),
        );
        expect(tester.widget<Text>(line).data, '投票（已失效）');
        expect(find.text('投票'), findsNothing, reason: 'no actions');

        // A host that keeps the shell for an unavailable view.
        await tester.pumpWidget(
          host(FlarePluginView(view: viewOf('unavailable'), inset: inset)),
        );
        expect(
          find.descendant(
            of: find.byKey(ValueKey('flare-plugin-inset-${inset.name}')),
            matching: find.byKey(const ValueKey('flare-plugin-card')),
          ),
          findsOneWidget,
        );
      }
      // An available embedded view has no such line.
      await tester.pumpWidget(
        host(FlarePluginView(view: viewOf('task'), embedded: true)),
      );
      expect(
        find.byKey(const ValueKey('flare-plugin-unavailable-title')),
        findsNothing,
      );
    },
  );

  group('view details key (detailKey)', () {
    for (final scenario in [
      for (final c in vectors['detailKey'] as List)
        if (((c as Map)['platforms'] as List).contains('flutter'))
          c.cast<String, Object?>(),
    ]) {
      testWidgets(scenario['name'] as String, (tester) async {
        final json = {...viewJson(scenario['view'] as String)};
        if (scenario['detail'] case final bool detail) json['detail'] = detail;
        var opened = 0;
        await tester.pumpWidget(
          host(
            FlarePluginView(
              view: FlarePluginViewModel.fromJson(json),
              embedded: scenario['embedded'] as bool? ?? false,
              busy: scenario['busy'] as bool? ?? false,
              busyActionId: scenario['busyActionId'] as String?,
              resolveUser: resolveUser,
              onAction: (_, _) {},
              onOpenDetail: scenario['handler'] == false
                  ? null
                  : () => opened += 1,
            ),
          ),
        );
        final expected = (scenario['expect'] as Map).cast<String, Object?>();
        final key = find.byKey(FlarePluginView.detailKey);
        final fact = expected['key'] as Map?;
        expect(key, fact == null ? findsNothing : findsOneWidget);
        if (fact != null) {
          final button = tester.widget<FlareButton>(key);
          expect(button.label, fact['label']);
          expect(button.disabled, !(fact['enabled'] as bool));
          expect(button.variant, FlareButtonVariant.quiet);
          expect(button.size, FlareControlSize.sm);
          expect(button.block, isFalse);
          expect(button.appearance, FlareButtonAppearance.text);
          // The key shares the footer, or sits in the header without actions.
          final view = FlarePluginViewModel.fromJson(json);
          for (final action in view.actions) {
            expect(
              tester
                  .getRect(key)
                  .overlaps(
                    tester.getRect(
                      find.byKey(ValueKey('flare-plugin-action-${action.id}')),
                    ),
                  ),
              isFalse,
            );
          }
        }
        if (expected.containsKey('seeAll')) {
          final seeAll = expected['seeAll'] as String?;
          if (seeAll == null) {
            expect(find.textContaining('查看全部'), findsNothing);
          } else {
            expect(find.text(seeAll), findsOneWidget);
          }
        }
        if (expected['opens'] == true) {
          await tester.tap(key);
          expect(opened, 1);
        }
      });
    }
  });

  testWidgets('drops the shell when embedded and shows the icon otherwise', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(FlarePluginView(view: viewOf('task'), icon: 'poll')),
    );
    expect(find.byKey(const ValueKey('flare-plugin-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('flare-plugin-icon')), findsOneWidget);
    await tester.pumpWidget(
      host(FlarePluginView(view: viewOf('task'), embedded: true)),
    );
    expect(find.byKey(const ValueKey('flare-plugin-card')), findsNothing);
    expect(find.text('整理 Q4 需求文档'), findsNothing);
  });

  testWidgets('keeps the card within the card width token and the parent', (
    tester,
  ) async {
    for (final width in [240.0, 600.0]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: FlarePluginView(view: viewOf('announcement')),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey('flare-plugin-card'))).width,
        width < FlareSizes.componentRichCardWidth
            ? width
            : FlareSizes.componentRichCardWidth,
      );
    }
  });

  group('FlarePluginDetailSheet', () {
    testWidgets('loading, error with retry, then the embedded detail view', (
      tester,
    ) async {
      var retries = 0;
      Widget sheet({
        bool loading = false,
        String? error,
        FlarePluginViewModel? view,
      }) => host(
        FlarePluginDetailSheet(
          title: '周末读书会报名',
          loading: loading,
          error: error,
          view: view,
          resolveUser: resolveUser,
          onRetry: () => retries += 1,
        ),
      );
      await tester.pumpWidget(sheet(loading: true));
      expect(find.byKey(FlarePluginDetailSheet.loadingKey), findsOneWidget);
      await tester.pumpWidget(sheet(error: '加载失败，请稍后再试'));
      expect(find.byKey(FlarePluginDetailSheet.errorKey), findsOneWidget);
      expect(find.text('加载失败，请稍后再试'), findsOneWidget);
      await tester.tap(find.text('重试'));
      expect(retries, 1);
      await tester.pumpWidget(sheet(view: viewOf('solitaire-more')));
      expect(find.byType(FlarePluginView), findsOneWidget);
      expect(
        tester.widget<FlarePluginView>(find.byType(FlarePluginView)).embedded,
        isTrue,
      );
      expect(find.text('《三体》'), findsOneWidget);
    });

    testWidgets(
      'hands the action error, form errors, members and settle token to the embedded view',
      (tester) async {
        const members = [FlarePluginMember(userId: 'u_alice01', name: 'Alice')];
        const errors = [
          FlarePluginFormError(
            input: 'line',
            issue: FlarePluginFormIssue.duplicateItem,
          ),
        ];
        await tester.pumpWidget(
          host(
            FlarePluginDetailSheet(
              view: viewOf('solitaire-more'),
              busyActionId: 'join',
              actionError: '提交失败',
              formErrors: errors,
              members: members,
              settleToken: 3,
            ),
          ),
        );
        final view = tester.widget<FlarePluginView>(
          find.byType(FlarePluginView),
        );
        expect(view.busyActionId, 'join');
        expect(view.error, '提交失败');
        expect(view.formErrors, errors);
        expect(view.members, members);
        expect(view.settleToken, 3);
        // The action's failure shows inside the sheet; it stays loaded.
        expect(find.text('提交失败'), findsOneWidget);
        expect(find.byKey(FlarePluginDetailSheet.errorKey), findsNothing);
      },
    );
  });

  group('FlarePluginDetailSheet paging (detailPaging)', () {
    for (final c in vectors['detailPaging'] as List) {
      final scenario = c as Map<String, dynamic>;
      testWidgets(scenario['name'] as String, (tester) async {
        final pages = <String>[];
        final base = viewJson(scenario['view'] as String);
        FlarePluginViewModel viewWith(Object? cursor) =>
            FlarePluginViewModel.fromJson({
              ...base,
              if (cursor != null) 'nextCursor': cursor,
            });
        var view = viewWith(scenario['nextCursor']);
        var loadingMore = scenario['loadingMore'] as bool;
        String? actionError;
        late StateSetter rebuild;
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return FlarePluginDetailSheet(
                  view: view,
                  loadingMore: loadingMore,
                  actionError: actionError,
                  onLoadMore: pages.add,
                );
              },
            ),
          ),
        );
        final key = find.byKey(FlarePluginDetailSheet.loadMoreKey);
        void check(Map<String, dynamic> fact, int before) {
          if (fact['loadMore'] != null) {
            expect(
              key.evaluate().isNotEmpty,
              fact['loadMore'],
              reason: 'load more shown',
            );
          }
          if (fact['enabled'] != null) {
            expect(
              tester.widget<FlareButton>(key).disabled,
              !(fact['enabled'] as bool),
            );
          }
          if (fact['spinning'] != null) {
            expect(tester.widget<FlareButton>(key).loading, fact['spinning']);
          }
          if (fact.containsKey('emit')) {
            final emit = fact['emit'];
            expect(pages.sublist(before), emit == null ? isEmpty : [emit]);
          }
        }

        final initial = Map<String, dynamic>.of(
          scenario['expect'] as Map<String, dynamic>,
        );
        final initialEmit = initial.remove('emit');
        check(initial, 0);
        if ((scenario['expect'] as Map).containsKey('emit')) {
          await tester.ensureVisible(key);
          await tester.tap(key, warnIfMissed: false);
          await tester.pump();
          expect(pages, initialEmit == null ? isEmpty : [initialEmit]);
        }
        for (final st in (scenario['steps'] as List?) ?? const []) {
          final step = st as Map<String, dynamic>;
          final before = pages.length;
          if (step['tap'] == true) {
            await tester.ensureVisible(key);
            await tester.tap(key, warnIfMissed: false);
            await tester.pump();
          }
          final hostStep = step['host'] as Map<String, dynamic>?;
          if (hostStep != null) {
            rebuild(() {
              if (hostStep.containsKey('nextCursor'))
                view = viewWith(hostStep['nextCursor']);
              if (hostStep['actionError'] != null)
                actionError = hostStep['actionError'] as String;
              if (hostStep['loadingMore'] != null)
                loadingMore = hostStep['loadingMore'] as bool;
            });
            await tester.pump();
          }
          check(step, before);
        }
      });
    }

    testWidgets('a settle forgets the asked page, so it can be asked again', (
      tester,
    ) async {
      final pages = <String>[];
      var settle = 0;
      late StateSetter rebuild;
      final view = FlarePluginViewModel.fromJson({
        ...viewJson('solitaire-more'),
        'nextCursor': 'page-2',
      });
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return FlarePluginDetailSheet(
                view: view,
                settleToken: settle,
                onLoadMore: pages.add,
              );
            },
          ),
        ),
      );
      final key = find.byKey(FlarePluginDetailSheet.loadMoreKey);
      await tester.ensureVisible(key);
      await tester.tap(key);
      await tester.pump();
      expect(tester.widget<FlareButton>(key).disabled, isTrue);
      rebuild(() => settle += 1);
      await tester.pump();
      expect(tester.widget<FlareButton>(key).disabled, isFalse);
      await tester.ensureVisible(key);
      await tester.tap(key);
      await tester.pump();
      expect(pages, ['page-2', 'page-2']);
    });
  });

  test('only an upgrade placeholder asks for the update status', () {
    expect(
      const FlarePluginViewModel(
        available: false,
        title: '看板',
        unavailableReason: FlarePluginUnavailableReason.upgradeRequired,
        minBuild: 41020,
      ).upgradeFloor,
      41020,
    );
    expect(
      const FlarePluginViewModel(
        available: false,
        title: '看板',
        unavailableReason: FlarePluginUnavailableReason.upgradeRequired,
      ).upgradeFloor,
      0,
    );
    expect(
      const FlarePluginViewModel(
        available: false,
        title: '',
        unavailableReason: FlarePluginUnavailableReason.disabled,
        minBuild: 41020,
      ).upgradeFloor,
      isNull,
    );
  });
}
