import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const group = FlareConversationIdentity(
    id: 'g1',
    title: 'Product room',
    kind: FlareConversationHeaderKind.group,
  );

  test(
    'header actions resolve defaults, capabilities and host configuration',
    () {
      final resolved = resolveConversationHeaderActions(
        identity: group,
        capabilities: const FlareConversationHeaderCapabilities(
          availableActionIds: {'search', 'addMember', 'share', 'task', 'pin'},
        ),
        configuration: const FlareConversationHeaderConfiguration(
          removeActionIds: {'share'},
          actionOverrides: [
            FlareConversationHeaderAction(
              id: 'addMember',
              label: 'Invite people',
              icon: 'person-add',
              placement: FlareConversationHeaderActionPlacement.add,
              order: 30,
              enabled: false,
              disabledReason: 'Read only',
            ),
          ],
        ),
        actions: const [
          FlareConversationHeaderAction(
            id: 'pin',
            label: 'Pin',
            placement: FlareConversationHeaderActionPlacement.primary,
            order: 5,
          ),
          FlareConversationHeaderAction(
            id: 'task',
            label: 'Create task',
            placement: FlareConversationHeaderActionPlacement.add,
            order: 40,
          ),
        ],
      );

      expect(resolved.map((action) => action.id), [
        'pin',
        'search',
        'addMember',
        'task',
      ]);
      expect(resolved[2].enabled, isFalse);
      expect(resolved[2].label, 'Invite people');
    },
  );

  testWidgets('compact header moves excess primary actions into More', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: FlareConversationHeader(identity: group, onAction: _ignore),
          ),
        ),
      ),
    );
    expect(find.text('Product room'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
  });
}

void _ignore(FlareConversationHeaderAction action) {}
