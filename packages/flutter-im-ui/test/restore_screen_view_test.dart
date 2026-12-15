import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// P7-2, P7-3 and P7-5: the restore pages.

const _copy = FlareAppStrings.zhCN;
const _kit = FlareStrings();

Widget _host(
  FlareRestoreScreen screen, {
  ValueChanged<FlareRestoreAction>? onAction,
  String? description,
  double textScale = 1,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      supportsAnnounce: true,
      textScaler: TextScaler.linear(textScale),
    ),
    child: FlareRestoreScreenView(
      screen: screen,
      onAction: onAction,
      description: description,
    ),
  ),
);

FlareRestoreScreen _at(FlareRestoreState state, [int ms = 0]) =>
    flareResolveRestoreScreen(state, Duration(milliseconds: ms));

/// Records what the page asks the platform to announce.
List<String> _announcements(WidgetTester tester) {
  final said = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (message) async {
      final data = (message as Map)['data'] as Map;
      if (message['type'] == 'announce') said.add(data['message'] as String);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return said;
}

void main() {
  testWidgets('viewport skeleton is still, only the first ready body fades', (
    tester,
  ) async {
    Future<void> show(FlareViewStatus status, {bool reduce = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduce),
              child: Align(
                child: SizedBox(
                  height: 135,
                  child: FlareConversationListContainer(
                    state: FlareViewState(status: status),
                    child: const Text('inbox'),
                  ),
                ),
              ),
            ),
          ),
        );
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('inbox'),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;
    await show(FlareViewStatus.loading);
    final skeleton = tester.widget<FlareSkeleton>(find.byType(FlareSkeleton));
    expect(skeleton.still, isTrue);
    expect(skeleton.rows, inInclusiveRange(2, 3));
    await show(FlareViewStatus.ready);
    expect(opacity(), FlareOpacity.peer);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(opacity(), inExclusiveRange(FlareOpacity.peer, 1));
    await show(FlareViewStatus.ready, reduce: true);
    expect(opacity(), 1);
    await show(FlareViewStatus.ready);
    expect(opacity(), 1);
    await show(FlareViewStatus.loading);
    await show(FlareViewStatus.ready);
    expect(opacity(), 1);
  });

  testWidgets('restoring shows the logo, the product, a ring and the line, '
      'and nothing to do', (tester) async {
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring)));
    expect(
      tester.getSize(find.byType(FlareBrandLogo)).width,
      FlareSizes.componentRestoreLogoSize,
    );
    expect(find.text(_copy.authBrandProduct), findsOneWidget);
    expect(find.text(_copy.restoreInProgress), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(FlareButton), findsNothing);
  });

  testWidgets('slow only changes the line; it never offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring, 10000)));
    expect(find.text(_copy.restoreSlow), findsOneWidget);
    expect(find.byType(FlareButton), findsNothing);
  });

  testWidgets('the waiting line is announced when it appears and when it '
      'changes, not on every frame', (tester) async {
    final said = _announcements(tester);
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring)));
    await tester.pump();
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring, 5000)));
    await tester.pump();
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring, 10000)));
    await tester.pump();
    expect(said, [_copy.restoreInProgress, _copy.restoreSlow]);
  });

  testWidgets('placeholders stay out of the accessibility tree', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(_at(FlareRestoreState.restoring)));
    // The logo is an image node of its own elsewhere; here it is decoration.
    expect(
      find.descendant(
        of: find.byType(FlareBrandLogo),
        matching: find.bySemanticsLabel('Flare IM'),
      ),
      findsNothing,
    );
    expect(
      tester.getSemantics(find.byType(CircularProgressIndicator)).label,
      isNot(contains(_copy.restoreInProgress)),
    );
    semantics.dispose();
  });

  testWidgets('a failed restore offers retry and another account, with focus '
      'on its title', (tester) async {
    final semantics = tester.ensureSemantics();
    final actions = <FlareRestoreAction>[];
    await tester.pumpWidget(
      _host(_at(FlareRestoreState.retryable), onAction: actions.add),
    );
    await tester.pump();
    expect(find.text(_copy.restoreFailedTitle), findsOneWidget);
    expect(find.text(_copy.authBrandProduct), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      tester.getSemantics(find.text(_copy.restoreFailedTitle)),
      matchesSemantics(
        label: _copy.restoreFailedTitle,
        isHeader: true,
        isFocusable: true,
        isFocused: true,
        hasFocusAction: true,
      ),
    );
    await tester.tap(find.text(_kit.retry));
    await tester.tap(find.text(_copy.restoreSwitchAccount));
    expect(actions, [FlareRestoreAction.retry, FlareRestoreAction.signIn]);
    semantics.dispose();
  });

  testWidgets('an expired session offers only sign in again, with the reason', (
    tester,
  ) async {
    final actions = <FlareRestoreAction>[];
    await tester.pumpWidget(
      _host(
        _at(FlareRestoreState.expired),
        onAction: actions.add,
        description: _kit.connectionKicked,
      ),
    );
    await tester.pump();
    expect(find.text(_copy.restoreExpiredTitle), findsOneWidget);
    expect(find.text(_kit.connectionKicked), findsOneWidget);
    expect(find.text(_kit.retry), findsNothing);
    expect(find.text(_copy.restoreSwitchAccount), findsNothing);
    await tester.tap(find.text(_copy.restoreSignInAgain));
    expect(actions, [FlareRestoreAction.signIn]);
  });

  testWidgets('nothing is drawn for the destination or the sign-in page', (
    tester,
  ) async {
    for (final state in [
      FlareRestoreState.ready,
      FlareRestoreState.signedOut,
    ]) {
      await tester.pumpWidget(_host(_at(state)));
      expect(find.byType(FlareScreen), findsNothing);
    }
  });

  testWidgets('large text in a short window scrolls without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(_at(FlareRestoreState.retryable), textScale: 2.5),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsWidgets);
  });
}
