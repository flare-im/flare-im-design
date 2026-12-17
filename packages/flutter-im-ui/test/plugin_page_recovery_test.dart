import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (actionId, label) in [
    ('retry', 'Retry original'),
    ('ack', 'Acknowledge result'),
  ]) {
    testWidgets('$label carries the command shown on the page', (tester) async {
      const ref = FlarePluginPageRef(
        pluginId: 'plugin.example',
        page: 'plugin.example.recovery',
      );
      final calls = <(String, Map<String, Object?>)>[];
      Widget page(String commandId) => MaterialApp(
        home: Scaffold(
          body: FlarePluginPage(
            page: ref,
            view: FlarePluginPageViewModel.fromJson({
              'available': true,
              'title': 'Recovery',
              'data': {
                'journal': {'commandId': commandId},
              },
              'actions': [
                {'id': actionId, 'label': label, 'style': 'primary'},
              ],
            }),
            onAction: (id, payload) => calls.add((id, payload.toJson())),
          ),
        ),
      );

      await tester.pumpWidget(page('old-command'));
      await tester.tap(find.text(label));
      await tester.pumpWidget(page('new-command'));
      await tester.tap(find.text(label));

      expect(calls.map((call) => call.$1), [actionId, actionId]);
      expect(calls.map((call) => call.$2['data']), [
        {
          'journal': {'commandId': 'old-command'},
        },
        {
          'journal': {'commandId': 'new-command'},
        },
      ]);
    });
  }
}
