import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/flare_im_ui.dart';

void main() {
  test('Unicode and literal query highlighting preserves original text', () {
    for (final pair in [
      ('İX', 'x'),
      ('a.b[a.b', 'a.b'),
      ('👋HELLO', 'hello'),
      ('abc', '  '),
    ]) {
      final spans = FlareSearchResults.highlightSpans(
        pair.$1,
        pair.$2,
        baseColor: Colors.black,
        matchColor: Colors.blue,
      );
      expect(spans.map((s) => s.text).join(), pair.$1);
    }
    final spans = FlareSearchResults.highlightSpans(
      'İX',
      'x',
      baseColor: Colors.black,
      matchColor: Colors.blue,
    );
    expect(
      spans.where((s) => s.style?.fontWeight == FontWeight.w600).single.text,
      'X',
    );
  });
  testWidgets(
    'filter change dims stale results, retries the submitted criteria, fits large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const original = FlareSearchCriteria(query: '11', filterId: 'all');
      var snapshot = const FlareSearchSnapshot(
        criteria: original,
        state: FlareSearchState.success,
        groups: [
          FlareSearchResultGroup(
            kind: FlareSearchResultKind.message,
            label: '消息',
            items: [
              FlareSearchResultItem(
                id: '1',
                kind: FlareSearchResultKind.message,
                title: '旧文本结果',
              ),
            ],
          ),
        ],
      );
      final requests = <FlareSearchCriteria>[];
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return FlareSearchPanel(
                      snapshot: snapshot,
                      filters: const {'all': '全部', 'file': '文件'},
                      onSearch: requests.add,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('旧文本结果'), findsOneWidget);
      await tester.tap(find.text('文件'));
      await tester.pump();
      expect(
        requests.single,
        const FlareSearchCriteria(query: '11', filterId: 'file'),
      );
      // Vue: the last results stay, dimmed, while the next search runs, so
      // the list never blanks; the field shows it is searching.
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.text('旧文本结果'),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        0.6,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      update(
        () => snapshot = FlareSearchSnapshot(
          criteria: requests.last,
          state: FlareSearchState.failure,
          error: '连接中断，请重试',
        ),
      );
      await tester.pump();
      // A failed search hides the stale list and offers 重试.
      expect(find.text('旧文本结果'), findsNothing);
      await tester.tap(find.text(const FlareStrings().retry));
      await tester.pump();
      expect(requests.length, 2);
      expect(requests.first, requests.last);
      update(
        () => snapshot = FlareSearchSnapshot(
          criteria: requests.last,
          state: FlareSearchState.success,
          groups: const [
            FlareSearchResultGroup(
              kind: FlareSearchResultKind.message,
              label: '文件',
              items: [
                FlareSearchResultItem(
                  id: 'f',
                  kind: FlareSearchResultKind.message,
                  title: '报告11.pdf',
                ),
              ],
            ),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('旧文本结果'), findsNothing);
      expect(find.byType(FlareSearchResults), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  // A search that takes a limit and returns no count can say a group is
  // truncated (hasMore) but not by how much: the row is the plain "查看更多", and
  // the counted row is kept for a known total, which wins when both are given.
  testWidgets(
    'a truncated group offers a countless more row, a counted one when the total is known',
    (tester) async {
      final viewed = <FlareSearchResultKind>[];
      const item = FlareSearchResultItem(
        id: 'u1',
        kind: FlareSearchResultKind.contact,
        title: '周屿',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareSearchResults(
              query: '周',
              onViewAll: viewed.add,
              groups: const [
                FlareSearchResultGroup(
                  kind: FlareSearchResultKind.contact,
                  label: '联系人',
                  items: [item],
                  hasMore: true,
                ),
                FlareSearchResultGroup(
                  kind: FlareSearchResultKind.group,
                  label: '群聊',
                  items: [item],
                  total: 9,
                  hasMore: true,
                ),
                FlareSearchResultGroup(
                  kind: FlareSearchResultKind.message,
                  label: '聊天记录',
                  items: [item],
                ),
              ],
            ),
          ),
        ),
      );
      const strings = FlareStrings();
      expect(find.text(strings.searchViewMore), findsOneWidget);
      expect(find.text(strings.viewAll(9)), findsOneWidget);
      await tester.tap(find.text(strings.searchViewMore));
      expect(viewed, [FlareSearchResultKind.contact]);
    },
  );

  // spec/global-search-layout-vectors.json: the lookup row closes the page,
  // under the results or under the empty text, and only a tap on it reaches
  // the host; a service row shows its icon, not an avatar.
  testWidgets('the lookup row comes last, also under the empty text', (
    tester,
  ) async {
    var lookups = 0;
    Widget page(List<FlareSearchResultGroup> groups) => MaterialApp(
      home: Scaffold(
        body: FlareSearchResults(
          query: '钱',
          groups: groups,
          emptyText: '只搜索了本机内容',
          onLookup: () => lookups++,
        ),
      ),
    );
    await tester.pumpWidget(
      page(const [
        FlareSearchResultGroup(
          kind: FlareSearchResultKind.service,
          label: '服务',
          items: [
            FlareSearchResultItem(
              id: 's1',
              kind: FlareSearchResultKind.service,
              title: '零钱',
              icon: 'wallet',
            ),
          ],
        ),
      ]),
    );
    final lookup = find.text(FlareAppStrings.zhCN.searchLookupRemote);
    expect(
      tester.getTopLeft(lookup).dy,
      greaterThan(tester.getTopLeft(find.text('零钱')).dy),
    );
    expect(find.byType(FlareAvatar), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is FlareIcon && w.name == 'wallet'),
      findsOneWidget,
    );
    expect(lookups, 0);
    await tester.tap(lookup);
    expect(lookups, 1);

    await tester.pumpWidget(page(const []));
    expect(find.text('只搜索了本机内容'), findsOneWidget);
    expect(
      tester.getTopLeft(lookup).dy,
      greaterThan(tester.getTopLeft(find.text('只搜索了本机内容')).dy),
    );
  });

  group('page layout', () {
    FlareSearchSnapshot results(int count, {String query = 'a'}) =>
        FlareSearchSnapshot(
          criteria: FlareSearchCriteria(query: query, filterId: 'all'),
          state: FlareSearchState.success,
          groups: [
            FlareSearchResultGroup(
              kind: FlareSearchResultKind.message,
              label: '消息',
              items: [
                for (var i = 0; i < count; i++)
                  FlareSearchResultItem(
                    id: 'm$i',
                    kind: FlareSearchResultKind.message,
                    title: '结果 $i',
                  ),
              ],
            ),
          ],
        );

    testWidgets('the field stays put and only the results scroll', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareSearchPanel(
              layout: FlareSearchPanelLayout.page,
              snapshot: results(60),
              filters: const {'all': '全部', 'text': '文本'},
              onSearch: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(FlareSearchBar));
      final before = tester.getRect(find.text('结果 3')).top;
      await tester.drag(find.text('结果 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(FlareSearchBar)), field);
      expect(
        tester.getRect(find.text('结果 3')).top,
        lessThan(before - 200),
        reason: 'the results scrolled under the fixed field',
      );
      expect(find.text('结果 0').hitTestable(), findsNothing);
      // Result rows run edge to edge: the panel adds no gutter of its own.
      expect(tester.getRect(find.byType(FlareSearchResults)).width, 402);
    });

    testWidgets('autofocus puts the caret in the field', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareSearchPanel(
              autofocus: true,
              layout: FlareSearchPanelLayout.page,
              snapshot: const FlareSearchSnapshot(
                criteria: FlareSearchCriteria(query: '', filterId: 'all'),
                state: FlareSearchState.idle,
              ),
              filters: const {'all': '全部'},
              onSearch: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isTrue);
    });

    testWidgets('no autofocus leaves the field alone', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareSearchPanel(
              snapshot: const FlareSearchSnapshot(
                criteria: FlareSearchCriteria(query: '', filterId: 'all'),
                state: FlareSearchState.idle,
              ),
              filters: const {'all': '全部'},
              onSearch: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isFalse);
    });
  });

  testWidgets('no results says so in the strings table language', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FlareStringsScope(
          strings: flareStringsEnglish,
          child: Scaffold(
            body: FlareSearchResults(groups: [], query: 'zzz'),
          ),
        ),
      ),
    );
    expect(find.text(flareStringsEnglish.noResults), findsOneWidget);
    expect(find.text('未找到结果'), findsNothing);
  });
}
