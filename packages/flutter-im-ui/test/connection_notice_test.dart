import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/connection_follower.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared connection notice table (`spec/connection-notice-vectors.json`):
/// statuses over time in, what the notice shows at each moment out. The Vue,
/// SwiftUI and Compose kits run the same file.
void main() {
  final table =
      jsonDecode(
            File(
              '../../spec/connection-notice-vectors.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = (table['cases'] as List).cast<Map<String, dynamic>>();

  T named<T extends Enum>(List<T> values, String name) =>
      values.firstWhere((v) => v.name == name);

  FlareConnectionStatus statusOf(Map<String, dynamic> raw) =>
      FlareConnectionStatus(
        phase: named(FlareConnectionPhase.values, raw['phase'] as String),
        quality: raw['quality'] == null
            ? null
            : named(FlareConnectionQuality.values, raw['quality'] as String),
        progress: (raw['progress'] as num?)?.toDouble(),
        nextRetryAt: raw['nextRetryAt'] as int?,
        attempt: raw['attempt'] as int?,
        reason: raw['reason'] as String?,
        developmentMode: raw['developmentMode'] as bool? ?? false,
      );

  test('the thresholds are the shared ones', () {
    final thresholds = table['thresholds'] as Map<String, dynamic>;
    expect(thresholds, {
      'labelDelayMs': FlareConnectionNoticeTracker.labelDelayMs,
      'labelMinShownMs': FlareConnectionNoticeTracker.labelMinShownMs,
      'offlineStripDelayMs': FlareConnectionNoticeTracker.offlineStripDelayMs,
      'unstableStripAttempt': FlareConnectionNoticeTracker.unstableStripAttempt,
    });
    expect(cases.length, greaterThanOrEqualTo(18));
  });

  for (final vector in cases) {
    final name = vector['name'] as String;
    test(name, () {
      final tracker = FlareConnectionNoticeTracker();
      final steps = (vector['steps'] as List).cast<Map<String, dynamic>>();
      for (var i = 0; i < steps.length; i++) {
        final step = steps[i];
        final at = step['at'] as int;
        final status = step['status'] as Map<String, dynamic>?;
        if (status != null) tracker.observe(statusOf(status), at);
        final model = tracker.present(at);
        final want = step['expect'] as Map<String, dynamic>;
        final seen = {
          'label': model.label?.name,
          'visible': model.visible,
          'text': model.text?.name,
          'tone': model.tone?.name,
          'action': model.action?.name,
          'badge': model.badge,
          'next': tracker.nextChangeAt(at),
        };
        final expected = {
          'label': want['label'],
          'visible': want['visible'] ?? false,
          'text': want['text'],
          'tone': want['tone'],
          'action': want['action'],
          'badge': want['badge'] ?? false,
          'next': want['next'],
        };
        expect(seen, expected, reason: '$name — step $i at $at');
      }
    });
  }

  test('takes the engine reason as a string and words only actionRequired', () {
    FlareConnectionNoticeModel at(FlareConnectionStatus status) =>
        (FlareConnectionNoticeTracker()..observe(status, 0)).present(5000);
    // switching carries its own reasons; they change nothing on the banner.
    for (final reason in [
      'failure',
      'drain',
      'failback',
      'manual',
      'manifest',
    ]) {
      expect(
        at(
          FlareConnectionStatus(
            phase: FlareConnectionPhase.switching,
            reason: reason,
          ),
        ),
        at(const FlareConnectionStatus(phase: FlareConnectionPhase.switching)),
        reason: reason,
      );
    }
    expect(
      const FlareConnectionStatus(
        phase: FlareConnectionPhase.actionRequired,
        reason: 'upgradeRequired',
      ).actionReason,
      FlareConnectionActionReason.upgradeRequired,
    );
    // An unknown reason is no error: it reads as expired, like a missing one.
    final unknown = at(
      const FlareConnectionStatus(
        phase: FlareConnectionPhase.actionRequired,
        reason: 'somethingNew',
      ),
    );
    expect(unknown.text, FlareConnectionNoticeText.expired);
    expect(unknown.action, FlareConnectionNoticeAction.signIn);
    expect(FlareConnectionActionReason.parse(null), isNull);
    expect(FlareConnectionActionReason.parse('drain'), isNull);
  });

  test('every label, strip and action has its words in both languages', () {
    const zh = FlareStrings();
    final han = RegExp(r'\p{Script=Han}', unicode: true);
    for (final label in FlareConnectionLabelText.values) {
      final model = FlareConnectionNoticeModel(label: label);
      expect(han.hasMatch(model.labelText(zh)!), isTrue, reason: '$label zh');
      expect(
        han.hasMatch(model.labelText(flareStringsEnglish)!),
        isFalse,
        reason: '$label en',
      );
    }
    for (final text in FlareConnectionNoticeText.values) {
      final model = FlareConnectionNoticeModel(visible: true, text: text);
      expect(han.hasMatch(model.message(zh)!), isTrue, reason: '$text zh');
      expect(
        han.hasMatch(model.message(flareStringsEnglish)!),
        isFalse,
        reason: '$text en',
      );
    }
    expect(FlareConnectionNoticeModel.hidden.message(zh), isNull);
    expect(FlareConnectionNoticeModel.hidden.labelText(zh), isNull);
    for (final action in FlareConnectionNoticeAction.values) {
      expect(
        flareConnectionActionLabel(action, zh),
        isNot(flareConnectionActionLabel(action, flareStringsEnglish)),
        reason: '$action',
      );
    }
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  // The trackers read the binding's fake clock, so pumping time moves them.
  setUp(() {
    FlareConnectionFollower.debugNow = () =>
        TestWidgetsFlutterBinding.instance.clock.now().millisecondsSinceEpoch;
  });

  // The neutral strip's dot pulses for as long as it is up, so it never
  // settles; one strip transition is over well within this.
  const settle = Duration(milliseconds: 300);
  const offline = FlareConnectionStatus(
    phase: FlareConnectionPhase.waitingForNetwork,
  );
  const unstable = FlareConnectionStatus(
    phase: FlareConnectionPhase.reconnecting,
    attempt: 2,
  );

  testWidgets('a short drop draws nothing; a long one raises the strip', (
    tester,
  ) async {
    await tester.pumpWidget(host(const FlareConnectionNotice(status: offline)));
    expect(find.byType(FlareStatusBanner), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(FlareStatusBanner), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(settle);
    expect(
      find.text(const FlareStrings().connectionWaitingForNetwork),
      findsOneWidget,
    );
    await tester.pumpWidget(
      host(
        const FlareConnectionNotice(
          status: FlareConnectionStatus(phase: FlareConnectionPhase.syncing),
        ),
      ),
    );
    await tester.pump(settle);
    expect(find.byType(FlareStatusBanner), findsNothing);
  });

  testWidgets(
    'draws the strip with its action only while the host handles it',
    (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        host(FlareConnectionNotice(status: unstable, onRetry: () => retried++)),
      );
      await tester.pump(settle);
      expect(
        find.text(const FlareStrings().connectionReconnecting),
        findsOneWidget,
      );
      await tester.tap(find.text(const FlareStrings().connectionRetry));
      expect(retried, 1);

      await tester.pumpWidget(
        host(const FlareConnectionNotice(status: unstable)),
      );
      await tester.pump(settle);
      expect(find.text(const FlareStrings().connectionRetry), findsNothing);
    },
  );

  testWidgets('the strip keeps one height whatever its words and action, '
      'and opens within 200 ms', (tester) async {
    final strip = find.byKey(const ValueKey('flare-connection-notice-strip'));
    final pane = find.byType(AnimatedSize);
    Widget at(FlareConnectionStatus status, {VoidCallback? retry}) => host(
      SizedBox(
        width: 360,
        child: FlareConnectionNotice(status: status, onRetry: retry),
      ),
    );
    await tester.pumpWidget(
      at(const FlareConnectionStatus(phase: FlareConnectionPhase.online)),
    );
    expect(tester.getSize(pane).height, 0);
    await tester.pumpWidget(at(unstable, retry: () {}));
    await tester.pump(const Duration(milliseconds: 100));
    final opening = tester.getSize(pane).height;
    await tester.pump(const Duration(milliseconds: 100));
    final open = tester.getSize(strip).height;
    expect(opening, greaterThan(0));
    expect(opening, lessThan(open));
    expect(tester.getSize(pane).height, open);
    // Same outage, different words, no action: the height does not move.
    await tester.pumpWidget(
      at(
        const FlareConnectionStatus(
          phase: FlareConnectionPhase.serviceUnavailable,
        ),
      ),
    );
    await tester.pump(settle);
    expect(tester.getSize(strip).height, open);
    await tester.pumpWidget(
      at(
        const FlareConnectionStatus(phase: FlareConnectionPhase.actionRequired),
      ),
    );
    await tester.pump(settle);
    expect(tester.getSize(strip).height, open);
  });

  testWidgets('the title-slot label never moves the content under the header', (
    tester,
  ) async {
    const below = ValueKey('below');
    Widget page(FlareConnectionStatus status) => host(
      Column(
        children: [
          FlareScreenHeader(title: '消息', connection: status),
          const SizedBox(key: below, height: 10),
        ],
      ),
    );
    await tester.pumpWidget(page(offline));
    final quiet = tester.getTopLeft(find.byKey(below));
    expect(find.byKey(const ValueKey('flare-connection-label')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(const FlareStrings().connectionWaiting), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(below)), quiet);
    await tester.pumpWidget(
      page(const FlareConnectionStatus(phase: FlareConnectionPhase.syncing)),
    );
    expect(find.text(const FlareStrings().connectionSyncing), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(below)), quiet);
    await tester.pumpWidget(
      page(const FlareConnectionStatus(phase: FlareConnectionPhase.online)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('flare-connection-label')), findsNothing);
    expect(tester.getTopLeft(find.byKey(below)), quiet);
  });

  testWidgets(
    'the chat header label takes the note\'s place, then gives it back',
    (tester) async {
      Widget header(FlareConnectionStatus status) => host(
        FlareConversationHeader(
          identity: const FlareConversationIdentity(
            id: 'c1',
            title: '小林',
            subtitle: '在线',
          ),
          connection: status,
        ),
      );
      await tester.pumpWidget(header(unstable));
      expect(find.text('在线'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(
        find.text(const FlareStrings().connectionConnecting),
        findsOneWidget,
      );
      expect(find.text('在线'), findsNothing);
      await tester.pumpWidget(
        header(const FlareConnectionStatus(phase: FlareConnectionPhase.online)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('在线'), findsOneWidget);
    },
  );

  testWidgets('online shows nothing; development mode wears its badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const FlareConnectionNotice(
          status: FlareConnectionStatus(
            phase: FlareConnectionPhase.online,
            quality: FlareConnectionQuality.poor,
          ),
        ),
      ),
    );
    expect(find.byType(FlareStatusBanner), findsNothing);
    expect(find.text('开发模式'), findsNothing);

    var signedIn = 0;
    await tester.pumpWidget(
      host(
        FlareConnectionNotice(
          status: const FlareConnectionStatus(
            phase: FlareConnectionPhase.actionRequired,
            reason: 'kicked',
            developmentMode: true,
          ),
          onSignIn: () => signedIn++,
        ),
      ),
    );
    await tester.pump(settle);
    expect(find.text('已在其他设备登录'), findsOneWidget);
    expect(find.text('开发模式'), findsOneWidget);
    await tester.tap(find.text('重新登录'));
    expect(signedIn, 1);
  });

  testWidgets('the copy follows the host language', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareStringsScope(
            strings: flareStringsEnglish,
            child: FlareConnectionNotice(
              status: const FlareConnectionStatus(
                phase: FlareConnectionPhase.actionRequired,
                reason: 'upgradeRequired',
              ),
              onUpdate: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Update the app to keep using it'), findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);
  });
}
