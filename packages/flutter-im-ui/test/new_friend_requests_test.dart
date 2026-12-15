import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// A request's source ("通过名片添加，由 X 推荐") is its own secondary line
// under the message, never sharing the message's line.

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('one quiet line tracks measured request tabs in $direction', (
      tester,
    ) async {
      Future<void> tabs(
        String selected, {
        int count = 2,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: FlareFilterTabs(
                  appearance: FlareFilterTabsAppearance.quiet,
                  options: [
                    FlareFilterTabOption(
                      value: 'in',
                      label: 'In',
                      badge: count,
                    ),
                    const FlareFilterTabOption(value: 'out', label: 'Outgoing'),
                  ],
                  selected: selected,
                  onSelect: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final line = find.byKey(const ValueKey('flare-filter-indicator'));
      double center(String label) => tester
          .getCenter(
            find
                .ancestor(of: find.text(label), matching: find.byType(InkWell))
                .first,
          )
          .dx;
      double x() {
        expect(line, findsOneWidget);
        double? result;
        expect(
          line,
          paints..something((method, args) {
            if (method != #drawRRect) return false;
            result = (args.first as RRect).center.dx;
            return true;
          }),
        );
        return tester.getTopLeft(line).dx + result!;
      }

      await tabs('in');
      final start = center('In');
      expect(x(), start);
      await tabs('out');
      expect(x(), start);
      await tester.pump(const Duration(milliseconds: 100));
      final mid = x();
      final end = center('Outgoing');
      expect(
        (mid - start) / (end - start),
        closeTo(FlareMotion.normalCurve.transform(.5), .001),
      );
      await tabs('in');
      expect(x(), closeTo(mid, .001));
      await tester.pump(FlareMotion.normal);
      expect(x(), start);
      await tabs('in', count: 84);
      expect(x(), center('In'));
      await tabs('out');
      await tester.pump(const Duration(milliseconds: 30));
      await tabs('out', reduced: true);
      expect(x(), center('Outgoing'));
      await tabs('out');
      expect(x(), center('Outgoing'));
    });
  }

  testWidgets('draws the source on its own line under the message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareNewFriendRequests(
            items: const [
              FlareFriendRequest(
                id: 'r1',
                name: 'Cleo',
                message: '我是 Cleo',
                source: '通过名片添加，由 Ann 推荐',
              ),
              FlareFriendRequest(id: 'r2', name: 'Ann', message: 'Hi'),
            ],
            onAccept: (_) {},
            onReject: (_) {},
          ),
        ),
      ),
    );
    final source = find.byKey(const ValueKey('flare-friend-request-source-r1'));
    expect(source, findsOneWidget);
    expect(tester.widget<Text>(source).data, '通过名片添加，由 Ann 推荐');
    expect(tester.widget<Text>(source).maxLines, 1);
    // Its own line: below the message, not beside it.
    final message = tester.getRect(find.text('我是 Cleo'));
    final line = tester.getRect(source);
    expect(line.top, greaterThanOrEqualTo(message.bottom));
    expect(line.left, message.left);
    // A request without a source keeps its two lines.
    expect(
      find.byKey(const ValueKey('flare-friend-request-source-r2')),
      findsNothing,
    );
  });
}
