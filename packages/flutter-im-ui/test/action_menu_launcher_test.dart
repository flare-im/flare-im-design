import 'dart:ui' show SemanticsAction;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

const _items = [
  FlareActionItem(id: 'start', label: 'Start', icon: 'comment'),
  FlareActionItem(id: 'add', label: 'Add', icon: 'person-add'),
  FlareActionItem(id: 'group', label: 'Group', icon: 'people'),
  FlareActionItem(id: 'scan', label: 'Scan', icon: 'scan', group: 'scan'),
];
final _button = find.byType(FlareIconButton);
final _panel = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ActionMenuPanel',
);
final _line = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ActionMenuSeparator',
);
Finder _row(String id) => find.byKey(ValueKey(id));

Widget _host(
  List<String> selected, {
  List<FlareActionItem> items = _items,
  bool active = true,
  bool dark = false,
  bool rail = false,
  bool rtl = false,
  bool reduce = false,
  double scale = 1,
}) {
  Widget button(BuildContext context, VoidCallback open) => FlareIconButton(
    semanticLabel: 'Quick',
    icon: 'add',
    variant: FlareIconButtonVariant.solid,
    customSize: FlareSizes.componentHeaderNewSize,
    onPressed: open,
  );
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: reduce,
          padding: EdgeInsets.zero,
        ),
        child: TickerMode(
          enabled: active,
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: FlareTheme(
              mode: dark ? FlareThemeMode.dark : FlareThemeMode.light,
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: rail
                        ? AlignmentDirectional.topStart
                        : AlignmentDirectional.topEnd,
                    child: rail
                        ? FlareActionMenu.rail(
                            items: items,
                            label: 'Commands',
                            onSelected: selected.add,
                            builder: button,
                          )
                        : FlareActionMenu(
                            items: items,
                            label: 'Commands',
                            onSelected: selected.add,
                            presentation: FlareActionMenuPresentation.anchored,
                            style: FlareActionMenuStyle.launcher,
                            builder: button,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

TextStyle _label(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style!;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('quiet filter tracks measured centres in $direction', (
      tester,
    ) async {
      Future<void> show(String selected, {bool reduce = false}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: reduce),
                child: Directionality(
                  textDirection: direction,
                  child: Scaffold(
                    body: FlareFilterTabs(
                      appearance: FlareFilterTabsAppearance.quiet,
                      options: const [
                        FlareFilterTabOption(value: 'a', label: 'A'),
                        FlareFilterTabOption(
                          value: 'b',
                          label: 'Much wider',
                          badge: 35,
                        ),
                        FlareFilterTabOption(value: 'c', label: 'End'),
                      ],
                      selected: selected,
                      onSelect: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          );
      final bar = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.constraints == BoxConstraints.tight(const Size(22, 3)),
      );
      double x() => tester.getCenter(bar).dx;
      double centre(String text) => tester
          .getCenter(
            find.ancestor(of: find.text(text), matching: find.byType(InkWell)),
          )
          .dx;
      await show('a');
      final start = x();
      expect(start, closeTo(centre('A'), .1));
      await show('b');
      expect(x(), closeTo(start, .1));
      await tester.pump(FlareMotion.normal ~/ 2);
      final half = x();
      final end = centre('Much wider');
      expect(
        half,
        closeTo(
          start + (end - start) * FlareMotion.normalCurve.transform(.5),
          .1,
        ),
      );
      await show('c');
      expect(x(), closeTo(half, .1));
      await tester.pump(FlareMotion.normal);
      expect(x(), closeTo(centre('End'), .1));
      await show('a');
      await tester.pump(FlareMotion.normal ~/ 3);
      await show('a', reduce: true);
      expect(x(), closeTo(centre('A'), .1));
      await show('a');
      expect(x(), closeTo(centre('A'), .1));
    });
  }

  testWidgets('rail Escape clears a held selection before pointer up', (
    tester,
  ) async {
    final picked = <String>[];
    await tester.pumpWidget(_host(picked, rail: true));
    final finger = await tester.startGesture(tester.getCenter(_button));
    await finger.moveBy(const Offset(14, 0));
    await tester.pump();
    await finger.moveTo(tester.getCenter(_row('add')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
    expect(_panel, findsNothing);
  });

  test('motion clocks keep their duration and easing', () {
    expect(
      [
        FlareMotion.fast,
        FlareMotion.normal,
        FlareMotion.slow,
        FlareMotion.spring,
        FlareMotion.refreshLoop,
      ].map((d) => d.inMilliseconds),
      [150, 200, 260, 360, 1200],
    );
    for (final curve in [
      FlareMotion.fastCurve,
      FlareMotion.normalCurve,
      FlareMotion.slowCurve,
    ]) {
      expect(curve, const Cubic(.22, 1, .36, 1));
    }
    expect(FlareMotion.springCurve, const Cubic(.34, 1.4, .5, 1));
    expect(FlareMotion.refreshLoopCurve, const Cubic(0, 0, 1, 1));
    expect(FlareMotion.launcher, const Duration(milliseconds: 140));
    expect(FlareMotion.launcherCurve, const Cubic(.2, .7, .2, 1));
    expect(FlareSizes.componentLauncherScale, .965);
    expect(FlareSizes.componentMenuScale, .977);
    expect(FlareOpacity.menu, .25);
  });

  for (final rail in [false, true]) {
    testWidgets('launcher uses the anchored entrance for rail=$rail', (
      tester,
    ) async {
      await tester.pumpWidget(_host([], rail: rail));
      await tester.tap(_button);
      await tester.pump();
      final ms = rail ? 150 : 140;
      final curve = rail ? FlareMotion.fastCurve : const Cubic(.2, .7, .2, 1);
      final size = rail ? 206.0 : 168.0;
      final scale = rail ? .977 : .965;
      final alpha = rail ? .25 : 0.0;
      final fade = find
          .ancestor(of: _panel, matching: find.byType(Opacity))
          .first;
      void check(double progress) {
        final t = curve.transform(progress);
        expect(
          tester.getRect(_panel).width,
          closeTo(size * (scale + (1 - scale) * t), .01),
        );
        expect(
          tester.widget<Opacity>(fade).opacity,
          closeTo(alpha + (1 - alpha) * t, .001),
        );
      }

      check(0);
      await tester.pump(Duration(milliseconds: ms ~/ 2));
      check(.5);
      await tester.pump(Duration(milliseconds: ms ~/ 2));
      check(1);
    });

    testWidgets('reducing motion settles once without reopening rail=$rail', (
      tester,
    ) async {
      final selected = <String>[];
      await tester.pumpWidget(_host(selected, rail: rail));
      await tester.tap(_button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final width = rail ? 206.0 : 168.0;
      expect(tester.getRect(_panel).width, lessThan(width));
      for (final reduce in [true, false]) {
        await tester.pumpWidget(_host(selected, rail: rail, reduce: reduce));
        expect(tester.getRect(_panel).width, width);
        expect(_row('add'), findsOneWidget);
      }
      await tester.tap(_row('add'));
      await tester.pump();
      expect(selected, ['add']);
      expect(_panel, findsNothing);
    });
  }

  testWidgets('launcher exposes each action once in screen reader traversal', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    await _tap(tester, _button);

    final nodes = tester.semantics.simulatedAccessibilityTraversal();
    for (final item in _items) {
      expect(nodes.where((node) => node.label == item.label), [
        isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
      ]);
    }
    expect(nodes.map((node) => node.label), isNot(contains('Quick')));
    final add = nodes.singleWhere((node) => node.label == 'Add');
    add.owner!.performAction(add.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(selected, ['add']);
    expect(_panel, findsNothing);
  });

  testWidgets('launcher is a named, dismissible menu on the current page', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    expect(tester.getSize(_button), const Size.square(48));
    final page = ModalRoute.of(tester.element(_button));
    await _tap(tester, _button);
    expect(ModalRoute.of(tester.element(_panel)), same(page));
    expect(find.text('Commands'), findsNothing);
    final glyphs = tester.widgetList<FlareIcon>(
      find.descendant(of: _panel, matching: find.byType(FlareIcon)),
    );
    expect(glyphs.map((glyph) => glyph.name), [
      'comment',
      'person-add',
      'people',
      'scan',
    ]);
    for (final glyph in glyphs) {
      expect(strokeGlyph(glyph.name), findsOneWidget);
    }
    expect(strokeGlyph('chevron-right'), findsNothing);
    final button = tester.getRect(_button);
    final menu = tester.getRect(_panel);
    expect(menu.width, 168);
    expect(menu.topRight, button.bottomRight + const Offset(0, 4));
    expect(tester.getSize(_row('start')).height, 48);
    expect(_label(tester, 'Add').fontSize, 17);
    expect(_label(tester, 'Add').color, const Color(0xFF20232D));
    expect(_line, findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Commands'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.dismiss), isTrue);
    node.owner!.performAction(node.id, SemanticsAction.dismiss);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    await _tap(tester, _button);
    await _tap(tester, find.text('Add'));
    expect(selected, ['add']);
    expect(_panel, findsNothing);
  });

  testWidgets('opening scales from the trigger corner in 140 ms', (
    tester,
  ) async {
    await tester.pumpWidget(_host([]));
    final anchor = tester.getBottomRight(_button) + const Offset(0, 4);
    await tester.tap(_button);
    await tester.pump();
    expect(tester.getRect(_panel).width, closeTo(168 * .965, .01));
    expect(tester.getTopRight(_panel), anchor);
    await tester.pump(const Duration(milliseconds: 140));
    expect(tester.getRect(_panel).width, 168);
    expect(tester.getTopRight(_panel), anchor);
  });

  testWidgets('toggle, outside and system Back dismiss without a pick', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    final origin = tester.getCenter(_button);
    for (final location in [origin, const Offset(10, 300)]) {
      await _tap(tester, _button);
      await tester.tapAt(location);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
    }
    await _tap(tester, _button);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_button, findsOneWidget);
    expect(_panel, findsNothing);
    expect(selected, isEmpty);
  });

  testWidgets('a retained but hidden source closes the menu', (tester) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    await _tap(tester, _button);
    await tester.pumpWidget(_host(selected, active: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(selected));
    expect(_panel, findsNothing);
    expect(selected, isEmpty);
  });

  testWidgets('scan removal updates the open menu and removes the divider', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    await _tap(tester, _button);
    expect(_line, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'FlareActionMenu scan',
    );
    await tester.pumpWidget(_host(selected, items: _items.take(3).toList()));
    await tester.pumpAndSettle();
    expect(_panel, findsOneWidget);
    expect(find.text('Scan'), findsNothing);
    expect(_line, findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'FlareActionMenu start',
    );
    await tester.pumpWidget(_host(selected, items: const []));
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(selected, isEmpty);
  });

  for (final rail in [false, true]) {
    testWidgets(
      '10px slide highlights only the current row and picks it (rail=$rail)',
      (tester) async {
        final selected = <String>[];
        await tester.pumpWidget(_host(selected, dark: true, rail: rail));
        final start = tester.getCenter(_button);
        final finger = await tester.startGesture(start);
        final unit = rail ? const Offset(1, 0) : const Offset(0, 1);
        await finger.moveTo(start + unit * 9);
        await tester.pump();
        expect(_panel, findsNothing);
        await finger.moveTo(start + unit * 10);
        await tester.pump();
        expect(_panel, findsOneWidget);
        expect(tester.getRect(_panel).width, rail ? 206 : 168);
        expect(tester.getSize(_row('start')).height, rail ? 42 : 48);
        expect(_label(tester, 'Start').fontSize, rail ? 14 : 17);
        expect(_label(tester, 'Start').color, const Color(0xFFF2F2F2));
        final icon = find.descendant(
          of: _row('start'),
          matching: strokeGlyph('comment'),
        );
        expect(tester.getSize(icon), const Size.square(20));
        expect(strokeColor(tester, 'comment'), const Color(0xFFAAABB0));
        await finger.moveTo(tester.getCenter(_row('add')));
        await tester.pump();
        expect(_label(tester, 'Add').color, const Color(0xFFC4B5FD));
        final boxes = tester.widgetList<DecoratedBox>(
          find.descendant(of: _row('add'), matching: find.byType(DecoratedBox)),
        );
        final colors = boxes.map(
          (box) => (box.decoration as BoxDecoration).color,
        );
        expect(colors, contains(const Color(0xFF2D2340)));
        final mark = find.descendant(
          of: _row('add'),
          matching: find.byType(VerticalDivider),
        );
        expect(tester.getSize(mark), const Size(3, 20));
        expect(
          tester.widget<VerticalDivider>(mark).color,
          const Color(0xFFC4B5FD),
        );
        await finger.moveTo(tester.getCenter(_row('group')));
        await tester.pump();
        expect(_label(tester, 'Add').color, const Color(0xFFF2F2F2));
        await finger.up();
        await tester.pumpAndSettle();
        expect(selected, ['group']);
        expect(_panel, findsNothing);
      },
    );
  }

  testWidgets('a fast slide can select before the next frame', (tester) async {
    final selected = <String>[];
    await tester.pumpWidget(_host(selected));
    final start = tester.getCenter(_button);
    final finger = await tester.startGesture(start);
    await finger.moveTo(start + const Offset(0, 56));
    await finger.up();
    await tester.pumpAndSettle();
    expect(selected, ['start']);
    expect(_panel, findsNothing);
  });

  testWidgets(
    'moving outside clears the highlight, cancellation and gaps do nothing',
    (tester) async {
      final selected = <String>[];
      await tester.pumpWidget(_host(selected));
      for (final mode in ['outside', 'cancel', 'gap']) {
        final finger = await tester.startGesture(tester.getCenter(_button));
        await finger.moveBy(const Offset(0, 10));
        await tester.pump();
        await finger.moveTo(tester.getCenter(_row('add')));
        await tester.pump();
        expect(_label(tester, 'Add').color, const Color(0xFF6D28D9));
        if (mode == 'cancel') {
          await finger.cancel();
        } else {
          await finger.moveTo(
            mode == 'gap' ? tester.getCenter(_line) : Offset.zero,
          );
          await tester.pump();
          expect(_label(tester, 'Add').color, const Color(0xFF20232D));
          await finger.up();
        }
        await tester.pumpAndSettle();
        expect(_panel, findsNothing);
        expect(selected, isEmpty);
      }
    },
  );

  testWidgets(
    'keyboard opens, moves, restores focus on Esc and executes once',
    (tester) async {
      final selected = <String>[];
      await tester.pumpWidget(_host(selected));
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await key(LogicalKeyboardKey.tab);
      final trigger = FocusManager.instance.primaryFocus;
      await key(LogicalKeyboardKey.enter);
      expect(_panel, findsOneWidget);
      await key(LogicalKeyboardKey.end);
      expect(_label(tester, 'Scan').color, const Color(0xFF6D28D9));
      await key(LogicalKeyboardKey.home);
      await key(LogicalKeyboardKey.arrowUp);
      await key(LogicalKeyboardKey.arrowDown);
      expect(_label(tester, 'Start').color, const Color(0xFF6D28D9));
      await key(LogicalKeyboardKey.escape);
      expect(_panel, findsNothing);
      expect(FocusManager.instance.primaryFocus, trigger);
      await key(LogicalKeyboardKey.enter);
      await key(LogicalKeyboardKey.arrowDown);
      await key(LogicalKeyboardKey.enter);
      expect(selected, ['add']);
      expect(_panel, findsNothing);
    },
  );

  testWidgets(
    'RTL mirrors phone and rail, reduced motion shows full size immediately',
    (tester) async {
      for (final rail in [false, true]) {
        await tester.pumpWidget(_host([], rtl: true, rail: rail, reduce: true));
        await tester.tap(_button);
        await tester.pump();
        final button = tester.getRect(_button);
        final menu = tester.getRect(_panel);
        expect(menu.width, rail ? 206 : 168);
        if (rail) {
          expect(menu.right, lessThan(button.left));
          expect(menu.top, button.top + 4);
        } else {
          expect(menu.topLeft, button.bottomLeft + const Offset(0, 4));
        }
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('overlay respects the physical insets a SafeArea consumed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    tester.view.padding = const FakeViewPadding(right: 28);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host([]));
    await _tap(tester, _button);
    expect(tester.getRect(_panel).right, 800 - 28 - 8);
  });

  testWidgets('large labels wrap and scroll in a short window', (tester) async {
    tester.view.physicalSize = const Size(220, 190);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final selected = <String>[];
    await tester.pumpWidget(
      _host(
        selected,
        scale: 2,
        items: [
          const FlareActionItem(id: 'long', label: 'A long translated label'),
          ..._items,
        ],
      ),
    );
    await _tap(tester, _button);
    expect(tester.getRect(_panel).left, greaterThanOrEqualTo(8));
    expect(tester.getRect(_panel).bottom, lessThanOrEqualTo(182));
    expect(tester.getSize(_row('long')).height, greaterThan(48));
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(_row('scan').hitTestable(), findsOneWidget);
    await _tap(tester, _row('scan'));
    expect(selected, ['scan']);
  });
}
