import 'dart:convert';
import 'dart:io';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

void main() {
  testWidgets('canonical swipe emits only enabled host-approved actions', (
    tester,
  ) async {
    final actions = <FlareConversationAction>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              child: FlareConversationRow(
                item: const ConversationRowData(
                  id: 'swipe',
                  title: 'Swipe conversation',
                ),
                swipeActions: const [
                  FlareConversationSwipeAction(
                    FlareConversationAction.pin,
                    'Pin',
                  ),
                  FlareConversationSwipeAction(
                    FlareConversationAction.delete,
                    'Delete',
                    enabled: false,
                  ),
                ],
                onAction: actions.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.text('Swipe conversation'), const Offset(-220, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    expect(actions, isEmpty);
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    expect(actions, [FlareConversationAction.pin]);
  });
  testWidgets('a hovered pane row shows the 38x36 menu key over the time', (
    tester,
  ) async {
    final opened = <Offset>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              child: FlareConversationRow(
                item: const ConversationRowData(
                  id: 'hover',
                  title: 'Hover conversation',
                  timestampLabel: '09:12',
                ),
                compact: true,
                onContextMenu: opened.add,
              ),
            ),
          ),
        ),
      ),
    );
    final key = strokeGlyph('more');
    expect(key, findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Hover conversation')));
    await tester.pump();
    expect(key, findsOneWidget);
    final box = tester.getRect(
      find.ancestor(of: key, matching: find.byType(Container)).first,
    );
    expect(box.size, const Size(38, 36));
    expect(box.right, 320 - 6);
    expect(box.top, 2);
    final time = tester.widget<Text>(find.text('09:12'));
    expect(time.style!.color, Colors.transparent);
    await tester.tap(key);
    expect(opened, [Offset(box.left, box.bottom)]);
  });
  testWidgets('swipe draws clear history in the danger colour like delete', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              child: FlareConversationRow(
                item: const ConversationRowData(
                  id: 'swipe',
                  title: 'Swipe conversation',
                ),
                swipeActions: const [
                  FlareConversationSwipeAction(
                    FlareConversationAction.markUnread,
                    'Unread',
                  ),
                  FlareConversationSwipeAction(
                    FlareConversationAction.clearHistory,
                    'Clear',
                  ),
                ],
                onAction: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.text('Swipe conversation'), const Offset(-220, 0));
    await tester.pumpAndSettle();
    final colors = FlareColors.of(
      tester.element(find.byType(FlareConversationRow)),
    );
    SlidableAction action(String label) => tester.widget<SlidableAction>(
      find.widgetWithText(SlidableAction, label),
    );
    expect(action('Unread').backgroundColor, colors.primary);
    expect(
      action('Unread').icon,
      FlareConversationActionSheet.iconFor(FlareConversationAction.markUnread),
    );
    expect(action('Clear').backgroundColor, colors.errorText);
    expect(
      action('Clear').icon,
      FlareConversationActionSheet.iconFor(
        FlareConversationAction.clearHistory,
      ),
    );
  });
  final vectors =
      jsonDecode(
            File(
              '../../spec/conversation-state-vectors.json',
            ).readAsStringSync(),
          )['cases']
          as List;
  for (final vector in vectors) {
    test('conversation ${vector['id']}', () {
      final item = ConversationRowData(
        id: vector['id'],
        title: 'Chat',
        failed: vector['failed'],
        draftPreview: vector['draft'],
        typing: vector['typing'],
        mentioned: vector['mentioned'],
        pinned: vector['pinned'],
        muted: vector['muted'],
        unreadCount: vector['unreadCount'],
      );
      expect(item.previewKind, vector['expectedKind']);
      expect(item.unreadLabel, vector['expectedUnread']);
    });
  }
  for (final width in [240.0, 280.0, 320.0, 360.0]) {
    testWidgets('conversation fits $width with combined state and large text', (
      tester,
    ) async {
      const previewText = 'Long sender: an even longer preview';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(2),
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: const FlareConversationRow(
                    mentionLabel: 'Someone mentioned you in this conversation',
                    item: ConversationRowData(
                      id: 'one',
                      title: 'Very long localized conversation title',
                      preview: previewText,
                      timestampLabel: 'Yesterday at 11:59 PM',
                      pinned: true,
                      muted: true,
                      mentioned: true,
                      unreadCount: 1200,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      // The mention is the preview's red prefix now, in the same line.
      final preview = tester.getRect(
        find.textContaining(previewText, findRichText: true),
      );
      final count = tester.getSize(find.text('999+'));
      final badge = tester.getRect(find.byType(FlareUnreadBadge));
      final row = tester.getRect(find.byType(FlareConversationRow));
      expect(preview.height, greaterThanOrEqualTo(2 * FlareSizes.fontSizeMd));
      expect(preview.width, greaterThanOrEqualTo(2 * FlareSizes.fontSizeMd));
      expect(count.height, greaterThanOrEqualTo(2 * FlareSizes.fontSizeXs));
      expect(badge.top, greaterThanOrEqualTo(preview.bottom));
      // The row's 17 end inset (prototype `.session .entry`).
      expect(badge.right, row.right - 17);
    });
  }
}
