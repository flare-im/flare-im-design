import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child, {double scale = 2, bool disableAnimations = true}) {
  return MaterialApp(
    builder: (context, content) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: disableAnimations,
      ),
      child: content!,
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  _pressMotionTests();
  _switchMotionTests();
  _skeletonMotionTests();

  for (final scale in [2.0, 3.2]) {
    testWidgets('critical controls remain reachable at ${scale}x text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        host(
          ListView(
            padding: const EdgeInsets.all(12),
            children: [
              FlareButton(
                label: 'Retry sending the message safely',
                block: true,
                onPressed: () {},
              ),
              const SizedBox(height: 12),
              const FlareInput(
                placeholder: 'Long localized account or conversation name',
              ),
              const SizedBox(height: 12),
              FlareConversationRow(
                item: const ConversationRowData(
                  id: 'large-text',
                  title: 'Long translated conversation title',
                  preview: 'Draft and latest message remain available',
                  timestampLabel: '23:59',
                  unreadCount: 120,
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(
                width: 280,
                child: FlareMessageMeta(
                  timestamp: '23:59',
                  edited: true,
                  ephemeral: FlareMessageEphemeralState.burnAfterRead,
                  status: FlareMessageDeliveryStatus.failed,
                ),
              ),
              const SizedBox(height: 12),
              FlareComposer(onSend: (_) => true),
            ],
          ),
          scale: scale,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Retry sending the message safely'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(FlareComposer),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(FlareComposer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reduced motion removes button transition', (tester) async {
    await tester.pumpWidget(
      host(FlareButton(label: 'Continue', onPressed: () {})),
    );
    expect(
      tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).duration,
      Duration.zero,
    );
  });

  testWidgets('hardware keyboard traverses and activates buttons', (
    tester,
  ) async {
    var activated = 0;
    await tester.pumpWidget(
      host(
        Row(
          children: [
            FlareButton(label: 'First', onPressed: () => activated++),
            FlareButton(label: 'Second', onPressed: () => activated++),
          ],
        ),
        scale: 1,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(activated, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(activated, 2);
  });
}

void _pressMotionTests() {
  for (final type in [FlareButton, FlareIconButton]) {
    Widget button(VoidCallback activate) => type == FlareButton
        ? FlareButton(label: 'Done', onPressed: activate)
        : FlareIconButton(
            icon: 'check',
            semanticLabel: 'Done',
            onPressed: activate,
          );

    double scale(WidgetTester tester) => tester
        .widget<ScaleTransition>(
          find.descendant(
            of: find.byType(type),
            matching: find.byType(ScaleTransition),
          ),
        )
        .scale
        .value;

    testWidgets('$type snaps on press and eases back until reduced', (
      tester,
    ) async {
      var calls = 0;
      final control = button(() => calls++);
      await tester.pumpWidget(host(control, disableAnimations: false));
      final target = find.byType(type);
      final bounds = tester.getRect(target);
      final finger = await tester.startGesture(bounds.center);
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(tester), FlareButton.pressScale);
      expect(tester.getRect(target), bounds);
      await finger.up();
      expect(calls, 1);
      await tester.pump();
      await tester.pump(FlareMotion.fast ~/ 2);
      final progress = FlareMotion.fastCurve.transform(.5);
      expect(
        scale(tester),
        closeTo(
          FlareButton.pressScale + (1 - FlareButton.pressScale) * progress,
          .0001,
        ),
      );
      await tester.pumpWidget(host(control));
      expect(scale(tester), 1);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(host(control, disableAnimations: false));
      expect(scale(tester), 1);
      expect(tester.binding.transientCallbackCount, 0);
      expect(calls, 1);
    });

    testWidgets('$type keeps press colour and action on a live motion change', (
      tester,
    ) async {
      var calls = 0;
      final control = button(() => calls++);
      await tester.pumpWidget(host(control, disableAnimations: false));
      final target = find.byType(type);
      final surface = find.descendant(
        of: target,
        matching: find.byType(DecoratedBox),
      );
      Color? fill() =>
          (tester.widget<DecoratedBox>(surface.first).decoration
                  as BoxDecoration)
              .color;
      final idle = fill();
      final finger = await tester.startGesture(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(FlareMotion.fast);
      final pressed = fill();
      expect(pressed, isNot(idle));
      expect(scale(tester), FlareButton.pressScale);
      await tester.pumpWidget(host(control));
      expect(scale(tester), 1);
      expect(fill(), pressed);
      expect(calls, 0);
      expect(tester.binding.transientCallbackCount, 0);
      await finger.up();
      await tester.pump();
      expect(fill(), idle);
      expect(calls, 1);
      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  testWidgets('a motion change preserves state in custom button content', (
    tester,
  ) async {
    final control = FlareButton(
      onPressed: () {},
      child: StatefulBuilder(builder: (_, _) => const Text('Done')),
    );
    await tester.pumpWidget(host(control, disableAnimations: false));
    final content = find.descendant(
      of: find.byType(FlareButton),
      matching: find.byType(StatefulBuilder),
    );
    final state = tester.state(content);
    await tester.pumpWidget(host(control));
    expect(tester.state(content), same(state));
  });
}

void _switchMotionTests() {
  Widget toggle(bool value, {bool reduce = false}) =>
      host(FlareSwitch(value: value), disableAnimations: reduce);

  final thumb = find.descendant(
    of: find.byType(AnimatedAlign),
    matching: find.byType(Container),
  );

  testWidgets('switch knob and track use the normal motion curve', (
    tester,
  ) async {
    await tester.pumpWidget(toggle(false));
    final start = tester.getCenter(thumb).dx;
    await tester.pumpWidget(toggle(true));
    await tester.pump(FlareMotion.normal ~/ 2);
    final middle = tester.getCenter(thumb).dx;
    await tester.pump(FlareMotion.normal ~/ 2);
    final end = tester.getCenter(thumb).dx;
    expect(
      (middle - start) / (end - start),
      closeTo(FlareMotion.normalCurve.transform(.5), .0001),
    );
    expect(
      tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).curve,
      FlareMotion.normalCurve,
    );
  });

  testWidgets('a switch in flight settles in the first reduced frame', (
    tester,
  ) async {
    await tester.pumpWidget(toggle(true));
    final end = tester.getCenter(thumb);
    await tester.pumpWidget(toggle(false, reduce: true));
    await tester.pumpWidget(toggle(false));
    await tester.pumpWidget(toggle(true));
    await tester.pump(FlareMotion.normal ~/ 2);
    expect(tester.getCenter(thumb), isNot(end));
    await tester.pumpWidget(toggle(true, reduce: true));
    expect(tester.getCenter(thumb), end);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(toggle(true));
    expect(tester.getCenter(thumb), end);
    expect(tester.binding.transientCallbackCount, 0);
  });
}

void _skeletonMotionTests() {
  Widget loading({
    bool still = false,
    bool reduce = false,
    bool visible = true,
  }) => host(
    TickerMode(
      enabled: visible,
      child: FlareSkeleton(still: still, rows: 1),
    ),
    disableAnimations: reduce,
  );

  for (final reason in ['still', 'reduced', 'hidden', 'background']) {
    testWidgets(
      'skeleton loop stops while $reason and resumes only when visible',
      (tester) async {
        await tester.pumpWidget(loading());
        await tester.pump(FlareMotion.refreshLoop ~/ 2);
        final loop =
            tester
                    .widget<AnimatedBuilder>(
                      find.descendant(
                        of: find.byType(FlareSkeleton),
                        matching: find.byType(AnimatedBuilder),
                      ),
                    )
                    .animation
                as AnimationController;
        expect(loop.duration, FlareMotion.refreshLoop);
        expect(loop.isAnimating, isTrue);
        if (reason == 'background') {
          addTearDown(
            () => tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            ),
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          await tester.pump();
        } else {
          await tester.pumpWidget(
            loading(
              still: reason == 'still',
              reduce: reason == 'reduced',
              visible: reason != 'hidden',
            ),
          );
        }
        expect(loop.isAnimating, isFalse);
        expect(tester.binding.transientCallbackCount, 0);
        if (reason == 'background') {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        }
        await tester.pumpWidget(loading());
        expect(loop.isAnimating, isTrue);
        await tester.pumpWidget(const SizedBox());
        expect(tester.binding.transientCallbackCount, 0);
      },
    );
  }
}
