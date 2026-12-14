import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _ref = FlarePluginPageRef(pluginId: 'plugin.task', page: 'home');
final _view = FlarePluginPageViewModel.fromJson({
  'available': true,
  'title': 'Tasks',
  'refreshMs': 3000,
  'nextCursor': '2',
  'tabs': [
    {'label': 'All tasks', 'page': 'home', 'selected': true},
    {'label': 'My tasks', 'page': 'mine'},
  ],
  'inputs': [
    {
      'id': 'state',
      'kind': 'select',
      'label': 'State',
      'choices': [
        {'value': 'open', 'label': 'Open'},
      ],
    },
  ],
  'blocks': [
    {
      'kind': 'rows',
      'filters': ['state'],
      'columns': [
        {'label': 'Task'},
      ],
      'actions': [
        {'id': 'finish', 'label': 'Finish'},
      ],
      'rows': [
        {
          'key': 'report',
          'cells': [{'text': 'April report'}],
          'actions': [{'id': 'finish', 'input': 'item'}],
        },
      ],
    },
  ],
});

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(
    body: FlareStringsScope(strings: flareStringsEnglish, child: child),
  ),
);

void main() {
  testWidgets('offline stops filters, tabs, rows, paging and refresh until online',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 1100);
    addTearDown(tester.view.reset);
    final events = <String>[];
    Widget page(bool offline) => _host(FlarePluginPage(
      page: _ref,
      offline: offline,
      view: _view,
      onReconnect: () => events.add('reconnect'),
      onTab: events.add,
      onFilter: (_) => events.add('filter'),
      onRefresh: (reason) => events.add(reason.name),
      onLoadMore: events.add,
      onAction: (id, _) => events.add(id),
    ));
    final finish = find.byKey(FlarePluginView.rowActionKey('report', 'finish'));
    final more = find.byKey(FlarePluginPage.loadMoreKey);
    await tester.pumpWidget(page(false));
    await tester.pumpWidget(page(true));
    expect(find.text(flareStringsEnglish.pluginViewOffline), findsOneWidget);
    expect(find.text('April report'), findsOneWidget);
    expect(tester.widget<FlareFilterTabs>(find.byType(FlareFilterTabs)).enabled, isFalse);
    expect(tester.widget<FlareSegmentedControl>(find.byKey(FlarePluginPage.tabsKey)).onSelect, isNull);
    for (final control in [finish, more]) {
      expect(tester.widget<FlareButton>(control).disabled, isTrue);
      await tester.tapAt(tester.getCenter(control));
    }
    await tester.tap(find.text('My tasks'));
    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(seconds: 3));
    expect(events, isEmpty);
    await tester.tap(find.text(flareStringsEnglish.connectionRetry));
    expect(events, ['reconnect']);
    await tester.pumpWidget(page(false));
    await tester.tap(finish);
    await tester.tap(find.text('My tasks'));
    await tester.tap(find.text('Open'));
    await tester.tap(more);
    expect(events, ['reconnect', 'finish', 'mine', 'filter', '2']);
    await tester.pump(const Duration(seconds: 3));
    expect(events.last, 'timer');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a failed first read offers reconnection in place of a network retry', (tester) async {
    final events = <String>[];
    Widget page(bool offline) => _host(FlarePluginPage(
      page: _ref,
      title: 'Tasks',
      error: 'Unavailable',
      offline: offline,
      onReconnect: () => events.add('reconnect'),
      onRetry: () => events.add('read'),
    ));
    await tester.pumpWidget(page(true));
    expect(find.byKey(FlarePluginPage.retryKey), findsNothing);
    await tester.tap(find.text(flareStringsEnglish.connectionRetry));
    await tester.pumpWidget(page(false));
    await tester.tap(find.byKey(FlarePluginPage.retryKey));
    expect(events, ['reconnect', 'read']);
  });

  testWidgets('account content stays out of the offline surface', (tester) async {
    final view = FlarePluginPageViewModel.fromJson({
      'available': true,
      'title': 'Account',
      'fields': [{'label': 'Details', 'value': 'Account summary'}],
    });
    Widget page(bool offline) => _host(FlarePluginPage(
      page: _ref,
      view: view,
      appearance: FlarePluginPageAppearance.account,
      offline: offline,
      onReconnect: () {},
    ));
    await tester.pumpWidget(page(false));
    expect(find.byType(FlareAccountView), findsOneWidget);
    await tester.pumpWidget(page(true));
    expect(find.byType(FlareAccountView), findsNothing);
    expect(find.text(flareStringsEnglish.connectionRetry), findsOneWidget);
    await tester.pumpWidget(page(false));
    expect(find.byType(FlareAccountView), findsOneWidget);
  });
}
