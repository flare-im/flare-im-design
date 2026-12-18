import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The mark a located row wears: the reader has to be able to see which row the
/// jump landed on. The numbers are the shared table
/// (`locate_highlight_vectors_test.dart`); this is the mark reaching the right
/// row, only one row, and leaving when the window closes.
Widget _host(Widget child, {bool reduceMotion = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Scaffold(body: child),
    ),
  ),
);

FlareMessageData _message(String id) => FlareMessageData(
  id: id,
  senderId: 'ann',
  senderName: 'Ann',
  content: FlareTextContent('message $id'),
);

/// The ring is a hard-edged shadow (no blur); the incoming bubble's own
/// elevation (shadows.sm) is blurred, so it is not a mark.
bool _isRing(BoxShadow shadow) => shadow.blurRadius == 0;

/// Every ring drawn anywhere in the tree.
List<BoxShadow> _marks(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(find.byType(DecoratedBox))
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .expand((decoration) => decoration.boxShadow ?? const <BoxShadow>[])
    .where(_isRing)
    .toList();

bool _marksRow(WidgetTester tester, String text) => tester
    .widgetList<DecoratedBox>(
      find.ancestor(of: find.text(text), matching: find.byType(DecoratedBox)),
    )
    .map((box) => box.decoration)
    .whereType<BoxDecoration>()
    .any((decoration) => (decoration.boxShadow ?? const []).any(_isRing));

/// Pumps frames — without advancing the clock, so the window does not run down —
/// until the mark appears. The mark is drawn by the row itself, so it can only
/// appear once that row is built.
Future<void> _untilMarked(WidgetTester tester) async {
  for (var frame = 0; frame < 12 && _marks(tester).isEmpty; frame++) {
    await tester.pump();
  }
}

Future<FlareMessageListController> _pump(
  WidgetTester tester, {
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(400, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = FlareMessageListController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _host(
      FlareMessageList(
        messages: [for (var i = 0; i < 40; i++) _message('m$i')],
        currentUserId: 'me',
        controller: controller,
      ),
      reduceMotion: reduceMotion,
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('a repeated hit on the same row renews the single mark', (
    tester,
  ) async {
    final controller = await _pump(tester, reduceMotion: true);
    controller.scrollToMessage('m35');
    await _untilMarked(tester);
    await tester.pump(const Duration(milliseconds: 1000));
    controller.scrollToMessage('m35');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(_marks(tester), hasLength(1));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
    expect(_marks(tester), isEmpty);
  });

  testWidgets('reducing motion settles an in-flight centering without replay', (
    tester,
  ) async {
    final controller = await _pump(tester);
    expect(controller.scrollToMessage('m32'), isTrue);
    await _untilMarked(tester);
    await tester.pump(FlareMotion.slow ~/ 5);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _host(
        FlareMessageList(
          messages: [for (var i = 0; i < 40; i++) _message('m$i')],
          currentUserId: 'me',
          controller: controller,
        ),
        reduceMotion: true,
      ),
    );
    await tester.pump();
    expect(controller.scroll.position.isScrollingNotifier.value, isFalse);
    final settled = controller.scroll.offset;
    await tester.pump(FlareMotion.slow);
    expect(controller.scroll.offset, closeTo(settled, .1));
    expect(_marksRow(tester, 'message m32'), isTrue);
  });

  testWidgets('newer offscreen jump wins before the first estimate lands', (
    tester,
  ) async {
    final controller = await _pump(tester, reduceMotion: true);
    expect(controller.scrollToMessage('m0'), isTrue);
    expect(controller.scrollToMessage('m18'), isTrue);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_marksRow(tester, 'message m18'), isTrue);
    expect(_marks(tester), hasLength(1));
  });

  testWidgets('a reader drag supersedes an outstanding estimate', (
    tester,
  ) async {
    final controller = await _pump(tester, reduceMotion: true);
    expect(controller.scrollToMessage('m1'), isTrue);
    final scroll = find.byType(CustomScrollView);
    final drag = await tester.startGesture(tester.getCenter(scroll));
    await drag.moveBy(const Offset(0, -60));
    await drag.moveBy(const Offset(0, -140));
    await tester.pump();
    final held = controller.scroll.offset;
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_marks(tester), isEmpty);
    expect(controller.scroll.offset, closeTo(held, .1));
    await drag.cancel();
  });

  testWidgets('quote and controller recheck a loaded target before locating', (
    tester,
  ) async {
    final controller = FlareMessageListController();
    addTearDown(controller.dispose);
    final unavailable = <String>[];
    var allowed = true;
    await tester.pumpWidget(
      _host(
        FlareMessageList(
          messages: [
            _message('original'),
            const FlareMessageData(
              id: 'reply',
              senderId: 'ann',
              senderName: 'Ann',
              content: FlareTextContent('reply'),
              replyTo: FlareReplyTarget(
                messageId: 'original',
                senderName: 'Ann',
                summary: 'quoted text',
              ),
            ),
          ],
          currentUserId: 'me',
          controller: controller,
          canLocateMessage: (id) => allowed && id == 'original',
          availableIntents: {FlareMessageIntentAction.locate},
          onIntent: (intent) {
            switch (intent) {
              case FlareLocateMessageIntent():
                {
                  unavailable.add(intent.targetMessageId);
                }
              default:
                break;
            }
            return null;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    allowed = false;
    expect(controller.scrollToMessage('original'), isFalse);
    await tester.tap(find.text('Ann · quoted text'));
    await tester.pump();
    expect(unavailable, ['original']);
    expect(_marks(tester), isEmpty);
    allowed = true;
    await tester.tap(find.text('Ann · quoted text'));
    await _untilMarked(tester);
    expect(_marksRow(tester, 'message original'), isTrue);
  });

  testWidgets('the row a jump landed on is marked, and fades out of it', (
    tester,
  ) async {
    final controller = await _pump(tester);
    expect(_marks(tester), isEmpty);

    expect(controller.scrollToMessage('m35'), isTrue);
    await _untilMarked(tester);
    expect(_marksRow(tester, 'message m35'), isTrue);
    final arrival = _marks(tester).single;

    await tester.pump(const Duration(milliseconds: 900));
    final later = _marks(tester).single;
    // It fades and reaches further out as it goes.
    expect(later.color.a, lessThan(arrival.color.a));
    expect(later.spreadRadius, greaterThan(arrival.spreadRadius));

    await tester.pumpAndSettle();
    expect(_marks(tester), isEmpty);
  });

  testWidgets('a landed jump is announced, so a reader who cannot see the ring '
      'is told the same thing', (tester) async {
    final announcements = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        final map = message as Map<Object?, Object?>;
        if (map['type'] == 'announce') {
          announcements.add(
            (map['data'] as Map<Object?, Object?>)['message'] as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          ),
    );

    final controller = await _pump(tester);
    expect(controller.scrollToMessage('m35'), isTrue);
    await _untilMarked(tester);
    await tester.pumpAndSettle();

    // The same one line a reply strip would show, named by its sender: the ring says this to everyone
    // who can see it.
    expect(announcements, ['已跳转到 Ann 的消息：message m35']);
  });

  testWidgets('only one row is marked: a second jump moves the mark', (
    tester,
  ) async {
    final controller = await _pump(tester);
    controller.scrollToMessage('m35');
    await _untilMarked(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_marksRow(tester, 'message m35'), isTrue);

    controller.scrollToMessage('m32');
    await tester.pump();
    await tester.pump();
    // Two marked rows would say the jump landed twice.
    expect(_marks(tester), hasLength(1));
    expect(_marksRow(tester, 'message m32'), isTrue);
    expect(_marksRow(tester, 'message m35'), isFalse);

    // The first row's window closing must not take the second row's mark.
    await tester.pump(const Duration(milliseconds: 1250));
    expect(_marksRow(tester, 'message m32'), isTrue);
    await tester.pumpAndSettle();
    expect(_marks(tester), isEmpty);
  });

  testWidgets('a reader who asked for less motion still gets the mark, held '
      'still', (tester) async {
    final controller = await _pump(tester, reduceMotion: true);
    controller.scrollToMessage('m35');
    await _untilMarked(tester);
    final arrival = _marks(tester).single;
    expect(_marksRow(tester, 'message m35'), isTrue);

    await tester.pump(const Duration(milliseconds: 900));
    final later = _marks(tester).single;
    // Less motion is not no answer: the same ring, not moving.
    expect(later.color, arrival.color);
    expect(later.spreadRadius, arrival.spreadRadius);

    await tester.pumpAndSettle();
    expect(_marks(tester), isEmpty);
  });
}
