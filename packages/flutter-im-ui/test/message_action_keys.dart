part of 'message_action_sheet_test.dart';

void _messageKeyTests() {
  for (final reduced in [false, true]) {
    testWidgets(
      'actions and reactions tint on down, release once, reduced=$reduced',
      (tester) async {
        var picks = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: FlareMessageActionSheet(
                  availability: const FlareMessageActionAvailability(
                    canReact: true,
                  ),
                  actions: const [
                    FlareMessageMenuEntry(
                      id: 'reply',
                      label: 'Reply',
                      icon: 'reply',
                    ),
                    FlareMessageMenuEntry(
                      id: 'report',
                      label: 'Report',
                      icon: 'report',
                    ),
                  ],
                  reactions: const ['OK'],
                  onAction: (_) => picks++,
                  onReact: (_) => picks++,
                ),
              ),
            ),
          ),
        );
        for (final name in ['Reply', 'Report', 'OK']) {
          final label = find.text(name);
          final key = find
              .ancestor(of: label, matching: find.byType(InkWell))
              .first;
          final tint = find.descendant(
            of: key,
            matching: find.byType(AnimatedContainer),
          );
          final rect = tester.getRect(key);
          final gesture = await tester.startGesture(rect.center);
          await tester.pump();
          expect(tint, findsOneWidget);
          final down = tester.widget<AnimatedContainer>(tint);
          expect(down.duration, Duration.zero);
          expect(
            (down.decoration! as BoxDecoration).color,
            FlareColors.of(tester.element(label)).bgHover,
          );
          await gesture.cancel();
          await tester.pump();
          final released = tester.widget<AnimatedContainer>(tint);
          expect(released.duration, reduced ? Duration.zero : FlareMotion.fast);
          await tester.pump(FlareMotion.fast);
          expect(tester.getRect(key), rect);
          expect(picks, 0);
        }
      },
    );
  }

  testWidgets('only enabled message keys expose their single tap action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareMessageActionSheet(
            availability: const FlareMessageActionAvailability(canReact: true),
            actions: const [
              FlareMessageMenuEntry(id: 'reply', label: 'Reply', icon: 'reply'),
              FlareMessageMenuEntry(
                id: 'report',
                label: 'Report',
                icon: 'report',
                enabled: false,
              ),
            ],
            reactions: const ['OK'],
            onAction: (_) {},
            onReact: (_) {},
          ),
        ),
      ),
    );
    for (final label in ['Reply', 'OK', 'Report']) {
      final target = find.bySemanticsLabel(label);
      expect(target, findsOneWidget, reason: label);
      final data = tester.getSemantics(target).getSemanticsData();
      expect(
        data.hasAction(SemanticsAction.tap),
        label != 'Report',
        reason: label,
      );
    }
    semantics.dispose();
  });
}
