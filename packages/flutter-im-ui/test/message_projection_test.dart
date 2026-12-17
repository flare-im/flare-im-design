import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

// Lifecycle mutation and reactions as the thread renders them; fixtures only.

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

const _strings = FlareStrings();
const _recalled = FlareMessageLifecycle(
  mutation: FlareMessageMutationState.recalled,
);

FlareMessageData _message(
  String id,
  String sender,
  String text, {
  FlareMessageLifecycle? lifecycle,
  List<FlareReactionGroup> reactions = const [],
}) => FlareMessageData(
  id: id,
  senderId: sender,
  senderName: sender == 'me' ? 'Me' : 'Ann',
  content: FlareTextContent(text),
  lifecycle: lifecycle,
  reactions: reactions,
);

void main() {
  testWidgets('the whole picked row toggles by tap or Space with one summary', (
    tester,
  ) async {
    var toggles = 0;
    await tester.pumpWidget(
      _host(
        FlareMessageList(
          currentUserId: 'me',
          messages: [_message('m', 'ann', 'shipped')],
          multiSelectMode: true,
          selectedIds: const {'m'},
          availableIntents: {FlareMessageIntentAction.toggleSelect},
          onIntent: (intent) {
            switch (intent) {
              case FlareRowIntent(
                action: FlareMessageIntentAction.toggleSelect,
              ):
                {
                  toggles++;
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
    final row = tester.getRect(find.byType(FlareMessageBubble));
    expect(row.height, greaterThanOrEqualTo(44));
    await tester.tapAt(row.centerRight - const Offset(1, 0));
    await tester.tap(find.text('shipped'), warnIfMissed: false);
    expect(toggles, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(toggles, 3);
    final check = find.byWidgetPredicate(
      (w) => w is FlareIcon && w.name == 'check',
    );
    final mark = find.ancestor(of: check, matching: selectionMark).first;
    expect(tester.getSize(check), const Size.square(16));
    expect(tester.getSize(mark), const Size.square(22));
    await tester.tap(mark);
    expect(toggles, 4);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('shipped'))),
      isSemantics(isSelected: true, hasTapAction: true),
    );
  });

  testWidgets(
    'selection tint takes 120 ms or is immediate with reduced motion',
    (tester) async {
      Future<void> pump(bool selected, {bool reduce = false}) =>
          tester.pumpWidget(
            _host(
              MediaQuery(
                data: MediaQueryData(disableAnimations: reduce),
                child: FlareMessageBubble(
                  message: _message('m', 'ann', 'shipped'),
                  currentUserId: 'me',
                  multiSelectMode: true,
                  selected: selected,
                  onToggleSelect: (_) {},
                ),
              ),
            ),
          );
      Color? tint() {
        final backdrop = find
            .ancestor(
              of: selectionMark.first,
              matching: find.byType(DecoratedBox),
            )
            .first;
        return (tester.widget<DecoratedBox>(backdrop).decoration
                as BoxDecoration)
            .color;
      }

      await pump(false);
      expect(tester.getSize(selectionMark.first), const Size.square(22));
      await pump(true);
      await tester.pump(const Duration(milliseconds: 60));
      expect(tint()?.a, allOf(greaterThan(0), lessThan(1)));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tint(), const Color(0xffeee8fb));
      await pump(false, reduce: true);
      expect(tint()?.a, 0);
      await pump(true, reduce: true);
      expect(tint(), const Color(0xffeee8fb));
    },
  );

  group('recalled messages', () {
    testWidgets('show a notice instead of their content and take no actions', (
      tester,
    ) async {
      final pressed = <String>[];
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            conversationKind: FlareConversationKind.group,
            messages: [
              _message('1', 'ann', 'secret A', lifecycle: _recalled),
              _message('2', 'me', 'secret B', lifecycle: _recalled),
              _message('3', 'ann', 'still here'),
            ],
            availableIntents: {
              FlareMessageIntentAction.longPress,
              FlareMessageIntentAction.swipeReply,
            },
            onIntent: (intent) {
              switch (intent) {
                case FlareRowIntent(action: FlareMessageIntentAction.longPress):
                  {
                    final message = intent.message;
                    pressed.add(message.id);
                  }
                default:
                  break;
              }
              return null;
            },
          ),
        ),
      );
      expect(find.textContaining('secret'), findsNothing);
      expect(_strings.messageRecalledGroupOther('Ann'), contains('Ann'));
      final groupOther = find.text(_strings.messageRecalledGroupOther('Ann'));
      expect(groupOther, findsOneWidget);
      expect(find.text(_strings.messageRecalledSelf), findsOneWidget);

      expect(find.byKey(const ValueKey('swipe-reply-1')), findsNothing);
      expect(find.byKey(const ValueKey('swipe-reply-2')), findsNothing);
      expect(find.byKey(const ValueKey('swipe-reply-3')), findsOneWidget);
      await tester.longPress(groupOther);
      await tester.longPress(find.text(_strings.messageRecalledSelf));
      await tester.longPress(find.text('still here'));
      expect(pressed, ['3']);
    });

    testWidgets('read as the peer in a single chat, without status, avatar '
        'or selection', (tester) async {
      final toggled = <String>[];
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FlareMessageBubble(
                message: _message('1', 'ann', 'secret A', lifecycle: _recalled),
                currentUserId: 'me',
                rowPresentation: const FlareMessageRowPresentation(
                  showAvatar: true,
                  reserveAvatarSpace: true,
                ),
                multiSelectMode: true,
                onToggleSelect: (message) => toggled.add(message.id),
              ),
              FlareMessageBubble(
                message: _message('2', 'me', 'secret B', lifecycle: _recalled),
                currentUserId: 'me',
                multiSelectMode: true,
                onToggleSelect: (message) => toggled.add(message.id),
              ),
            ],
          ),
        ),
      );
      expect(find.textContaining('secret'), findsNothing);
      expect(find.text(_strings.messageRecalledPeer), findsOneWidget);
      expect(find.text(_strings.messageRecalledSelf), findsOneWidget);
      expect(find.byType(FlareAvatar), findsNothing);
      expect(find.byType(FlareMessageStatus), findsNothing);
      expect(selectionMark, findsNothing);
      await tester.tap(find.text(_strings.messageRecalledPeer));
      expect(toggled, isEmpty);
    });
  });

  group('reactions', () {
    const reactions = [
      FlareReactionGroup(emoji: '👍', count: 2, reactedBySelf: true),
      FlareReactionGroup(emoji: '🎉', count: 1),
    ];

    testWidgets('pills toggle the current user reaction', (tester) async {
      final toggled = <(String, String)>[];
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [
              _message('1', 'ann', 'shipped', reactions: reactions),
              _message(
                '2',
                'me',
                'got it',
                reactions: const [FlareReactionGroup(emoji: '❤️', count: 1)],
              ),
            ],
            availableIntents: {FlareMessageIntentAction.react},
            onIntent: (intent) {
              switch (intent) {
                case FlareReactIntent():
                  {
                    final message = intent.message;
                    final emoji = intent.emoji;
                    toggled.add((message.id, emoji));
                  }
                default:
                  break;
              }
              return null;
            },
          ),
        ),
      );
      await tester.tap(find.text('🎉 1'));
      await tester.tap(find.text('❤️ 1'));
      expect(toggled, [('1', '🎉'), ('2', '❤️')]);
    });

    testWidgets('pills are display-only without a handler', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            messages: [_message('1', 'ann', 'shipped', reactions: reactions)],
          ),
        ),
      );
      expect(find.text('👍 2'), findsOneWidget);
      // Labels, not disabled buttons: nothing to announce as a control.
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('pills do not toggle in multi-select mode', (tester) async {
      final toggled = <String>[];
      await tester.pumpWidget(
        _host(
          FlareMessageList(
            currentUserId: 'me',
            multiSelectMode: true,
            messages: [_message('1', 'ann', 'shipped', reactions: reactions)],
            availableIntents: {FlareMessageIntentAction.react},
            onIntent: (intent) {
              switch (intent) {
                case FlareReactIntent():
                  {
                    final emoji = intent.emoji;
                    toggled.add(emoji);
                  }
                default:
                  break;
              }
              return null;
            },
          ),
        ),
      );
      expect(find.byType(TextButton), findsNothing);
      expect(toggled, isEmpty);
    });
  });
}
