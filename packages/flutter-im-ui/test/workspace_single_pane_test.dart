import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// B5.4 (FR-083 / FR-095): a workspace keeps the list beside the chat only while
// the chat keeps its minimum width. On its own (no shell) the frame resolves the
// mode from its own box.
//
// the chat keeps its minimum width. Below navigation + list + chat (72 + 320 +
// 360 = 752) it shows one pane at a time, keeps the rail, and a detail becomes a
// page the host routes to rather than an overlay over a screen-wide pane.

Widget _layout({
  required double width,
  double textScale = 1,
  bool hasDetail = false,
  FlareWorkspacePane activePane = FlareWorkspacePane.content,
  ValueChanged<FlareWorkspacePresentation>? onLayoutChange,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          height: 800,
          child: FlareAppLayout(
            navigation: const SizedBox(
              width: FlareSizes.navigationRailWidth,
              child: Text('rail'),
            ),
            primary: const Text('list'),
            content: const Text('chat'),
            detail: hasDetail ? const Text('detail') : null,
            hasDetail: hasDetail,
            activePane: activePane,
            onLayoutChange: onLayoutChange,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('Back leaves other retained compact destinations intact', (
    tester,
  ) async {
    _roomFor(tester, 390);
    final pops = <int>[];
    final showing = ValueNotifier(1);
    addTearDown(showing.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: showing,
            builder: (_, current, _) => Stack(
              children: [
                for (final index in [0, 1])
                  Offstage(
                    offstage: current != index,
                    child: TickerMode(
                      enabled: current == index,
                      child: FlareAppLayout(
                        activePane: pops.contains(index)
                            ? FlareWorkspacePane.primary
                            : FlareWorkspacePane.content,
                        primary: Text('list $index'),
                        content: Text('chat $index'),
                        onPaneBack: (_) => pops.add(index),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('chat 1'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    showing.value = 0;
    await tester.pumpAndSettle();
    expect(pops, [1]);
    expect(find.text('chat 0'), findsOneWidget);
  });

  testWidgets('removing the open launcher releases Back on a persistent list', (
    tester,
  ) async {
    _roomFor(tester, 390);
    Widget host(bool visible) => MaterialApp(
      home: Scaffold(
        body: FlareAppLayout(
          activePane: FlareWorkspacePane.primary,
          onPaneBack: (_) => fail('no selection'),
          primary: visible
              ? Center(
                  child: FlareActionMenu(
                    style: FlareActionMenuStyle.launcher,
                    presentation: FlareActionMenuPresentation.anchored,
                    items: const [FlareActionItem(id: 'one', label: 'One')],
                    label: 'Quick',
                    onSelected: (_) => fail('no selection'),
                    builder: (_, open) =>
                        TextButton(onPressed: open, child: const Text('Open')),
                  ),
                )
              : const Text('list'),
          content: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    final root = ModalRoute.of(tester.element(find.byType(FlareAppLayout)))!;
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(root.popDisposition, RoutePopDisposition.doNotPop);
    await tester.pumpWidget(host(false));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);
    expect(root.popDisposition, RoutePopDisposition.bubble);
  });

  testWidgets('the primary pane owns one incremental Cupertino push, edge '
      'cancel keeps the chat and row gestures still reply', (tester) async {
    _roomFor(tester, 390);
    final selected = ValueNotifier(FlareWorkspacePane.primary);
    addTearDown(selected.dispose);
    final pops = <FlareWorkspacePane>[];
    final replies = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: selected,
            builder: (_, pane, _) => FlareAppLayout(
              activePane: pane,
              primary: const Text('list'),
              content: Column(
                children: [
                  Expanded(
                    child: FlareMessageList(
                      conversationId: 'a',
                      currentUserId: 'me',
                      messages: [_row('a')],
                      availableIntents: {FlareMessageIntentAction.swipeReply},
                      onIntent: (intent) {
                        switch (intent) {
                          case FlareRowIntent(
                            action: FlareMessageIntentAction.swipeReply,
                          ):
                            {
                              final row = intent.message;
                              replies.add(row.id);
                            }
                          default:
                            break;
                        }
                        return null;
                      },
                    ),
                  ),
                  const TextField(),
                ],
              ),
              onPaneBack: (page) {
                pops.add(page);
                selected.value = FlareWorkspacePane.primary;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = tester.element(find.text('list'));
    final stack = Navigator.of(list);
    expect(stack.canPop(), isFalse);
    selected.value = FlareWorkspacePane.content;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final row = find.text('row a');
    final route = ModalRoute.of(tester.element(row))!;
    expect(route.animation!.value, inExclusiveRange(0, 1));
    expect(route.navigator, same(stack));
    expect(stack.widget.pages, hasLength(2));
    expect(list.mounted, isTrue);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'draft');
    await tester.pump();
    final edge = await tester.startGesture(Offset(2, tester.getCenter(row).dy));
    await edge.moveBy(const Offset(24, 0));
    await tester.pump();
    await edge.moveBy(const Offset(84, 0));
    await tester.pump();
    expect(route.animation!.value, inExclusiveRange(0, 1));
    await edge.up();
    await tester.pumpAndSettle();
    expect(route.isCurrent, isTrue);
    expect(pops, isEmpty);
    expect(replies, isEmpty);
    expect(find.text('draft'), findsOneWidget);

    final swipe = await tester.startGesture(tester.getCenter(row));
    await swipe.moveBy(const Offset(24, 0));
    await swipe.moveBy(const Offset(82, 0));
    await swipe.up();
    await tester.pumpAndSettle();
    expect(replies, ['a']);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(pops, [FlareWorkspacePane.content]);
    expect(tester.element(find.text('list')), same(list));
    expect(stack.canPop(), isFalse);
  });

  testWidgets('wide chat consumes its first valid timeline once and cancels '
      'stale, hidden and reduced entries', (tester) async {
    _roomFor(tester, 1360);
    Future<void> show(
      String id, {
      bool loading = false,
      bool reduced = false,
      bool visible = true,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: TickerMode(
              enabled: visible,
              child: FlareAppLayout(
                activePane: FlareWorkspacePane.content,
                primary: const Text('list'),
                content: Column(
                  key: ValueKey(id),
                  children: [
                    Expanded(
                      child: FlareMessageList(
                        conversationId: id,
                        currentUserId: 'me',
                        loading: loading,
                        messages: loading ? const [] : [_row(id)],
                      ),
                    ),
                    const Text('composer'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final viewport = find.byType(CustomScrollView);
    double top() => tester.getTopLeft(viewport).dy;
    double opacity() => tester
        .widgetList<FadeTransition>(
          find.ancestor(of: viewport, matching: find.byType(FadeTransition)),
        )
        .fold(1.0, (alpha, fade) => alpha * fade.opacity.value);
    await show('a');
    await tester.pumpAndSettle();
    final initial = top();
    final composer = tester.getRect(find.text('composer'));
    expect(opacity(), 1);
    await show('b', loading: true);
    await tester.pump(const Duration(seconds: 1));
    await show('b');
    expect(top(), closeTo(initial + 4, .001));
    expect(opacity(), closeTo(.48, .001));
    expect(tester.getRect(find.text('composer')), composer);
    await tester.pump(const Duration(milliseconds: 75));
    expect(top(), inExclusiveRange(initial, initial + 4));
    expect(opacity(), inExclusiveRange(.48, 1));
    await show('c');
    expect(find.text('row b', skipOffstage: false), findsNothing);
    expect(top(), closeTo(initial + 4, .001));
    await tester.pump(FlareMotion.fast);
    expect(top(), initial);
    await show('c', loading: true);
    await show('c');
    expect(top(), initial, reason: 'refresh is not a new selection');

    await show('d', loading: true);
    await show('e');
    expect(top(), closeTo(initial + 4, .001));
    await show('e', reduced: true);
    expect(top(), initial);
    await show('e');
    expect(top(), initial);
    await show('f', visible: false);
    await show('f');
    expect(top(), initial);
    await show('g', reduced: true);
    expect(top(), initial);
    expect(opacity(), 1);
  });

  testWidgets(
    'a closing surface cannot pass taps through to an obscured list',
    (tester) async {
      var taps = 0;
      Widget host(bool open) => MaterialApp(
        home: FlareAppLayout.drillDown(
          list: GestureDetector(
            onTap: () => taps++,
            child: const ColoredBox(color: Colors.white),
          ),
          detail: open ? const Text('Detail') : null,
        ),
      );
      await tester.pumpWidget(host(true));
      await tester.pumpWidget(host(false));
      await tester.tapAt(const Offset(200, 200));
      expect(taps, 0);
      await tester.pump(FlareMotion.fast);
      await tester.tapAt(const Offset(200, 200));
      expect(taps, 1);
    },
  );

  testWidgets('drill down reverses on close and keeps only the list alive', (
    tester,
  ) async {
    Widget host(String? id, {bool reduced = false}) => Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: FlareAppLayout.drillDown(
          list: const Text('directory'),
          detail: id == null ? null : Text(id, key: ValueKey(id)),
        ),
      ),
    );
    await tester.pumpWidget(host(null));
    final list = tester.element(find.text('directory'));
    await tester.pumpWidget(host('A'));
    expect(tester.getTopLeft(find.text('A')).dx, -22);
    await tester.pump(FlareMotion.normal ~/ 2);
    final mid = tester.getTopLeft(find.text('A')).dx;
    expect(mid, inExclusiveRange(-22, 0));
    await tester.pumpWidget(host(null));
    expect(find.text('A', skipOffstage: false), findsNothing);
    expect(tester.element(find.text('directory')), same(list));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(FlareMotion.fast);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(host('B'));
    await tester.pumpWidget(host('B', reduced: true));
    expect(tester.getTopLeft(find.text('B')).dx, 0);
    await tester.pumpWidget(host(null, reduced: true));
    await tester.pumpWidget(host(null));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a tablet below 752 shows one pane and keeps the rail', (
    tester,
  ) async {
    await tester.pumpWidget(_layout(width: 700));
    await tester.pumpAndSettle();
    expect(find.text('rail'), findsOneWidget);
    expect(find.text('chat'), findsOneWidget, reason: 'the active pane');
    expect(find.text('list'), findsNothing, reason: 'no second pane');
  });

  testWidgets('the pane that shows is the host active pane', (tester) async {
    await tester.pumpWidget(
      _layout(width: 700, activePane: FlareWorkspacePane.primary),
    );
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(find.text('chat'), findsNothing);
  });

  testWidgets('at 752 and above the list sits beside the chat again', (
    tester,
  ) async {
    await tester.pumpWidget(_layout(width: 752));
    await tester.pumpAndSettle();
    expect(find.text('rail'), findsOneWidget);
    expect(find.text('list'), findsOneWidget);
    expect(find.text('chat'), findsOneWidget);
  });

  testWidgets('the width the layout reads is its own box, not the window', (
    tester,
  ) async {
    // A 700-wide frame inside a 1400-wide window is still one pane.
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_layout(width: 700));
    await tester.pumpAndSettle();
    expect(find.text('list'), findsNothing);
  });

  // FR-110: only the chat's minimum grows with the text (360 x 1.5 = 540); the
  // rail and the list keep the widths they are drawn at. 72 + 320 + 540 = 932.
  testWidgets('text scale grows only the chat: 932 at 1.5 fits two panes', (
    tester,
  ) async {
    _roomFor(tester, 1000);
    await tester.pumpWidget(_layout(width: 931, textScale: 1.5));
    await tester.pumpAndSettle();
    expect(find.text('list'), findsNothing);
    await tester.pumpWidget(_layout(width: 932, textScale: 1.5));
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
  });

  testWidgets('the host is told the presentation, once per change', (
    tester,
  ) async {
    final reports = <FlareWorkspacePresentation>[];
    await tester.pumpWidget(
      _layout(width: 700, hasDetail: true, onLayoutChange: reports.add),
    );
    await tester.pumpAndSettle();
    expect(reports, hasLength(1), reason: 'the first resolution');
    expect(reports.single.paneMode, FlareWorkspacePaneMode.singlePane);
    expect(reports.single.detail, FlareWorkspaceDetailPresentation.route);

    // A rebuild with the same width says nothing new.
    await tester.pumpWidget(
      _layout(width: 700, hasDetail: true, onLayoutChange: reports.add),
    );
    await tester.pumpAndSettle();
    expect(reports, hasLength(1));

    // Growing past the two-pane width is a change.
    await tester.pumpWidget(
      _layout(width: 800, hasDetail: true, onLayoutChange: reports.add),
    );
    await tester.pumpAndSettle();
    expect(reports, hasLength(2));
    expect(reports.last.paneMode, FlareWorkspacePaneMode.dualPane);
    expect(reports.last.detail, FlareWorkspaceDetailPresentation.overlay);
  });

  testWidgets('a detail in one-pane mode is a page, not an overlay', (
    tester,
  ) async {
    final reports = <FlareWorkspacePresentation>[];
    await tester.pumpWidget(
      _layout(
        width: 700,
        hasDetail: true,
        activePane: FlareWorkspacePane.detail,
        onLayoutChange: reports.add,
      ),
    );
    await tester.pumpAndSettle();
    expect(reports.single.detail, FlareWorkspaceDetailPresentation.route);
    // The host routes to it; the kit shows it as the one pane, with no overlay
    // surface over a screen-wide pane.
    expect(find.text('detail'), findsOneWidget);
    expect(find.text('chat'), findsNothing);
    expect(find.byType(Material).evaluate().length, lessThan(4));

    // Wide enough for two panes, the same detail is an overlay again.
    await tester.pumpWidget(
      _layout(
        width: 800,
        hasDetail: true,
        activePane: FlareWorkspacePane.detail,
        onLayoutChange: reports.add,
      ),
    );
    await tester.pumpAndSettle();
    expect(reports.last.detail, FlareWorkspaceDetailPresentation.overlay);
    expect(find.text('chat'), findsOneWidget);
    expect(find.text('detail'), findsOneWidget);
  });

  testWidgets('a phone reports one pane too', (tester) async {
    final reports = <FlareWorkspacePresentation>[];
    await tester.pumpWidget(
      _layout(width: 390, hasDetail: true, onLayoutChange: reports.add),
    );
    await tester.pumpAndSettle();
    expect(reports.single.paneMode, FlareWorkspacePaneMode.singlePane);
    expect(reports.single.detail, FlareWorkspaceDetailPresentation.route);
  });

  // FR-110: a desktop draws a 280 sidebar, and the rule counts it: 280 + 320 +
  // 360 = 960. The old rule never checked two panes on a desktop, so a 900 wide
  // desktop squeezed the chat to 300.
  testWidgets('a desktop keeps two panes only with room for its sidebar', (
    tester,
  ) async {
    _roomFor(tester, 1100);
    await tester.pumpWidget(_layout(width: 959, hasDetail: true));
    await tester.pumpAndSettle();
    expect(find.text('list'), findsNothing);
    await tester.pumpWidget(_layout(width: 1000, hasDetail: true));
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(find.text('chat'), findsOneWidget);
  });
}

/// The default test surface is 800 wide, and a wider SizedBox inside it is
/// quietly clamped to 800: give the layout the room its width names.
void _roomFor(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

FlareMessageData _row(String id) => FlareMessageData(
  id: id,
  senderId: 'ann',
  senderName: 'Ann',
  content: FlareTextContent('row $id'),
);
