import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _submit = find.byKey(const ValueKey('flare-plugin-choices-submit'));
final _cancel = find.byKey(const ValueKey('flare-plugin-choices-cancel'));
const _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
});

void _screenSize(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = defaultTargetPlatform == TargetPlatform.macOS
      ? const Size(1100, 800)
      : const Size(390, 844);
  addTearDown(tester.view.reset);
}

Finder _check(int index) => find.descendant(
  of: find.byKey(ValueKey('flare-plugin-option-$index')),
  matching: find.byKey(const ValueKey('flare-plugin-option-check')),
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

typedef _Vote = (String, FlarePluginPageActionPayload);

Widget _page(
  List<_Vote> calls, {
  bool fixed = false,
  bool voted = false,
  bool offline = false,
  String? busy,
  String viewer = 'alice',
  String poll = 'p1',
}) => MaterialApp(
  builder: (_, child) =>
      FlareStringsScope(strings: flareStringsEnglish, child: child!),
  home: Scaffold(
    body: FlarePluginPage(
      page: const FlarePluginPageRef(pluginId: 'x.poll', page: 'x.poll.mine'),
      viewerId: viewer,
      offline: offline,
      busyActionId: busy,
      view: FlarePluginPageViewModel.fromJson({
        'available': true,
        'title': 'Lunch',
        'data': {'pollId': poll},
        'blocks': [
          {
            'kind': 'choices',
            'voted': voted,
            'options': [
              {'index': 0, 'label': 'Rice', 'selected': voted},
              {'index': 1, 'label': 'Noodles'},
            ],
            'action': {
              'id': fixed ? 'voteBlindOnce' : 'voteBlind',
              'label': 'Vote',
              if (fixed) 'confirm': 'This vote is final',
            },
          },
        ],
      }),
      onAction: (id, payload) => calls.add((id, payload)),
    ),
  ),
);

void main() {
  for (final fixed in [false, true]) {
    testWidgets(
      'single choice on a page waits for confirmation (fixed: $fixed)',
      (tester) async {
        _screenSize(tester);
        final calls = <_Vote>[];
        await tester.pumpWidget(_page(calls, fixed: fixed));
        await _tap(tester, find.text('Rice'));
        expect(calls, isEmpty);
        expect(find.byType(FlareDangerConfirm), findsNothing);
        expect(
          tester.widget<FlareButton>(_submit).label,
          flareStringsEnglish.confirmAction,
        );
        expect(
          tester.widget<FlareButton>(_cancel).label,
          flareStringsEnglish.cancel,
        );
        expect(_check(0), findsOneWidget);
        await _tap(tester, _cancel);
        expect(_check(0), findsNothing);
        expect(_submit, findsNothing);
        await _tap(tester, find.text('Noodles'));
        expect(calls, isEmpty);
        await _tap(tester, _submit);
        if (fixed) {
          expect(calls, isEmpty);
          expect(find.text('This vote is final'), findsOneWidget);
          await _tap(tester, find.widgetWithText(FlareButton, 'Vote'));
        }
        expect(calls.single.$1, fixed ? 'voteBlindOnce' : 'voteBlind');
        expect(calls.single.$2.toJson(), {
          'page': {'pluginId': 'x.poll', 'page': 'x.poll.mine'},
          'data': {'pollId': 'p1'},
          'selection': [1],
        });
      },
      variant: _platforms,
    );
  }

  testWidgets(
    'a changed vote on the page can be cancelled or confirmed',
    (tester) async {
      _screenSize(tester);
      final calls = <_Vote>[];
      await tester.pumpWidget(_page(calls, voted: true));
      expect(_check(0), findsOneWidget);
      await _tap(tester, find.text('Noodles'));
      expect(_check(1), findsOneWidget);
      expect(_check(0), findsNothing);
      await _tap(tester, _cancel);
      expect(_check(0), findsOneWidget);
      expect(_check(1), findsNothing);
      expect(_submit, findsNothing);
      await _tap(tester, find.text('Noodles'));
      expect(calls, isEmpty);
      await _tap(tester, _submit);
      expect(calls.single.$2.selection, [1]);
      await tester.pumpWidget(_page(calls, voted: true, busy: 'voteBlind'));
      expect(tester.widget<FlareButton>(_submit).loading, isTrue);
      expect(tester.widget<FlareButton>(_cancel).disabled, isTrue);
      await tester.tap(_submit);
      await tester.pump();
      expect(calls, hasLength(1));
    },
    variant: _platforms,
  );

  testWidgets('offline keeps a draft distinct from a submitted vote', (
    tester,
  ) async {
    final calls = <_Vote>[];
    await tester.pumpWidget(_page(calls, voted: true));
    await _tap(tester, find.text('Noodles'));
    await tester.pumpWidget(_page(calls, voted: true, offline: true));
    expect(_check(1), findsOneWidget);
    expect(tester.widget<FlareButton>(_submit).disabled, isTrue);
    await _tap(tester, _cancel);
    expect(_check(0), findsOneWidget);
    await tester.pumpWidget(_page(calls, voted: true));
    expect(_submit, findsNothing);
    expect(calls, isEmpty);
  });

  for (final change in ['poll', 'viewer', 'offline']) {
    testWidgets('a final vote is discarded if the $change state changes', (
      tester,
    ) async {
      final calls = <_Vote>[];
      await tester.pumpWidget(_page(calls, fixed: true));
      await _tap(tester, find.text('Rice'));
      await _tap(tester, _submit);
      expect(find.text('This vote is final'), findsOneWidget);
      await tester.pumpWidget(
        _page(
          calls,
          fixed: true,
          poll: change == 'poll' ? 'p2' : 'p1',
          viewer: change == 'viewer' ? 'bob' : 'alice',
          offline: change == 'offline',
        ),
      );
      final confirm = find.widgetWithText(FlareButton, 'Vote');
      if (change == 'viewer') {
        // Even an offstage confirmation belongs only to the previous viewer.
        expect(
          find.text('This vote is final', skipOffstage: false),
          findsNothing,
        );
        expect(confirm, findsNothing);
        await tester.pumpAndSettle();
      } else {
        await _tap(tester, confirm);
      }
      expect(calls, isEmpty);
      if (change != 'offline') {
        expect(_submit, findsNothing);
        expect(_check(0), findsNothing);
      }
    });
  }
}
