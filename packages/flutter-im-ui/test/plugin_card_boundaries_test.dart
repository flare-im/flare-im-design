import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _card(FlarePluginView child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('same-card status updates replace only the current badge and '
      'revocation drops it immediately', (tester) async {
    late FlarePluginViewModel view;
    FlareContentRegistry.register(
      'status-test',
      (_, _, _) => FlarePluginView(view: view),
    );
    addTearDown(() => FlareContentRegistry.unregister('status-test'));
    Future<void> show(String value, {bool available = true}) {
      view = FlarePluginViewModel(
        available: available,
        title: 'Check-in',
        blocks: [FlarePluginStatusBlock(text: value)],
      );
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageBubble(
              currentUserId: 'me',
              surface: FlareMessageSurface.card,
              message: FlareMessageData(
                id: 'one',
                senderId: 'u',
                senderName: 'User',
                content: const FlareGenericContent(
                  contentType: 'status-test',
                  label: 'Check-in',
                ),
              ),
            ),
          ),
        ),
      );
    }

    final fading = find.descendant(
      of: find.byType(FlarePluginView),
      matching: find.byWidgetPredicate(
        (w) => w is FadeTransition && w.opacity.value < 1,
      ),
    );
    await show('Waiting');
    final before = tester.state(find.byType(FlarePluginView));
    expect(find.text('Waiting'), findsOneWidget);
    expect(fading, findsNothing);
    await show('Finished');
    expect(tester.state(find.byType(FlarePluginView)), same(before));
    expect(find.text('Waiting'), findsNothing);
    expect(find.text('Finished'), findsOneWidget);
    expect(fading, findsOneWidget);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(fading, findsOneWidget);
    await show('Finished', available: false);
    expect(find.text('Finished'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Finished')), findsNothing);
    expect(fading, findsNothing);
  });

  testWidgets('X199 replies stay live from start until the exact end', (
    tester,
  ) async {
    var now = 1800000000000;
    final previous = flarePluginNowMs;
    flarePluginNowMs = () => now;
    addTearDown(() => flarePluginNowMs = previous);
    final replies = <List<int>?>[];
    final view = FlarePluginViewModel(
      available: true,
      title: 'Team sync',
      blocks: [
        FlarePluginTimeBlock(
          atMs: now + 500,
          endMs: now + 1800,
          countdown: true,
        ),
        const FlarePluginChoicesBlock(
          options: [
            FlarePluginChoice(index: 0, label: 'Accept'),
            FlarePluginChoice(index: 1, label: 'Decline'),
          ],
          action: FlarePluginAction(id: 'rsvp', label: 'Reply'),
        ),
      ],
    );
    Widget card({bool offline = false}) => _card(
      FlarePluginView(
        view: view,
        offline: offline,
        onAction: (id, payload) => replies.add(payload.selection),
      ),
    );
    await tester.pumpWidget(card(offline: true));
    expect(find.textContaining('距开始'), findsOneWidget);
    now += 500;
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('进行中'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    expect(replies, isEmpty);
    await tester.pumpWidget(card());
    await tester.tap(find.text('Accept'));
    await tester.pump();
    expect(replies, [
      [0],
    ]);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(card());
    now += 1300;
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.text('进行中'), findsNothing);
    expect(find.text('已结束'), findsOneWidget);
    await tester.tap(find.text('Decline'));
    expect(replies, hasLength(1));
  });
}
