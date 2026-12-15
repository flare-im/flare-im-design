import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'large directory builds a window and keeps the visible ID after insertion',
    (tester) async {
      int built = 0;
      final contacts = [
        for (var i = 0; i < 10000; i++)
          FlareContact(id: '$i', name: 'A${i.toString().padLeft(5, "0")}'),
      ];
      Widget page(List<FlareContact> rows) => MaterialApp(
        home: Scaffold(
          body: FlareContactList(
            items: rows,
            trailingBuilder: (_, row) {
              built++;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpWidget(page(contacts));
      expect(built, lessThan(50));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1450));
      await tester.pumpAndSettle();
      final anchor = tester
          .widgetList<FlareContactItem>(
            find.byType(FlareContactItem).hitTestable(),
          )
          .first
          .item;
      final before = tester.getTopLeft(find.text(anchor.name));
      await tester.pumpWidget(
        page([
          for (var i = 0; i < 45; i++)
            FlareContact(id: 'insert$i', name: 'A-$i'),
          ...contacts,
        ]),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text(anchor.name)).dy,
        closeTo(before.dy, 1),
      );
    },
  );
}
