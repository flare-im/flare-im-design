import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('H040 the edit menu offers image paste without clipboard text', (
    tester,
  ) async {
    var reads = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.hasStrings') return {'value': false};
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareComposer(
            onPasteImage: () async {
              reads++;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.longPress(find.byKey(const ValueKey('composer-input')));
    await tester.pumpAndSettle();
    expect(reads, 0);
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(find.text('Paste'), findsNothing);
  });

  testWidgets(
    'H040 paste preserves the draft and delegates plain text to the editor',
    (tester) async {
      final controller = TextEditingController(text: 'draft');
      addTearDown(controller.dispose);
      var image = true;
      var reads = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': ' text'};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      Future<void> paste({bool blocked = false}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareComposer(
                controller: controller,
                sendBlocked: blocked,
                onPasteImage: () async {
                  reads++;
                  return image;
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('composer-input')));
        controller.selection = TextSelection.collapsed(
          offset: controller.text.length,
        );
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      await paste();
      expect(reads, 1);
      expect(controller.text, 'draft');
      image = false;
      await paste();
      expect(reads, 2);
      expect(controller.text, 'draft text');
      await paste(blocked: true);
      expect(reads, 2);
      expect(controller.text, 'draft text text');
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('text paste from the chat edit menu on ${platform.name}', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      const clipboardText = '  第一行\n第二行  ';
      final imageRead = Completer<bool>();
      var imageReads = 0;
      var textReads = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.hasStrings') return {'value': true};
        if (call.method == 'Clipboard.getData') {
          textReads++;
          return {'text': clipboardText};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FlareComposer(
                controller: controller,
                onPasteImage: () {
                  imageReads++;
                  return imageRead.future;
                },
              ),
            ),
          ),
        ),
      );

      await tester.longPress(find.byKey(const ValueKey('composer-input')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pump();
      expect(imageReads, 1);
      expect(textReads, 0);

      imageRead.complete(false);
      await tester.pumpAndSettle();

      expect(textReads, 1);
      expect(controller.text, clipboardText);
    });
  }
}
