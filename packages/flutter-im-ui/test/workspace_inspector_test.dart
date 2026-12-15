import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [900.0, 1360.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'inspector owns the only moving surface at $width, rtl=$rtl',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 850);
          addTearDown(tester.view.reset);
          var taps = 0;
          Future<void> show(
            String? name, {
            bool reduce = false,
            String owner = 'A',
          }) => tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 850),
                  disableAnimations: reduce,
                ),
                child: Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: Scaffold(
                    body: FlareAppLayout(
                      primary: const ColoredBox(
                        color: Colors.white,
                        key: ValueKey('list'),
                      ),
                      content: ColoredBox(
                        color: Colors.grey,
                        key: ValueKey(owner),
                      ),
                      activePane: name == null
                          ? FlareWorkspacePane.content
                          : FlareWorkspacePane.detail,
                      hasDetail: name != null,
                      detail: name == null
                          ? null
                          : GestureDetector(
                              key: ValueKey(name),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => taps++,
                              child: Center(child: Text(name)),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          );
          Finder byId(String id) => find.byKey(ValueKey(id));
          Rect chat() => tester.getRect(byId('A'));
          double x(String id) => tester.getCenter(byId(id)).dx;
          double alpha(String id) => tester
              .widgetList<FadeTransition>(
                find.ancestor(
                  of: byId(id),
                  matching: find.byType(FadeTransition),
                ),
              )
              .fold(1.0, (a, f) => a * f.opacity.value);
          await show(null);
          final list = tester.getRect(byId('list'));
          final closed = chat();
          await show('Profile');
          final open = chat();
          expect(open.width < closed.width, width > 1000);
          final start = x('Profile');
          expect(alpha('Profile'), FlareOpacity.inspector);
          await tester.pump(FlareMotion.normal ~/ 2);
          expect(alpha('Profile'), inExclusiveRange(FlareOpacity.inspector, 1));
          expect(chat(), open);
          await tester.tap(byId('Profile'));
          expect(taps, 1);
          await tester.pumpAndSettle();
          expect(
            start - x('Profile'),
            closeTo((rtl ? -1 : 1) * FlareSizes.componentInspectorOffset, .1),
          );
          expect(tester.getRect(byId('list')), list);
          final end = x('Profile');
          await show('Search');
          expect(byId('Profile'), findsNothing);
          expect(alpha('Search'), FlareOpacity.peer);
          expect(x('Search'), end);
          await tester.pumpAndSettle();
          final point = tester.getCenter(byId('Search'));
          await show(null);
          expect(chat(), closed);
          await tester.pump(FlareMotion.fast ~/ 2);
          expect(alpha('Search'), lessThan(1));
          expect(find.bySemanticsLabel('Search'), findsNothing);
          await tester.tapAt(point);
          expect(taps, 1);
          final closingX = x('Search');
          await show('Search');
          expect(x('Search'), closeTo(closingX, .1));
          await show('Search', reduce: true);
          expect(x('Search'), end);
          expect(alpha('Search'), 1);
          await show(null, reduce: true);
          expect(byId('Search'), findsNothing);
          await show('Profile');
          await tester.pump(FlareMotion.normal ~/ 2);
          await show(null, owner: 'B');
          expect(byId('Profile'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
