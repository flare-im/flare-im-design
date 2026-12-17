import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// FR-082: the timeline dates the first loaded message and every message on a
// new local calendar day, and nothing else — every bubble already shows its
// time. The unread divider follows the date pill of the same message.

const _strings = FlareStrings();

FlareMessageData _msg(
  String id,
  DateTime at, {
  String sender = 'bob',
  FlareGroupMemberRole? senderRole,
}) => FlareMessageData(
  id: id,
  senderId: sender,
  senderName: sender,
  senderRole: senderRole,
  content: FlareTextContent('text $id'),
  sentAtMs: at.millisecondsSinceEpoch,
);

Widget _list(
  List<FlareMessageData> messages, {
  String? unreadFromId,
  String locale = 'zh-CN',
}) => MaterialApp(
  home: Scaffold(
    body: FlareMessageList(
      messages: messages,
      currentUserId: 'me',
      unreadFromId: unreadFromId,
      locale: locale,
    ),
  ),
);

/// Rows as the reader sees them, top to bottom. The timeline grows upwards
/// from the newest message (a reversed viewport with its centre at the
/// bottom), so element order is not reading order: assert on the geometry.
List<T> _topToBottom<T extends Widget>(WidgetTester tester) {
  final widgets = tester.widgetList<T>(find.byType(T)).toList();
  widgets.sort(
    (a, b) => tester
        .getTopLeft(find.byWidget(a))
        .dy
        .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
  );
  return widgets;
}

List<String> _pills(WidgetTester tester) =>
    _topToBottom<FlareDatePill>(tester).map((pill) => pill.label).toList();

/// The lowest date pill on screen.
Finder _lastPill(WidgetTester tester) =>
    find.byWidget(_topToBottom<FlareDatePill>(tester).last);

