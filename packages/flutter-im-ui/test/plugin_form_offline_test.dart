import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final pinned in [false, true]) {
    testWidgets(
      'offline ${pinned ? 'pinned' : 'sheet'} form keeps edits without submitting',
      (tester) async {
        final answers = <Map<String, Object?>>[];
        var cancelled = false;
        Widget form(bool offline) => MaterialApp(
          home: Scaffold(
            body: FlarePluginForm(
              embedded: pinned,
              pinSubmit: pinned,
              offline: offline,
              inputs: const [
                FlarePluginInput(
                  id: 'answer',
                  kind: FlarePluginInputKind.text,
                  label: 'Answer',
                  required: true,
                ),
              ],
              onSubmit: answers.add,
              onCancel: () => cancelled = true,
            ),
          ),
        );
        final submit = find.byKey(const ValueKey('flare-plugin-form-submit'));
        final reason = find.text(
          const FlareStrings().pluginViewAvailableOnline,
        );
        final field = find.byType(EditableText);
        await tester.pumpWidget(form(false));
        await tester.enterText(field, 'first');
        await tester.pumpWidget(form(true));
        expect(find.text('first'), findsOneWidget);
        expect(reason, findsOneWidget);
        final button = tester.widget<FlareButton>(submit);
        expect(button.disabled, isTrue);
        expect(button.loading, isFalse);
        await tester.enterText(field, 'revised');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        tester
            .state<FlarePluginFormState>(find.byType(FlarePluginForm))
            .submit();
        await tester.tap(submit);
        await tester.pump();
        expect(answers, isEmpty);
        if (!pinned) {
          await tester.tap(
            find.byKey(const ValueKey('flare-plugin-form-cancel')),
          );
          expect(cancelled, isTrue);
        }
        await tester.pumpWidget(form(false));
        expect(reason, findsNothing);
        expect(find.text('revised'), findsOneWidget);
        expect(answers, isEmpty);
        await tester.tap(submit);
        await tester.pump();
        expect(answers, [
          {'answer': 'revised'},
        ]);
      },
    );
  }

  testWidgets('offline form blocks host requests including delayed callbacks', (
    tester,
  ) async {
    final files = <FlarePluginFileAction>[];
    final locations = <FlarePluginLocationAction>[];
    final searches = <String>[];
    Widget form(bool offline) => MaterialApp(
      home: Scaffold(
        body: FlarePluginForm(
          offline: offline,
          inputs: const [
            FlarePluginInput(
              id: 'attachment',
              label: 'Attachment',
              kind: FlarePluginInputKind.file,
              file: FlarePluginFilePolicy(
                accept: ['image/png'],
                maxBytes: 4096,
                upload: FlarePluginFileUploadPolicy(
                  prepareOperation: 'plugin.form.upload.prepare',
                  completeOperation: 'plugin.form.upload.complete',
                  purpose: 'attachment',
                ),
              ),
            ),
            FlarePluginInput(
              id: 'place',
              label: 'Place',
              kind: FlarePluginInputKind.location,
              precision: FlarePluginLocationPrecision.coarse,
            ),
            FlarePluginInput(
              id: 'members',
              label: 'Members',
              kind: FlarePluginInputKind.members,
            ),
          ],
          onFileAction: files.add,
          onLocationAction: locations.add,
          onMemberSearch: searches.add,
        ),
      ),
    );
    final upload = find.byType(FlareFileUpload);
    final locate = find.byKey(const ValueKey('flare-plugin-location-locate'));
    final members = find.byKey(
      const ValueKey('flare-plugin-members-choose-members'),
    );
    await tester.pumpWidget(form(false));
    final chooseFile = tester.widget<FlareFileUpload>(upload).onChoose!;
    final locateNow = tester.widget<FlareButton>(locate).onPressed!;
    final pickMembers = tester.widget<FlareButton>(members).onPressed!;
    await tester.pumpWidget(form(true));
    expect(tester.widget<FlareFileUpload>(upload).disabled, isTrue);
    expect(tester.widget<FlareButton>(locate).disabled, isTrue);
    expect(tester.widget<FlareButton>(members).disabled, isTrue);
    chooseFile();
    locateNow();
    pickMembers();
    await tester.pump();
    expect(files, isEmpty);
    expect(locations, isEmpty);
    expect(searches, isEmpty);
    await tester.pumpWidget(form(false));
    expect(tester.widget<FlareButton>(members).disabled, isFalse);
    await tester.tap(locate);
    tester.widget<FlareFileUpload>(upload).onChoose!();
    await tester.pump();
    expect(files.single.action, FlarePluginFileActionKind.choose);
    expect(locations.single.action, FlarePluginLocationActionKind.locate);
    await tester.tap(members);
    await tester.pumpAndSettle();
    final picker = find.byType(FlareContactPicker);
    final search = tester.widget<FlareContactPicker>(picker).onSearch!;
    expect(searches, ['']);
    await tester.pumpWidget(form(true));
    await tester.pumpAndSettle();
    expect(tester.widget<FlareContactPicker>(picker).searchable, isFalse);
    search('Ann');
    expect(searches, ['']);
    await tester.pumpWidget(form(false));
    await tester.pumpAndSettle();
    expect(tester.widget<FlareContactPicker>(picker).searchable, isTrue);
    tester.widget<FlareContactPicker>(picker).onSearch!('Bob');
    expect(searches, ['', 'Bob']);
  });
}
