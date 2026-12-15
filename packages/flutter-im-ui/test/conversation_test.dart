import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

ConversationRowData _row(
  String id,
  String title, {
  int unread = 0,
  bool pinned = false,
  bool muted = false,
  bool mentioned = false,
  String? draft,
  String preview = 'hi there',
}) {
  return ConversationRowData(
    id: id,
    title: title,
    preview: preview,
    timestampLabel: '14:32',
    unreadCount: unread,
    pinned: pinned,
    muted: muted,
    mentioned: mentioned,
    draftPreview: draft,
  );
}

void main() {
  group('FlareConversationRow', () {
    testWidgets('shows title, time and preview', (tester) async {
      await tester.pumpWidget(
        _host(FlareConversationRow(item: _row('c1', 'Team Flare'))),
      );
      expect(find.text('Team Flare'), findsOneWidget);
      expect(find.text('14:32'), findsOneWidget);
      expect(find.textContaining('hi there'), findsOneWidget);
    });

    testWidgets('renders unread badge, caps at 999+', (tester) async {
      await tester.pumpWidget(
        _host(FlareConversationRow(item: _row('c1', 'A', unread: 1200))),
      );
      expect(find.text('999+'), findsOneWidget);
    });

    testWidgets(
      'a one-digit unread badge stays compact in the metadata column',
      (tester) async {
        await tester.pumpWidget(
          _host(FlareConversationRow(item: _row('c1', 'A', unread: 1))),
        );

        // Prototype `.count`: 18 high, at least 18 wide.
        final size = tester.getSize(find.byType(FlareUnreadBadge));
        expect(size.width, inInclusiveRange(18, 28));
        expect(size.height, 18);
      },
    );

    testWidgets('draft takes precedence over preview', (tester) async {
      await tester.pumpWidget(
        _host(FlareConversationRow(item: _row('c1', 'A', draft: 'wip'))),
      );
      // The prefix comes from FlareStrings, like every other inline string —
      // it used to be a hardcoded '[Draft] ' that no host could translate.
      expect(
        find.textContaining(const FlareStrings().conversationRowDraft.trim()),
        findsOneWidget,
      );
      expect(find.textContaining('wip'), findsOneWidget);
    });

    testWidgets('a host can still override the draft prefix', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareConversationRow(
            item: _row('c1', 'A', draft: 'wip'),
            draftLabel: '[Entwurf] ',
          ),
        ),
      );
      expect(find.textContaining('[Entwurf]'), findsOneWidget);
      expect(
        find.textContaining(const FlareStrings().conversationRowDraft.trim()),
        findsNothing,
      );
    });

    testWidgets('muted shows the mute glyph', (tester) async {
      await tester.pumpWidget(
        _host(FlareConversationRow(item: _row('c1', 'A', muted: true))),
      );
      expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
    });

    testWidgets('tap raises onSelect', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _host(
          FlareConversationRow(
            item: _row('c1', 'Alpha'),
            onSelect: () => tapped = true,
          ),
        ),
      );
      await tester.tap(find.text('Alpha'));
      expect(tapped, isTrue);
    });

    testWidgets('long press raises onLongPress', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        _host(
          FlareConversationRow(
            item: _row('c1', 'Alpha'),
            onLongPress: () => pressed = true,
          ),
        ),
      );
      await tester.longPress(find.text('Alpha'));
      expect(pressed, isTrue);
    });

    testWidgets('previewSpansBuilder replaces the plain preview body', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareConversationRow(
            item: _row('c1', 'A', preview: 'plain text'),
            previewSpansBuilder: (context, base) => [
              const WidgetSpan(child: Icon(Icons.emoji_emotions, size: 12)),
              const TextSpan(text: 'rich body'),
            ],
          ),
        ),
      );
      expect(find.byIcon(Icons.emoji_emotions), findsOneWidget);
      expect(find.textContaining('rich body'), findsOneWidget);
      expect(find.textContaining('plain text'), findsNothing);
    });

    testWidgets('previewSpansBuilder is ignored while a draft exists', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareConversationRow(
            item: _row('c1', 'A', draft: 'wip'),
            previewSpansBuilder: (context, base) => const [
              TextSpan(text: 'should not show'),
            ],
          ),
        ),
      );
      expect(find.textContaining('wip'), findsOneWidget);
      expect(find.textContaining('should not show'), findsNothing);
    });
  });

  group('FlareConversationList', () {
    final rows = List.generate(80, (i) => _row('r$i', 'Row $i'));
    Finder row(int i) => find.byKey(ValueKey('r$i'));
    double y(WidgetTester tester, int i) => tester.getTopLeft(row(i)).dy;

    Future<void> show(
      WidgetTester tester,
      List<ConversationRowData> items, {
      bool reduced = false,
      double scale = 1,
      VoidCallback? onLoadMore,
      ValueChanged<ConversationRowData>? onSelect,
    }) => tester.pumpWidget(
      _host(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(800, 600),
            disableAnimations: reduced,
            textScaler: TextScaler.linear(scale),
          ),
          child: FlareConversationList(
            items: items,
            onLoadMore: onLoadMore,
            onSelect: onSelect,
          ),
        ),
      ),
    );

    Future<void> readFrom(WidgetTester tester, int i) async {
      final height = tester.getSize(row(0)).height;
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      position.jumpTo(i * height + 7);
      await tester.pump();
    }

    double opacity(WidgetTester tester, Finder child) {
      final fades = find.ancestor(
        of: child,
        matching: find.byType(FadeTransition),
      );
      return tester
          .widgetList<FadeTransition>(fades)
          .fold<double>(1, (value, fade) => value * fade.opacity.value);
    }

    testWidgets(
      'the first surviving ID remains the anchor when it is itself pinned',
      (tester) async {
        await show(tester, rows);
        await readFrom(tester, 28);
        final before = y(tester, 28);
        await show(tester, [
          _row('r28', 'Row 28', pinned: true),
          ...rows.where((e) => e.id != 'r28'),
        ]);
        expect(y(tester, 28), closeTo(before, .01));
        await show(tester, rows);
        expect(y(tester, 28), closeTo(before, .01));
        await tester.pumpAndSettle();
        expect(y(tester, 28), closeTo(before, .01));
      },
    );

    testWidgets(
      'a batch taller than the cache preserves the first large-type row',
      (tester) async {
        await show(tester, rows, scale: 2);
        await readFrom(tester, 20);
        final before = y(tester, 20);
        final batch = List.generate(
          40,
          (i) => _row('b$i', 'Batch $i', preview: 'long ' * 45),
        );
        await show(tester, [...batch, ...rows], scale: 2);
        expect(y(tester, 20), closeTo(before, .01));
        await tester.pumpAndSettle();
        expect(y(tester, 20), closeTo(before, .01));
      },
    );

    for (final reduced in [false, true]) {
      testWidgets(
        'inserts, pin/unpin and anchor deletion preserve reading Y (reduced=$reduced)',
        (tester) async {
          var loads = 0;
          Future<void> update(List<ConversationRowData> next) =>
              show(tester, next, reduced: reduced, onLoadMore: () => loads++);
          await update(rows);
          await readFrom(tester, 28);
          final anchor = y(tester, 28);
          final neighbour = y(tester, 29);
          final batch = [
            ...List.generate(100, (i) => _row('b$i', 'Batch $i')),
            ...rows,
          ];
          await update(batch);
          expect(y(tester, 28), closeTo(anchor, .01));
          await update(rows);
          expect(y(tester, 28), closeTo(anchor, .01));
          await update([
            _row('r61', 'Row 61', pinned: true),
            ...rows.where((item) => item.id != 'r61'),
          ]);
          expect(y(tester, 28), closeTo(anchor, .01));
          await update(rows);
          expect(y(tester, 28), closeTo(anchor, .01));
          await update([...rows]..removeAt(28));
          expect(row(28), findsNothing);
          expect(y(tester, 29), closeTo(neighbour, .01));
          await tester.pumpAndSettle();
          expect(y(tester, 29), closeTo(neighbour, .01));
          expect(loads, 0);
        },
      );
    }

    testWidgets('a wrapped preview above a large-type anchor corrects once', (
      tester,
    ) async {
      await show(tester, rows, scale: 2);
      await readFrom(tester, 10);
      final before = y(tester, 10);
      await show(
        tester,
        [...rows]..[9] = _row('r9', 'Row 9', preview: 'more ' * 45),
        scale: 2,
      );
      expect(y(tester, 10), closeTo(before, .01));
      await tester.pumpAndSettle();
      expect(y(tester, 10), closeTo(before, .01));
    });

    testWidgets('a held row stays put across insertion and a drag stays live', (
      tester,
    ) async {
      String? selected;
      Future<void> update(List<ConversationRowData> items) =>
          show(tester, items, onSelect: (item) => selected = item.id);
      await update(rows);
      final before = y(tester, 2);
      final press = await tester.startGesture(tester.getCenter(row(2)));
      await update([_row('n', 'New'), ...rows]);
      expect(y(tester, 2), closeTo(before, .01));
      expect(opacity(tester, find.text('New')), 1);
      await press.up();
      await tester.pump();
      expect(selected, 'r2');
      final drag = await tester.startGesture(tester.getCenter(row(2)));
      await drag.moveBy(const Offset(0, -60));
      await drag.moveBy(const Offset(0, -40));
      await tester.pump();
      final dragged = y(tester, 2);
      await update([_row('m', 'More'), _row('n', 'New'), ...rows]);
      expect(y(tester, 2), closeTo(dragged, .01));
      await drag.moveBy(const Offset(0, -23));
      await tester.pump();
      expect(y(tester, 2), closeTo(dragged - 23, .01));
      await drag.cancel();
    });

    testWidgets(
      'only a single new row fades at rest and reduced motion stops it',
      (tester) async {
        await show(tester, rows);
        final next = [_row('n', 'New'), ...rows];
        await show(tester, next);
        final label = find.text('New');
        expect(opacity(tester, label), closeTo(.58, .001));
        expect(opacity(tester, find.text('Row 0')), 1);
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(opacity(tester, label), inExclusiveRange(.58, 1));
        await show(tester, next, reduced: true);
        expect(opacity(tester, label), 1);
        await show(tester, next);
        expect(opacity(tester, label), 1);
        await show(tester, [_row('x', 'X'), _row('y', 'Y'), ...next]);
        expect(opacity(tester, find.text('X')), 1);
        expect(opacity(tester, find.text('Y')), 1);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'the first unread badge fades alone, counts and batches update in place',
      (tester) async {
        await show(tester, rows);
        final height = tester.getSize(row(1)).height;
        final one = [...rows]..[1] = _row('r1', 'Row 1', unread: 1);
        await show(tester, one);
        final badge = find.byType(FlareUnreadBadge);
        expect(opacity(tester, badge), closeTo(.58, .001));
        expect(opacity(tester, find.text('Row 1')), 1);
        final end = tester.getTopRight(badge).dx;
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(opacity(tester, badge), inExclusiveRange(.58, 1));
        await tester.pump(FlareMotion.fast);
        expect(opacity(tester, badge), 1);
        await show(tester, [...rows]..[1] = _row('r1', 'Row 1', unread: 1200));
        expect(find.text('999+'), findsOneWidget);
        expect(tester.getTopRight(badge).dx, end);
        expect(tester.getSize(row(1)).height, height);
        expect(opacity(tester, badge), 1);
        await show(tester, [
          for (var i = 0; i < rows.length; i++)
            _row('r$i', 'Row $i', unread: 7),
        ]);
        expect(opacity(tester, badge), 1);
        await show(tester, rows);
        expect(badge, findsNothing);
      },
    );

    testWidgets(
      'one visible pin moves in place and an interruption drops removed targets',
      (tester) async {
        await show(tester, rows);
        final from = y(tester, 2);
        final to = y(tester, 0);
        await show(tester, [
          _row('r2', 'Row 2', pinned: true),
          ...rows.where((e) => e.id != 'r2'),
        ]);
        expect(y(tester, 2), closeTo(from, .01));
        await tester.pump(FlareMotion.normal ~/ 2);
        expect(y(tester, 2), inExclusiveRange(to, from));
        await show(tester, [...rows]..removeAt(2));
        expect(row(2), findsNothing);
        expect(y(tester, 0), closeTo(to, .01));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'stale failure and status resize keep one list and the same reading line',
      (tester) async {
        var retries = 0;
        Future<void> update({
          bool stale = false,
          double strip = 0,
          double pane = 550,
        }) => tester.pumpWidget(
          _host(
            SizedBox(
              height: pane,
              child: FlareConversationListContainer(
                status: SizedBox(height: strip),
                state: FlareViewState<List<Object?>>(
                  status: stale ? FlareViewStatus.error : FlareViewStatus.ready,
                  stale: stale,
                  error: 'List unavailable',
                ),
                child: FlareConversationList(items: rows),
                onRetry: () => retries++,
              ),
            ),
          ),
        );
        await update();
        await readFrom(tester, 17);
        final state = tester.state<ScrollableState>(find.byType(Scrollable));
        final before = y(tester, 19);
        await update(stale: true);
        expect(
          tester.state<ScrollableState>(find.byType(Scrollable)),
          same(state),
        );
        expect(y(tester, 19), closeTo(before, .01));
        expect(
          opacity(tester, find.text('List unavailable')),
          closeTo(.58, .001),
        );
        await tester.tap(find.text(const FlareStrings().retry));
        expect(retries, 1);
        await update(stale: true, strip: 28);
        expect(y(tester, 19), closeTo(before, .01));
        await update(strip: 64);
        expect(y(tester, 19), closeTo(before, .01));
        await update(pane: 420);
        expect(y(tester, 19), closeTo(before, .01));
        await tester.pumpAndSettle();
        expect(retries, 1);
      },
    );

    testWidgets('empty shows placeholder', (tester) async {
      await tester.pumpWidget(_host(const FlareConversationList(items: [])));
      expect(find.text(const FlareStrings().noConversations), findsOneWidget);
    });

    testWidgets('loading with no items shows spinner', (tester) async {
      await tester.pumpWidget(
        _host(const FlareConversationList(items: [], loading: true)),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('renders rows and marks the active one', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareConversationList(
            items: [_row('c1', 'One'), _row('c2', 'Two')],
            activeId: 'c2',
          ),
        ),
      );
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
    });

    testWidgets('selecting a row reports the item', (tester) async {
      ConversationRowData? picked;
      await tester.pumpWidget(
        _host(
          FlareConversationList(
            items: [_row('c1', 'One'), _row('c2', 'Two')],
            onSelect: (item) => picked = item,
          ),
        ),
      );
      await tester.tap(find.text('Two'));
      expect(picked?.id, 'c2');
    });
  });

  group('FlareConversationSliverList', () {
    Widget sliverHost(Widget sliver) =>
        _host(CustomScrollView(slivers: [sliver]));

    testWidgets('builds one row per id via rowBuilder', (tester) async {
      final built = <String>[];
      await tester.pumpWidget(
        sliverHost(
          FlareConversationSliverList(
            ids: const ['a', 'b'],
            rowBuilder: (context, id) {
              built.add(id);
              return SizedBox(height: 40, child: Text('row-$id'));
            },
          ),
        ),
      );
      expect(built, ['a', 'b']);
      expect(find.text('row-a'), findsOneWidget);
      expect(find.text('row-b'), findsOneWidget);
    });

    testWidgets('empty ids show the host placeholder', (tester) async {
      await tester.pumpWidget(
        sliverHost(
          FlareConversationSliverList(
            ids: const [],
            emptyPlaceholder: const Text('nothing here'),
            rowBuilder: (context, id) => const SizedBox.shrink(),
          ),
        ),
      );
      expect(find.text('nothing here'), findsOneWidget);
    });

    testWidgets('empty + loading shows a spinner, not the placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(
        sliverHost(
          FlareConversationSliverList(
            ids: const [],
            loading: true,
            emptyPlaceholder: const Text('nothing here'),
            rowBuilder: (context, id) => const SizedBox.shrink(),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('nothing here'), findsNothing);
    });
  });
}
