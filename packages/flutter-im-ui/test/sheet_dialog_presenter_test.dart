import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

part 'message_sheet_drag.dart';

const _phone = Size(402, 874);
const _desktop = Size(1280, 800);

Future<BuildContext> _pumpHost(WidgetTester tester, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return captured;
}

Finder get _materialSheet => find.byType(BottomSheet);

void _reduce(WidgetTester tester, bool value) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: value);
}

double _alpha(WidgetTester tester, Finder child) {
  final ancestors = tester.widgetList(
    find.ancestor(
      of: child,
      matching: find.byWidgetPredicate(
        (w) => w is Opacity || w is FadeTransition,
      ),
    ),
  );
  return ancestors.fold<double>(
    1,
    (value, w) =>
        value *
        (w is Opacity ? w.opacity : (w as FadeTransition).opacity.value),
  );
}

Animation<double> _progress(WidgetTester tester, Finder child) =>
    ModalRoute.of(tester.element(child))!.animation!;

void main() {
  _messageSheetDragTests();
  testWidgets(
    'a held drag stays under the finger and settles without motion on release',
    (tester) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final context = await _pumpHost(tester, size: _phone);
      final result = FlareBottomSheet.show<void>(
        context,
        presentation: FlareSheetPresentation.message,
        builder: (_) => const SizedBox(height: 240, child: Text('Hold')),
      );
      await tester.pumpAndSettle();
      final rest = tester.getRect(_materialSheet);
      final finger = await tester.startGesture(rest.center);
      await finger.moveBy(const Offset(0, 25));
      await finger.moveBy(const Offset(0, 32));
      await tester.pump();
      final held = tester.getRect(_materialSheet);
      expect(held.top, greaterThan(rest.top));
      _reduce(tester, true);
      await tester.pump();
      expect(tester.getRect(_materialSheet), held);
      await finger.up();
      await tester.pump();
      expect(tester.getRect(_materialSheet), rest);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(_materialSheet, findsNothing);
      await result;
    },
  );

  const items = [
    FlareActionItem(id: 'pick', label: 'Pick'),
    FlareActionItem(id: 'more', label: 'More', badge: '42'),
  ];
  Future<String?> menu(BuildContext context) => FlareActionMenu.show(
    context,
    items: items,
    label: 'Options',
    presentation: FlareActionMenuPresentation.anchored,
    anchor: const Rect.fromLTWH(120, 120, 0, 0),
  );

  testWidgets(
    'anchored menu settles without replay and keeps focus and selection',
    (tester) async {
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final context = await _pumpHost(tester, size: _desktop);
      final result = menu(context);
      await tester.pump();
      final pick = find.text('Pick');
      expect(_alpha(tester, pick), .25);
      final first = tester.getRect(pick);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(_alpha(tester, pick), inExclusiveRange(.25, 1));
      _reduce(tester, true);
      await tester.pump();
      expect(_progress(tester, pick).value, 1);
      final rest = tester.getRect(pick);
      expect(first.width / rest.width, closeTo(.977, .001));
      expect(_alpha(tester, pick), 1);
      _reduce(tester, false);
      await tester.pump();
      expect(tester.getRect(pick), rest);
      expect(Focus.of(tester.element(pick)).hasFocus, isTrue);
      await tester.tap(pick);
      await tester.pump();
      expect(await result, 'pick');
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(pick.hitTestable(), findsNothing);
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map(
          (node) => node.label,
        ),
        isNot(contains('Pick')),
      );
      expect(_alpha(tester, pick), inExclusiveRange(0, 1));
      for (final label in ['More', '42']) {
        expect(_alpha(tester, find.text(label)), _alpha(tester, pick));
      }
      final backing = find
          .ancestor(
            of: pick,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color ==
                      FlareColors.of(context).bgElevated,
            ),
          )
          .first;
      expect(_alpha(tester, backing), 1);
      await tester.pumpAndSettle();
      expect(pick, findsNothing);
    },
  );

  testWidgets('an anchored menu can stop in either direction and closes once', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final context = await _pumpHost(tester, size: _desktop);
    final pick = find.text('Pick');
    for (final closing in [false, true]) {
      _reduce(tester, false);
      await tester.pump();
      final result = menu(context);
      await tester.pump();
      if (closing) {
        await tester.pumpAndSettle();
        Navigator.pop(context);
        await tester.pump();
      }
      final progress = _progress(tester, pick);
      await tester.pump(const Duration(milliseconds: 42));
      expect(progress.value, inExclusiveRange(0, 1));
      _reduce(tester, true);
      await tester.pump();
      expect(progress.value, closing ? 0 : 1);
      if (!closing) await tester.binding.handlePopRoute();
      await tester.pump();
      expect(pick, findsNothing);
      expect(await result, isNull);
    }
  });

  testWidgets(
    'custom anchored panels enter locally and keep their requested geometry',
    (tester) async {
      final context = await _pumpHost(tester, size: _desktop);
      final result = FlareActionMenu.showPanel<void>(
        context,
        anchor: const Rect.fromLTWH(500, 60, 30, 30),
        size: const Size(320, 200),
        builder: (_) => const Center(child: Text('Tools')),
      );
      final tools = find.text('Tools');
      await tester.pump();
      final first = tester.getRect(tools);
      expect(_alpha(tester, tools), .30);
      await tester.pump(FlareMotion.fast);
      final rest = tester.getRect(tools);
      expect(first.width / rest.width, closeTo(.976, .001));
      expect(first.center - rest.center, const Offset(0, 5));
      expect(_alpha(tester, tools), 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tools, findsNothing);
      await result;
    },
  );

  group('FlareBottomSheet.show', () {
    testWidgets('frames the content under a title and returns the pop value', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final context = await _pumpHost(tester, size: _phone);
      final result = FlareBottomSheet.show<String>(
        context,
        title: 'Pick one',
        builder: (sheetContext) => TextButton(
          onPressed: () => Navigator.of(sheetContext).pop('picked'),
          child: const Text('Option'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FlareBottomSheet), findsOneWidget);
      expect(_materialSheet, findsOneWidget);
      expect(
        tester.getSemantics(find.text('Pick one')),
        isSemantics(isHeader: true, namesRoute: true),
      );
      await tester.tap(find.text('Option'));
      await tester.pumpAndSettle();
      expect(await result, 'picked');
      expect(find.byType(FlareBottomSheet), findsNothing);
      semantics.dispose();
    });

    testWidgets('auto is a sheet on a phone and a Modal on a wide window', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(
        context,
        title: '选择',
        builder: (_) => const Text('Body'),
      );
      await tester.pumpAndSettle();
      expect(_materialSheet, findsOneWidget);
      expect(find.byType(FlareModal), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsNothing);

      context = await _pumpHost(tester, size: _desktop);
      final result = FlareBottomSheet.show<String>(
        context,
        title: '选择',
        builder: (_) => const Text('Body'),
      );
      await tester.pumpAndSettle();
      expect(_materialSheet, findsNothing);
      // The same FlareBottomSheet hands its content to a Modal: the title
      // leads and still names the route, and there is no close control.
      expect(find.byType(FlareBottomSheet), findsOneWidget);
      expect(
        find.ancestor(of: find.text('Body'), matching: find.byType(FlareModal)),
        findsOneWidget,
      );
      expect(
        tester.widget<FlareModal>(find.byType(FlareModal)).showClose,
        isFalse,
      );
      expect(
        tester.getSemantics(find.text('选择')),
        isSemantics(isHeader: true, namesRoute: true),
      );
      final box = tester.getRect(find.byType(FlareModal));
      expect(box.center.dx, closeTo(_desktop.width / 2, 1));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsNothing);
      expect(await result, isNull);
      semantics.dispose();
    });

    testWidgets('presentation sheet stays a sheet on a wide window', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _desktop);
      FlareBottomSheet.show<void>(
        context,
        presentation: FlareSheetPresentation.sheet,
        builder: (_) => const Text('Body'),
      );
      await tester.pumpAndSettle();
      expect(_materialSheet, findsOneWidget);
      expect(find.byType(FlareModal), findsNothing);
    });

    testWidgets('auto is resolved once, when the sheet opens', (tester) async {
      final context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(context, builder: (_) => const Text('Body'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = _desktop;
      await tester.pumpAndSettle();
      expect(_materialSheet, findsOneWidget);
      expect(find.byType(FlareModal), findsNothing);
    });

    testWidgets('the scrim closes a dismissible sheet with null', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _phone);
      final result = FlareBottomSheet.show<String>(
        context,
        builder: (_) => const Text('Body'),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Body'), findsNothing);
      expect(await result, isNull);
    });

    testWidgets('the scrim is the kit scrim token', (tester) async {
      for (final size in [_phone, _desktop]) {
        final context = await _pumpHost(tester, size: size);
        FlareBottomSheet.show<void>(
          context,
          builder: (_) => const Text('Body'),
        );
        await tester.pumpAndSettle();
        final scrim = FlareColors.of(context).scrim;
        expect(
          tester
              .widgetList<ModalBarrier>(find.byType(ModalBarrier))
              .map((barrier) => barrier.color),
          contains(scrim),
          reason: '$size',
        );
        Navigator.of(tester.element(find.text('Body'))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the message sheet uses the message sheet scrim', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(
        context,
        presentation: FlareSheetPresentation.message,
        builder: (_) => const Text('Body'),
      );
      await tester.pumpAndSettle();
      final colors = FlareColors.of(context);
      final barriers = tester
          .widgetList<ModalBarrier>(find.byType(ModalBarrier))
          .map((barrier) => barrier.color);
      expect(barriers, contains(colors.messageSheetScrim));
      expect(barriers, isNot(contains(colors.scrim)));
    });

    testWidgets('a sheet that is not dismissible ignores scrim and back', (
      tester,
    ) async {
      for (final size in [_phone, _desktop]) {
        final context = await _pumpHost(tester, size: size);
        FlareBottomSheet.show<void>(
          context,
          dismissible: false,
          builder: (_) => const Text('Busy'),
        );
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Busy'), findsOneWidget, reason: '$size scrim');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Busy'), findsOneWidget, reason: '$size back');
        Navigator.of(tester.element(find.text('Busy'))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('busy locks drag, scrim and back while it is up', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _phone);
      final busy = ValueNotifier<bool>(true);
      addTearDown(busy.dispose);
      final result = FlareBottomSheet.show<String>(
        context,
        title: '举报',
        busy: busy,
        builder: (_) => const SizedBox(height: 300, child: Text('Form')),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Form'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsOneWidget, reason: 'drag');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsOneWidget, reason: 'scrim');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsOneWidget, reason: 'back');

      busy.value = false;
      await tester.pump();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsNothing);
      expect(await result, isNull);
    });

    testWidgets('busy locks the Modal form too', (tester) async {
      final context = await _pumpHost(tester, size: _desktop);
      final busy = ValueNotifier<bool>(true);
      addTearDown(busy.dispose);
      FlareBottomSheet.show<void>(
        context,
        title: '举报',
        busy: busy,
        builder: (_) => const Text('Form'),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FlareModal>(find.byType(FlareModal)).busy, isTrue);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsOneWidget);
      busy.value = false;
      await tester.pump();
      expect(tester.widget<FlareModal>(find.byType(FlareModal)).busy, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Form'), findsNothing);
    });

    testWidgets('caps its height and hands the content bounded constraints', (
      tester,
    ) async {
      for (final size in [_phone, _desktop]) {
        final context = await _pumpHost(tester, size: size);
        FlareBottomSheet.show<void>(
          context,
          title: '成员',
          maxHeight: 300,
          builder: (_) => ListView(
            children: [
              for (var i = 0; i < 60; i++)
                SizedBox(height: 40, child: Text('row $i')),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final list = tester.getRect(find.byType(ListView));
        expect(list.height, lessThanOrEqualTo(300), reason: '$size');
        Navigator.of(tester.element(find.byType(ListView))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the default cap is 72% of the height the keyboard leaves', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(
        context,
        builder: (_) =>
            const SingleChildScrollView(child: SizedBox(height: 2000)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final sheet = tester.getRect(_materialSheet);
      expect(sheet.height, lessThanOrEqualTo(_phone.height * 0.72 + 1));
    });

    testWidgets('titleHidden names the surface without drawing the title', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(
        context,
        title: '消息操作',
        titleHidden: true,
        builder: (_) => const Text('Reply'),
      );
      await tester.pumpAndSettle();
      expect(find.text('消息操作'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('消息操作')),
        isSemantics(label: '消息操作', namesRoute: true),
      );
      semantics.dispose();
    });

    testWidgets('a sheet opened inside a nested navigator covers the window', (
      tester,
    ) async {
      tester.view.physicalSize = _phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext inner;
      await tester.pumpWidget(
        MaterialApp(
          home: Row(
            children: [
              const Expanded(child: SizedBox.expand()),
              SizedBox(
                width: 200,
                child: Navigator(
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (context) {
                      inner = context;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      FlareBottomSheet.show<void>(inner, builder: (_) => const Text('Body'));
      await tester.pumpAndSettle();
      expect(tester.getRect(_materialSheet).width, _phone.width);
    });

    testWidgets('the sheet rises in FlareMotion.slow (§7)', (tester) async {
      final context = await _pumpHost(tester, size: _phone);
      FlareBottomSheet.show<void>(context, builder: (_) => const Text('Body'));
      await tester.pump();
      final route = ModalRoute.of(tester.element(find.text('Body')))!;
      expect(route.transitionDuration, FlareMotion.slow);
      await tester.pumpAndSettle();
    });

    testWidgets(
      'reduced sheet and dialog are solid and idle on the first frame',
      (tester) async {
        _reduce(tester, true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        for (final size in [_phone, _desktop]) {
          final context = await _pumpHost(tester, size: size);
          final result = FlareBottomSheet.show<int>(
            context,
            builder: (inner) => GestureDetector(
              onTap: () => Navigator.pop(inner, 7),
              child: const Text('Now'),
            ),
          );
          await tester.pump();
          final body = find.text('Now');
          final rest = tester.getRect(body);
          expect(_alpha(tester, body), 1, reason: '$size');
          expect(_progress(tester, body).isCompleted, isTrue);
          expect(tester.hasRunningAnimations, isFalse);
          await tester.pump(FlareMotion.slow);
          expect(tester.getRect(body), rest);
          await tester.tap(body);
          await tester.pump();
          expect(body, findsNothing);
          expect(await result, 7);
        }
      },
    );

    testWidgets('message sheet slides solid over a faster independent scrim', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _phone);
      final result = FlareBottomSheet.show<void>(
        context,
        presentation: FlareSheetPresentation.message,
        builder: (_) => const SizedBox(height: 200, child: Text('Menu')),
      );
      await tester.pump();
      final start = tester.getRect(_materialSheet);
      expect(start.top, _phone.height);
      expect(_alpha(tester, find.text('Menu')), 1);
      Color? scrim() => tester
          .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier).last)
          .color
          .value;
      expect(scrim()!.a, 0);
      await tester.pump(FlareMotion.slow ~/ 2);
      expect(
        tester.getTopLeft(_materialSheet).dy,
        closeTo(
          start.top - start.height * FlareMotion.slowCurve.transform(.5),
          .1,
        ),
      );
      expect(_alpha(tester, find.text('Menu')), 1);
      await tester.pump(FlareMotion.fast - FlareMotion.slow ~/ 2);
      expect(scrim(), FlareColors.of(context).messageSheetScrim);
      await tester.pump(FlareMotion.slow - FlareMotion.fast);
      expect(tester.getBottomLeft(_materialSheet).dy, _phone.height);
      Navigator.of(context).pop();
      await tester.pump();
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(_alpha(tester, find.text('Menu')), 1);
      expect(
        tester.getBottomLeft(_materialSheet).dy,
        greaterThan(_phone.height),
      );
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(tester.getTopLeft(_materialSheet).dy, _phone.height);
      // Flutter disposes the route on the tick after the endpoint.
      await tester.pump(const Duration(microseconds: 1));
      await tester.pump();
      expect(_materialSheet, findsNothing);
      await result;
    });

    for (final closing in [false, true]) {
      testWidgets(
        'motion disabled mid-sheet settles immediately, closing=$closing',
        (tester) async {
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          final context = await _pumpHost(tester, size: _phone);
          final result = FlareBottomSheet.show<int>(
            context,
            builder: (_) => const Text('Live'),
          );
          await tester.pump();
          if (closing) {
            await tester.pumpAndSettle();
            Navigator.of(context).pop(2);
            await tester.pump();
          }
          await tester.pump(const Duration(milliseconds: 45));
          final body = find.text('Live');
          final progress = _progress(tester, body);
          expect(progress.value, inExclusiveRange(0, 1));
          _reduce(tester, true);
          await tester.pump();
          expect(progress.value, closing ? 0 : 1);
          if (!closing) {
            final rest = tester.getRect(body);
            expect(_alpha(tester, body), 1);
            _reduce(tester, false);
            await tester.pump();
            expect(tester.getRect(body), rest);
            expect(tester.hasRunningAnimations, isFalse);
            Navigator.of(context).pop(2);
            await tester.pumpAndSettle();
          }
          await tester.pump();
          expect(body, findsNothing);
          expect(await result, 2);
        },
      );
    }

    testWidgets(
      'cancelled drag never selects or strands a partially open sheet',
      (tester) async {
        final context = await _pumpHost(tester, size: _phone);
        var taps = 0;
        FlareBottomSheet.show<void>(
          context,
          builder: (_) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(height: 240, child: Text('Drag')),
          ),
        );
        await tester.pumpAndSettle();
        final rest = tester.getRect(_materialSheet);
        final gesture = await tester.startGesture(rest.center);
        await gesture.moveBy(const Offset(0, 25));
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(tester.getRect(_materialSheet).top, greaterThan(rest.top));
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(tester.getRect(_materialSheet), rest);
        expect(taps, 0);
        Navigator.pop(context);
        await tester.pumpAndSettle();
      },
    );
  });

  group('FlareModal.show', () {
    testWidgets('returns the value its modal pops', (tester) async {
      final context = await _pumpHost(tester);
      final result = FlareModal.show<bool>(
        context,
        builder: (dialogContext) => FlareModal(
          title: 'Leave?',
          footer: [
            FlareButton(
              label: 'Leave',
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
          child: const Text('You can come back later.'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Leave?'), findsOneWidget);
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });

    testWidgets('frames plain content with the header it is given', (
      tester,
    ) async {
      final context = await _pumpHost(tester, size: _desktop);
      final result = FlareModal.show<String>(
        context,
        title: '说明',
        builder: (_) => const Text('正文'),
      );
      await tester.pumpAndSettle();
      expect(
        find.ancestor(of: find.text('正文'), matching: find.byType(FlareModal)),
        findsOneWidget,
      );
      await tester.tap(find.byType(FlareIconButton));
      await tester.pumpAndSettle();
      expect(find.text('正文'), findsNothing);
      expect(await result, isNull);
    });

    testWidgets('gives a bare kit card the Material its field needs', (
      tester,
    ) async {
      final context = await _pumpHost(tester);
      FlareModal.show<void>(
        context,
        framed: false,
        builder: (_) => const Center(child: FlareMomentComposer()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FlareMomentComposer), findsOneWidget);
      expect(find.byType(FlareModal), findsNothing);
    });

    testWidgets('a modal that is not dismissible ignores barrier and back', (
      tester,
    ) async {
      final context = await _pumpHost(tester);
      FlareModal.show<void>(
        context,
        dismissible: false,
        title: 'Saving',
        builder: (_) => const Text('Wait'),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Saving'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Saving'), findsOneWidget);
      final close = find.byType(FlareIconButton);
      expect(tester.widget<FlareIconButton>(close).disabled, isTrue);
    });
  });
}
