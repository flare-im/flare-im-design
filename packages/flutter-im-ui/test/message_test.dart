import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

FlareMessageData _msg(
  String id,
  String sender,
  FlareMessageContent content, {
  FlareMessageDeliveryStatus status = FlareMessageDeliveryStatus.sent,
}) => FlareMessageData(
  id: id,
  senderId: sender,
  senderName: sender,
  content: content,
  timeLabel: '14:32',
  status: status,
);

void main() {
  group('FlareMessageContentView', () {
    testWidgets('renders text', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(content: FlareTextContent('hello')),
        ),
      );
      expect(find.text('hello'), findsOneWidget);
    });

    testWidgets('renders file name and size', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(
            content: FlareFileContent(
              name: 'report.pdf',
              url: 'x',
              sizeBytes: 2048,
            ),
          ),
        ),
      );
      expect(find.text('report.pdf'), findsOneWidget);
      // Size and type, the type read off the name.
      expect(find.text('2.0 KB · PDF'), findsOneWidget);
    });

    testWidgets(
      'unknown type uses localized fallback without showing its wire type',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const FlareMessageContentView(
              content: FlareGenericContent(
                contentType: 'vote',
                label: '投票: 午餐',
              ),
            ),
          ),
        );
        expect(find.text('不支持的消息类型'), findsOneWidget);
        expect(find.text('消息类型'), findsNothing);
      },
    );

    testWidgets('registry override renders a custom type', (tester) async {
      FlareContentRegistry.register(
        'vote',
        (context, content, ctx) => const Text('CUSTOM-VOTE'),
      );
      addTearDown(() => FlareContentRegistry.unregister('vote'));
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(
            content: FlareGenericContent(contentType: 'vote', label: 'x'),
          ),
        ),
      );
      expect(find.text('CUSTOM-VOTE'), findsOneWidget);
    });
  });

  group('FlareMessageBubble', () {
    final changing = find.byWidgetPredicate(
      (w) => w is FadeTransition && w.opacity.value < 1,
    );
    testWidgets('status changes fade only the latest mark and stop instantly', (
      tester,
    ) async {
      Future<void> show(
        FlareMessageDeliveryStatus status, {
        bool reduce = false,
      }) => tester.pumpWidget(
        _host(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: FlareMessageStatus(status: status),
          ),
        ),
      );
      final mark = find.descendant(
        of: find.byType(FlareMessageStatus),
        matching: changing,
      );
      await show(FlareMessageDeliveryStatus.pending);
      expect(mark, findsNothing);
      await show(FlareMessageDeliveryStatus.sending);
      final first = tester.widget<FadeTransition>(mark).opacity.value;
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(
        tester.widget<FadeTransition>(mark).opacity.value,
        greaterThan(first),
      );
      await show(FlareMessageDeliveryStatus.sent);
      expect(mark, findsOneWidget);
      await show(FlareMessageDeliveryStatus.read);
      expect(find.byKey(FlareMessageStatus.doubleCheckKey), findsOneWidget);
      expect(mark, findsOneWidget);
      await show(FlareMessageDeliveryStatus.read, reduce: true);
      expect(mark, findsNothing);
      await show(FlareMessageDeliveryStatus.read);
      expect(mark, findsNothing);
      await tester.pump(FlareMotion.fast);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('failed and retrying keep the text and timestamp in place', (
      tester,
    ) async {
      var retries = 0;
      Future<void> show(FlareMessageDeliveryStatus status) => tester.pumpWidget(
        _host(
          SizedBox(
            width: 300,
            child: FlareMessageBubble(
              message: _msg(
                'm',
                'me',
                FlareTextContent('abcdefghij ' * 8),
                status: status,
              ),
              currentUserId: 'me',
              onResend: (_) => retries++,
            ),
          ),
        ),
      );
      final body = find.byKey(FlareMessageBubble.bubbleSurfaceKey);
      await show(FlareMessageDeliveryStatus.sending);
      final frame = tester.getRect(body);
      final time = tester.getRect(find.text('14:32'));
      await show(FlareMessageDeliveryStatus.failed);
      expect(tester.getRect(body), frame);
      expect(tester.getRect(find.text('14:32')), time);
      final retry = tester.getCenter(find.byKey(FlareMessageStatus.retryKey));
      await tester.tapAt(retry);
      expect(retries, 1);
      await show(FlareMessageDeliveryStatus.sending);
      expect(tester.getRect(body), frame);
      expect(tester.getRect(find.text('14:32')), time);
      await tester.tapAt(retry);
      expect(retries, 1);
    });

    testWidgets('retry fits beside a long body and avatar on a narrow phone', (
      tester,
    ) async {
      Future<void> show(FlareMessageDeliveryStatus status) => tester.pumpWidget(
        _host(
          SizedBox(
            width: 300,
            child: FlareMessageBubble(
              message: _msg(
                'm',
                'me',
                FlareTextContent('x' * 62),
                status: status,
              ),
              currentUserId: 'me',
              rowPresentation: const FlareMessageRowPresentation(
                reserveAvatarSpace: true,
                showAvatar: true,
              ),
              onResend: (_) {},
            ),
          ),
        ),
      );
      final body = find.byKey(FlareMessageBubble.bubbleSurfaceKey);
      await show(FlareMessageDeliveryStatus.sending);
      final frame = tester.getRect(body);
      await show(FlareMessageDeliveryStatus.failed);
      expect(tester.getRect(body), frame);
      expect(
        frame.contains(
          tester.getCenter(find.byKey(FlareMessageStatus.retryKey)),
        ),
        isTrue,
      );
    });

    testWidgets('a single edit fades only the marker, a batch is static', (
      tester,
    ) async {
      FlareMessageData row(String id, bool edited) => FlareMessageData(
        id: id,
        senderId: 'a',
        senderName: 'A',
        content: FlareTextContent('$id $edited'),
        timeLabel: '14:32',
        edited: edited,
      );
      final messages = [row('first', false), row('second', false)];
      Future<void> show() => tester.pumpWidget(
        _host(
          FlareMessageList(messages: List.of(messages), currentUserId: 'me'),
        ),
      );
      final fades = find.descendant(
        of: find.byType(FlareMessageBubble),
        matching: changing,
      );
      await show();
      await tester.pumpAndSettle();
      messages[0] = row('first', true);
      await show();
      expect(fades, findsOneWidget);
      expect(
        find.descendant(of: fades, matching: find.textContaining('已编辑')),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: find.text('14:32'), matching: changing),
        findsNothing,
      );
      await tester.pump(FlareMotion.fast);
      expect(fades, findsNothing);
      messages[0] = row('first', false);
      messages[1] = row('second', true);
      await show();
      expect(find.text('second true'), findsOneWidget);
      expect(fades, findsNothing);
    });

    for (final removal in ['recall', 'delete', 'expiry']) {
      testWidgets(
        '$removal removes stale body, actions and semantics immediately',
        (tester) async {
          var replies = 0;
          Future<void> show([FlareMessageLifecycle? lifecycle]) =>
              tester.pumpWidget(
                _host(
                  FlareMessageBubble(
                    message: FlareMessageData(
                      id: 'm',
                      senderId: 'me',
                      senderName: 'Me',
                      content: const FlareTextContent('sensitive'),
                      lifecycle: lifecycle,
                    ),
                    surface: FlareMessageSurface.bubble,
                    currentUserId: 'me',
                    onLongPress: (_) => replies++,
                  ),
                ),
              );
          await show();
          final position = tester.getCenter(find.text('sensitive'));
          expect(find.bySemanticsLabel(RegExp('sensitive')), findsWidgets);
          await show(switch (removal) {
            'recall' => const FlareMessageLifecycle(
              mutation: FlareMessageMutationState.recalled,
            ),
            'delete' => const FlareMessageLifecycle(
              mutation: FlareMessageMutationState.deleted,
            ),
            _ => const FlareMessageLifecycle(
              ephemeral: FlareMessageEphemeralState.expired,
            ),
          });
          expect(find.text('sensitive'), findsNothing);
          expect(find.bySemanticsLabel(RegExp('sensitive')), findsNothing);
          final content = find.descendant(
            of: find.byType(FlareMessageBubble),
            matching: changing,
          );
          expect(content, findsOneWidget);
          await tester.pump(FlareMotion.fast);
          expect(content, findsNothing);
          await tester.longPressAt(position);
          expect(replies, 0);
        },
      );
    }

    testWidgets('own message shows delivery status', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareMessageBubble(
            message: _msg(
              'm1',
              'me',
              const FlareTextContent('hi'),
              status: FlareMessageDeliveryStatus.read,
            ),
            currentUserId: 'me',
          ),
        ),
      );
      expect(find.byKey(FlareMessageStatus.doubleCheckKey), findsOneWidget);
    });

    testWidgets("other's message shows no status tick", (tester) async {
      await tester.pumpWidget(
        _host(
          FlareMessageBubble(
            message: _msg('m1', 'bob', const FlareTextContent('hi')),
            currentUserId: 'me',
          ),
        ),
      );
      expect(find.byType(FlareMessageStatus), findsNothing);
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('system/notification message renders centred, no bubble', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareMessageBubble(
            message: _msg(
              'm1',
              'sys',
              const FlareNotificationContent('Bob 加入了群聊'),
            ),
            currentUserId: 'me',
          ),
        ),
      );
      expect(find.text('Bob 加入了群聊'), findsOneWidget);
    });

    testWidgets('failed status is tappable to resend', (tester) async {
      var resent = false;
      await tester.pumpWidget(
        _host(
          FlareMessageBubble(
            message: _msg(
              'm1',
              'me',
              const FlareTextContent('hi'),
              status: FlareMessageDeliveryStatus.failed,
            ),
            currentUserId: 'me',
            onResend: (_) => resent = true,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.error_rounded));
      expect(resent, isTrue);
    });
  });

  group('FlareMessageList', () {
    testWidgets('empty shows placeholder', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageList(
            messages: [],
            currentUserId: 'me',
            emptyText: 'No messages yet',
          ),
        ),
      );
      expect(find.text('No messages yet'), findsOneWidget);
    });

    testWidgets('renders each message', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [
              _msg('m1', 'bob', const FlareTextContent('one')),
              _msg('m2', 'me', const FlareTextContent('two')),
            ],
          ),
        ),
      );
      expect(find.text('one'), findsOneWidget);
      expect(find.text('two'), findsOneWidget);
    });

    testWidgets('long-press reports the message', (tester) async {
      FlareMessageData? pressed;
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [_msg('m1', 'bob', const FlareTextContent('one'))],
            availableIntents: {FlareMessageIntentAction.longPress},
            onIntent: (intent) {
              switch (intent) {
                case FlareRowIntent(action: FlareMessageIntentAction.longPress):
                  {
                    final m = intent.message;
                    pressed = m;
                  }
                default:
                  break;
              }
              return null;
            },
          ),
        ),
      );
      await tester.longPress(find.text('one'));
      expect(pressed?.id, 'm1');
    });

    testWidgets('swipe-to-reply reports the message without dismissing it', (
      tester,
    ) async {
      FlareMessageData? replied;
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [_msg('m1', 'bob', const FlareTextContent('one'))],
            availableIntents: {FlareMessageIntentAction.swipeReply},
            onIntent: (intent) {
              switch (intent) {
                case FlareRowIntent(
                  action: FlareMessageIntentAction.swipeReply,
                ):
                  {
                    final message = intent.message;
                    replied = message;
                  }
                default:
                  break;
              }
              return null;
            },
          ),
        ),
      );
      await tester.drag(
        find.byKey(const ValueKey('swipe-reply-m1')),
        const Offset(420, 0),
      );
      await tester.pumpAndSettle();
      expect(replied?.id, 'm1');
      expect(find.text('one'), findsOneWidget);
    });
  });

  group('FlarePinnedMessageBar', () {
    testWidgets('empty renders nothing', (tester) async {
      await tester.pumpWidget(_host(const FlarePinnedMessageBar(items: [])));
      expect(find.byIcon(Icons.push_pin_outlined), findsNothing);
    });

    testWidgets('tap focuses and cycles through many', (tester) async {
      final focused = <String>[];
      await tester.pumpWidget(
        _host(
          FlarePinnedMessageBar(
            items: const [
              FlarePinnedMessage(id: 'p1', summary: 'first'),
              FlarePinnedMessage(id: 'p2', summary: 'second'),
            ],
            onFocus: (i) => focused.add(i.id),
          ),
        ),
      );
      expect(find.text('first'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      await tester.tap(find.text('first'));
      await tester.pump();
      expect(focused, ['p1']);
      expect(find.text('second'), findsOneWidget);
    });

    testWidgets('a border.primary hairline closes the bar (G1)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FlarePinnedMessageBar(
            items: [FlarePinnedMessage(id: 'p1', summary: 'first')],
          ),
        ),
      );
      final border =
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text('first'),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(
        (border.border! as Border).bottom,
        BorderSide(color: FlareColors.light.borderPrimary),
      );
    });
  });

  testWidgets('FlareConversationHeader shows identity and fires actions', (
    tester,
  ) async {
    String? actioned;
    await tester.pumpWidget(
      _host(
        FlareConversationHeader(
          identity: const FlareConversationIdentity(
            id: 'team',
            title: 'Team Flare',
            subtitle: '在线',
          ),
          capabilities: const FlareConversationHeaderCapabilities(
            availableActionIds: {'search'},
          ),
          onAction: (action) => actioned = action.id,
        ),
      ),
    );
    expect(find.text('Team Flare'), findsOneWidget);
    expect(find.text('在线'), findsOneWidget);
    await tester.tap(strokeGlyph('search'));
    expect(actioned, 'search');
  });

  group('FlareMessageSliverList', () {
    Widget sliverHost(Widget sliver) =>
        _host(CustomScrollView(slivers: [sliver]));

    testWidgets('builds one row per key via rowBuilder', (tester) async {
      final built = <String>[];
      await tester.pumpWidget(
        sliverHost(
          FlareMessageSliverList(
            keys: const ['m1', 'm2'],
            rowBuilder: (context, key) {
              built.add(key);
              return SizedBox(height: 40, child: Text('row-$key'));
            },
          ),
        ),
      );
      expect(built, ['m1', 'm2']);
      expect(find.text('row-m1'), findsOneWidget);
      expect(find.text('row-m2'), findsOneWidget);
    });

    testWidgets('empty keys show the host placeholder', (tester) async {
      await tester.pumpWidget(
        sliverHost(
          FlareMessageSliverList(
            keys: const [],
            emptyPlaceholder: const Text('no messages here'),
            rowBuilder: (context, key) => const SizedBox.shrink(),
          ),
        ),
      );
      expect(find.text('no messages here'), findsOneWidget);
    });

    testWidgets('empty + loading shows a spinner, not the placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(
        sliverHost(
          FlareMessageSliverList(
            keys: const [],
            loading: true,
            emptyPlaceholder: const Text('no messages here'),
            rowBuilder: (context, key) => const SizedBox.shrink(),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('no messages here'), findsNothing);
    });
  });
}
