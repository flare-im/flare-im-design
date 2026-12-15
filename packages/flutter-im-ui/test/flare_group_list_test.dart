import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final search in [true, false]) {
    testWidgets(
      'group action stays separate from row selection (search=$search)',
      (tester) async {
        const group = FlareGroupSummary(
          id: 'alpha',
          name: 'Alpha',
          memberCount: 3,
        );
        final actions = <String>[];
        void select(FlareGroupSummary item) => actions.add('chat ${item.id}');
        Widget info(BuildContext context, FlareGroupSummary item) =>
            FlareIconButton(
              icon: 'info',
              semanticLabel: 'Info ${item.name}',
              onPressed: () => actions.add('info ${item.id}'),
            );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: search
                  ? FlareContactList(
                      items: const [],
                      groupMatches: const [group],
                      onSelectGroup: select,
                      groupTrailingBuilder: info,
                    )
                  : FlareGroupList(
                      items: const [group],
                      onSelect: select,
                      trailingBuilder: info,
                    ),
            ),
          ),
        );
        await tester.tap(find.bySemanticsLabel('Info Alpha'));
        await tester.tap(find.text('Alpha'));
        expect(actions, ['info alpha', 'chat alpha']);
      },
    );
  }

  testWidgets('group shortcuts scroll with a short empty list', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 150,
            child: FlareGroupList(
              items: [],
              header: SizedBox(height: 120, child: Text('Create or join')),
              empty: FlareEmptyState(title: 'No groups'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Create or join'), findsOneWidget);
    await tester.drag(find.byType(FlareGroupList), const Offset(0, -130));
    await tester.pumpAndSettle();
    expect(find.text('No groups').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('group rows work without a host Material ancestor', (
    tester,
  ) async {
    const group = FlareGroupSummary(
      id: 'group-1',
      name: '跨端群聊',
      memberCount: 3,
    );
    FlareGroupSummary? selected;

    // MaterialApp supplies theme/directionality but the home itself has no
    // Material paint surface. This matches the Cupertino-style Flutter hosts
    // that previously threw "No Material widget found" when a row appeared.
    await tester.pumpWidget(
      MaterialApp(
        home: FlareGroupList(
          items: const [group],
          onSelect: (value) => selected = value,
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.text(group.name));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(selected, same(group));
  });
}
