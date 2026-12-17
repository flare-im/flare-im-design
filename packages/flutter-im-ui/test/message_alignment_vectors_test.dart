import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final vectors =
      jsonDecode(
            File('../../spec/message-grouping-vectors.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  for (final vector
      in (vectors['alignmentCases'] as List).cast<Map<String, dynamic>>()) {
    testWidgets(vector['name'] as String, (tester) async {
      final rows = (vector['rows'] as List).cast<Map<String, dynamic>>();
      final rtl = vector['direction'] == 'rtl';
      final messages = [
        for (final (index, row) in rows.indexed)
          FlareMessageData(
            id: row['id'] as String,
            senderId: row['senderId'] as String,
            senderName:
                row['senderName'] as String? ??
                (row['senderId'] as String).toUpperCase(),
            senderRole: row['senderRole'] == 'owner'
                ? FlareGroupMemberRole.owner
                : null,
            sentAtMs: 1792632600000 + index * 30000,
            timeLabel: '09:00',
            content: row['surface'] == 'card'
                ? const FlareCardContent(userId: 'card-user', title: 'Card')
                : FlareTextContent(row['id'] as String),
            status: FlareMessageDeliveryStatus.read,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(
              body: FlareMessageList(
                alignment: FlareMessageAlignment.values.byName(
                  vector['alignment'] as String,
                ),
                currentUserId: 'me',
                conversationKind: FlareConversationKind.values.byName(
                  vector['conversationKind'] as String,
                ),
                messages: messages,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(FlareMessageList);
      for (final row in rows) {
        final id = row['id'];
        final bubble = find.byWidgetPredicate(
          (widget) => widget is FlareMessageBubble && widget.message.id == id,
        );
        final rendered = tester.widget<FlareMessageBubble>(bubble);
        expect(
          rendered.rowPresentation.avatarPlacement.name,
          row['side'],
          reason: id.toString(),
        );
        expect(
          rendered.rowPresentation.tail,
          row['tail'],
          reason: id.toString(),
        );
        expect(rendered.surface!.name, row['surface'], reason: id.toString());
        expect(
          find
              .descendant(
                of: bubble,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is FlareAvatar &&
                      widget.userId == rendered.message.senderId,
                ),
              )
              .evaluate()
              .isNotEmpty,
          row['avatar'],
          reason: id.toString(),
        );
        expect(
          find
              .descendant(
                of: bubble,
                matching: find.text(rendered.message.senderName),
              )
              .evaluate()
              .isNotEmpty,
          row['name'],
          reason: id.toString(),
        );

        final badge = row['roleBadge'] as String?;
        if (badge != null) {
          expect(
            find.descendant(of: bubble, matching: find.text(badge)),
            findsOneWidget,
            reason: id.toString(),
          );
        }

        final surface = find.descendant(
          of: bubble,
          matching: row['tail'] == true
              ? find.byKey(FlareMessageBubble.bubbleSurfaceKey)
              : find.text('Card'),
        );
        final onRight = (row['side'] == 'trailing') != rtl;
        expect(
          tester.getCenter(surface).dx > tester.getCenter(list).dx,
          onRight,
          reason: id.toString(),
        );
        if (row['tail'] == true) {
          final decoration =
              tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
          final radius = decoration.borderRadius! as BorderRadius;
          expect(
            onRight ? radius.topRight.x : radius.topLeft.x,
            FlareSizes.radiusBubbleTail,
          );
          expect(
            decoration.color,
            row['outgoing'] == true
                ? FlareColors.light.messageOutgoingBackground
                : FlareColors.light.messageIncomingBackground,
          );
        }
      }
    });
  }
}
