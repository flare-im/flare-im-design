import 'dart:async';
import 'dart:convert';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

FlareMessageData _row(FlareMessageEphemeralState state) => FlareMessageData(
  id: 'retained',
  senderId: 'sender',
  senderName: 'Sender',
  lifecycle: FlareMessageLifecycle(ephemeral: state),
  content: state == FlareMessageEphemeralState.readOnce
      ? const FlareImageContent(url: 'https://example.invalid/photo')
      : const FlareTextContent('stale body'),
);

void main() {
  testWidgets(
    'C127 the panel opens a separate text task without changing the draft',
    (tester) async {
      const words = FlareStrings();
      final draft = TextEditingController(text: 'ordinary draft');
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareComposer(
              controller: draft,
              actions: const [
                FlareComposerAction(
                  id: 'poll',
                  label: 'Poll',
                  icon: 'vote',
                  group: FlareComposerAction.interactionGroup,
                ),
              ],
              onBurnAfterRead: () => selected++,
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip(words.composerMore));
      await tester.pumpAndSettle();
      expect(find.byType(FlareFilterTabs), findsNothing);
      await tester.tap(find.text(words.messageBurnText).first);
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(draft.text, 'ordinary draft');
      await tester.pumpWidget(const SizedBox.shrink());
      draft.dispose();
    },
  );

  testWidgets(
    'C126 single picture opt-in removes captions, albums have no switch',
    (tester) async {
      const item = FlareMediaUploadItem(
        id: 'photo',
        name: 'photo',
        state: FlareImageUploadState.selected,
        statusText: '',
      );
      var readOnce = false;
      Future<void> show(List<FlareMediaUploadItem> items) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => FlareComposerMediaPreview(
                items: items,
                captionPlaceholder: 'caption',
                onRemove: (_) {},
                onCancel: () {},
                onSend: () {},
                readOnce: readOnce,
                onReadOnceChanged: (value) => setState(() => readOnce = value),
              ),
            ),
          ),
        ),
      );
      await show([item]);
      const strings = FlareStrings();
      // Caption starts collapsed and expands on demand; hint is hidden until readOnce is active.
      expect(find.byType(FlareTextarea), findsNothing);
      expect(find.text(strings.messageReadOnceHint), findsNothing);
      expect(find.text('caption'), findsOneWidget);
      await tester.tap(find.text(strings.messageReadOnce));
      await tester.pumpAndSettle();
      expect(readOnce, isTrue);
      expect(find.text(strings.messageReadOnceHint), findsOneWidget);
      expect(find.byType(FlareTextarea), findsNothing);
      expect(find.text('caption'), findsNothing);
      readOnce = false;
      await show([
        item,
        const FlareMediaUploadItem(
          id: 'second',
          name: 'second',
          state: FlareImageUploadState.selected,
          statusText: '',
        ),
      ]);
      expect(find.text(strings.messageReadOnce), findsNothing);
      await tester.tap(find.text('caption'));
      await tester.pumpAndSettle();
      expect(find.byType(FlareTextarea), findsOneWidget);
    },
  );

  Future<void> openViewer(
    WidgetTester tester,
    Future<FlareEphemeralContent?> Function() open, {
    bool photo = false,
    FlareRouteScope? session,
  }) async {
    final row = _row(
      photo
          ? FlareMessageEphemeralState.readOnce
          : FlareMessageEphemeralState.burnAfterRead,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FlareContentScope(
              builders: const {},
              onOpenEphemeral: (_) => FlareEphemeralViewer.show(
                context,
                photo: photo,
                open: open,
                scope: session ?? FlareRouteScope(),
              ),
              child: FlareMessageBubble(
                message: row,
                currentUserId: 'recipient',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('stale body'), findsNothing);
    await tester.tap(find.text(const FlareStrings().messageOpenOnce));
    await tester.pump();
    await tester.pump();
  }

  testWidgets(
    'C127 server grant starts a 10 second countdown and erases without a second command',
    (tester) async {
      var opens = 0;
      await openViewer(tester, () async {
        opens++;
        return const FlareEphemeralContent.text(
          'display only',
          Duration(seconds: 10),
        );
      });
      expect(find.text('display only'), findsOneWidget);
      expect(find.text('10 秒后销毁'), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('1 秒后销毁'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('display only'), findsNothing);
      expect(find.byType(FlareEphemeralViewer), findsNothing);
      expect(opens, 1);
    },
  );

  testWidgets(
    'C127 long text keeps the countdown visible and never extends the ten-second limit',
    (tester) async {
      await openViewer(
        tester,
        () async => FlareEphemeralContent.text(
          'line\n' * 100,
          const Duration(minutes: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('10 秒后销毁').hitTestable(), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.byType(FlareEphemeralViewer), findsNothing);
    },
  );

  testWidgets('C127 revoked access discards an unsent protected draft', (
    tester,
  ) async {
    final session = FlareRouteScope();
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final result = FlareBottomSheet.prompt(
      tester.element(find.byType(Scaffold)),
      title: const FlareStrings().messageBurnText,
      scope: session,
      ephemeral: true,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'unsent');
    session.revoke();
    await tester.pumpAndSettle();
    expect(find.text('unsent'), findsNothing);
    expect(await result, isNull);
  });

  testWidgets(
    'C127 close destroys text immediately and account change closes a viewer',
    (tester) async {
      final session = FlareRouteScope();
      for (final close in [true, false]) {
        await openViewer(
          tester,
          () async => const FlareEphemeralContent.text(
            'private',
            Duration(seconds: 10),
          ),
          session: session,
        );
        await tester.pumpAndSettle();
        expect(find.text('private'), findsOneWidget);
        if (close) {
          await tester.binding.handlePopRoute();
        } else {
          session.revoke();
          // FlareRouteScope removes its route in a microtask, before the next frame.
          await tester.idle();
        }
        await tester.pump();
        expect(find.text('private'), findsNothing);
        await tester.pumpAndSettle();
        expect(find.byType(FlareEphemeralViewer), findsNothing);
      }
    },
  );

  testWidgets('C127 leaving the foreground discards an open message', (
    tester,
  ) async {
    await openViewer(
      tester,
      () async =>
          const FlareEphemeralContent.text('private', Duration(seconds: 10)),
    );
    await tester.pumpAndSettle();
    expect(find.text('private'), findsOneWidget);
    try {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(find.text('private'), findsNothing);
      expect(find.byType(FlareEphemeralViewer), findsNothing);
    } finally {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
  });

  testWidgets(
    'C126 only the private image renderer sees the body, and back clears bytes',
    (tester) async {
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAEAAAAAgCAIAAAAt/+nTAAAATklEQVR4nO3PUQkAIBTAwBfOcGYxpSH8OITBAtxm7fN1wwUNaEEDWtCAFjSgBQ1oQQNa0IAWNKAFDWhBA1rQgBY0oAUNaEEDWtCAFjx2ASsgsKacX5PvAAAAAElFTkSuQmCC',
      );
      await openViewer(
        tester,
        () async =>
            FlareEphemeralContent.image(bytes, const Duration(hours: 1)),
        photo: true,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FlarePrivateMemoryImage), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(bytes.any((v) => v != 0), isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FlarePrivateMemoryImage), findsNothing);
      expect(bytes, everyElement(0));
    },
  );

  testWidgets('C126 dismiss while loading cannot reveal late bytes', (
    tester,
  ) async {
    final grant = Completer<FlareEphemeralContent?>();
    await openViewer(tester, () => grant.future, photo: true);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final bytes = base64Decode('AQID');
    grant.complete(
      FlareEphemeralContent.image(bytes, const Duration(minutes: 1)),
    );
    await tester.pump();
    expect(find.byType(FlarePrivateMemoryImage), findsNothing);
    expect(bytes, everyElement(0));
  });

  testWidgets('C128 offline and sender cards expose no open action', (
    tester,
  ) async {
    const words = FlareStrings();
    for (final user in ['recipient', 'sender']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageBubble(
              message: _row(FlareMessageEphemeralState.burnAfterRead),
              currentUserId: user,
            ),
          ),
        ),
      );
      expect(find.text(words.messageOpenOnce), findsNothing);
      expect(
        find.text(words.messageOpenOnline),
        user == 'sender' ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('C128 refusal keeps the body hidden', (tester) async {
    await openViewer(tester, () async => null);
    await tester.pumpAndSettle();
    expect(find.text(const FlareStrings().messageExpired), findsOneWidget);
    expect(find.text('stale body'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  });
  test('C126 retained pictures are not in galleries or downloads', () {
    final row = _row(FlareMessageEphemeralState.readOnce);
    expect(flareImageGalleryItems([row]), isEmpty);
    expect(flareMediaDownloadStateKey(row, row.content), isNull);
  });

  test(
    'C127 a quote and a jump announcement never reproduce retained text',
    () {
      final row = _row(FlareMessageEphemeralState.burnAfterRead);
      const words = FlareStrings();
      expect(
        flareReplyTargetFor(row, words).summary,
        words.messageBurnAfterRead,
      );
      expect(
        flareLocatedAnnouncement(row, words),
        isNot(contains('stale body')),
      );
    },
  );

  test('C128 no menu actions even for moderators or failed sends', () {
    for (final state in FlareMessageEphemeralState.values.skip(1)) {
      expect(
        resolveMessageCapabilities(
          FlareMessageCapabilityInput(
            lifecycle: FlareMessageLifecycle(
              ephemeral: state,
              send: FlareMessageSendState.failed,
            ),
            own: true,
            canModerate: true,
            supportsSave: true,
          ),
        ),
        isEmpty,
        reason: state.name,
      );
    }
  });

  testWidgets(
    'C128 expired row blocks context menu, swipe, selection and stale content',
    (tester) async {
      var calls = 0;
      Future<void> pump({bool selecting = false}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              messages: [_row(FlareMessageEphemeralState.expired)],
              currentUserId: 'recipient',
              multiSelectMode: selecting,
              availableIntents: {
                FlareMessageIntentAction.longPress,
                FlareMessageIntentAction.swipeReply,
                FlareMessageIntentAction.toggleSelect,
              },
              onIntent: (intent) {
                switch (intent) {
                  case FlareRowIntent(
                    action: FlareMessageIntentAction.longPress,
                  ):
                    {
                      calls++;
                    }
                  case FlareRowIntent(
                    action: FlareMessageIntentAction.swipeReply,
                  ):
                    {
                      calls++;
                    }
                  case FlareRowIntent(
                    action: FlareMessageIntentAction.toggleSelect,
                  ):
                    {
                      calls++;
                    }
                  default:
                    break;
                }
                return null;
              },
            ),
          ),
        ),
      );
      await pump();
      await tester.pumpAndSettle();
      expect(find.text('stale body'), findsNothing);
      final notice = find.text(const FlareStrings().messageExpiredTitle);
      expect(
        find.text(const FlareStrings().messageExpiredDetail),
        findsOneWidget,
      );
      expect(notice, findsOneWidget);
      await tester.longPress(notice);
      await tester.drag(notice, const Offset(125, 0));
      await pump(selecting: true);
      await tester.tap(notice);
      expect(calls, 0);
    },
  );

  testWidgets('B-03 sender card and expired bubble use sender copy', (tester) async {
    Widget wrap(FlareStrings strings, Widget child) => MaterialApp(
      home: Scaffold(body: FlareStringsScope(strings: strings, child: child)),
    );
    for (final strings in [const FlareStrings(), flareStringsEnglish]) {
      for (final state in [
        FlareMessageEphemeralState.readOnce,
        FlareMessageEphemeralState.burnAfterRead,
      ]) {
        final photo = state == FlareMessageEphemeralState.readOnce;
        final sent = photo ? strings.messageReadOnceSentHint : strings.messageBurnSentHint;
        final recv = photo ? strings.messageReadOnceHint : strings.messageBurnHint;
        for (final self in [true, false]) {
          await tester.pumpWidget(wrap(
            strings,
            FlareContentScope(
              builders: const {},
              onOpenEphemeral: (_) {},
              child: FlareEphemeralMessageCard(message: _row(state), self: self, selecting: false),
            ),
          ));
          expect(find.text(self ? sent : recv), findsOneWidget);
          expect(find.text(self ? recv : sent), findsNothing);
          expect(find.text(strings.messageOpenOnce), self ? findsNothing : findsOneWidget);
        }
      }
      await tester.pumpWidget(wrap(
        strings,
        FlareMessageList(messages: [_row(FlareMessageEphemeralState.expired)], currentUserId: 'sender'),
      ));
      await tester.pumpAndSettle();
      expect(find.text(strings.messageEphemeralSentExpired), findsOneWidget);
      expect(find.text(strings.messageEphemeralSentExpiredDetail), findsOneWidget);
      expect(find.text('stale body'), findsNothing);
    }
  });
}
