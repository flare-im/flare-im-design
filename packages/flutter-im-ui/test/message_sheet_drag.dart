part of 'sheet_dialog_presenter_test.dart';

void _messageSheetDragTests() {
  testWidgets(
    'a second action during exit cannot pop the chat or restore focus twice',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var restores = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextButton(
              autofocus: true,
              focusNode: focus,
              onPressed: () {},
              child: const Text('Chat'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      focus.addListener(() {
        if (focus.hasFocus) restores++;
      });
      final result = FlareMessageActionSheet.show(
        tester.element(find.text('Chat')),
        availability: const FlareMessageActionAvailability(
          canReply: true,
          canReact: true,
        ),
        reactions: const ['OK'],
      );
      await tester.pumpAndSettle();
      final sheet = tester.widget<FlareMessageActionSheet>(
        find.byType(FlareMessageActionSheet),
      );
      sheet.onAction!('reply');
      sheet.onReact!('OK');
      await tester.pumpAndSettle();
      expect((await result)?.actionId, 'reply');
      expect(find.text('Chat'), findsOneWidget);
      expect(restores, 1);
      expect(focus.hasFocus, isTrue);
    },
  );

  Future<BuildContext> show(
    WidgetTester tester, {
    ValueNotifier<bool>? busy,
    VoidCallback? onTap,
  }) async {
    final host = await _pumpHost(tester, size: _phone);
    FlareBottomSheet.show<void>(
      host,
      presentation: FlareSheetPresentation.message,
      busy: busy,
      builder: (_) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const SizedBox(height: 240, child: Text('Menu')),
      ),
    );
    await tester.pump();
    return host;
  }

  testWidgets(
    'message sheet grabs the painted position mid-entry and settles without a tap',
    (tester) async {
      var taps = 0;
      final host = await show(tester, onTap: () => taps++);
      await tester.pump(FlareMotion.slow ~/ 4);
      final from = tester.getRect(_materialSheet);
      final gesture = await tester.startGesture(from.center);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(
        tester.getRect(_materialSheet),
        from,
        reason: 'finger stopped the clock',
      );
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      final caught = tester.getRect(_materialSheet);
      expect(caught.top, inInclusiveRange(from.top - .1, from.top + 24.1));
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      expect(tester.getRect(_materialSheet).top, closeTo(caught.top + 24, .1));
      expect(_alpha(tester, find.text('Menu')), 1);
      await gesture.up();
      await tester.pump();
      await tester.pump(FlareMotion.fast);
      expect(tester.getBottomLeft(_materialSheet).dy, _phone.height);
      expect(taps, 0);
      Navigator.pop(host);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'disabling motion under a captured sheet keeps the finger and snaps on release',
    (tester) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final host = await show(tester);
      await tester.pumpAndSettle();
      final rest = tester.getRect(_materialSheet);
      final drag = await tester.startGesture(rest.center);
      await drag.moveBy(const Offset(0, 24));
      await drag.moveBy(const Offset(0, 30));
      await tester.pump();
      final held = tester.getRect(_materialSheet);
      expect(held.top, closeTo(rest.top + 30, .1));
      _reduce(tester, true);
      await tester.pump();
      expect(tester.getRect(_materialSheet), held);
      await drag.up();
      await tester.pump();
      expect(tester.getRect(_materialSheet), rest);
      _reduce(tester, false);
      await tester.pump();
      expect(tester.getRect(_materialSheet), rest);
      Navigator.pop(host);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'reduced message drag cancellation releases immediately without a tap',
    (tester) async {
      _reduce(tester, true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var taps = 0;
      final host = await show(tester, onTap: () => taps++);
      final rest = tester.getRect(_materialSheet);
      final drag = await tester.startGesture(rest.center);
      await drag.moveBy(const Offset(0, 24));
      await drag.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(tester.getRect(_materialSheet).top, closeTo(rest.top + 30, .1));
      await drag.cancel();
      await tester.pump();
      expect(tester.getRect(_materialSheet), rest);
      expect(taps, 0);
      Navigator.pop(host);
      await tester.pumpAndSettle();
    },
  );

  for (final still in [false, true]) {
    testWidgets(
      'message drag returns or dismisses on one route, reduced=$still',
      (tester) async {
        _reduce(tester, still);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        var taps = 0;
        final context = await show(tester, onTap: () => taps++);
        await tester.pumpAndSettle();
        final rest = tester.getRect(_materialSheet);
        for (final dy in [60.0, rest.height * .6]) {
          final gesture = await tester.startGesture(rest.center);
          await gesture.moveBy(const Offset(0, 24));
          await gesture.moveBy(Offset(0, dy));
          await tester.pump();
          expect(
            tester.getRect(_materialSheet).top,
            closeTo(rest.top + dy, .1),
          );
          final scrim = tester.widget<AnimatedModalBarrier>(
            find.byType(AnimatedModalBarrier).last,
          );
          expect(
            scrim.color.value!.a,
            closeTo(
              FlareColors.of(context).messageSheetScrim.a *
                  (1 - dy / rest.height),
              .01,
            ),
          );
          await gesture.up();
          await tester.pump();
          if (!still) {
            await tester.pump(const Duration(milliseconds: 12));
            expect(_alpha(tester, find.text('Menu')), 1);
            expect(tester.getRect(_materialSheet).top, greaterThan(rest.top));
            await tester.pump(FlareMotion.fast);
            await tester.pump();
          }
          if (dy == 60) {
            expect(tester.getRect(_materialSheet), rest);
          } else {
            expect(_materialSheet, findsNothing);
          }
          expect(taps, 0);
        }
      },
    );
  }

  testWidgets('busy message sheet ignores drag and back', (tester) async {
    final busy = ValueNotifier(true);
    addTearDown(busy.dispose);
    final host = await show(tester, busy: busy);
    await tester.pumpAndSettle();
    final rest = tester.getRect(_materialSheet);
    await tester.drag(_materialSheet, Offset(0, rest.height));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getRect(_materialSheet), rest);
    busy.value = false;
    await tester.pump();
    Navigator.pop(host);
    await tester.pumpAndSettle();
    expect(_materialSheet, findsNothing);
  });
}
