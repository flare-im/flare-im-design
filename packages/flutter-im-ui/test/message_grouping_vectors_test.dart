import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Row presentation, date labels and the unread divider against the shared
/// spec/message-grouping-vectors.json (the Vue, SwiftUI and Compose kits read
/// the same file).
void main() {
  final table =
      jsonDecode(
            File('../../spec/message-grouping-vectors.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final nowMs = table['nowMs'] as int;
  final offset = table['utcOffsetMinutes'] as int;

  Map<String, Object?> rowFact(FlareTimelineRow row) => switch (row) {
    FlareTimelineDateRow r => {'kind': 'date', 'label': r.label.name},
    FlareTimelineUnreadRow() => {'kind': 'unread'},
    FlareTimelineMessageRow r => {
      'kind': 'message',
      'id': r.id,
      'showAvatar': r.presentation.showAvatar,
      'showSenderName': r.presentation.showSenderName,
      'reserveAvatarSpace': r.presentation.reserveAvatarSpace,
      'avatarPlacement': r.presentation.avatarPlacement.name,
      'tail': r.presentation.tail,
    },
  };

  for (final v in (table['cases'] as List).cast<Map<String, dynamic>>()) {
    test(v['name'] as String, () {
      final options = v['options'] as Map<String, dynamic>? ?? const {};
      final items = [
        for (final m in (v['messages'] as List).cast<Map<String, dynamic>>())
          FlareTimelineItem(
            id: m['id'] as String,
            senderId: m['senderId'] as String,
            atMs: m['atMs'] as int,
            surface: FlareMessageSurface.values.byName(m['surface'] as String),
          ),
      ];
      final rows = flareTimelineRows(
        items,
        currentUserId: v['currentUserId'] as String,
        groupConversation: v['conversationKind'] == 'group',
        unreadFromId: v['unreadFromId'] as String?,
        showIncomingAvatar: options['showIncomingAvatar'] as bool? ?? true,
        showSelfAvatar: options['showSelfAvatar'] as bool? ?? true,
        showGroupSenderName: options['showGroupSenderName'] as bool? ?? true,
        nowMs: nowMs,
        utcOffsetMinutes: offset,
      );
      expect(rows.map(rowFact).toList(), v['rows']);
    });
  }

  // The list draws what the rules say: plain date text and a tail on every
  // bubble, with the avatar and the name on each row.
  testWidgets('the date label is plain caption text with no fill', (
    tester,
  ) async {
    for (final colors in [FlareColors.light, FlareColors.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          home: FlareTheme(
            colors: colors,
            child: const Scaffold(body: FlareDatePill(label: '今天')),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(FlareDatePill),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('今天'));
      expect(text.style!.color, colors.textSecondary);
      expect(text.style!.fontSize, FlareSizes.fontSizeSm);
    }
  });

  testWidgets('a list gives every row its avatar, name and tail', (
    tester,
  ) async {
    FlareMessageData m(String id, int at, FlareMessageContent content) =>
        FlareMessageData(
          id: id,
          senderId: 'u1',
          senderName: 'U1',
          sentAtMs: at,
          timeLabel: '09:0$id',
          content: content,
        );
    const base = 1792632600000;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareMessageList(
            currentUserId: 'me',
            conversationKind: FlareConversationKind.group,
            messages: [
              m('1', base, const FlareTextContent('hi')),
              m(
                '2',
                base + 60000,
                const FlareCardContent(userId: 'u9', title: 'Card'),
              ),
              m('3', base + 120000, const FlareTextContent('there')),
            ],
          ),
        ),
      ),
    );
    final bubbles = tester
        .widgetList<FlareMessageBubble>(find.byType(FlareMessageBubble))
        .toList();
    expect(bubbles.map((b) => b.surface), [
      FlareMessageSurface.bubble,
      FlareMessageSurface.card,
      FlareMessageSurface.bubble,
    ]);
    expect(bubbles.map((b) => b.rowPresentation.tail), [true, false, true]);
    expect(bubbles.every((b) => b.rowPresentation.showAvatar), isTrue);
    expect(find.text('U1'), findsNWidgets(3));
  });
}
