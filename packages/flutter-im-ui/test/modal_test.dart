import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Size size, Widget modal) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: modal)));
  await tester.pumpAndSettle();
}

Rect _box(WidgetTester tester) => tester.getRect(
  find
      .descendant(of: find.byType(FlareModal), matching: find.byType(Container))
      .first,
);

Finder get _close => find.byWidgetPredicate(
  (widget) => widget is FlareIconButton && widget.icon == 'close',
);

void main() {
  testWidgets('a revoked confirmation never closes a newer dialog', (
    tester,
  ) async {
    await _pump(tester, const Size(900, 700), const Text('Host'));
    final context = tester.element(find.text('Host'));
    final owner = FlareRouteScope();
    final gate = Completer<void>();
    final prompt = FlareDangerConfirm.show(
      context,
      title: 'Sign out',
      description: 'Test account',
      confirmText: 'Continue',
      scope: owner,
      action: () async {
        await gate.future;
        owner.revoke();
      },
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    final next = FlareModal.show<int>(
      context,
      builder: (_) => const Text('Next'),
    );
    await tester.pump();
    gate.complete();
    await tester.idle();
    await tester.pump();
    expect(await prompt, isFalse);
    expect(find.text('Test account', skipOffstage: false), findsNothing);
    expect(find.text('Next'), findsOneWidget);
    Navigator.pop(context, 2);
    await tester.pumpAndSettle();
    expect(await next, 2);
  });

  testWidgets('a settings switch reverses on the latest tap inside the modal', (
    tester,
  ) async {
    final values = <bool>[];
    await _pump(
      tester,
      const Size(900, 700),
      FlareModal(
        title: 'Preferences',
        child: StatefulBuilder(
          builder: (_, update) => FlareSwitch(
            value: values.lastOrNull ?? false,
            onChanged: (value) => update(() => values.add(value)),
          ),
        ),
      ),
    );
    final toggle = find.byType(FlareSwitch);
    final knob = find.descendant(
      of: find.descendant(of: toggle, matching: find.byType(AnimatedAlign)),
      matching: find.byType(Container),
    );
    final start = tester.getCenter(knob).dx;
    await tester.tap(toggle);
    await tester.pump();
    await tester.pump(FlareMotion.normal ~/ 2);
    final middle = tester.getCenter(knob).dx;
    expect(middle, greaterThan(start));
    await tester.tap(toggle);
    await tester.pump();
    expect(tester.getCenter(knob).dx, closeTo(middle, .01));
    expect(tester.widget<FlareSwitch>(toggle).value, isFalse);
    await tester.pump(FlareMotion.normal);
    expect(tester.getCenter(knob).dx, start);
    expect(values, [true, false]);
  });

  testWidgets('Back consumed by a local entry does not start a panel exit', (
    tester,
  ) async {
    await _pump(tester, const Size(900, 700), const Text('Host'));
    final context = tester.element(find.text('Host'));
    final result = FlareActionMenu.showPanel<void>(
      context,
      builder: (_) => const Material(child: Text('Outer')),
    );
    await tester.pump();
    final outer = find.text('Outer');
    final route = ModalRoute.of(tester.element(outer))!;
    route.addLocalHistoryEntry(LocalHistoryEntry());
    await tester.pump(FlareMotion.fast ~/ 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(outer.hitTestable(), findsOneWidget);
    expect(route.isCurrent, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(outer, findsNothing);
    await result;
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'responsive sheet fling owns only its route, reduced=$reduced',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await _pump(tester, const Size(400, 800), const Text('Host'));
        final context = tester.element(find.text('Host'));
        final parent = FlareBottomSheet.show<void>(
          context,
          presentation: FlareSheetPresentation.responsive,
          builder: (_) => const SizedBox(height: 260, child: Text('Fly')),
        );
        await tester.pumpAndSettle();
        final target = find.text('Fly');
        await tester.fling(target, const Offset(0, 100), 1500);
        await tester.pump();
        if (reduced) expect(target, findsNothing);
        final top = FlareModal.show<int>(
          context,
          builder: (_) => const Text('New'),
        );
        await tester.pumpAndSettle();
        expect(find.text('New'), findsOneWidget);
        expect(target, findsNothing);
        await parent;
        Navigator.pop(context, 1);
        await tester.pumpAndSettle();
        expect(await top, 1);
      },
    );
  }

  testWidgets(
    'responsive sheet stops a rebound when the motion preference changes',
    (tester) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, const Size(400, 800), const Text('Host'));
      final context = tester.element(find.text('Host'));
      final result = FlareBottomSheet.show<void>(
        context,
        presentation: FlareSheetPresentation.responsive,
        builder: (_) => const SizedBox(height: 260, child: Text('Rebound')),
      );
      await tester.pumpAndSettle();
      final body = find.text('Rebound');
      final rest = tester.getRect(body);
      await tester.timedDrag(
        body,
        const Offset(0, 90),
        const Duration(milliseconds: 800),
      );
      await tester.pump();
      expect(tester.getRect(body).top, greaterThan(rest.top));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(tester.getRect(body), rest);
      expect(tester.hasRunningAnimations, isFalse);
      tester.view.physicalSize = const Size(1200, 800);
      await tester.pump();
      expect(find.byType(FlareModal), findsOneWidget);
      expect(find.text('Rebound'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await result;
    },
  );

  testWidgets('disposing a navigator with an entering dialog cancels motion', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800), const Text('Host'));
    FlareModal.show<void>(
      tester.element(find.text('Host')),
      builder: (_) => const Text('Dialog'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 38));
    expect(find.text('Dialog'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(FlareMotion.slow);
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'revocation removes a busy sheet or anchored menu under a newer dialog',
    (tester) async {
      final busy = ValueNotifier(true);
      addTearDown(busy.dispose);
      await _pump(tester, const Size(400, 800), const Text('Host'));
      final context = tester.element(find.text('Host'));
      for (final menu in [false, true]) {
        final scope = FlareRouteScope();
        final result = menu
            ? FlareActionMenu.show(
                context,
                scope: scope,
                label: 'Actions',
                anchor: const Rect.fromLTWH(70, 100, 0, 0),
                presentation: FlareActionMenuPresentation.anchored,
                items: const [FlareActionItem(id: 'pick', label: 'Target')],
              )
            : FlareBottomSheet.show<String>(
                context,
                scope: scope,
                busy: busy,
                builder: (_) => const Text('Target'),
              );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(find.text('Target'), findsOneWidget);
        final top = FlareModal.show<int>(
          context,
          builder: (_) => const Text('Top'),
        );
        await tester.pump();
        scope.revoke();
        await tester.pump();
        await tester.pump();
        expect(find.text('Target', skipOffstage: false), findsNothing);
        expect(await result, isNull);
        expect(find.text('Top'), findsOneWidget);
        Navigator.pop(context, 2);
        await tester.pumpAndSettle();
        expect(await top, 2);
        expect(Navigator.canPop(context), isFalse);
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final closing in [false, true]) {
    testWidgets('dialog stops in flight on reduced motion, closing=$closing', (
      tester,
    ) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, const Size(1024, 768), const Text('Entry'));
      final context = tester.element(find.text('Entry'));
      final result = FlareModal.show<int>(
        context,
        builder: (_) => const Text('Dialog'),
      );
      await tester.pump();
      final dialog = find.text('Dialog');
      final progress = ModalRoute.of(tester.element(dialog))!.animation!;
      if (closing) {
        await tester.pumpAndSettle();
        Navigator.pop(context, 4);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 35));
      expect(progress.value, inExclusiveRange(0, 1));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(progress.value, closing ? 0 : 1);
      if (!closing) {
        expect(_close.hitTestable(), findsOneWidget);
        Navigator.pop(context, 4);
      }
      await tester.pump();
      expect(dialog, findsNothing);
      expect(await result, 4);
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets(
    'a nested dialog closes once above a busy sheet, with no replay',
    (tester) async {
      final busy = ValueNotifier(true);
      addTearDown(busy.dispose);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, const Size(390, 800), const Text('Entry'));
      final context = tester.element(find.text('Entry'));
      final parent = FlareBottomSheet.show<int>(
        context,
        busy: busy,
        builder: (_) => const Text('Sheet'),
      );
      await tester.pumpAndSettle();
      final sheet = tester.element(find.text('Sheet'));
      final nested = FlareModal.show<void>(
        sheet,
        builder: (_) => const Text('Nested'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pump();
      expect(find.text('Nested'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Nested'), findsNothing);
      await nested;
      await tester.binding.handlePopRoute();
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      expect(find.text('Sheet'), findsOneWidget);
      busy.value = false;
      await tester.pump();
      Navigator.pop(sheet, 3);
      await tester.pump();
      expect(find.text('Sheet'), findsNothing);
      expect(await parent, 3);
      expect(find.text('Entry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('centered at the kit dialog width', (tester) async {
    await _pump(
      tester,
      const Size(1280, 800),
      const FlareModal(title: '标题', child: Text('正文')),
    );
    final box = _box(tester);
    expect(box.width, FlareSizes.componentSheetDialogWidth);
    expect(box.center.dx, closeTo(640, 1));
    expect(box.center.dy, closeTo(400, 1));
  });

  testWidgets('clamped to the window minus the page gutters', (tester) async {
    await _pump(
      tester,
      const Size(320, 700),
      const FlareModal(width: 720, title: '标题', child: Text('正文')),
    );
    expect(_box(tester).width, 320 - 2 * FlareSizes.spacingXl);
  });

  testWidgets('fill takes the whole height cap; a non-scrolling body owns '
      'its scrolling', (tester) async {
    await _pump(
      tester,
      const Size(1280, 800),
      FlareModal(
        title: '搜索',
        width: 720,
        maxHeight: 500,
        fill: true,
        scrollable: false,
        child: ListView(
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 40, child: Text('结果 $i')),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final box = _box(tester);
    expect(box.width, 720);
    expect(box.height, 500);
  });

  testWidgets('the footer is a trailing row wide and a stacked column on a '
      'phone, primary on top', (tester) async {
    Widget modal() => FlareModal(
      title: '删除',
      footer: [
        FlareButton(label: '取消', onPressed: () {}),
        FlareButton(label: '删除', onPressed: () {}),
      ],
      child: const Text('正文'),
    );
    await _pump(tester, const Size(1280, 800), modal());
    var cancel = tester.getRect(find.widgetWithText(FlareButton, '取消'));
    var confirm = tester.getRect(find.widgetWithText(FlareButton, '删除'));
    expect(cancel.top, confirm.top);
    expect(confirm.left, greaterThan(cancel.right));
    expect(
      confirm.right,
      closeTo(_box(tester).right - FlareSizes.spacingXl, 1),
    );

    await _pump(tester, const Size(402, 874), modal());
    cancel = tester.getRect(find.widgetWithText(FlareButton, '取消'));
    confirm = tester.getRect(find.widgetWithText(FlareButton, '删除'));
    expect(confirm.bottom, lessThanOrEqualTo(cancel.top));
    expect(confirm.width, cancel.width);
  });

  testWidgets('busy disables the close control and blocks back', (
    tester,
  ) async {
    var closed = 0;
    await _pump(
      tester,
      const Size(1280, 800),
      FlareModal(
        title: '保存中',
        busy: true,
        onClose: () => closed++,
        child: const Text('正文'),
      ),
    );
    expect(tester.widget<FlareIconButton>(_close).disabled, isTrue);
    await tester.tap(_close);
    expect(closed, 0);
  });

  testWidgets('showClose false draws no close; the close control reports', (
    tester,
  ) async {
    var closed = 0;
    await _pump(
      tester,
      const Size(1280, 800),
      FlareModal(
        title: '标题',
        onClose: () => closed++,
        actions: [TextButton(onPressed: () {}, child: const Text('编辑'))],
        child: const Text('正文'),
      ),
    );
    expect(find.text('编辑'), findsOneWidget);
    await tester.tap(_close);
    expect(closed, 1);

    await _pump(
      tester,
      const Size(1280, 800),
      const FlareModal(title: '标题', showClose: false, child: Text('正文')),
    );
    expect(_close, findsNothing);
  });

  testWidgets('without a visible title the label, or the strings table, '
      'names it', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      const Size(1280, 800),
      const FlareModal(label: '全局搜索', showClose: false, child: Text('正文')),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('全局搜索')),
      isSemantics(label: '全局搜索', namesRoute: true),
    );

    await _pump(
      tester,
      const Size(1280, 800),
      const FlareModal(showClose: false, child: Text('正文')),
    );
    expect(
      find.bySemanticsLabel(const FlareStrings().modalLabel),
      findsOneWidget,
    );

    await _pump(
      tester,
      const Size(1280, 800),
      const FlareModal(title: '隐藏标题', titleHidden: true, child: Text('正文')),
    );
    expect(find.text('隐藏标题'), findsNothing);
    expect(find.bySemanticsLabel('隐藏标题'), findsOneWidget);
    semantics.dispose();
  });
}
