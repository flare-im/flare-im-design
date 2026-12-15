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
          'cells': [
            {'text': 'April report'},
          ],
          'actions': [
            {'id': 'finish', 'input': 'item'},
          ],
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

FlarePluginPageViewModel _actionPage(int fields) =>
    FlarePluginPageViewModel.fromJson({
      'available': true,
      'title': 'Notes',
      'inputs': [
        for (var i = 0; i < fields; i++)
          {'id': 'field$i', 'label': 'Note $i', 'kind': 'text'},
      ],
      'actions': [
        {
          'id': 'send',
          'label': 'Send note',
          if (fields == 0)
            'confirm': 'Send this private note?'
          else
            'form': [for (var i = 0; i < fields; i++) 'field$i'],
        },
        // With two forms neither is the page's inline editor.
        if (fields != 0)
          {
            'id': 'save',
            'label': 'Save draft',
            'form': ['field0'],
          },
      ],
    });

void _revokedActionTests() {
  for (final (name, fields, width) in [
    ('confirmation', 0, 1080.0),
    ('dialog', 1, 1080.0),
    ('sheet', 1, 390.0),
    ('full page', 5, 390.0),
  ]) {
    testWidgets('revoking a plugin removes its $name and draft', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 840);
      addTearDown(tester.view.reset);
      final allowed = _actionPage(fields);
      final denied = FlarePluginPageViewModel.fromJson({
        'available': false,
        'unavailableReason': 'no_permission',
      });
      var calls = 0;
      Widget page(FlarePluginPageViewModel view, {String? error}) => _host(
        FlarePluginPage(
          page: _ref,
          view: view,
          error: error,
          onAction: (_, _) => calls++,
        ),
      );
      await tester.pumpWidget(page(allowed));
      void open() => tester
          .state<FlarePluginViewState>(find.byType(FlarePluginView))
          .runAction('send');
      open();
      await tester.pumpAndSettle();
      final overlay = find.byType(
        fields == 0 ? FlareDangerConfirm : FlarePluginForm,
        skipOffstage: false,
      );
      final element = tester.element(overlay);
      if (fields > 0) {
        await tester.enterText(find.byType(EditableText).first, 'Draft note');
        await tester.pump();
      }
      await tester.pumpWidget(page(allowed, error: 'Temporary error'));
      expect(tester.element(overlay), same(element));
      if (fields > 0) expect(find.text('Draft note'), findsOneWidget);

      await tester.pumpWidget(page(denied));
      await tester.pump();
      expect(overlay, findsNothing);
      expect(find.text('Draft note', skipOffstage: false), findsNothing);
      expect(find.byKey(FlarePluginPage.unavailableKey), findsOneWidget);
      expect(calls, 0);
      expect(tester.takeException(), isNull);

      if (fields == 0) {
        await tester.pumpWidget(page(allowed));
        await tester.pumpAndSettle();
        open();
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: overlay,
            matching: find.widgetWithText(FlareButton, 'Send note'),
          ),
        );
        await tester.pumpAndSettle();
        expect(calls, 1);
      }
    });
  }
}

