import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

const _strings = FlareStrings();

/// Editing a sent message and a conversation that takes no messages: the Vue
/// composer's `editing` / `editPreview` / `clear-edit` and `statusHint`.
void main() {
  testWidgets('the strip resizes alone and swaps targets with one live tree', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final draft = TextEditingController.fromValue(
      const TextEditingValue(
        text: 'original draft',
        selection: TextSelection(baseOffset: 2, extentOffset: 5),
      ),
    );
    final edit = TextEditingController(text: 'editing');
    addTearDown(draft.dispose);
    addTearDown(edit.dispose);
    final original = draft.value;
    var cancels = 0;
    Future<void> show({bool editing = false, String? reply}) =>
        tester.pumpWidget(
          _host(
            FlareComposer(
              controller: editing ? edit : draft,
              editing: editing,
              editPreview: 'before',
              onClearEdit: () => cancels++,
              replyTo: reply == null
                  ? null
                  : FlareReplyTarget(
                      messageId: reply,
                      senderName: 'Ann',
                      summary: reply,
                    ),
              onCancelReply: () => fail('old target retained its action'),
            ),
          ),
        );
    double height() => tester.getSize(find.byType(FlareComposer)).height;
    await show();
    final compact = height();
    final input = find.byType(ExtendedTextField);
    final state = tester.state(input);
    await show(reply: 'quoted');
    expect(height(), compact);
    await tester.pump(FlareMotion.normal ~/ 2);
    final middle = height();
    expect(middle, greaterThan(compact));
    await tester.pump(FlareMotion.normal ~/ 2);
    final full = height();
    expect(full, greaterThan(middle));

    await show(editing: true);
    expect(height(), full);
    expect(find.text('quoted'), findsNothing);
    expect(find.byType(FlareComposerReplyStrip), findsOneWidget);
    final fade = find
        .ancestor(
          of: find.byType(FlareComposerReplyStrip),
          matching: find.byType(FadeTransition),
        )
        .first;
    double alpha() => tester.widget<FadeTransition>(fade).opacity.value;
    final start = alpha();
    expect(start, lessThan(1));
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(alpha(), allOf(greaterThan(start), lessThan(1)));
    await tester.tap(find.bySemanticsLabel(_strings.composerCancelEdit));
    expect(cancels, 1);
    await show();
    expect(find.byType(FlareComposerReplyStrip), findsNothing);
    expect(height(), full);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(height(), allOf(greaterThan(compact), lessThan(full)));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(height(), compact);
    expect(draft.value, original);
    expect(tester.state(input), same(state));
    await show(reply: 'again');
    expect(height(), full);
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    expect(height(), full);
  });
  test(
    'rich edit needs permission and restorable source, copy uses plain text',
    () {
      List<String> actions(bool allowed, bool hasSource) => messageMenuActions(
        FlareMessageActionAvailability(canEdit: allowed, canCopy: true),
        _strings,
        content: FlareRichTextContent(
          docJson: '{}',
          plainText: 'readable',
          hasEditableSource: hasSource,
        ),
      ).map((action) => action.id).toList();
      expect(actions(true, true), ['copy', 'edit']);
      expect(actions(false, true), ['copy']);
      expect(actions(true, false), ['copy']);
    },
  );

  testWidgets(
    'saving source preserves indentation, line breaks and a failed edit',
    (tester) async {
      const source = '    code 👋\n\n**bold**  \nnext  \n';
      final controller = TextEditingController(text: source);
      addTearDown(controller.dispose);
      final saved = <String>[];
      await tester.pumpWidget(
        _host(
          FlareComposer(
            controller: controller,
            editing: true,
            rich: true,
            onSendRich: (_) => fail('an edit must not send a new document'),
            onSend: (text) async {
              saved.add(text);
              return saved.length > 1;
            },
          ),
        ),
      );
      await tester.tap(find.byTooltip(_strings.composerSaveEdit));
      await tester.pumpAndSettle();
      expect(controller.text, source);
      expect(saved, [source]);
      await tester.tap(find.byTooltip(_strings.composerSaveEdit));
      await tester.pumpAndSettle();
      expect(saved, [source, source]);
      expect(controller.text, isEmpty);
    },
  );

  testWidgets('editing isolates the original rich draft and its formatting', (
    tester,
  ) async {
    final draft = TextEditingController(text: 'draft');
    final edit = TextEditingController(text: '# Source');
    addTearDown(draft.dispose);
    addTearDown(edit.dispose);
    String? sent;
    Widget composer({bool editing = false, bool busy = false}) => _host(
      FlareComposer(
        controller: editing ? edit : draft,
        editing: editing,
        disabled: busy,
        onSendRich: (text) => sent = text,
      ),
    );
    await tester.pumpWidget(composer());
    await tester.tap(find.byTooltip(_strings.composerRichText));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(_strings.composerBold));
    await tester.pumpAndSettle();
    await tester.pumpWidget(composer(editing: true));
    await tester.pumpAndSettle();
    final field = tester.widget<ExtendedTextField>(
      find.byType(ExtendedTextField),
    );
    expect(field.controller!.text, '# Source');
    expect(field.style!.fontWeight, FontWeight.normal);
    await tester.pumpWidget(composer(editing: true, busy: true));
    await tester.pumpWidget(composer());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(_strings.send));
    await tester.pumpAndSettle();
    expect(sent, '**draft**');
  });

  testWidgets('an edit shows its strip instead of the reply, saves from the '
      'send key and closes from the strip', (tester) async {
    final controller = TextEditingController(text: 'fixed text');
    addTearDown(controller.dispose);
    final sent = <String>[];
    var cleared = 0;
    await tester.pumpWidget(
      _host(
        FlareComposer(
          controller: controller,
          editing: true,
          editPreview: 'original text',
          replyTo: const FlareReplyTarget(
            messageId: 'm1',
            senderName: 'Ann',
            summary: 'quoted',
          ),
          onClearEdit: () => cleared++,
          onSend: (text) {
            sent.add(text);
            return true;
          },
        ),
      ),
    );

    expect(find.text(_strings.composerEditingMessage), findsOneWidget);
    expect(find.text('original text'), findsOneWidget);
    expect(
      find.text('quoted'),
      findsNothing,
      reason: 'the edit owns the strip',
    );
    expect(find.byTooltip(_strings.composerSaveEdit), findsOneWidget);
    expect(find.byTooltip(_strings.composerRichText), findsNothing);

    await tester.tap(find.byTooltip(_strings.composerSaveEdit));
    await tester.pumpAndSettle();
    expect(sent, ['fixed text']);
    expect(controller.text, '', reason: 'a saved edit clears like a send');

    await tester.tap(find.bySemanticsLabel(_strings.composerCancelEdit));
    await tester.pump();
    expect(cleared, 1);
  });

  testWidgets('without an edit the composer is the plain one', (tester) async {
    await tester.pumpWidget(_host(FlareComposer(onSend: (_) => true)));
    expect(find.text(_strings.composerEditingMessage), findsNothing);
    expect(find.byTooltip(_strings.send), findsOneWidget);
    expect(
      tester
          .widget<ExtendedTextField>(find.byType(ExtendedTextField))
          .decoration
          ?.hintText,
      _strings.composerPlaceholder,
    );
  });

  testWidgets('an edit falls back to the field text and its own placeholder', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'typed');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        FlareComposer(
          controller: controller,
          editing: true,
          onSend: (_) => true,
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('composer-edit-strip')),
        matching: find.text('typed'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<ExtendedTextField>(find.byType(ExtendedTextField))
          .decoration
          ?.hintText,
      _strings.composerEditingPlaceholder,
    );
  });

  testWidgets('a status hint says why the conversation takes no messages', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FlareComposer(
          disabled: true,
          statusHint: 'You can no longer post here',
        ),
      ),
    );
    expect(find.byKey(const ValueKey('composer-status-hint')), findsOneWidget);
    expect(find.text('You can no longer post here'), findsOneWidget);
    expect(
      tester.widget<ExtendedTextField>(find.byType(ExtendedTextField)).enabled,
      isFalse,
    );

    await tester.pumpWidget(_host(const FlareComposer(statusHint: '  ')));
    expect(find.byKey(const ValueKey('composer-status-hint')), findsNothing);
  });
}
