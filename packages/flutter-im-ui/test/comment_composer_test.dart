import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _strings = FlareStrings();
const _reply = FlareMomentComment(
  id: 'c',
  author: FlareMomentAuthor(id: 'u', name: 'Lee'),
  text: 'Hi',
);

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

Future<void> _submit(WidgetTester tester, LogicalKeyboardKey modifier) async {
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

void main() {
  testWidgets(
    'choosing a reply focuses the compact field and preserves the draft',
    (tester) async {
      var cancelled = 0;
      Widget host({FlareMomentComment? replyTo, bool disabled = false}) =>
          _host(
            FlareCommentComposer(
              value: 'draft',
              replyTo: replyTo,
              onCancelReply: () => cancelled++,
              disabled: disabled,
              onChanged: (_) {},
            ),
          );
      await tester.pumpWidget(host());
      TextField field() => tester.widget<TextField>(find.byType(TextField));
      expect(field().minLines, 1);
      expect(field().maxLines, 3);
      expect(field().focusNode!.hasFocus, isFalse);
      await tester.pumpWidget(host(replyTo: _reply));
      await tester.pumpAndSettle();
      expect(field().focusNode!.hasFocus, isTrue);
      expect(field().controller!.text, 'draft');
      expect(find.bySemanticsLabel(RegExp('Lee')), findsWidgets);
      await tester.tap(find.bySemanticsLabel(_strings.cancelReply));
      expect(cancelled, 1);
      await tester.pumpWidget(host(replyTo: _reply, disabled: true));
      expect(field().enabled, isFalse);
      expect(
        tester.widget<FlareButton>(find.byType(FlareButton)).disabled,
        isTrue,
      );
    },
  );

  testWidgets(
    'the sheet retains a failed draft, retries and locks during submit',
    (tester) async {
      var cancelled = 0;
      var sent = 0;
      Widget host({String? error, bool busy = false}) => _host(
        FlareCommentComposer.sheet(
          value: 'draft',
          maxLength: 6,
          replyDescription: 'Lee',
          error: error,
          busy: busy,
          onChanged: (_) {},
          onSubmit: () => sent++,
          onCancel: () => cancelled++,
        ),
      );
      await tester.pumpWidget(host(error: 'Offline'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.minLines, 2);
      expect(field.maxLines, 5);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.text('Lee'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('5 / 6'), findsOneWidget);
      expect(field.controller!.text, 'draft');
      await tester.tap(find.text(_strings.retry));
      expect(sent, 1);
      await tester.pumpWidget(host(busy: true));
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(
        tester
            .widgetList<FlareButton>(find.byType(FlareButton))
            .map((button) => button.disabled),
        everyElement(isTrue),
      );
      await tester.tap(find.text(_strings.cancel), warnIfMissed: false);
      expect(cancelled, 0);
      await tester.pumpWidget(host());
      await tester.tap(find.text(_strings.cancel));
      expect(cancelled, 1);
    },
  );

  testWidgets('Ctrl and Cmd + Enter submit only committed non-blank text', (
    tester,
  ) async {
    var draft = '';
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, update) => FlareCommentComposer.sheet(
            value: draft,
            onChanged: (text) => update(() => draft = text),
            onSubmit: () => sent.add(draft),
            onCancel: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, '  ');
    await tester.pump();
    await _submit(tester, LogicalKeyboardKey.controlLeft);
    expect(sent, isEmpty);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'im',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump();
    await _submit(tester, LogicalKeyboardKey.metaLeft);
    expect(sent, isEmpty);
    await tester.enterText(field, 'done');
    await tester.pump();
    await _submit(tester, LogicalKeyboardKey.controlLeft);
    await _submit(tester, LogicalKeyboardKey.metaLeft);
    expect(sent, ['done', 'done']);
  });
}
