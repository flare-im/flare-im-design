import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The group read ring of FlareMessageMeta (receipt `markRules.ring` and
/// `ringLabel`): 17 wide after the time, its summary on hover, an image
/// without a listener and a button with one.
Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

const _partial = FlareMessageReadSummary(
  readCount: 2,
  unreadCount: 3,
  total: 5,
);

void main() {
  const strings = FlareStrings();
  final ring = find.byKey(FlareMessageMeta.readRingKey);

  testWidgets('standalone group metadata reserves the fallback tap square', (
    tester,
  ) async {
    var opened = 0;
    Future<void> show(FlareMessageReadSummary? summary) => tester.pumpWidget(
      _host(
        FlareMessageMeta(
          timestamp: '10:00',
          group: true,
          status: FlareMessageDeliveryStatus.sent,
          placement: FlareMessageMetaPlacement.below,
          readSummary: summary,
          onReadReceiptOpen: () => opened++,
        ),
      ),
    );
    await show(null);
    final meta = find.byType(FlareMessageMeta);
    final frame = tester.getRect(meta);
    await show(_partial);
    expect(tester.getRect(meta), frame);
    expect(tester.getSize(ring), const Size.square(FlareSizes.touchTarget));
    await tester.tap(ring);
    expect(opened, 1);
  });

  testWidgets('disabled group receipts keep their slot without a hit target', (
    tester,
  ) async {
    var opened = 0;
    Future<void> show(bool selecting) => tester.pumpWidget(
      _host(
        FlareMessageBubble(
          message: const FlareMessageData(
            id: 'group',
            senderId: 'me',
            senderName: 'Me',
            timeLabel: '10:00',
            content: FlareTextContent('group content'),
            readSummary: _partial,
            reactions: [FlareReactionGroup(emoji: 'OK', count: 1)],
          ),
          currentUserId: 'me',
          conversationKind: FlareConversationKind.group,
          multiSelectMode: selecting,
          onReadReceiptOpen: (_) => opened++,
        ),
      ),
    );
    await show(false);
    final meta = find.byType(FlareMessageMeta);
    final before = tester.getSize(meta);
    await tester.tap(ring);
    expect(opened, 1);
    await show(true);
    expect(tester.getSize(meta), before);
    await tester.tap(ring);
    expect(opened, 1);
  });

  for (final withReaction in [false, true]) {
    testWidgets('the group check reserves the ring and touch room '
        '(reaction $withReaction)', (tester) async {
      var opened = 0;
      Future<void> show(FlareMessageReadSummary? summary) => tester.pumpWidget(
        _host(
          FlareMessageBubble(
            message: FlareMessageData(
              id: 'card',
              senderId: 'me',
              senderName: 'Me',
              content: const FlareCardContent(userId: 'u', title: 'Alice'),
              timeLabel: '12:00',
              readSummary: summary,
              reactions: [
                if (withReaction)
                  const FlareReactionGroup(emoji: 'A', count: 1),
              ],
            ),
            currentUserId: 'me',
            conversationKind: FlareConversationKind.group,
            onReadReceiptOpen: (_) => opened++,
          ),
        ),
      );
      final row = find.byType(FlareMessageBubble);
      await show(null);
      final before = tester.getRect(row);
      final beforeTime = tester.getRect(find.text('12:00'));
      final check = tester.getCenter(find.byType(FlareMessageStatus));
      await tester.tapAt(check);
      expect(opened, 0);
      await show(_partial);
      expect(tester.getRect(row), before);
      expect(tester.getRect(find.text('12:00')), beforeTime);
      expect(tester.getCenter(ring), check);
      final fade = find.ancestor(
        of: ring,
        matching: find.byWidgetPredicate(
          (w) => w is FadeTransition && w.opacity.value < 1,
        ),
      );
      expect(fade, findsOneWidget);
      await tester.tapAt(check.translate(0, FlareSizes.touchTarget / 2 - 1));
      expect(opened, 1);
      await tester.pump(FlareMotion.fast);
      await show(
        const FlareMessageReadSummary(readCount: 5, unreadCount: 0, total: 5),
      );
      expect(fade, findsNothing);
      expect(tester.getRect(row), before);
      await show(null);
      await tester.tapAt(check);
      expect(opened, 1);
      expect(tester.getRect(row), before);
    });
  }

  testWidgets('without a listener the ring is an image named by its summary', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const FlareMessageMeta(
          timestamp: '10:00',
          status: FlareMessageDeliveryStatus.sent,
          group: true,
          readSummary: _partial,
        ),
      ),
    );
    expect(ring, findsOneWidget);
    expect(find.byType(FlareMessageStatus), findsNothing);
    expect(find.bySemanticsLabel('2 人已读，3 人未读'), findsOneWidget);
    expect(
      tester
          .widget<Tooltip>(
            find.descendant(of: ring, matching: find.byType(Tooltip)),
          )
          .message,
      '2 人已读，3 人未读',
    );
    semantics.dispose();
  });

  testWidgets('C242 hover and focus share the read counts until exit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        FlareMessageMeta(
          status: FlareMessageDeliveryStatus.sent,
          group: true,
          readSummary: _partial,
          onReadReceiptOpen: () {},
        ),
      ),
    );
    final counts = find.text('2 人已读，3 人未读', findRichText: true);
    final center = tester.getCenter(ring);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer();
    await pointer.moveTo(center);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(counts, findsOneWidget);
    await pointer.removePointer();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(counts, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(counts, findsOneWidget);
    expect(tester.getCenter(ring), center);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(counts, findsNothing);
  });

  testWidgets('with a listener it is a button: tap, Enter and Space open', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var opened = 0;
    await tester.pumpWidget(
      _host(
        FlareMessageMeta(
          timestamp: '10:00',
          status: FlareMessageDeliveryStatus.read,
          group: true,
          readSummary: _partial,
          onReadReceiptOpen: () => opened++,
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('2 人已读，3 人未读, ${strings.messageReadRingOpen}'),
      findsOneWidget,
    );
    await tester.tap(ring);
    expect(opened, 1);
    // A tap inside its 48 square but off the ring still opens.
    await tester.tapAt(
      tester.getCenter(ring).translate(FlareSizes.touchTarget / 2 - 3, 0),
    );
    expect(opened, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(opened, 4);
    semantics.dispose();
  });

  testWidgets('the ring is 17, white on a bubble and the read colour '
      'elsewhere', (tester) async {
    Future<CustomPaint> paintOf(Color? tint) async {
      await tester.pumpWidget(
        _host(
          FlareMessageMeta(
            status: FlareMessageDeliveryStatus.sent,
            group: true,
            readSummary: _partial,
            tint: tint,
          ),
        ),
      );
      final paint = find.descendant(
        of: ring,
        matching: find.byType(CustomPaint),
      );
      expect(
        tester.getSize(paint.last),
        const Size.square(FlareSizes.componentReadReceiptRingSize),
      );
      return tester.widget<CustomPaint>(paint.last);
    }

    final plain = await paintOf(null);
    final onBubble = await paintOf(Colors.white);
    expect(plain.painter, isNot(onBubble.painter));
    // The painter repaints when its colour, state or share changes.
    expect(onBubble.painter!.shouldRepaint(plain.painter!), isTrue);
  });

  testWidgets('a group message without a valid summary shows one check', (
    tester,
  ) async {
    for (final summary in const <FlareMessageReadSummary?>[
      null,
      FlareMessageReadSummary(readCount: 3, unreadCount: 3, total: 5),
      FlareMessageReadSummary(readCount: 0, unreadCount: 0, total: 0),
    ]) {
      await tester.pumpWidget(
        _host(
          FlareMessageMeta(
            status: FlareMessageDeliveryStatus.read,
            group: true,
            readSummary: summary,
          ),
        ),
      );
      expect(ring, findsNothing);
      expect(find.byKey(FlareMessageStatus.doubleCheckKey), findsNothing);
      expect(
        tester
            .widget<FlareMessageStatus>(find.byType(FlareMessageStatus))
            .status,
        FlareMessageDeliveryStatus.sent,
      );
    }
  });

  testWidgets('the picker: arrows move, Escape closes with escaped', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox.square(dimension: 40);
          },
        ),
      ),
    );
    final result = FlareMessageReactionPicker.show(
      context,
      anchor: const Rect.fromLTWH(100, 100, 0, 0),
      selected: {flareQuickReactions[1]},
    );
    await tester.pumpAndSettle();
    expect(
      Focus.of(
        tester.element(find.text(flareQuickReactions.first)),
      ).hasPrimaryFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(
      Focus.of(
        tester.element(find.text(flareQuickReactions[1])),
      ).hasPrimaryFocus,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await result, FlareMessageReactionPicker.escaped);
  });
}