void main() {
  _revokedActionTests();
  testWidgets(
    'retry banner and header consume the same refresh offer',
    (tester) async {
      final calls = <FlarePluginRefreshReason>[];
      Widget page() => _host(
        FlarePluginPage(
          page: _ref,
          view: _view,
          error: 'Try again',
          onRefresh: calls.add,
        ),
      );
      await tester.pumpWidget(page());
      final banner = find.byKey(FlarePluginPage.bannerKey);
      final retry = tester.widget<FlareStatusBanner>(banner).onAction!;
      final header = find.byKey(FlarePluginPage.refreshKey);
      retry();
      await tester.tap(header);
      expect(calls, [FlarePluginRefreshReason.key]);
      await tester.pump();
      await tester.pumpWidget(page());
      retry();
      expect(calls, hasLength(1));
      await tester.tap(header);
      expect(calls, hasLength(2));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('a retry callback cannot survive a disabled catalog result', (
    tester,
  ) async {
    int retries = 0;
    Widget host(String reason) => _host(
      FlarePluginPage(
        page: _ref,
        view: FlarePluginPageViewModel.fromJson({
          'available': false,
          'unavailableReason': reason,
        }),
        onRetry: () => retries++,
      ),
    );
    await tester.pumpWidget(host('catalog_unreachable'));
    final retry = tester
        .widget<FlareButton>(find.byKey(FlarePluginPage.retryKey))
        .onPressed!;
    await tester.pumpWidget(host('disabled'));
    retry();
    expect(retries, 0);
  });

  testWidgets('a failed refresh and a retry leave the inline editor mounted', (
    tester,
  ) async {
    final view = FlarePluginPageViewModel.fromJson({
      'available': true,
      'title': 'Notes',
      'inputs': [
        {'id': 'note', 'kind': 'text', 'label': 'Note'},
      ],
      'actions': [
        {
          'id': 'send',
          'label': 'Send',
          'style': 'primary',
          'form': ['note'],
        },
      ],
    });
    var actions = 0;
    Widget page({String? error, bool refreshing = false}) => _host(
      FlarePluginPage(
        page: _ref,
        view: view,
        error: error,
        refreshing: refreshing,
        onRetry: () {},
        onAction: (_, _) => actions++,
      ),
    );
    await tester.pumpWidget(page());
    final field = find.byType(EditableText);
    await tester.enterText(field, 'Keep this');
    final state = tester.state(field);
    for (final update in [
      page(error: 'Not connected'),
      page(refreshing: true),
      page(),
    ]) {
      await tester.pumpWidget(update);
      expect(tester.state(field), same(state));
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      expect(find.text('Keep this'), findsOneWidget);
      expect(
        find.ancestor(
          of: field,
          matching: find.byWidgetPredicate(
            (w) => w is FadeTransition && w.opacity.value < 1,
          ),
        ),
        findsNothing,
      );
    }
    expect(actions, 0);
  });

  testWidgets(
    'first ready fades once, refresh keeps the active row and revocation clears it',
    (tester) async {
      final row = find.text('April report');
      final fade = find.ancestor(
        of: row,
        matching: find.byWidgetPredicate(
          (w) => w is FadeTransition && w.opacity.value < 1,
        ),
      );
      Widget page(
        FlarePluginPageViewModel? view, {
        bool refreshing = false,
        bool reduced = false,
      }) => _host(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(800, 600),
            disableAnimations: reduced,
          ),
          child: FlarePluginPage(
            page: _ref,
            view: view,
            loading: view == null,
            refreshing: refreshing,
          ),
        ),
      );
      await tester.pumpWidget(page(null));
      await tester.pump(const Duration(milliseconds: 299));
      expect(find.byKey(FlarePluginPage.skeletonKey), findsNothing);
      await tester.pumpWidget(page(_view));
      expect(find.byKey(FlarePluginPage.skeletonKey), findsNothing);
      expect(row, findsOneWidget);
      expect(fade, findsOneWidget);
      expect(
        tester.widget<FadeTransition>(fade).opacity.value,
        FlareOpacity.peer,
      );
      final before = tester.element(row);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(
        tester.widget<FadeTransition>(fade).opacity.value,
        inExclusiveRange(FlareOpacity.peer, 1),
      );
      await tester.pumpWidget(page(_view, reduced: true));
      expect(fade, findsNothing);
      await tester.pumpWidget(page(_view, refreshing: true));
      expect(fade, findsNothing);
      expect(tester.element(row), same(before));
      for (final reason in [
        'disabled',
        'no_permission',
        'not_installed',
        'catalog_unreachable',
      ]) {
        await tester.pumpWidget(
          page(
            FlarePluginPageViewModel.fromJson({
              'available': false,
              'unavailableReason': reason,
            }),
          ),
        );
        expect(find.byKey(FlarePluginPage.unavailableKey), findsOneWidget);
        expect(
          find.byKey(FlarePluginPage.retryKey),
          reason == 'catalog_unreachable' ? findsOneWidget : findsNothing,
        );
        expect(find.text('April report', skipOffstage: false), findsNothing);
      }
      await tester.pumpWidget(page(null));
      await tester.pumpWidget(page(_view, reduced: true));
      expect(fade, findsNothing);
      expect(row, findsOneWidget);
    },
  );

  testWidgets('a retry after losing access cannot resurrect restricted tabs', (
    tester,
  ) async {
    Widget page(FlarePluginPageViewModel? view) =>
        _host(FlarePluginPage(page: _ref, view: view, loading: view == null));
    await tester.pumpWidget(page(_view));
    expect(find.byKey(FlarePluginPage.tabsKey), findsOneWidget);
    await tester.pumpWidget(
      page(
        FlarePluginPageViewModel.fromJson({
          'available': false,
          'unavailableReason': 'no_permission',
        }),
      ),
    );
    expect(find.byKey(FlarePluginPage.tabsKey), findsNothing);
    await tester.pumpWidget(page(null));
    expect(find.byKey(FlarePluginPage.tabsKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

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
