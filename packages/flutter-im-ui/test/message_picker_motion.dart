part of 'message_action_sheet_test.dart';

void _pickerMotionTests() {
  const anchor = Rect.fromLTWH(125, 140, 0, 0);
  for (final reaction in [false, true]) {
    testWidgets(
      'a second activation leaves the chat intact, reaction=$reaction',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: Text('Host')));
        final host = tester.element(find.text('Host'));
        unawaited(
          Navigator.of(host).push<void>(
            MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('Chat')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.text('Chat'));
        final result = reaction
            ? FlareMessageReactionPicker.show(context, anchor: anchor)
            : FlareActionMenu.show(
                context,
                anchor: anchor,
                label: 'Options',
                items: const [FlareActionItem(id: 'reply', label: 'Reply')],
                presentation: FlareActionMenuPresentation.anchored,
              );
        await tester.pumpAndSettle();
        final target = find.text(
          reaction ? flareQuickReactions.first : 'Reply',
        );
        await tester.tap(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(find.text('Chat'), findsOneWidget);
        expect(await result, reaction ? flareQuickReactions.first : 'reply');
      },
    );

    testWidgets('anchored ${reaction ? 'reaction' : 'menu'} scales from '
        'its point with an opaque backing until exit', (tester) async {
      final trigger = FocusNode();
      addTearDown(trigger.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextButton(
              autofocus: true,
              focusNode: trigger,
              onPressed: () {},
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.text('Open'));
      final result = reaction
          ? FlareMessageReactionPicker.show(context, anchor: anchor)
          : FlareActionMenu.show(
              context,
              anchor: anchor,
              label: 'Options',
              items: const [FlareActionItem(id: 'reply', label: 'Reply')],
              presentation: FlareActionMenuPresentation.anchored,
            );
      await tester.pump();
      final label = find.text(reaction ? flareQuickReactions.first : 'Reply');
      final backing = find
          .ancestor(
            of: label,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color ==
                      FlareColors.of(context).bgElevated,
            ),
          )
          .first;
      double alpha(Finder target) => tester
          .widgetList(
            find.ancestor(
              of: target,
              matching: find.byWidgetPredicate(
                (w) => w is Opacity || w is FadeTransition,
              ),
            ),
          )
          .fold<double>(
            1,
            (a, w) =>
                a *
                (w is Opacity
                    ? w.opacity
                    : (w as FadeTransition).opacity.value),
          );
      final first = tester.getRect(backing);
      expect(alpha(backing), 1);
      expect(alpha(label), FlareOpacity.menu);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(backing), 1);
      expect(alpha(label), inExclusiveRange(FlareOpacity.menu, 1));
      await tester.pumpAndSettle();
      final end = tester.getRect(backing);
      expect(
        first.width / end.width,
        closeTo(FlareSizes.componentMenuScale, .001),
      );
      expect(first.left, closeTo(anchor.left, .01));
      expect(end.left, anchor.left);
      expect(alpha(label), 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(
        await result,
        reaction ? FlareMessageReactionPicker.escaped : null,
      );
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(label.hitTestable(), findsNothing);
      expect(alpha(backing), 1);
      expect(alpha(label), inExclusiveRange(0, 1));
      expect(trigger.hasPrimaryFocus, isTrue);
      expect(tester.getRect(backing), end);
      await tester.pumpAndSettle();
      expect(label, findsNothing);
    });
  }
}
