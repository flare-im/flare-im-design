import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _strings = FlareStrings();
const _ann = FlareContactPickerEntry(userId: 'a', name: 'Ann');
const _bo = FlareContactPickerEntry(userId: 'b', name: 'Bo');
const _team = FlareForwardTarget(id: 't', name: 'Team');
const _room = FlareForwardTarget(id: 'r', name: 'Review');

void main() {
  testWidgets(
    'contact review keeps search and tab, and removes a revoked member',
    (tester) async {
      final sent = <String>[];
      var cancelled = false;
      Widget picker({
        bool revoked = false,
        bool busy = false,
        String? blocked,
      }) => MaterialApp(
        home: Scaffold(
          body: FlareContactPicker(
            groups: [
              const FlareContactPickerGroup(
                id: flareContactPickerFriends,
                entries: [_ann],
              ),
              FlareContactPickerGroup(
                id: flareContactPickerGroupMembers,
                entries: [if (!revoked) _bo],
              ),
            ],
            shareTarget: _team,
            shareBlockedReason: blocked,
            sending: busy,
            onSelect: (people) => sent.add(people.single.userId),
            onCancel: () => cancelled = true,
          ),
        ),
      );
      await tester.pumpWidget(picker());
      await tester.tap(find.text(_strings.contactPickerGroupMembers));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Bo');
      await tester.pump();
      final row = find.byKey(const ValueKey('flare-contact-picker-b'));
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(find.text('Team'), findsOneWidget);
      expect(find.text(_strings.cardPersonal), findsOneWidget);
      await tester.tap(find.text(_strings.cardShareReselect));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Bo',
      );
      await tester.tap(row);
      await tester.pumpWidget(picker(blocked: _strings.presenceOffline));
      await tester.tap(find.text(_strings.send));
      expect(sent, isEmpty);
      await tester.pumpWidget(picker(revoked: true));
      expect(find.byType(FlareCardShareConfirmation), findsNothing);
      expect(row, findsNothing);

      await tester.pumpWidget(picker());
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_strings.send));
      expect(sent, ['b']);
      await tester.pumpWidget(picker(busy: true));
      await tester.tap(find.text(_strings.cancel));
      await tester.tap(find.text(_strings.cardShareReselect));
      expect(cancelled, isFalse);
      expect(sent, ['b']);
      await tester.pumpWidget(picker());
      await tester.tap(find.text(_strings.cancel));
      expect(cancelled, isTrue);
    },
  );

  testWidgets(
    'forwarding reviews the full selection, then only failed recipients',
    (tester) async {
      final sends = <List<String>>[];
      Widget picker(List<String> selected) => MaterialApp(
        home: Scaffold(
          body: FlareForwardPicker(
            targets: const [_team, _room],
            shareItems: const [
              FlareCardContent(title: 'Ginkgo', kind: FlareCardKind.group),
              FlareTextContent('See you'),
            ],
            selected: selected,
            onConfirm: sends.add,
          ),
        ),
      );
      await tester.pumpWidget(picker(['r', 't']));
      await tester.tap(find.text(_strings.confirmAction));
      await tester.pumpAndSettle();
      expect(sends, isEmpty);
      for (final text in [
        'Team',
        'Review',
        'Ginkgo',
        'See you',
        _strings.cardGroupReadOnly,
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      await tester.tap(find.text(_strings.send));
      expect(sends.single, ['r', 't']);
      await tester.pumpWidget(picker(['r']));
      expect(find.text('Team'), findsNothing);
      expect(find.text('Review'), findsOneWidget);
      await tester.tap(find.text(_strings.send));
      expect(sends.last, ['r']);
    },
  );
}
