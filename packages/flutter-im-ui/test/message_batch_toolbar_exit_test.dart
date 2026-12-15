import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/src/components/flare_message_batch_toolbar.dart';

import 'glyph_finder.dart';

/// The toolbar owns leaving the selection: Escape and the system back exit it, an editable
/// control keeps its own Escape, and a running batch consumes both without exiting.
void main() {
  const caps = FlareMessageBatchCapabilities(delete: true);
  Widget host({required VoidCallback? onExit, bool busy = false}) =>
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const TextField(key: Key('draft')),
              FlareMessageBatchToolbar(
                selectedIds: const ['a'],
                total: 3,
                capabilities: caps,
                busy: busy,
                onExit: onExit,
              ),
            ],
          ),
        ),
      );

  testWidgets('message action and exit glyphs follow the window width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final width in [320.0, 1024.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(host(onExit: () {}));
      final selectAll = find.byIcon(Icons.done_all);
      final delete = strokeGlyph('delete');
      final close = strokeGlyph('close');
      expect(selectAll, findsOneWidget);
      expect(delete, findsOneWidget);
      expect(close, findsNWidgets(2));
      final size = Size.square(width == 320 ? 24 : 16);
      expect(tester.getSize(selectAll), size);
      expect(tester.getSize(delete), size);
      for (final icon in close.evaluate()) {
        expect(icon.size, size);
      }
    }
  });

  testWidgets('Escape leaves the selection, unless a text field has focus', (
    tester,
  ) async {
    var exits = 0;
    await tester.pumpWidget(host(onExit: () => exits++));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(exits, 1);
    // Typing: the field's Escape comes first; the toolbar leaves it alone.
    await tester.tap(find.byKey(const Key('draft')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(exits, 1);
  });

  testWidgets('a running batch consumes Escape and back without exiting', (
    tester,
  ) async {
    var exits = 0;
    await tester.pumpWidget(host(onExit: () => exits++, busy: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(exits, 0);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    // A vetoed pop counts as handled: consumed, the page stays, nothing exits.
    expect(await navigator.maybePop(), isTrue);
    expect(exits, 0);
  });

  testWidgets(
    'the system back leaves the selection before it leaves the page',
    (tester) async {
      var exits = 0;
      await tester.pumpWidget(host(onExit: () => exits++));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      // Consumed by the toolbar (the page stays), and the selection is gone.
      expect(await navigator.maybePop(), isTrue);
      expect(exits, 1);
    },
  );

  testWidgets('without an exit handler nothing is claimed', (tester) async {
    await tester.pumpWidget(host(onExit: null));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    // Nothing vetoes the pop: on the root route it simply bubbles to the system.
    expect(await navigator.maybePop(), isFalse);
    expect(tester.takeException(), isNull);
  });
}
