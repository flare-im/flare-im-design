import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _redPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==';
const _redDataUrl = 'data:image/png;base64,$_redPng';

/// Builds the exact host ChatScreen + FlareIMAppKit two-pane scaffold structure
/// used in `flare-im-examples/apps/flare-im-flutter-app`.
Widget _buildHostApp({
  required FlareMessageListController listController,
  required FocusNode composerFocus,
  required TextEditingController composerController,
  FlareReplyTarget? replyTo,
  VoidCallback? onCancelReply,
  bool Function(String text)? onSend,
}) {
  final messages = <FlareMessageData>[
    FlareMessageData(
      id: 'm-text-1',
      senderId: 'peer',
      senderName: 'QA Android Sender A',
      content: const FlareTextContent('Hello before album'),
    ),
    FlareMessageData(
      id: 'm-album-3',
      senderId: 'me',
      senderName: 'Me',
      content: FlareImageGroupContent(
        images: List.generate(
          3,
          (_) => const FlareImageContent(
            url: _redDataUrl,
            width: 800,
            height: 800,
          ),
        ),
      ),
    ),
    FlareMessageData(
      id: 'm-album-9',
      senderId: 'me',
      senderName: 'Me',
      content: FlareImageGroupContent(
        images: List.generate(
          9,
          (_) => const FlareImageContent(
            url: _redDataUrl,
            width: 800,
            height: 800,
          ),
        ),
      ),
    ),
    FlareMessageData(
      id: 'm-long-1',
      senderId: 'peer',
      senderName: 'QA Android Sender A',
      content: const FlareImageContent(
        url: _redDataUrl,
        width: 800,
        height: 4000,
      ),
    ),
  ];

  return MaterialApp(
    home: FlareIMAppKit(
      configuration: const FlareIMAppConfiguration(
        features: FlareFeatureSet({'conversations'}),
        navigation: [
          FlareNavigationGroup(
            id: 'main',
            items: [
              FlareNavigationItem(
                id: 'chats',
                label: '消息',
                icon: 'chats',
              ),
            ],
          ),
        ],
      ),
      activeNavigationId: 'chats',
      destinationBuilder: (context, id) => FlareConversationWorkspace(
        activePane: FlarePane.chat,
        list: const ColoredBox(color: Colors.white),
        chat: Scaffold(
          appBar: FlareConversationHeader(
            identity: const FlareConversationIdentity(
              id: 'conv-1',
              title: 'QA Android Sender A',
            ),
            capabilities: const FlareConversationHeaderCapabilities(
              availableActionIds: {'search', 'details'},
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: FlareMessageList(
                  currentUserId: 'me',
                  controller: listController,
                  messages: messages,
                ),
              ),
              FlareMessageBatchToolbar.slot(
                toolbar: null,
                composer: FlareComposer(
                  key: const ValueKey('conv-1'),
                  focusNode: composerFocus,
                  controller: composerController,
                  replyTo: replyTo,
                  onCancelReply: onCancelReply,
                  enableVoice: true,
                  placeholder: '发送给 QA Android Sender A',
                  onSend: onSend ?? (_) => true,
                  onImage: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<List<FlutterErrorDetails>> _captureFlutterErrors(
  Future<void> Function() body,
) async {
  final errors = <FlutterErrorDetails>[];
  final oldHandler = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await body();
  } finally {
    FlutterError.onError = oldHandler;
  }
  return errors;
}

void main() {
  testWidgets(
    'R4 LI-02 (1): Android API 36 landscape (2400x1080 @2.625) with IME open keeps message list visible and 0 overflow while typing',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      const dpr = 2.625;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(2400, 1080); // 914.29 x 411.43 dp
      tester.view.padding = const FakeViewPadding(top: 63); // 24.0 dp status bar
      tester.view.viewPadding = const FakeViewPadding(top: 63);
      tester.view.viewInsets = const FakeViewPadding(bottom: 690); // 262.86 dp Gboard

      final listController = FlareMessageListController();
      final composerFocus = FocusNode();
      final composerController = TextEditingController();
      addTearDown(composerFocus.dispose);
      addTearDown(composerController.dispose);

      final errors = await _captureFlutterErrors(() async {
        await tester.pumpWidget(
          _buildHostApp(
            listController: listController,
            composerFocus: composerFocus,
            composerController: composerController,
          ),
        );
        await tester.pumpAndSettle();

        // Focus composer and enter long multi-line text while landscape IME stays open
        await tester.tap(find.byKey(const ValueKey('composer-input')));
        await tester.pump();
        tester.testTextInput.enterText(
          'Long landscape draft line one that exceeds single-row field width\nSecond line',
        );
        await tester.pump();
      });

      final listSize = tester.getSize(find.byType(FlareMessageList));
      final composerSize = tester.getSize(find.byType(FlareComposer));
      final headerSize = tester.getSize(find.byType(FlareConversationHeader));
      debugPrint(
        '[R4_CASE1] header=${headerSize.width.toStringAsFixed(2)}x${headerSize.height.toStringAsFixed(2)} '
        'list=${listSize.width.toStringAsFixed(2)}x${listSize.height.toStringAsFixed(2)} '
        'composer=${composerSize.width.toStringAsFixed(2)}x${composerSize.height.toStringAsFixed(2)} '
        'focused=${composerFocus.hasFocus} errors=${errors.length}',
      );
      for (final err in errors) {
        debugPrint('[FLUTTER_ERROR] ${err.exceptionAsString()}');
      }

      expect(errors, isEmpty, reason: 'Expected 0 layout overflow errors');
      expect(listSize.height, greaterThan(0), reason: 'Message list must remain visible');
      expect(composerFocus.hasFocus, isTrue, reason: 'Composer must stay focused');
      expect(composerController.text, contains('Second line'));
    },
  );

  testWidgets(
    'R4 LI-02 (2): portrait IME -> rotate to landscape keeping IME -> dismiss IME restores headroom and keeps 0 overflow',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      const dpr = 2.625;
      tester.view.devicePixelRatio = dpr;
      // 1. Portrait 1080x2400 @2.625 (411.43 x 914.29 dp) with IME closed
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
      tester.view.viewInsets = FakeViewPadding.zero;

      final listController = FlareMessageListController();
      final composerFocus = FocusNode();
      final composerController = TextEditingController();
      addTearDown(composerFocus.dispose);
      addTearDown(composerController.dispose);

      late Size landscapeImeListSize;
      late Size landscapeImeComposerSize;
      late Size landscapeNoImeListSize;
      late double portraitTallHeight;
      late double portraitImeTallHeight;

      final errors = await _captureFlutterErrors(() async {
        await tester.pumpWidget(
          _buildHostApp(
            listController: listController,
            composerFocus: composerFocus,
            composerController: composerController,
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await tester.pumpAndSettle();

        portraitTallHeight = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage)).height;

        // 2. Focus input and open portrait soft keyboard (297.14 dp)
        await tester.tap(find.byKey(const ValueKey('composer-input')));
        await tester.pump();
        tester.view.padding = const FakeViewPadding(top: 63);
        tester.view.viewInsets = const FakeViewPadding(bottom: 780);
        await tester.pumpAndSettle();

        portraitImeTallHeight = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage)).height;

        // 3. Rotate to landscape (2400x1080 @2.625) keeping soft keyboard open (262.86 dp)
        tester.view.physicalSize = const Size(2400, 1080);
        tester.view.padding = const FakeViewPadding(top: 63);
        tester.view.viewPadding = const FakeViewPadding(top: 63);
        tester.view.viewInsets = const FakeViewPadding(bottom: 690);
        await tester.pumpAndSettle();

        landscapeImeListSize = tester.getSize(find.byType(FlareMessageList));
        landscapeImeComposerSize = tester.getSize(find.byType(FlareComposer));

        // 4. Dismiss keyboard in landscape -> restore full landscape view with nav bar
        composerFocus.unfocus();
        tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
        tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();

        landscapeNoImeListSize = tester.getSize(find.byType(FlareMessageList));
      });

      final albums = tester.widgetList<FlareImageGroupMessage>(find.byType(FlareImageGroupMessage)).toList();
      final albumSizes = [
        for (final finder in find.byType(FlareImageGroupMessage).evaluate())
          (finder.renderObject as RenderBox?)?.size,
      ];
      debugPrint(
        '[R4_CASE2] portraitTall=$portraitTallHeight portraitImeTall=$portraitImeTallHeight '
        'landImeList=${landscapeImeListSize.width.toStringAsFixed(2)}x${landscapeImeListSize.height.toStringAsFixed(2)} '
        'landImeComposer=${landscapeImeComposerSize.width.toStringAsFixed(2)}x${landscapeImeComposerSize.height.toStringAsFixed(2)} '
        'landNoImeList=${landscapeNoImeListSize.width.toStringAsFixed(2)}x${landscapeNoImeListSize.height.toStringAsFixed(2)} '
        'albums=${albums.length} sizes=$albumSizes errors=${errors.length}',
      );
      for (final err in errors) {
        debugPrint('[FLUTTER_ERROR] ${err.exceptionAsString()}');
      }

      expect(errors, isEmpty, reason: 'Expected 0 overflow errors across portrait->landscape IME rotation');
      expect(portraitImeTallHeight, closeTo(portraitTallHeight, 0.5));
      expect(landscapeImeListSize.height, greaterThan(0));
      expect(landscapeNoImeListSize.height, greaterThan(180));
      for (final size in albumSizes) {
        if (size != null) {
          expect(landscapeNoImeListSize.height - size.height, greaterThanOrEqualTo(72.0 - 0.5));
        }
      }
    },
  );

  testWidgets(
    'R4 LI-04 audit: closing FlareImagePreview preserves original SemanticsNode ID and triggers Android Navigator FocusSemanticEvent',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);

      final handle = tester.ensureSemantics();

      final accessibilityMessages = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        SystemChannels.accessibility.name,
        (ByteData? message) async {
          if (message != null) {
            accessibilityMessages.add(const StandardMessageCodec().decodeMessage(message));
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          SystemChannels.accessibility.name,
          null,
        ),
      );

      final listController = FlareMessageListController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 600,
              child: FlareMessageList(
                currentUserId: 'me',
                controller: listController,
                messages: [
                  for (var i = 0; i < 6; i++)
                    FlareMessageData(
                      id: 't-$i',
                      senderId: 'peer',
                      senderName: 'QA Android Sender A',
                      content: FlareTextContent('Text $i'),
                    ),
                  FlareMessageData(
                    id: 'long-target',
                    senderId: 'peer',
                    senderName: 'QA Android Sender A',
                    content: const FlareImageContent(
                      url: _redDataUrl,
                      width: 800,
                      height: 4000,
                      alt: '长图样例',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      final imageFinder = find.byType(FlareImageMessage);
      expect(imageFinder, findsOneWidget);
      final beforeNode = tester.getSemantics(imageFinder);
      final beforeId = beforeNode.id;
      final beforeOffset = listController.scroll.offset;

      // Simulate TalkBack having accessibility focus on the 1:5 image node before activating it
      ServicesBinding.instance.accessibilityFocus.value = beforeId;
      addTearDown(() => ServicesBinding.instance.accessibilityFocus.value = null);

      await tester.tap(imageFinder);
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsOneWidget);

      // Close preview and wait past Android Navigator refocus delay (300ms)
      Navigator.of(tester.element(find.byType(FlareImagePreview))).pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(FlareImagePreview), findsNothing);
      final afterNode = tester.getSemantics(imageFinder);
      final focusEvents = accessibilityMessages
          .whereType<Map<Object?, Object?>>()
          .where((m) => m['type'] == 'focus')
          .toList();
      debugPrint(
        '[R4_LI04_AUDIT] beforeNodeId=$beforeId afterNodeId=${afterNode.id} '
        'label="${afterNode.label}" isButton=${afterNode.flagsCollection.isButton} '
        'isImage=${afterNode.flagsCollection.isImage} '
        'scrollBefore=$beforeOffset scrollAfter=${listController.scroll.offset} '
        'focusEvents=$focusEvents',
      );

      expect(afterNode.id, beforeId, reason: 'Original image SemanticsNode ID must remain stable');
      expect(afterNode.label, contains('长图'));
      expect(afterNode.flagsCollection.isButton, isTrue);
      expect(afterNode.flagsCollection.isImage, isTrue);
      expect(listController.scroll.offset, closeTo(beforeOffset, 0.01));
      expect(
        focusEvents.any((e) => e['nodeId'] == beforeId),
        isTrue,
        reason: 'Navigator must send FocusSemanticEvent back to original image SemanticsNode',
      );
      handle.dispose();
    },
  );

  testWidgets(
    'R4 LI-02 (3): Android landscape IME with reply strip open stays 0 overflow',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      const dpr = 2.625;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(2400, 1080);
      tester.view.padding = const FakeViewPadding(top: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63);
      tester.view.viewInsets = const FakeViewPadding(bottom: 690);

      final listController = FlareMessageListController();
      final composerFocus = FocusNode();
      final composerController = TextEditingController();
      addTearDown(composerFocus.dispose);
      addTearDown(composerController.dispose);

      final errors = await _captureFlutterErrors(() async {
        await tester.pumpWidget(
          _buildHostApp(
            listController: listController,
            composerFocus: composerFocus,
            composerController: composerController,
            replyTo: const FlareReplyTarget(
              messageId: 'm-text-1',
              senderName: 'QA Android Sender A',
              summary: 'Hello before album',
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

      final composerSize = tester.getSize(find.byType(FlareComposer));
      final listSize = tester.getSize(find.byType(FlareMessageList));
      debugPrint(
        '[R4_CASE3_REPLY] list=${listSize.width.toStringAsFixed(2)}x${listSize.height.toStringAsFixed(2)} '
        'composer=${composerSize.width.toStringAsFixed(2)}x${composerSize.height.toStringAsFixed(2)} '
        'errors=${errors.length}',
      );
      expect(errors, isEmpty);
      expect(composerSize.height, lessThanOrEqualTo(64.6));
    },
  );

  testWidgets(
    'R5 Regression 1: Android landscape IME + reply quote keeps message list visible (> 20dp) with reachable quote identity and cancel button',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      const dpr = 2.625;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(2400, 1080);
      tester.view.padding = const FakeViewPadding(top: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63);
      tester.view.viewInsets = const FakeViewPadding(bottom: 690);

      final listController = FlareMessageListController();
      final composerFocus = FocusNode();
      final composerController = TextEditingController();
      addTearDown(composerFocus.dispose);
      addTearDown(composerController.dispose);
      var cancelled = 0;

      final errors = await _captureFlutterErrors(() async {
        await tester.pumpWidget(
          _buildHostApp(
            listController: listController,
            composerFocus: composerFocus,
            composerController: composerController,
            replyTo: const FlareReplyTarget(
              messageId: 'm-text-1',
              senderName: 'QA Android Sender A',
              summary: 'QR4-QUOTE-SUMMARY',
            ),
            onCancelReply: () => cancelled++,
          ),
        );
        await tester.pumpAndSettle();
      });

      final listSize = tester.getSize(find.byType(FlareMessageList));
      final composerSize = tester.getSize(find.byType(FlareComposer));
      final strings = FlareStrings.of(tester.element(find.byType(FlareComposer)));
      final cancelFinder = find.byTooltip(strings.cancelReply);

      debugPrint(
        '[R5_REG1_QUOTE_IME] list=${listSize.width.toStringAsFixed(2)}x${listSize.height.toStringAsFixed(2)} '
        '(${(listSize.height * dpr).toStringAsFixed(1)}px) '
        'composer=${composerSize.width.toStringAsFixed(2)}x${composerSize.height.toStringAsFixed(2)} '
        'cancelFound=${cancelFinder.evaluate().length} errors=${errors.length}',
      );

      expect(errors, isEmpty, reason: 'Expected 0 overflow with reply + landscape IME');
      expect(
        listSize.height,
        greaterThanOrEqualTo(20.0),
        reason: 'Message list must stay visible & operable (>= 20dp) when reply quote coexists with landscape IME',
      );
      expect(find.textContaining('QA Android Sender A'), findsWidgets);
      expect(cancelFinder, findsOneWidget);
      final cancelBox = tester.getRect(cancelFinder);
      final composerRect = tester.getRect(find.byType(FlareComposer));
      expect(cancelBox.top, greaterThanOrEqualTo(composerRect.top - 0.5));
      expect(cancelBox.bottom, lessThanOrEqualTo(composerRect.bottom + 0.5));
      await tester.tap(cancelFinder);
      await tester.pump();
      expect(cancelled, 1, reason: 'Cancel reply button must remain reachable and trigger onCancelReply');
    },
  );

  testWidgets(
    'R5 Regression 2: expanded composer + landscape IME real Enter newline preserves literal \\n byte-for-byte on send',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      const dpr = 2.625;
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const Size(2400, 1080);
      tester.view.padding = const FakeViewPadding(top: 63);
      tester.view.viewPadding = const FakeViewPadding(top: 63);
      tester.view.viewInsets = FakeViewPadding.zero;

      final listController = FlareMessageListController();
      final composerFocus = FocusNode();
      final composerController = TextEditingController();
      addTearDown(composerFocus.dispose);
      addTearDown(composerController.dispose);
      final sent = <String>[];

      final errors = await _captureFlutterErrors(() async {
        await tester.pumpWidget(
          _buildHostApp(
            listController: listController,
            composerFocus: composerFocus,
            composerController: composerController,
            onSend: (text) {
              sent.add(text);
              return true;
            },
          ),
        );
        await tester.pumpAndSettle();

        // Step 1: Expand composer (matches QA flow: tap expand icon -> keyboard closes)
        await tester.tap(find.byKey(const ValueKey('composer-resize-action')));
        await tester.pumpAndSettle();

        // Step 2: Re-focus composer in landscape -> Gboard opens (262.86dp)
        await tester.tap(find.byKey(const ValueKey('composer-input')));
        await tester.pump();
        tester.view.viewInsets = const FakeViewPadding(bottom: 690);
        await tester.pumpAndSettle();

        // Step 3: Enter first line via real TextInput, send real Android Enter + newline
        tester.testTextInput.enterText('QR4-LINE-ONE');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.newline);
        await tester.pump();
        expect(sent, isEmpty, reason: 'Android Enter/newline must not prematurely send draft');
        // Simulate Android IME committing newline + second line through EditableText formatters
        tester.testTextInput.enterText('QR4-LINE-ONE\nQR4-LINE-TWO');
        await tester.pump();
      });

      final field = tester.widget<ExtendedTextField>(
        find.byKey(const ValueKey('composer-input')),
      );
      final draftBeforeSend = composerController.text;
      final listSize = tester.getSize(find.byType(FlareMessageList));
      final composerSize = tester.getSize(find.byType(FlareComposer));

      // Step 4: Tap actual Send button
      await tester.tap(find.byType(FlareComposerSendButton));
      await tester.pumpAndSettle();

      debugPrint(
        '[R5_REG2_NEWLINE] maxLines=${field.maxLines} keyboardType=${field.keyboardType} '
        'draft="$draftBeforeSend" draftCodeUnits=${draftBeforeSend.codeUnits} sent=$sent '
        'list=${listSize.width.toStringAsFixed(2)}x${listSize.height.toStringAsFixed(2)} '
        'composer=${composerSize.width.toStringAsFixed(2)}x${composerSize.height.toStringAsFixed(2)} '
        'errors=${errors.length}',
      );

      expect(errors, isEmpty);
      expect(field.maxLines, isNot(1), reason: 'Composer field must remain multiline (maxLines != 1)');
      expect(
        draftBeforeSend,
        'QR4-LINE-ONE\nQR4-LINE-TWO',
        reason: 'Draft must retain literal newline byte 0x0A through EditableText inputFormatters',
      );
      expect(
        sent,
        ['QR4-LINE-ONE\nQR4-LINE-TWO'],
        reason: 'Sent payload must preserve exact newline byte-for-byte',
      );
      expect(sent.single.codeUnits, 'QR4-LINE-ONE\nQR4-LINE-TWO'.codeUnits);
      expect(listSize.height, greaterThanOrEqualTo(20.0));
    },
  );
}
