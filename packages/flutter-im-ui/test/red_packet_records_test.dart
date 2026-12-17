import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget records(String tab, {String icon = 'red-packet', bool visible = true}) =>
    MaterialApp(
      home: Scaffold(
        body: FlarePluginPage(
          visible: visible,
          resolveUser: (id) => const FlarePluginUser(name: '阿乙'),
          page: FlarePluginPageRef(pluginId: 'demo', page: tab),
          view: FlarePluginPageViewModel(
            available: true,
            title: '记录',
            tabs: [
              for (final name in ['收', '发'])
                FlarePluginPageTab(
                  page: name,
                  label: name,
                  selected: tab == name,
                ),
            ],
            blocks: [
              const FlarePluginHeroBlock(
                label: '今年',
                value: '¥93.42',
                amount: true,
              ),
              const FlarePluginFieldsBlock(
                fields: [FlarePluginField(label: '红包个数', value: '9')],
              ),
              FlarePluginRowsBlock(
                icon: icon,
                source: tab,
                columns: const [
                  FlarePluginColumn(label: '金额'),
                  FlarePluginColumn(label: '红包'),
                ],
                rows: [
                  FlarePluginRow(
                    key: 'a',
                    cells: [
                      FlarePluginRowCell(text: '¥7.39'),
                      if (tab == '收')
                        const FlarePluginRowCell(
                          text: '',
                          format: {'kind': 'person', 'userId': 'bob'},
                        )
                      else
                        const FlarePluginRowCell(text: '普通红包'),
                    ],
                  ),
                ],
              ),
            ],
          ),
          onTab: (_) {},
        ),
      ),
    );

void main() {
  testWidgets(
    'conceal hero and records together, reset across tabs and visibility changes',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        void masked() {
          expect(find.textContaining('¥'), findsNothing);
          expect(find.bySemanticsLabel(RegExp('93.42|7.39')), findsNothing);
        }

        Future<void> show() async {
          await tester.tap(find.bySemanticsLabel('显示金额'));
          await tester.pumpAndSettle();
          expect(find.text('¥93.42'), findsOneWidget);
          expect(find.text('¥7.39'), findsOneWidget);
        }

        await tester.pumpWidget(records('收'));
        await tester.pumpAndSettle();
        masked();
        expect(find.text('今年 · 9 个'), findsOneWidget);
        expect(find.text('最近记录'), findsOneWidget);
        expect(find.text('阿乙'), findsOneWidget);
        expect(
          tester.widget<FlareAvatar>(find.byType(FlareAvatar)).userId,
          'bob',
        );
        await show();
        await tester.pumpWidget(records('发'));
        await tester.pumpAndSettle();
        masked();
        expect(find.text('普通红包'), findsOneWidget);
        await show();
        await tester.pumpWidget(records('发', visible: false));
        await tester.pumpAndSettle();
        masked();
        await tester.pumpWidget(records('发'));
        await tester.pumpAndSettle();
        await show();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        masked();
        await tester.pumpWidget(records('发', icon: 'gift'));
        await tester.pumpAndSettle();
        expect(find.text('¥7.39'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );
}