void main() {
  group('FlareTimeFormat.timelineDate', () {
    final now = DateTime(2026, 9, 15, 9);
    String label(DateTime time, String locale) => FlareTimeFormat.timelineDate(
      time,
      today: 'Today',
      yesterday: 'Yesterday',
      locale: locale,
      now: now,
    );

    test('today and yesterday use the given words', () {
      expect(label(DateTime(2026, 9, 15, 0, 1), 'zh-CN'), 'Today');
      expect(label(DateTime(2026, 9, 14, 23, 59), 'en-US'), 'Yesterday');
      expect(
        FlareTimeFormat.timelineDate(
          DateTime(2026, 8, 31, 22),
          today: 'Today',
          yesterday: 'Yesterday',
          locale: 'de-DE',
          now: DateTime(2026, 9, 1, 8),
        ),
        'Yesterday',
      );
    });

    test('this year is month and day, an earlier year adds the year', () {
      expect(label(DateTime(2026, 3, 7, 10), 'zh-CN'), '3/7');
      expect(label(DateTime(2026, 3, 7, 10), 'en-GB'), '7/3');
      expect(label(DateTime(2025, 11, 2, 10), 'zh-CN'), '2025/11/2');
      expect(label(DateTime(2025, 11, 2, 10), 'en-US'), '11/2/2025');
    });

    test('sameDay compares the local calendar day', () {
      expect(
        FlareTimeFormat.sameDay(
          DateTime(2026, 9, 15, 0, 0),
          DateTime(2026, 9, 15, 23, 59),
        ),
        isTrue,
      );
      expect(
        FlareTimeFormat.sameDay(
          DateTime(2026, 9, 14, 23, 59),
          DateTime(2026, 9, 15, 0, 0),
        ),
        isFalse,
      );
    });
  });

  group('FlareMessageList date separators', () {
    testWidgets('the first loaded message is dated', (tester) async {
      final now = DateTime.now();
      await tester.pumpWidget(
        _list([_msg('a', DateTime(now.year, now.month, now.day, 0, 5))]),
      );
      expect(_pills(tester), [_strings.today]);
    });

    testWidgets('hours apart on the same day: one pill only', (tester) async {
      final base = DateTime(2024, 5, 1, 8);
      await tester.pumpWidget(
        _list([
          _msg('a', base),
          _msg('b', base.add(const Duration(hours: 3))),
          _msg('c', base.add(const Duration(hours: 9)), sender: 'me'),
        ]),
      );
      expect(_pills(tester), ['2024/5/1']);
    });

    testWidgets('crossing midnight starts a new day, minutes apart or not', (
      tester,
    ) async {
      await tester.pumpWidget(
        _list([
          _msg('a', DateTime(2024, 5, 1, 23, 55)),
          _msg('b', DateTime(2024, 5, 2, 0, 3)),
          _msg('c', DateTime(2024, 5, 2, 9)),
        ]),
      );
      expect(_pills(tester), ['2024/5/1', '2024/5/2']);
      // The second pill sits between the two messages it separates.
      final pill = tester.getRect(_lastPill(tester));
      expect(
        pill.top,
        greaterThanOrEqualTo(tester.getRect(find.text('text a')).bottom),
      );
      expect(
        pill.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('text b')).top),
      );
    });

    testWidgets('yesterday and a previous year, in the given locale', (
      tester,
    ) async {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
      final lastYear = DateTime(now.year - 1, 3, 7, 10);
      await tester.pumpWidget(
        _list([_msg('a', lastYear), _msg('b', yesterday)], locale: 'en-US'),
      );
      expect(_pills(tester), ['3/7/${now.year - 1}', _strings.yesterday]);
    });

    testWidgets('a message without a time starts no day', (tester) async {
      await tester.pumpWidget(
        _list([
          _msg('a', DateTime(2024, 5, 1, 10)),
          const FlareMessageData(
            id: 'pending',
            senderId: 'me',
            senderName: 'me',
            content: FlareTextContent('sending'),
          ),
          _msg('b', DateTime(2024, 5, 1, 11)),
        ]),
      );
      expect(_pills(tester), ['2024/5/1']);
    });

    testWidgets('the unread divider comes after the date pill of its message', (
      tester,
    ) async {
      await tester.pumpWidget(
        _list([
          _msg('a', DateTime(2024, 5, 1, 10)),
          _msg('b', DateTime(2024, 5, 2, 9)),
          _msg('c', DateTime(2024, 5, 2, 9, 1), sender: 'me'),
          _msg('d', DateTime(2024, 5, 2, 9, 2)),
        ], unreadFromId: 'b'),
      );
      expect(_pills(tester), ['2024/5/1', '2024/5/2']);
      final divider = find.byType(FlareUnreadDivider);
      expect(divider, findsOneWidget);
      // The kit's words, with no count.
      expect(find.text(_strings.unreadDivider), findsOneWidget);
      final pill = tester.getRect(_lastPill(tester));
      final line = tester.getRect(divider);
      final message = tester.getRect(find.text('text b'));
      expect(pill.bottom, lessThanOrEqualTo(line.top));
      expect(line.bottom, lessThanOrEqualTo(message.top));
    });

    testWidgets(
      'every incoming group row shows its sender and role across dates',
      (tester) async {
        const role = FlareGroupMemberRole.admin;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareMessageList(
                messages: [
                  _msg('a', DateTime(2024, 5, 1, 23, 58), senderRole: role),
                  _msg('b', DateTime(2024, 5, 1, 23, 59), senderRole: role),
                  _msg('c', DateTime(2024, 5, 2, 0, 0), senderRole: role),
                ],
                currentUserId: 'me',
                conversationKind: FlareConversationKind.group,
                locale: 'zh-CN',
              ),
            ),
          ),
        );
        expect(_pills(tester), ['2024/5/1', '2024/5/2']);
        for (final id in ['a', 'b', 'c']) {
          final row = find.byWidgetPredicate(
            (w) => w is FlareMessageBubble && w.message.id == id,
          );
          expect(row, findsOneWidget);
          expect(
            find.descendant(of: row, matching: find.text('bob')),
            findsOneWidget,
            reason: 'Sender name for message $id',
          );
          expect(
            find.descendant(of: row, matching: find.text('管理员')),
            findsOneWidget,
            reason: 'Sender role for message $id',
          );
        }
      },
    );

    testWidgets('the timeline date is plain text; a floating one keeps its '
        'surface', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FlareDatePill(label: '今天'),
                FlareDatePill(label: '昨天', floating: true),
              ],
            ),
          ),
        ),
      );
      Finder chip(String label) => find.descendant(
        of: find.widgetWithText(FlareDatePill, label),
        matching: find.byType(Container),
      );
      // rules.datePill: plain caption text with no fill.
      expect(chip('今天'), findsNothing);
      final floating =
          tester.widget<Container>(chip('昨天')).decoration! as BoxDecoration;
      expect(floating.border, isNotNull);
      expect(floating.boxShadow, isNotEmpty);
    });
  });
}
