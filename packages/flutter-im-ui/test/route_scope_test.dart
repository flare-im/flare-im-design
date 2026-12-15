import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('revocation before presentation never builds protected content', (
    tester,
  ) async {
    final scope = FlareRouteScope();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Home')),
      ),
    );
    final result = FlareBottomSheet.show<void>(
      tester.element(find.text('Home')),
      scope: scope,
      builder: (_) => throw StateError('Revoked content was built'),
    );
    scope.revoke();
    await tester.pumpAndSettle();
    await result;
    expect(navigator.currentState!.canPop(), isFalse);
  });

  testWidgets('a scope removes its own stacked sheets, most recent first', (
    tester,
  ) async {
    final scope = FlareRouteScope();
    final closed = <String>[];
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );
    final home = tester.element(find.text('Home'));
    for (final name in ['Editor', 'Audience']) {
      FlareBottomSheet.show<void>(
        home,
        scope: scope,
        builder: (_) => Text(name),
      ).then((_) => closed.add(name));
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);
    }
    scope.revoke();
    scope.revoke();
    await tester.pumpAndSettle();
    expect(closed, ['Audience', 'Editor']);
    expect(find.byType(FlareBottomSheet), findsNothing);
  });
}
