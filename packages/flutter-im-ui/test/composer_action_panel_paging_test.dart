import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The "+" panel pages on a phone (rows × columns per page, page dots) and
// shows at most three scrolling rows on a desktop; a new list keeps the page.
Widget _host(Widget child) => MaterialApp(
  home: FlareStringsScope(
    strings: const FlareStrings(),
    child: Scaffold(
      body: Align(alignment: Alignment.topCenter, child: child),
    ),
  ),
);

List<FlareComposerAction> _actions(int count, {String prefix = 'a'}) => [
  for (var i = 0; i < count; i++)
    FlareComposerAction(id: '$prefix$i', label: '$prefix$i', icon: 'plugin'),
];

int _tiles(WidgetTester tester) => tester
    .widgetList(
      find.descendant(
        of: find.byType(FlareComposerActionPanel),
        matching: find.byType(InkWell),
      ),
    )
    .length;

Iterable<Key> _dots(WidgetTester tester) => tester
    .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
    .map((dot) => dot.key)
    .whereType<Key>();

double _dotWidth(WidgetTester tester, int index) => tester
    .widget<AnimatedContainer>(
      find.byKey(ValueKey('flare-action-panel-dot-$index')),
    )
    .constraints!
    .maxWidth;

void main() {
  testWidgets('a phone panel shows no 聊天工具 row; readers and wide screens keep it', (
    tester,
  ) async {
    const strings = FlareStrings();
    addTearDown(tester.view.reset);
    Future<void> pump(Size size) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        _host(FlareComposerActionPanel(actions: _actions(4))),
      );
      await tester.pump();
    }

    await pump(const Size(390, 800));
    expect(find.text(strings.composerToolsTitle), findsNothing);
    expect(find.bySemanticsLabel(strings.composerToolsTitle), findsOneWidget);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await pump(const Size(1280, 800));
    debugDefaultTargetPlatformOverride = null;
    expect(find.text(strings.composerToolsTitle), findsOneWidget);
  });

  testWidgets('X037 All restores page one and ungrouped tools on mobile', (
    tester,
  ) async {
    const strings = FlareStrings();
    await tester.pumpWidget(
      _host(
        FlareComposerActionPanel(
          actions: [
            const FlareComposerAction(id: 'custom', icon: 'plugin'),
            const FlareComposerAction(
              id: 'file',
              icon: 'file',
              group: 'attachment',
            ),
            for (var i = 0; i < 10; i++)
              FlareComposerAction(
                id: 'i$i',
                icon: 'plugin',
                group: 'interaction',
              ),
          ],
        ),
      ),
    );
    await tester.tap(find.text(strings.composerFilterInteractions));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('i9'), findsOneWidget);
    await tester.tap(find.text(strings.composerFilterAll));
    await tester.pumpAndSettle();
    expect(_dotWidth(tester, 0), 12);
    expect(find.text('custom'), findsOneWidget);
    expect(find.text(strings.actionFile), findsOneWidget);
    expect(find.text('i0'), findsOneWidget);
  });

  testWidgets(
    'X038 desktop attachments preserve allowed order and All restores ungrouped tools',
    (tester) async {
      final picked = <String>[];
      await tester.pumpWidget(
        _host(
          FlareComposerActionPanel(
            formFactor: FlareComposerPanelFormFactor.desktop,
            actions: const [
              FlareComposerAction(
                id: 'file',
                icon: 'file',
                group: 'attachment',
              ),
              FlareComposerAction(
                id: 'poll',
                icon: 'poll',
                group: 'interaction',
              ),
              FlareComposerAction(
                id: 'image',
                icon: 'image',
                group: 'attachment',
              ),
              FlareComposerAction(id: 'other', icon: 'plugin'),
              FlareComposerAction(
                id: 'video',
                icon: 'video',
                group: 'attachment',
              ),
            ],
            capabilities: const FlareComposerCapabilities(
              availableActionIds: {'file', 'poll', 'other', 'video'},
            ),
            onAction: (action) => picked.add(action.id),
          ),
        ),
      );
      const strings = FlareStrings();
      await tester.tap(find.text(strings.composerFilterAttachments));
      await tester.pumpAndSettle();
      expect(find.text(strings.actionVote), findsNothing);
      expect(find.text(strings.actionImage), findsNothing);
      expect(find.text('other'), findsNothing);
      final file = find.text(strings.actionFile);
      final video = find.text(strings.actionVideo);
      expect(tester.getCenter(file).dx, lessThan(tester.getCenter(video).dx));
      await tester.tap(video);
      expect(picked, ['video']);
      await tester.tap(find.text(strings.composerFilterAll));
      await tester.pumpAndSettle();
      expect(find.text(strings.actionVote), findsOneWidget);
      expect(find.text('other'), findsOneWidget);
      expect(find.text(strings.actionImage), findsNothing);
    },
  );

  testWidgets('X039 mobile filters reset pages and drop revoked interactions', (
    tester,
  ) async {
    const strings = FlareStrings();
    Widget menu(int count) => _host(
      FlareComposerActionPanel(
        actions: [
          const FlareComposerAction(
            id: 'file',
            icon: 'file',
            group: 'attachment',
          ),
          for (var i = 0; i < count; i++)
            FlareComposerAction(
              id: 'i$i',
              icon: 'plugin',
              group: 'interaction',
            ),
        ],
      ),
    );
    await tester.pumpWidget(menu(10));
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('i9'), findsOneWidget);
    await tester.tap(find.text(strings.composerFilterInteractions));
    await tester.pumpAndSettle();
    expect(find.text('i0'), findsOneWidget);
    expect(find.text(strings.actionFile), findsNothing);
    expect(_dotWidth(tester, 0), 12);
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('i9'), findsOneWidget);
    await tester.pumpWidget(menu(9));
    await tester.pumpAndSettle();
    expect(find.text('i0'), findsOneWidget);
    expect(find.text(strings.actionFile), findsNothing);
    expect(_dotWidth(tester, 0), 12);
    await tester.pumpWidget(menu(0));
    await tester.pumpAndSettle();
    expect(find.byType(FlareFilterTabs), findsNothing);
    expect(find.text(strings.actionFile), findsOneWidget);
    await tester.pumpWidget(menu(1));
    await tester.pumpAndSettle();
    expect(find.text(strings.actionFile), findsOneWidget);
    expect(find.text('i0'), findsOneWidget);
  });

  testWidgets('X039 losing a group resets All even if page two still exists', (
    tester,
  ) async {
    Widget menu({required bool showPoll}) => _host(
      FlareComposerActionPanel(
        actions: [
          for (var i = 0; i < 10; i++)
            FlareComposerAction(id: 'f$i', icon: 'file', group: 'attachment'),
          if (showPoll)
            const FlareComposerAction(
              id: 'poll',
              icon: 'poll',
              group: 'interaction',
            ),
        ],
      ),
    );
    await tester.pumpWidget(menu(showPoll: true));
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('f9'), findsOneWidget);
    await tester.pumpWidget(menu(showPoll: false));
    await tester.pumpAndSettle();
    expect(find.byType(FlareFilterTabs), findsNothing);
    expect(find.text('f0'), findsOneWidget);
    expect(_dotWidth(tester, 0), 12);
  });

  testWidgets('a phone pages eight tiles at a time with page dots', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(11))),
    );
    expect(_tiles(tester), 8);
    expect(find.text('a7'), findsOneWidget);
    expect(find.text('a8'), findsNothing);
    expect(_dots(tester), hasLength(2));
    expect(_dotWidth(tester, 0), 12);
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('a8'), findsOneWidget);
    expect(find.text('a10'), findsOneWidget);
    expect(_dotWidth(tester, 1), 12);
  });

  testWidgets('one page draws no dots, and rows and columns are the host\'s', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(8))),
    );
    expect(_dots(tester), isEmpty);
    await tester.pumpWidget(
      _host(
        FlareComposerActionPanel(
          actions: _actions(8),
          rows: 1,
          crossAxisCount: 5,
        ),
      ),
    );
    expect(_tiles(tester), 5);
    expect(_dots(tester), hasLength(2));
  });

  testWidgets('a desktop shows every tile in at most three scrolling rows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        FlareComposerActionPanel(
          actions: _actions(17),
          formFactor: FlareComposerPanelFormFactor.desktop,
        ),
      ),
    );
    expect(find.byType(PageView), findsNothing);
    expect(_dots(tester), isEmpty);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    final scroller = tester.getSize(find.byType(SingleChildScrollView));
    expect(
      scroller.height,
      3 * FlareComposerActionPanel.rowExtent + 2 * FlareSizes.spacing2sm,
    );
    await tester.scrollUntilVisible(
      find.text('a16'),
      100,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('a16'), findsOneWidget);
  });

  testWidgets('a new list keeps the page, and clamps when pages go away', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(12))),
    );
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('a8'), findsOneWidget);
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(12).sublist(1))),
    );
    await tester.pumpAndSettle();
    expect(find.text('a9'), findsOneWidget);
    expect(_dotWidth(tester, 1), 12);
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(4))),
    );
    await tester.pumpAndSettle();
    expect(find.text('a0'), findsOneWidget);
    expect(_dots(tester), isEmpty);
  });

  testWidgets('a tile that appears fades in, the ones already there do not', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FlareComposerActionPanel(actions: _actions(2))),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _host(
        FlareComposerActionPanel(
          actions: [
            ..._actions(2),
            ..._actions(1, prefix: 'new'),
          ],
        ),
      ),
    );
    FadeTransition fade(String label) => tester.widget<FadeTransition>(
      find
          .ancestor(of: find.text(label), matching: find.byType(FadeTransition))
          .first,
    );
    expect(fade('a0').opacity.value, 1);
    expect(fade('new0').opacity.value, 0);
    await tester.pump(FlareMotion.fast);
    expect(fade('new0').opacity.value, 1);
  });

  testWidgets('the composer hides "+" when its menu is empty', (tester) async {
    Widget composer(List<FlareComposerAction> actions) =>
        _host(SizedBox(width: 390, child: FlareComposer(actions: actions)));
    await tester.pumpWidget(composer(_actions(1)));
    expect(find.byTooltip('更多功能'), findsOneWidget);
    await tester.pumpWidget(composer(const []));
    expect(find.byTooltip('更多功能'), findsNothing);
  });
}
