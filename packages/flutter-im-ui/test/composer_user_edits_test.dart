import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

/// `onTyping` means "the person edited the text", not "the text changed". The difference is invisible
/// until a host drives a typing signal from it: the composer's own clear after a send would then read as
/// someone typing, and so would every text the host puts back — the original of a send that failed, for
/// one. Vue has drawn this line since it had a composer (`user-input`); R7 drew it on the other three.
void main() {
  testWidgets(
    'preedit stays visible but only the confirmed candidate reaches the draft',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final edits = <String>[];
      final sent = <String>[];
      await tester.pumpWidget(
        _host(
          FlareComposer(
            controller: controller,
            onTyping: edits.add,
            onSend: (text) {
              sent.add(text);
              return true;
            },
          ),
        ),
      );
      await tester.tap(find.byType(ExtendedTextField));
      await tester.pump();
      for (final text in ['n', 'ni', '你']) {
        final value = TextEditingValue(
          text: text,
          composing: TextRange(start: 0, end: text.length),
          selection: TextSelection.collapsed(offset: text.length),
        );
        tester.testTextInput.updateEditingValue(value);
        await tester.pump();
        expect(controller.value, value);
      }
      expect(edits, isEmpty);
      tester.testTextInput.updateEditingValue(
        controller.value.copyWith(
          composing: defaultTargetPlatform == TargetPlatform.iOS
              ? const TextRange.collapsed(1)
              : TextRange.empty,
        ),
      );
      await tester.pump();
      expect(edits, ['你']);
      expect(sent, isEmpty);
      await tester.tap(strokeGlyph('send'));
      await tester.pumpAndSettle();
      expect(sent, ['你']);
      expect(edits, ['你']);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'preedit cannot be sent by a tap or an early submit callback',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final sent = <(String, TextRange)>[];
      await tester.pumpWidget(
        _host(
          FlareComposer(
            controller: controller,
            onSend: (text) {
              sent.add((text, controller.value.composing));
              return false;
            },
          ),
        ),
      );
      final input = find.byType(ExtendedTextField);
      await tester.tap(input);
      await tester.pump();
      const marked = TextEditingValue(
        text: 'ni',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      tester.testTextInput.updateEditingValue(marked);
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pump();
      expect(sent, isEmpty);
      final button = tester.widget<FlareComposerSendButton>(
        find.byType(FlareComposerSendButton),
      );
      await tester.tap(strokeGlyph('send'), warnIfMissed: false);
      await tester.pump();
      tester.widget<ExtendedTextField>(input).onSubmitted!('ni');
      await tester.pump();
      expect(sent, isEmpty);
      expect(button.active, isFalse);
      expect(controller.value, marked);

      // A real submit action finalizes the native composing range first.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '你',
          selection: TextSelection.collapsed(offset: 1),
          composing: TextRange(start: 0, end: 1),
        ),
      );
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(sent, [('你', TextRange.empty)]);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('the clear after a send is not an edit by the person', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final edits = <String>[];
    await tester.pumpWidget(
      _host(
        FlareComposer(
          controller: controller,
          onTyping: edits.add,
          onSend: (_) => true,
        ),
      ),
    );

    await tester.tap(find.byType(ExtendedTextField));
    await tester.pump();
    tester.testTextInput.enterText('hello');
    await tester.pump();
    expect(edits, ['hello']);

    await tester.tap(strokeGlyph('send'));
    await tester.pumpAndSettle();
    expect(controller.text, '', reason: 'the send clears the composer');
    expect(edits, ['hello'], reason: 'and says nothing about it');
  });

  testWidgets('changing conversation clears without reporting an edit', (
    tester,
  ) async {
    final edits = <String>[];
    await tester.pumpWidget(
      _host(
        FlareComposer(
          conversationKey: 'c1',
          onTyping: edits.add,
          onSend: (_) => true,
        ),
      ),
    );
    await tester.tap(find.byType(ExtendedTextField));
    await tester.pump();
    tester.testTextInput.enterText('hello');
    await tester.pump();
    expect(edits, ['hello']);

    await tester.pumpWidget(
      _host(
        FlareComposer(
          conversationKey: 'c2',
          onTyping: edits.add,
          onSend: (_) => true,
        ),
      ),
    );
    await tester.pump();
    expect(edits, ['hello']);
  });

  testWidgets(
    'tapping into a composer that already holds a draft is not typing',
    (tester) async {
      final controller = TextEditingController(text: 'a draft from last time');
      addTearDown(controller.dispose);
      final edits = <String>[];
      await tester.pumpWidget(
        _host(
          FlareComposer(
            controller: controller,
            onTyping: edits.add,
            onSend: (_) => true,
          ),
        ),
      );

      await tester.tap(find.byType(ExtendedTextField));
      await tester.pump();
      // The caret moved; the text did not. A controller notifies for both.
      controller.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();
      expect(edits, isEmpty);
    },
  );

  testWidgets('what the person types is reported, every time', (tester) async {
    final edits = <String>[];
    await tester.pumpWidget(
      _host(FlareComposer(onTyping: edits.add, onSend: (_) => true)),
    );
    await tester.tap(find.byType(ExtendedTextField));
    await tester.pump();
    tester.testTextInput.enterText('h');
    await tester.pump();
    tester.testTextInput.enterText('hi');
    await tester.pump();
    tester.testTextInput.enterText('');
    await tester.pump();
    expect(edits, ['h', 'hi', '']);
  });
}
