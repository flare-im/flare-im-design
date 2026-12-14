import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const words = FlareStrings();
  final action = find.byKey(const ValueKey('flare-plugin-action-withdraw'));
  final dialog = find.byType(FlareDangerConfirm);
  Finder button(String label) => find.descendant(
    of: dialog,
    matching: find.widgetWithText(FlareButton, label),
  );

  Widget host(
    List<String> calls, {
    String entry = 'Ann',
    String viewer = 'me',
  }) => MaterialApp(
    home: Scaffold(
      body: FlarePluginView(
        viewerId: viewer,
        view: FlarePluginViewModel.fromJson({
          'available': true,
          'title': 'Registration',
          'actions': [
            {'id': 'withdraw', 'label': 'Withdraw mine', 'confirm': entry},
          ],
        }),
        onAction: (id, _) => calls.add(id),
      ),
    ),
  );

  testWidgets('withdraw can be cancelled and only confirmation dispatches', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(host(calls));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(tester.widget<FlareDangerConfirm>(dialog).description, 'Ann');
    expect(calls, isEmpty);
    await tester.tap(button(words.cancel));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(calls, isEmpty);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(button('Withdraw mine'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(calls, ['withdraw']);
  });

  for (final changeViewer in [false, true]) {
    testWidgets(
      'a stale confirmation cannot affect a new ${changeViewer ? 'viewer' : 'entry'}',
      (tester) async {
        final calls = <String>[];
        await tester.pumpWidget(host(calls));
        await tester.tap(action);
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          changeViewer
              ? host(calls, viewer: 'other')
              : host(calls, entry: 'updated'),
        );
        await tester.pumpAndSettle();
        await tester.tap(button('Withdraw mine'));
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
      },
    );
  }
}
