import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/models/message_list_paging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';
import 'message_entry_fixture.dart';

/// The shared paging table (`spec/message-list-paging-vectors.json`): what the
/// two ends of the list draw, when the list asks for a page by itself, and what
/// the floating key at the bottom does. The four kits read the same table.
void main() {
  for (final reason in ['paging', 'hidden viewport', 'scrolling']) {
    testWidgets(
      'entry is consumed while $reason and never waits to scroll in',
      (tester) async {
        final controller = FlareMessageListController();
        addTearDown(controller.dispose);
        final rows = [for (var i = 0; i < 40; i++) entryRow('history $i')];
        final token = Object();
        final height = reason == 'hidden viewport' ? 0.0 : 320.0;
        await showEntry(
          tester,
          rows,
          controller: controller,
          newer: reason == 'paging',
          height: height,
        );
        await tester.pumpAndSettle();
        final drag = reason == 'scrolling'
            ? await tester.startGesture(
                tester.getCenter(find.byType(FlareMessageList)),
              )
            : null;
        await drag?.moveBy(const Offset(0, 60));
        await tester.pump();
        final anchor = controller.readingAnchor;
        final next = [...rows, entryRow('draft')];
        await showEntry(
          tester,
          next,
          controller: controller,
          token: token,
          height: height,
        );
        expect(entryLayers(tester), isEmpty);
        if (reason == 'paging') {
          expect(controller.readingAnchor, anchor);
        }
        await drag?.up();
        await tester.pumpAndSettle();
        await showEntry(tester, next, controller: controller, token: token);
        controller.scroll.jumpTo(0);
        await tester.pump();
        expect(entryLayers(tester), isEmpty);
        if (reason != 'paging') expect(controller.readingAnchor, isNull);
      },
    );
  }

  final table =
      jsonDecode(
            File(
              '../../spec/message-list-paging-vectors.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;

  FlareMessageListEnd end(Map<String, dynamic> raw) => FlareMessageListEnd(
    has: raw['has'] as bool,
    loading: raw['loading'] as bool,
    error: raw['error'] as String?,
    handled: raw['handled'] as bool,
  );

  test('the list asks within the distances the table names', () {
    final auto = table['autoRequest'] as Map<String, dynamic>;
    expect(auto['olderWithin'], flareMessageListOlderWithin);
    expect(auto['newerWithin'], flareMessageListNewerWithin);
    expect((table['edges'] as List).length, greaterThanOrEqualTo(11));
    expect((table['requests'] as List).length, greaterThanOrEqualTo(21));
    expect((table['jumpToLatest'] as List).length, greaterThanOrEqualTo(8));
  });

  for (final raw in (table['edges'] as List).cast<Map<String, dynamic>>()) {
    test('draws: ${raw['id']}', () {
      final expected = raw['expected'] as Map<String, dynamic>;
      expect(
        flareMessageListEdge(end(raw)),
        FlareMessageListEdge(
          spinner: expected['spinner'] as bool,
          error: expected['error'] as bool,
          button: expected['button'] as bool,
        ),
      );
    });
  }

  for (final raw in (table['requests'] as List).cast<Map<String, dynamic>>()) {
    test('asks: ${raw['id']}', () {
      final expected = raw['expected'] as Map<String, dynamic>;
      final wanted = flareMessageListRequests(
        fromTop: (raw['fromTop'] as num).toDouble(),
        fromBottom: (raw['fromBottom'] as num).toDouble(),
        older: end(raw['older'] as Map<String, dynamic>),
        newer: end(raw['newer'] as Map<String, dynamic>),
      );
      expect(
        (wanted.older, wanted.newer),
        (expected['older'] as bool, expected['newer'] as bool),
      );
    });
  }

  for (final raw
      in (table['jumpToLatest'] as List).cast<Map<String, dynamic>>()) {
    test('back to latest: ${raw['id']}', () {
      final expected = raw['expected'] as Map<String, dynamic>;
      final entry = flareMessageListLatestEntry(
        hasNewer: raw['hasNewer'] as bool,
        handled: raw['handled'] as bool,
        belowCount: raw['belowCount'] as int,
      );
      expect(
        (entry.shown, entry.count, entry.action?.name),
        (
          expected['shown'] as bool,
          expected['count'] as int,
          expected['action'] as String?,
        ),
      );
    });
  }

  final windows = ((table['windows'] as Map<String, dynamic>)['cases'] as List)
      .cast<Map<String, dynamic>>();
  test('the window table has its cases', () {
    expect(windows.length, greaterThanOrEqualTo(17));
  });
  for (final raw in windows) {
    test('window: ${raw['id']}', () {
      expect(
        flareMessageListWindowReplaced(
          (raw['previous'] as List).cast<String>(),
          (raw['next'] as List).cast<String>(),
          jumpRequested: raw['jumpRequested'] as bool? ?? false,
          hasNewer: raw['hasNewer'] as bool? ?? false,
          previousWindowId: raw['previousWindowId'] as String?,
          windowId: raw['windowId'] as String?,
        ),
        raw['expected'] as bool,
      );
    });
  }

  test('rows appended to a detached window are a newer page', () {
    const window = ['m1', 'm2', 'm3'];
    expect(
      flareMessageListNewerPage(window, [...window, 'm4'], wasDetached: true),
      isTrue,
    );
    expect(
      flareMessageListNewerPage(window, [...window, 'm4'], wasDetached: false),
      isFalse,
    );
    expect(
      flareMessageListNewerPage(window, ['m0', ...window], wasDetached: true),
      isFalse,
    );
    expect(
      flareMessageListNewerPage(window, [
        'x1',
        'x2',
        'x3',
        'x4',
      ], wasDetached: true),
      isFalse,
    );
  });

  group('the list', () {
    List<FlareMessageData> rows(int from, int to, {String sender = 'ann'}) => [
      for (var i = from; i <= to; i++)
        FlareMessageData(
          id: 'm$i',
          senderId: sender,
          senderName: sender,
          content: FlareTextContent('第 $i 条'),
          sentAtMs: 1736922600000 + i * 60000,
        ),
    ];
    const strings = FlareStrings();

    Widget host(Widget list) => MaterialApp(
      home: Scaffold(body: SizedBox(height: 400, child: list)),
    );

    for (final (panel, platform) in const [
      ('mention', TargetPlatform.android),
      ('mention', TargetPlatform.iOS),
    ]) {
      final ios = platform == TargetPlatform.iOS;
      final name = ios ? 'iOS $panel' : panel;
      testWidgets('$name search leaves paging inside the timeline', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = ios
            ? const Size(402, 874)
            : const Size(392, 880);
        if (ios) tester.view.padding = const FakeViewPadding(top: 62);
        addTearDown(tester.view.reset);
        var requests = 0;
        var last = 15;
        late StateSetter refresh;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              appBar: AppBar(),
              body: Column(
                children: [
                  Expanded(
                    child: StatefulBuilder(
                      builder: (_, rebuild) {
                        refresh = rebuild;
                        return FlareMessageList(
                          messages: rows(1, last),
                          currentUserId: 'me',
                          hasOlder: true,
                          onLoadOlder: () => requests++,
                        );
                      },
                    ),
                  ),
                  const FlareComposer(
                    mentionCandidates: [
                      FlareMentionCandidate(id: 'ann', name: 'Ann'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final older = find.text(strings.messageListLoadOlder);
        final timeline = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!;
        timeline.jumpTo(timeline.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(older.hitTestable(), findsOneWidget);
        final initial = tester.getTopLeft(find.text('第 1 条'));
        await tester.tap(strokeGlyph(panel));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FlareSearchBar));
        tester.view.viewInsets = FakeViewPadding(bottom: ios ? 335 : 349);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(tester.testTextInput.isVisible, isTrue);
        final dock = find.byType(
          panel == 'mention' ? FlareMentionPicker : FlareEmojiStickerPicker,
        );
        expect(tester.getBottomLeft(dock).dy, ios ? 539 : 531);
        final list = tester.getRect(find.byType(FlareMessageList));
        expect(list.height, ios ? 0 : inExclusiveRange(0, 48));
        expect(timeline.position.viewportDimension, list.height);
        expect(list.bottom, tester.getTopLeft(find.byType(FlareComposer)).dy);
        expect(older.hitTestable(), findsNothing);

        if (panel == 'mention') {
          tester.testTextInput.enterText('n');
          // A message arrives while search covers the first row.
          refresh(() => last++);
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel(strings.collapse));
          await tester.pumpAndSettle();
        }
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('第 1 条')), initial);
        expect(older.hitTestable(), findsOneWidget);
        await tester.tap(older);
        expect(requests, 1);
      });
    }

    testWidgets(
      'rapid taps ask for a detached window once, failure allows retry',
      (tester) async {
        var requests = 0;
        Future<void> show(String? error) => tester.pumpWidget(
          host(
            FlareMessageList(
              messages: rows(1, 30),
              currentUserId: 'me',
              hasNewer: true,
              newerError: error,
              onJumpToLatest: () => requests++,
            ),
          ),
        );
        await show(null);
        final key = find.byType(FlareScrollToLatest);
        await tester.tap(key);
        await tester.tap(key);
        expect(requests, 1);
        await show('offline');
        await tester.tap(key);
        expect(requests, 2);
      },
    );

    testWidgets('a detached window offers newer pages and the latest', (
      tester,
    ) async {
      final asked = <String>[];
      await tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, 30),
            currentUserId: 'me',
            hasNewer: true,
            onLoadNewer: () => asked.add('newer'),
            onJumpToLatest: () => asked.add('latest'),
          ),
        ),
      );
      await tester.tap(find.text(strings.messageListLoadNewer));
      await tester.tap(find.byType(FlareScrollToLatest));
      expect(asked, ['newer', 'latest']);
    });

    testWidgets('a list left at its defaults has no newer end and no key', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, 30),
            currentUserId: 'me',
            onLoadNewer: () {},
            onJumpToLatest: () {},
          ),
        ),
      );
      expect(find.text(strings.messageListLoadNewer), findsNothing);
      expect(find.byType(FlareScrollToLatest), findsNothing);
    });

    testWidgets('a detached window without a jump has no back-to-latest key', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, 30),
            currentUserId: 'me',
            hasNewer: true,
            onLoadNewer: () {},
          ),
        ),
      );
      expect(find.byType(FlareScrollToLatest), findsNothing);
    });

    testWidgets('a newer page loading shows a spinner, a failure a retry', (
      tester,
    ) async {
      var calls = 0;
      var loading = true;
      String? error = '加载失败';
      Future<void> render() => tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, 30),
            currentUserId: 'me',
            hasNewer: true,
            loadingNewer: loading,
            newerError: error,
            onLoadNewer: () => calls++,
          ),
        ),
      );
      await render();
      expect(find.text(strings.messageListLoadNewer), findsNothing);
      expect(find.text('加载失败'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      loading = false;
      await render();
      expect(find.text('加载失败'), findsOneWidget);
      await tester.tap(find.text(strings.messageListLoadNewer));
      expect(calls, 1);
    });

    testWidgets('a drag near the bottom of a detached window asks for newer', (
      tester,
    ) async {
      final asked = <String>[];
      await tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, 30),
            currentUserId: 'me',
            hasNewer: true,
            hasOlder: true,
            onLoadNewer: () => asked.add('newer'),
            onLoadOlder: () => asked.add('older'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(asked, ['newer']);
    });

    testWidgets(
      'a window that does not overflow asks for older pages by itself',
      (tester) async {
        // `fill`: rows that fit the viewport cannot be dragged at all under
        // clamping physics, so without the list asking they never grow.
        final asked = <String>[];
        var messages = rows(29, 30);
        var loading = false;
        Future<void> render() => tester.pumpWidget(
          host(
            FlareMessageList(
              messages: messages,
              currentUserId: 'me',
              hasOlder: true,
              loadingOlder: loading,
              onLoadOlder: () => asked.add('older'),
            ),
          ),
        );
        await render();
        await tester.pumpAndSettle();
        expect(asked, ['older']);
        // A page that brings no rows does not ask again.
        loading = true;
        await render();
        loading = false;
        await render();
        await tester.pumpAndSettle();
        expect(asked, ['older']);
        // One that lands and still fits asks for the next.
        messages = rows(28, 30);
        await render();
        await tester.pumpAndSettle();
        expect(asked, ['older', 'older']);
      },
    );

    Future<void> syncPage(
      WidgetTester tester,
      int last, {
      required bool attached,
      FlareMessageListController? controller,
      VoidCallback? onLoadNewer,
    }) async {
      await tester.pumpWidget(
        host(
          FlareMessageList(
            messages: rows(1, last),
            currentUserId: 'me',
            controller: controller,
            followInitialSync: true,
            hasNewer: !attached,
            onLoadNewer: onLoadNewer,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final first in [0, 12]) {
      testWidgets('initial sync follows the latest from $first cached rows', (
        tester,
      ) async {
        final controller = FlareMessageListController();
        addTearDown(controller.dispose);
        await syncPage(
          tester,
          first,
          attached: first == 0,
          controller: controller,
        );
        await syncPage(tester, 24, attached: false, controller: controller);
        expect(controller.scroll.position.extentBefore, 0);
        await syncPage(tester, 36, attached: true, controller: controller);
        expect(controller.scroll.position.extentBefore, 0);
        expect(find.text('第 36 条').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('paging by hand takes precedence over initial sync', (
      tester,
    ) async {
      var requests = 0;
      await syncPage(
        tester,
        30,
        attached: false,
        onLoadNewer: () => requests++,
      );
      final reading = find.text('第 30 条');
      final y = tester.getTopLeft(reading).dy;
      await tester.tap(find.text(strings.messageListLoadNewer));
      expect(requests, 1);
      await syncPage(tester, 40, attached: true);
      expect(tester.getTopLeft(reading).dy, closeTo(y, 1));
      expect(find.text('第 40 条'), findsNothing);
    });

    testWidgets('a newer page keeps the reader where they are', (tester) async {
      var messages = rows(1, 30);
      var hasNewer = true;
      Future<void> render() => tester.pumpWidget(
        host(
          FlareMessageList(
            messages: messages,
            currentUserId: 'me',
            hasNewer: hasNewer,
            onLoadNewer: () {},
            onJumpToLatest: () {},
          ),
        ),
      );
      await render();
      await tester.pumpAndSettle();
      final key = find.text('第 30 条');
      final y = tester.getTopLeft(key).dy;
      // The page ends in the reader's own messages and attaches the window.
      messages = [...messages, ...rows(31, 40, sender: 'me')];
      hasNewer = false;
      await render();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(key).dy, closeTo(y, 1));
      expect(find.text('第 40 条'), findsNothing);
    });

    testWidgets('the latest window the reader asked for opens at its newest', (
      tester,
    ) async {
      var messages = rows(1, 30);
      var hasNewer = true;
      Future<void> render() => tester.pumpWidget(
        host(
          FlareMessageList(
            messages: messages,
            currentUserId: 'me',
            hasNewer: hasNewer,
            onLoadNewer: () {},
            onJumpToLatest: () {},
          ),
        ),
      );
      await render();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FlareScrollToLatest));
      messages = rows(500, 540);
      hasNewer = false;
      await render();
      await tester.pumpAndSettle();
      expect(find.text('第 540 条'), findsOneWidget);
      expect(find.byType(FlareScrollToLatest), findsNothing);
    });

    // Rows added below a reader at the oldest row leave it at the top of the
    // far end. The list used to pin the top row, which left a blank screen
    // above it once scrolled back there. Rows inserted on screen push the
    // rows above them up; a message appended moves nothing.
    for (final (name, first, next, older) in [
      (
        'rows inserted under the oldest',
        [...rows(1, 2, sender: 'me'), ...rows(40, 55)],
        [...rows(1, 2, sender: 'me'), ...rows(20, 55)],
        true,
      ),
      ('a message appended', rows(1, 30), rows(1, 31), false),
    ]) {
      testWidgets('$name leave no blank above the oldest row', (tester) async {
        var messages = first;
        Future<void> render() => tester.pumpWidget(
          host(
            FlareMessageList(
              messages: messages,
              currentUserId: 'me',
              hasOlder: older,
              onLoadOlder: older ? () {} : null,
            ),
          ),
        );
        await render();
        await tester.pumpAndSettle();
        final timeline = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!;
        // Rows not yet laid out are estimated: jump until the far end holds.
        Future<void> toOldestEnd() async {
          do {
            timeline.jumpTo(timeline.position.maxScrollExtent);
            await tester.pumpAndSettle();
          } while (timeline.position.pixels <
              timeline.position.maxScrollExtent);
        }

        await toOldestEnd();
        final listTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
        final oldest = find.text('第 1 条');
        final before = tester.getTopLeft(oldest).dy - listTop;

        messages = next;
        await render();
        await tester.pumpAndSettle();
        if (!older) {
          expect(tester.getTopLeft(oldest).dy - listTop, closeTo(before, 1));
        }
        await toOldestEnd();
        expect(tester.getTopLeft(oldest).dy - listTop, closeTo(before, 1));
      });
    }
  });

  group('at the bottom', () {
    final bottom = table['atBottom'] as Map<String, dynamic>;
    test('within the distance the table names', () {
      expect(bottom['within'], flareMessageListBottomWithin);
      expect((bottom['cases'] as List).length, greaterThanOrEqualTo(18));
    });
    for (final raw in (bottom['cases'] as List).cast<Map<String, dynamic>>()) {
      test('reports: ${raw['id']}', () {
        final report = FlareMessageListBottomReport();
        final steps = (raw['steps'] as List).cast<Map<String, dynamic>>();
        final told = [
          for (final step in steps)
            switch (step['do'] as String) {
              'layout' => report.layout((step['fromBottom'] as num).toDouble()),
              'replaced' => report.replaced(),
              'jumpedToLatest' => report.jumpedToLatest(),
              'located' => report.located(),
              'readerMoved' => report.readerMoved(),
              'wentToLatest' => report.wentToLatest(),
              'emptied' => report.emptied(),
              'anotherConversation' => (() {
                report.anotherConversation();
                return null;
              })(),
              final other => throw StateError('unknown step $other'),
            },
        ];
        expect(told, [for (final step in steps) step['reports'] as bool?]);
      });
    }
  });

  group('fill', () {
    final cases = ((table['fill'] as Map<String, dynamic>)['cases'] as List)
        .cast<Map<String, dynamic>>();
    test('the fill table has its cases', () {
      expect(cases.length, greaterThanOrEqualTo(7));
    });
    for (final raw in cases) {
      test('fills the viewport: ${raw['id']}', () {
        expect(
          flareMessageListFillsViewport(
            fromTop: (raw['fromTop'] as num?)?.toDouble(),
            fromBottom: (raw['fromBottom'] as num?)?.toDouble(),
          ),
          raw['expected'] as bool,
        );
      });
    }
  });
}
