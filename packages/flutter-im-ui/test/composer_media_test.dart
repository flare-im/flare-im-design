import 'dart:async';
import 'dart:typed_data';

import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  for (final grid in [false, true]) {
    testWidgets(
      'attachment frame keeps its slot and decodes once, grid=$grid',
      (tester) async {
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final provider = MemoryImage(Uint8List(1));
        final frame = Completer<ImageInfo>();
        imageCache.putIfAbsent(
          provider,
          () => OneFrameImageStreamCompleter(frame.future),
        );
        addTearDown(() => imageCache.evict(provider));
        final items = [
          FlareMediaUploadItem(
            id: 'one',
            name: 'photo',
            state: FlareImageUploadState.selected,
            statusText: 'ready',
            image: provider,
          ),
          if (grid)
            const FlareMediaUploadItem(
              id: 'two',
              name: 'other',
              state: FlareImageUploadState.selected,
              statusText: 'ready',
            ),
        ];
        final send = find.byKey(const ValueKey('confirm'));
        Future<void> show() => tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              items: items,
              onRemove: (_) {},
              onSend: () => fail('no automatic send'),
              onCancel: () {},
              sendKey: const ValueKey('confirm'),
            ),
          ),
        );
        await show();
        final slot = tester.getRect(send);
        final image = find.byType(Image);
        final state = tester.state(image);
        final pixels = await tester.runAsync(
          () => createTestImage(width: 123, height: 72),
        );
        frame.complete(ImageInfo(image: pixels!));
        await tester.pump();
        await tester.pump();
        expect(tester.getRect(send), slot);
        final fade = find.descendant(
          of: image,
          matching: find.byType(FadeTransition),
        );
        double alpha() => tester.widget<FadeTransition>(fade).opacity.value;
        final start = alpha();
        expect(start, lessThan(1));
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(alpha(), allOf(greaterThan(start), lessThan(1)));
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        await tester.pump();
        expect(alpha(), 1);
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await show();
        expect(alpha(), 1);
        expect(tester.state(image), same(state));
        expect(
          tester
              .widget<RawImage>(
                find.descendant(of: image, matching: find.byType(RawImage)),
              )
              .image!
              .width,
          123,
        );
        expect(tester.getRect(send), slot);
      },
    );
  }

  group('FlareComposerMediaPreview polish & layout', () {
    testWidgets(
      'denoises single image filename/size, preserves file metadata, and falls back on image decode failure',
      (tester) async {
        const strings = FlareStrings();
        final validProvider = MemoryImage(Uint8List(1));
        final validFrame = Completer<ImageInfo>();
        imageCache.putIfAbsent(
          validProvider,
          () => OneFrameImageStreamCompleter(validFrame.future),
        );
        addTearDown(() => imageCache.evict(validProvider));
        final pixels = await tester.runAsync(
          () => createTestImage(width: 100, height: 100),
        );
        validFrame.complete(ImageInfo(image: pixels!));

        await tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              kind: 'image',
              items: [
                FlareMediaUploadItem(
                  id: 'p1',
                  name: 'image_picker_E6CF3FE1.jpg',
                  state: FlareImageUploadState.selected,
                  statusText: 'ready',
                  image: validProvider,
                  sizeBytes: 182_600,
                ),
              ],
              captionPlaceholder: strings.composerImageCaption,
              onRemove: (_) {},
              onCancel: () {},
              onSend: () {},
              onPreview: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Primary image view hides raw temp filename & persistent file size.
        expect(find.text('image_picker_E6CF3FE1.jpg'), findsNothing);
        expect(find.textContaining('KB'), findsNothing);
        // Accessible labels remain present for screen readers.
        expect(
          find.bySemanticsLabel(
            '${strings.pluginFilePreview}: image_picker_E6CF3FE1.jpg',
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            '${strings.pluginFileRemove}: image_picker_E6CF3FE1.jpg',
          ),
          findsOneWidget,
        );

        // Regular file keeps recognizable name and size.
        await tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              kind: 'file',
              items: const [
                FlareMediaUploadItem(
                  id: 'f1',
                  name: 'quarterly-report.pdf',
                  state: FlareImageUploadState.selected,
                  statusText: 'ready',
                  sizeBytes: 2048,
                ),
              ],
              onRemove: (_) {},
              onCancel: () {},
              onSend: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('quarterly-report.pdf'), findsOneWidget);
        expect(find.text('2.0 KB'), findsOneWidget);

        // Corrupt image shows recognizable fallback with filename and failure text.
        final brokenProvider = MemoryImage(Uint8List.fromList([1, 2, 3]));
        addTearDown(() => imageCache.evict(brokenProvider));
        await tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              kind: 'image',
              items: [
                FlareMediaUploadItem(
                  id: 'bad1',
                  name: 'broken-photo.png',
                  state: FlareImageUploadState.selected,
                  statusText: 'ready',
                  image: brokenProvider,
                  sizeBytes: 4096,
                ),
              ],
              onRemove: (_) {},
              onCancel: () {},
              onSend: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('broken-photo.png'), findsOneWidget);
        expect(find.text(strings.imageLoadFailed), findsOneWidget);
      },
    );

    testWidgets(
      'video preview exposes play affordance when playable and recognizable fallback when unplayable',
      (tester) async {
        const strings = FlareStrings();
        String? previewed;
        await tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              kind: 'video',
              items: const [
                FlareMediaUploadItem(
                  id: '/tmp/clip.mp4',
                  name: 'IMG_TEMP_9999.mp4',
                  state: FlareImageUploadState.selected,
                  statusText: 'ready',
                  sizeBytes: 512_000,
                ),
              ],
              captionPlaceholder: strings.composerVideoCaption,
              onRemove: (_) {},
              onCancel: () {},
              onSend: () {},
              onPreview: (id) => previewed = id,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('IMG_TEMP_9999.mp4'), findsNothing);
        expect(find.textContaining('KB'), findsNothing);
        expect(
          find.bySemanticsLabel('${strings.play}: IMG_TEMP_9999.mp4'),
          findsOneWidget,
        );
        await tester.tap(
          find.bySemanticsLabel('${strings.play}: IMG_TEMP_9999.mp4'),
        );
        expect(previewed, '/tmp/clip.mp4');

        // Unplayable video (onPreview == null) falls back to filename + size + error feedback.
        await tester.pumpWidget(
          _host(
            FlareComposerMediaPreview(
              kind: 'video',
              items: const [
                FlareMediaUploadItem(
                  id: '/tmp/missing.mp4',
                  name: 'missing-clip.mp4',
                  state: FlareImageUploadState.selected,
                  statusText: 'ready',
                  sizeBytes: 0,
                ),
              ],
              onRemove: (_) {},
              onCancel: () {},
              onSend: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('missing-clip.mp4'), findsOneWidget);
        expect(find.text(strings.videoLoadFailed), findsOneWidget);
      },
    );

    testWidgets(
      'keeps Send reachable in landscape, long image, keyboard and 2x large text, and auto-expands saved caption draft',
      (tester) async {
        const strings = FlareStrings();
        final longProvider = MemoryImage(Uint8List(1));
        final longFrame = Completer<ImageInfo>();
        imageCache.putIfAbsent(
          longProvider,
          () => OneFrameImageStreamCompleter(longFrame.future),
        );
        addTearDown(() => imageCache.evict(longProvider));
        final tallPixels = await tester.runAsync(
          () => createTestImage(width: 90, height: 400),
        );
        longFrame.complete(ImageInfo(image: tallPixels!));

        // Landscape short window + soft keyboard + 2x text scaling.
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = const FakeViewPadding(bottom: 120);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewInsets();
        });

        var sent = 0;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(844, 390),
              viewInsets: EdgeInsets.only(bottom: 120),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              home: Scaffold(
                body: SafeArea(
                  child: SizedBox(
                    height: 270,
                    child: FlareComposerMediaPreview(
                      kind: 'image',
                      items: [
                        FlareMediaUploadItem(
                          id: 'tall',
                          name: 'tall-screenshot.png',
                          state: FlareImageUploadState.selected,
                          statusText: 'ready',
                          image: longProvider,
                        ),
                      ],
                      caption: '保留的长图说明',
                      captionPlaceholder: strings.composerImageCaption,
                      original: true,
                      onOriginalChanged: (_) {},
                      onReadOnceChanged: (_) {},
                      onRemove: (_) {},
                      onCancel: () {},
                      onSend: () => sent++,
                      sendKey: const ValueKey('send-tall'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Existing caption draft auto-expands for read/edit/retry.
        expect(find.byType(FlareTextarea), findsOneWidget);
        expect(find.text('保留的长图说明'), findsOneWidget);
        // Send button stays pinned and tappable within the bounded viewport.
        final sendFinder = find.byKey(const ValueKey('send-tall'));
        expect(sendFinder, findsOneWidget);
        final rect = tester.getRect(sendFinder);
        expect(rect.bottom, lessThanOrEqualTo(270));
        await tester.tap(sendFinder);
        expect(sent, 1);
      },
    );
  });

  group('FlareComposer', () {
    testWidgets('send is disabled until there is text, then sends and clears', (
      tester,
    ) async {
      String? sent;
      await tester.pumpWidget(
        _host(
          FlareComposer(
            onSend: (t) {
              sent = t;
              return true;
            },
          ),
        ),
      );

      // empty → tapping send does nothing
      await tester.tap(strokeGlyph('send'));
      expect(sent, isNull);

      await tester.tap(find.byType(ExtendedTextField));
      await tester.pump();
      tester.testTextInput.enterText('hello world');
      await tester.pump();
      await tester.tap(strokeGlyph('send'));
      expect(sent, 'hello world');

      // cleared after send
      expect(find.text('hello world'), findsNothing);
    });

    testWidgets('attach button fires onAttach', (tester) async {
      var attached = false;
      await tester.pumpWidget(
        _host(FlareComposer(onAttach: () => attached = true)),
      );
      await tester.tap(strokeGlyph('add'));
      expect(attached, isTrue);
    });

    testWidgets('reply strip shows the target and cancels', (tester) async {
      var cancelled = false;
      await tester.pumpWidget(
        _host(
          FlareComposer(
            replyTo: const FlareReplyTarget(senderName: 'Bob', summary: 'hey'),
            replyLabel: 'Reply',
            onCancelReply: () => cancelled = true,
          ),
        ),
      );
      expect(find.text('Reply Bob'), findsOneWidget);
      await tester.tap(find.byTooltip(const FlareStrings().cancelReply));
      expect(cancelled, isTrue);
    });

    testWidgets('tapping the mic gives a hint and keeps the editor', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareComposer(enableVoice: true, onVoiceSend: (_, _) async => true),
        ),
      );
      expect(find.byType(ExtendedTextField), findsOneWidget);
      await tester.tap(strokeGlyph('mic'));
      await tester.pump();
      expect(find.byType(FlareInlineVoice), findsNothing);
      expect(find.text('按住说话，松开发送'), findsOneWidget);
      expect(find.byType(ExtendedTextField), findsOneWidget);
    });

    testWidgets('+ opens the inline action panel and reports selection', (
      tester,
    ) async {
      FlareComposerAction? picked;
      await tester.pumpWidget(
        _host(
          FlareComposer(
            actions: FlareComposerActionPanel.defaultActions,
            onAction: (a) => picked = a,
          ),
        ),
      );
      await tester.tap(strokeGlyph('add'));
      await tester.pumpAndSettle();
      const strings = FlareStrings();
      expect(find.text(strings.actionImage), findsWidgets);
      await tester.tap(find.text(strings.actionFile).first);
      expect(picked?.id, 'file');
    });
  });

  group('FlareRichMarkdownInput', () {
    testWidgets('bold button wraps input with **', (tester) async {
      final controller = TextEditingController(text: 'hi');
      await tester.pumpWidget(
        _host(FlareRichMarkdownInput(controller: controller)),
      );
      await tester.tap(find.byIcon(Icons.format_bold_rounded));
      await tester.pump();
      expect(controller.text, contains('**'));
    });

    testWidgets('shows counter at maxLength', (tester) async {
      final controller = TextEditingController(text: 'abc');
      await tester.pumpWidget(
        _host(FlareRichMarkdownInput(controller: controller, maxLength: 10)),
      );
      expect(find.text('3/10'), findsOneWidget);
    });
  });

  group('FlareMarkdownPreview', () {
    testWidgets('renders heading, bullet and bold', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMarkdownPreview(
            content: '# Title\n\n- item one\n\nsome **bold** text',
            showStats: true,
          ),
        ),
      );
      expect(find.textContaining('Title'), findsOneWidget);
      expect(find.textContaining('item one'), findsOneWidget);
      expect(find.textContaining('words'), findsOneWidget); // stats footer
    });
  });

  group('FlareComposerActionPanel', () {
    testWidgets('renders default actions and reports selection', (
      tester,
    ) async {
      FlareComposerAction? picked;
      await tester.pumpWidget(
        _host(FlareComposerActionPanel(onAction: (a) => picked = a)),
      );
      const strings = FlareStrings();
      expect(find.text(strings.actionImage), findsOneWidget);
      expect(find.text(strings.actionFile), findsOneWidget);
      await tester.tap(find.text(strings.actionFile));
      expect(picked?.id, 'file');
    });

    test('default set stays useful and restrained', () {
      final ids = FlareComposerActionPanel.defaultActions
          .map((a) => a.id)
          .toList();
      expect(ids, [
        'image',
        'camera',
        'video',
        'file',
        'voice',
        'location',
        'card',
      ]);
      // Default tiles carry no baked-in label; it is resolved from strings.
      for (final a in FlareComposerActionPanel.defaultActions) {
        expect(a.label, isNull);
      }
    });

    testWidgets('default labels follow the FlareStringsScope', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FlareStringsScope(
            strings: const FlareStrings().copyWith(
              actionCard: 'Contact',
              composerVoiceInput: 'Voice',
            ),
            child: const Scaffold(body: FlareComposerActionPanel()),
          ),
        ),
      );
      expect(find.text('Contact'), findsOneWidget);
      expect(find.text('Voice'), findsOneWidget);
      // fields the host did not override keep the kit default
      expect(find.text(const FlareStrings().actionImage), findsOneWidget);
    });

    test(
      'resolver supports hide, disable, reorder, custom and capability filtering',
      () {
        const actions = [
          FlareComposerAction(
            id: 'file',
            label: 'File',
            icon: 'folder',
            order: 30,
          ),
          FlareComposerAction(
            id: 'voice',
            label: 'Voice',
            icon: 'mic',
            visible: false,
          ),
          FlareComposerAction(
            id: 'order',
            label: 'Order',
            icon: 'file',
            order: 20,
            intent: 'open-order',
          ),
          FlareComposerAction(
            id: 'image',
            label: 'Image',
            icon: 'image',
            order: 10,
            enabled: false,
          ),
        ];
        final resolved = resolveFlareComposerActions(
          actions: actions,
          capabilities: const FlareComposerCapabilities(
            availableActionIds: {'image', 'order', 'file'},
          ),
        );
        expect(resolved.map((action) => action.id), ['image', 'order', 'file']);
        expect(resolved.first.enabled, isFalse);
        expect(resolved[1].intent, 'open-order');
      },
    );

    testWidgets('an explicit label overrides the strings default', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FlareComposerActionPanel(
            actions: [
              FlareComposerAction(id: 'image', label: 'Photo', icon: 'image'),
              FlareComposerAction(id: 'translate', icon: 'translate'),
              FlareComposerAction(id: 'custom', icon: 'mini-app'),
            ],
          ),
        ),
      );
      expect(find.text('Photo'), findsOneWidget);
      expect(find.text(const FlareStrings().actionImage), findsNothing);
      expect(find.text(const FlareStrings().actionTranslate), findsOneWidget);
      // unknown ids fall back to the id itself rather than rendering blank
      expect(find.text('custom'), findsOneWidget);
    });
  });

  group('media viewers', () {
    testWidgets('ImagePreview renders nothing when show=false', (tester) async {
      await tester.pumpWidget(
        _host(const FlareImagePreview(show: false, imageSrc: 'x')),
      );
      expect(strokeGlyph('close'), findsNothing);
    });

    testWidgets('ImagePreview shows close and fires onClose', (tester) async {
      var closed = false;
      await tester.pumpWidget(
        _host(
          FlareImagePreview(
            show: true,
            imageSrc: 'https://example.com/x.png',
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.tap(strokeGlyph('close'));
      expect(closed, isTrue);
    });

    testWidgets('ImagePreview delegates media loading to the host builder', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareImagePreview(
            show: true,
            imageSrc: 'file:///tmp/preview.png',
            imageBuilder: (context, source) =>
                Text(source, key: const ValueKey('host-image-loader')),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('host-image-loader')), findsOneWidget);
      expect(find.text('file:///tmp/preview.png'), findsOneWidget);
    });

    testWidgets('VideoPlayer shows title and the host play affordance', (
      tester,
    ) async {
      // A host that starts playback itself keeps the poster and play key; the
      // kit's own playback is covered in media_defaults_test.dart.
      var plays = 0;
      await tester.pumpWidget(
        _host(
          FlareVideoPlayer(
            show: true,
            videoSrc: 'https://example.com/x.mp4',
            title: 'Clip',
            onPlay: () => plays++,
          ),
        ),
      );
      expect(find.text('Clip'), findsOneWidget);
      expect(strokeGlyph('play'), findsOneWidget);
      await tester.tap(strokeGlyph('play'));
      expect(plays, 1);
    });
  });

  group('FlareConversationDetails', () {
    testWidgets('shows title, connection and toggles mute', (tester) async {
      bool? muted;
      await tester.pumpWidget(
        _host(
          FlareConversationDetails(
            conversation: const FlareConversationSummary(
              id: 'c1',
              title: 'Team',
            ),
            connectionText: '已连接',
            labels: const FlareConversationDetailsLabels(mute: 'Mute'),
            onMute: (v) => muted = v,
          ),
        ),
      );
      expect(find.text('Team'), findsOneWidget);
      expect(find.text('已连接'), findsOneWidget);
      await tester.tap(find.text('Mute'));
      expect(muted, isTrue);
    });

    testWidgets('delete action fires onDelete', (tester) async {
      var deleted = false;
      await tester.pumpWidget(
        _host(
          FlareConversationDetails(
            conversation: const FlareConversationSummary(
              id: 'c1',
              title: 'Team',
            ),
            labels: const FlareConversationDetailsLabels(
              delete: 'Delete conversation',
            ),
            onDelete: () => deleted = true,
          ),
        ),
      );
      await tester.tap(find.text('Delete conversation'));
      expect(deleted, isTrue);
    });
  });

  group('FlareStartConversationSheet', () {
    testWidgets('selects contacts and confirms with ids', (tester) async {
      List<String>? ids;
      await tester.pumpWidget(
        _host(
          FlareStartConversationSheet(
            contacts: const [
              FlareContactOption(id: 'u1', name: 'Ann'),
              FlareContactOption(id: 'u2', name: 'Bob'),
            ],
            confirmLabel: 'OK',
            onConfirm: (v) => ids = v,
          ),
        ),
      );
      await tester.tap(find.text('Ann'));
      await tester.pump();
      await tester.tap(find.textContaining('OK'));
      expect(ids, ['u1']);
    });

    testWidgets('search filters the list', (tester) async {
      await tester.pumpWidget(
        _host(
          FlareStartConversationSheet(
            contacts: const [
              FlareContactOption(id: 'u1', name: 'Ann'),
              FlareContactOption(id: 'u2', name: 'Bob'),
            ],
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Bob');
      await tester.pump();
      // scope to the ListTile — the search field itself now shows "Bob" too
      expect(find.widgetWithText(ListTile, 'Ann'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Bob'), findsOneWidget);
    });
  });
}
