import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'flow modal preserves three nested providers and closes idempotently',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (inner) {
              context = inner;
              return const Scaffold();
            },
          ),
        ),
      );
      final stack = FlarePluginFlowStack();
      Future<FlarePluginFlowDismissal>? open(String id, [String? parent]) =>
          stack.open(
            context,
            id: id,
            parentId: parent,
            builder: (_) => FlarePluginFlowModal(
              providerName: 'Provider $id',
              providerIcon: 'lock',
              onClose: () =>
                  stack.close(id, FlarePluginFlowDismissal.cancelled),
              child: const SizedBox.shrink(),
            ),
          );

      final first = open('one')!;
      await tester.pumpAndSettle();
      expect(find.text('Provider one'), findsOneWidget);
      expect(open('one'), isNull);
      expect(open('orphan', 'missing'), isNull);
      final second = open('two', 'one')!;
      await tester.pumpAndSettle();
      final third = open('three', 'two')!;
      await tester.pumpAndSettle();
      expect(find.text('Provider three'), findsOneWidget);
      expect(open('four', 'three'), isNull);

      final top = find.ancestor(
        of: find.text('Provider three'),
        matching: find.byType(FlarePluginFlowModal),
      );
      await tester.tap(
        find.descendant(of: top, matching: find.byType(FlareIconButton)),
      );
      await tester.pumpAndSettle();
      expect(await third, FlarePluginFlowDismissal.cancelled);
      expect(find.text('Provider two'), findsOneWidget);
      stack.close('three', FlarePluginFlowDismissal.finished);
      stack.close('two', FlarePluginFlowDismissal.finished);
      stack.close('two', FlarePluginFlowDismissal.finished);
      await tester.pumpAndSettle();
      expect(await second, FlarePluginFlowDismissal.finished);
      expect(find.text('Provider one'), findsOneWidget);
      stack.reset();
      await tester.pumpAndSettle();
      expect(await first, FlarePluginFlowDismissal.finished);
    },
  );
}
