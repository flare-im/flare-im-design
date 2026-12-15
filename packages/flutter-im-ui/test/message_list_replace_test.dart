import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_locate_highlight_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show OpacityLayer;
import 'message_entry_fixture.dart';

/// A window the host replaces as a whole and a locate that lands in it
/// (`spec/message-list-paging-vectors.json` `locateAfterReplace`), on the
/// widget: the list asks for no page by itself until the reader drags it, and
/// the located row ends in the viewport, marked, even when a page of older rows
/// lands while the list is still scrolling to it. Rows keep their own height;
/// the viewport is the table's.
void main() {
  testWidgets(
    'an inactive app consumes the occurrence and ends an in-flight entry',
    (tester) async {
      final old = entryRow('history');
      final rows = [old, entryRow('draft')];
      final token = Object();
      await showEntry(tester, [old]);
      await tester.pumpAndSettle();
      await showEntry(tester, rows, token: token);
      expect(entryLayers(tester), hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      try {
        await tester.pump();
        expect(entryLayers(tester), isEmpty);
        await showEntry(tester, [...rows, entryRow('second')], token: Object());
        expect(entryLayers(tester), isEmpty);
      } finally {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
      await tester.pump();
      expect(entryLayers(tester), isEmpty);
    },
  );

  testWidgets(
    'only the new body paints at +9 and .32, keeps its hit box and consumes once',
    (tester) async {
      final old = entryRow('history');
      final row = entryRow('draft');
      final token = Object();
      await showEntry(tester, [old]);
      await tester.pumpAndSettle();
      await showEntry(tester, [old, row], token: token);
      final layer = entryLayers(tester).single;
      final bubble = tester.getRect(find.byType(FlareMessageBubble).last);
      final content = tester.getRect(find.byType(FlareMessageContentView).last);
      final time = tester.getRect(find.byType(FlareMessageMeta).last);
      final start = layer.offset.dy;
      expect(
        find.byType(FlareMessageContentView).last.hitTestable(),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 75));
      final middle = tester.layers.whereType<OpacityLayer>().singleWhere(
        (l) =>
            l.alpha ==
            (255 * (.32 + .68 * FlareMotion.fastCurve.transform(.5))).round(),
      );
      expect(
        start - middle.offset.dy,
        closeTo(9 * FlareMotion.fastCurve.transform(.5), .01),
      );
      expect(tester.getRect(find.byType(FlareMessageMeta).last), time);
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.getRect(find.byType(FlareMessageBubble).last), bubble);
      expect(
        tester.getRect(find.byType(FlareMessageContentView).last),
        content,
      );
      expect(entryLayers(tester), isEmpty);
      await showEntry(tester, [old, entryRow('draft')], token: token);
      expect(entryLayers(tester), isEmpty);
      await showEntry(tester, [old, entryRow('s3')], token: token);
      expect(entryLayers(tester), isEmpty);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  for (final reason in [
    'first',
    'window',
    'batch',
    'author',
    'denied',
    'background',
    'reduced',
    'merged',
  ]) {
    testWidgets('discard $reason without replay on rebuild', (tester) async {
      final token = Object();
      final old = entryRow('history');
      final rows = [
        old,
        if (reason == 'batch') entryRow('other'),
        entryRow('draft', sender: reason == 'author' ? 'ann' : 'me'),
      ];
      if (reason != 'first') {
        await showEntry(tester, [
          old,
        ], window: reason == 'window' ? 'old' : 'latest');
        await tester.pumpAndSettle();
      }
      await showEntry(
        tester,
        rows,
        token: token,
        allowed: reason != 'denied',
        enabled: reason != 'background',
        reduced: reason == 'reduced',
      );
      if (reason == 'merged') {
        expect(entryLayers(tester), hasLength(1));
        await showEntry(tester, [old, entryRow('s1')]);
      }
      expect(entryLayers(tester), isEmpty);
      await showEntry(tester, rows, token: token);
      expect(entryLayers(tester), isEmpty);
    });
  }

  testWidgets('runtime reduce stops immediately and never catches up', (
    tester,
  ) async {
    final rows = [entryRow('history'), entryRow('draft')];
    final token = Object();
    await showEntry(tester, [rows.first]);
    await tester.pumpAndSettle();
    await showEntry(tester, rows, token: token);
    expect(entryLayers(tester), hasLength(1));
    await tester.pump(const Duration(milliseconds: 30));
    await showEntry(tester, rows, token: token, reduced: true);
    expect(tester.binding.transientCallbackCount, 0);
    await showEntry(tester, rows, token: token);
    expect(entryLayers(tester), isEmpty);
  });

  final table =
      jsonDecode(
            File(
              '../../spec/message-list-paging-vectors.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final spec = table['locateAfterReplace'] as Map<String, dynamic>;
  final viewport = (spec['viewportHeight'] as num).toDouble();
  final pageRows = spec['pageRows'] as int;
  final cases = (spec['cases'] as List).cast<Map<String, dynamic>>();

  List<FlareMessageData> rows(int from, int to) => [
    for (var i = from; i <= to; i++)
      FlareMessageData(
        id: 'm$i',
        senderId: i.isOdd ? 'ann' : 'lee',
        senderName: 'Ann',
        content: FlareTextContent('第 $i 条'),
        // A second apart within one day: no date pill between the rows.
        sentAtMs: DateTime(2025, 1, 15).millisecondsSinceEpoch + i * 1000,
      ),
  ];

  test('the table has its cases', () {
    expect(cases.length, greaterThanOrEqualTo(8));
  });

  testWidgets('H045 restores a reading row offset only while accessible', (
    tester,
  ) async {
    final controller = FlareMessageListController();
    addTearDown(controller.dispose);
    var allowed = true;
    Future<void> show(int count) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareMessageList(
            key: ValueKey(count),
            messages: rows(1, count),
            currentUserId: 'me',
            conversationId: 'c1',
            controller: controller,
            canLocateMessage: (_) => allowed,
          ),
        ),
      ),
    );
    await show(50);
    expect(controller.readingAnchor, isNull);
    controller.scroll.jumpTo(725);
    await tester.pumpAndSettle();
    final saved = controller.readingAnchor!;
    await show(75);
    await tester.pumpAndSettle();
    allowed = false;
    expect(
      await controller.restoreReadingAnchor(saved.id, saved.offset),
      isFalse,
    );
    expect(controller.scroll.offset, 0);
    allowed = true;
    expect(await controller.restoreReadingAnchor('missing', 0), isFalse);
    expect(
      await controller.restoreReadingAnchor(saved.id, double.nan),
      isFalse,
    );
    final restored = controller.restoreReadingAnchor(saved.id, saved.offset);
    await tester.pumpAndSettle();
    expect(await restored, isTrue);
    expect(controller.readingAnchor!.id, saved.id);
    expect(controller.readingAnchor!.offset, closeTo(saved.offset, 1));
  });

  for (final vector in cases) {
    testWidgets(vector['id'] as String, (tester) async {
      final before = vector['before'] as Map<String, dynamic>;
      final after = vector['after'] as Map<String, dynamic>;
      final expected = vector['expected'] as Map<String, dynamic>;
      final locate = vector['locate'] as int;
      final asked = <String>[];
      var messages = rows(before['from'] as int, before['to'] as int);
      var hasNewer = before['hasNewer'] as bool;
      var windowId = before['windowId'] as String?;
      var loadingOlder = false;
      final controller = FlareMessageListController();
      addTearDown(controller.dispose);
      Future<void> render() => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: viewport,
                child: FlareMessageList(
                  messages: messages,
                  currentUserId: 'me',
                  conversationId: 'c1',
                  controller: controller,
                  hasOlder: true,
                  hasNewer: hasNewer,
                  windowId: windowId,
                  loadingOlder: loadingOlder,
                  onLoadOlder: () {
                    asked.add('older');
                    loadingOlder = true;
                  },
                  onLoadNewer: () => asked.add('newer'),
                  onJumpToLatest: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final list = find.byType(CustomScrollView);
      // (1) The reader is at the bottom of `before`.
      await render();
      await tester.pumpAndSettle();
      // (2) The reader drags to the top, and the list asks for older history.
      if (vector['readerAskedOlder'] as bool) {
        await tester.drag(list, const Offset(0, 20000));
        await tester.pumpAndSettle();
        await render();
      }
      // (3) The host hands the list `after`.
      messages = rows(after['from'] as int, after['to'] as int);
      hasNewer = after['hasNewer'] as bool;
      windowId = after['windowId'] as String?;
      await render();
      await tester.pump();
      // (4) The locate trip asks the list once the window is drawn.
      expect(controller.scrollToMessage('m$locate'), isTrue);
      // A row the list has not built yet is approached first; the mark goes
      // on once the list reaches it.
      String? markedId() => tester
          .widget<FlareLocateHighlightScope>(
            find.byType(FlareLocateHighlightScope),
          )
          .messageId;
      for (var frame = 0; frame < 12 && markedId() == null; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final marked = markedId() == 'm$locate';
      // (5) A page of older rows lands while the list is still moving.
      if (vector['pageLands'] as bool) {
        await tester.pump(const Duration(milliseconds: 16));
        final first = int.parse(messages.first.id.substring(1));
        messages = [...rows(first - pageRows, first - 1), ...messages];
        loadingOlder = false;
        await render();
      }
      await tester.pumpAndSettle();
      // (6) The reader drags the list themselves.
      final moves = vector['readerMovesTo'] as String?;
      if (moves != null) {
        await tester.drag(list, Offset(0, moves == 'top' ? 20000 : -20000));
        await tester.pumpAndSettle();
      }
      final view = tester.getRect(list);
      final row = find.text('第 $locate 条');
      final inView =
          row.evaluate().isNotEmpty &&
          tester.getRect(row).top >= view.top &&
          tester.getRect(row).bottom <= view.bottom;
      expect({
        'requests': asked,
        'locatedInView': inView,
        'marked': marked,
      }, expected);
    });
  }
}
