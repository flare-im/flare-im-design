import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a detail edit blocks unchanged text and submits one new value', (
    tester,
  ) async {
    final edits = <Map<String, Object?>?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlarePluginDetailSheet(
            view: FlarePluginViewModel.fromJson({
              'title': 'Details',
              'available': true,
              'actions': [
                {
                  'id': 'save',
                  'label': 'Edit',
                  'form': ['title'],
                },
              ],
              'inputs': [
                {
                  'id': 'title',
                  'kind': 'text',
                  'label': 'Title',
                  'default': 'East',
                },
              ],
            }),
            editText: (actionId: 'save', inputId: 'title', value: 'East'),
            onAction: (id, payload) => edits.add(payload.formValues),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('flare-plugin-form-submit'));
    expect(tester.widget<FlareButton>(submit).disabled, isTrue);
    await tester.enterText(find.byType(EditableText), ' East ');
    await tester.pump();
    expect(tester.widget<FlareButton>(submit).disabled, isTrue);
    await tester.enterText(find.byType(EditableText), 'West');
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(edits, [
      {'title': 'West'},
    ]);
  });
}
