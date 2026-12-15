import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_content_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  String id,
  Widget child, {
  FlareContentMotion motion = FlareContentMotion.peer,
  TextDirection direction = TextDirection.ltr,
  bool reduce = false,
  bool active = true,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: TickerMode(
      enabled: active,
      child: FocusScope(
        child: Center(
          child: FlareContentTransition(
            changeKey: id,
            motion: motion,
            child: child,
          ),
        ),
      ),
    ),
  ),
);

const _box = SizedBox.square(dimension: 48);

double _opacity(WidgetTester tester) =>
    tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value;

void _motionTests() {
  const fast = (FlareMotion.fast, FlareMotion.fastCurve);
  const normal = (FlareMotion.normal, FlareMotion.normalCurve);
  const slow = (FlareMotion.slow, FlareMotion.slowCurve);
  for (final (motion, from, opacity, (duration, curve)) in const [
    (FlareContentMotion.peer, Offset.zero, .58, fast),
    (FlareContentMotion.thread, Offset(0, 4), .48, fast),
    (FlareContentMotion.search, Offset(0, 6), .48, fast),
    (FlareContentMotion.push, Offset(30, 0), .38, slow),
    (FlareContentMotion.back, Offset(-16, 0), .52, normal),
    (FlareContentMotion.inspector, Offset(22, 0), .34, normal),
    (FlareContentMotion.register, Offset(0, 7), .48, normal),
    (FlareContentMotion.login, Offset(0, -5), .48, normal),
  ]) {
    testWidgets('${motion.name} enters in logical pixels only on a new key', (
      tester,
    ) async {
      final pane = find.byWidget(_box);
      await tester.pumpWidget(_host('a', _box, motion: motion));
      final origin = tester.getTopLeft(pane);
      expect(_opacity(tester), 1);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(_host('b', _box, motion: motion));
      expect(tester.getTopLeft(pane), origin + from);
      expect(_opacity(tester), opacity);
      await tester.pump(duration ~/ 2);
      final t = curve.transform(.5);
      final middle = origin + from * (1 - t);
      expect(tester.getTopLeft(pane), offsetMoreOrLessEquals(middle));
      expect(_opacity(tester), closeTo(opacity + (1 - opacity) * t, .0001));
      await tester.pumpWidget(_host('b', _box, motion: motion));
      expect(tester.getTopLeft(pane), offsetMoreOrLessEquals(middle));
      await tester.pump(duration ~/ 2);
      expect(tester.getTopLeft(pane), origin);
      expect(_opacity(tester), 1);
      // Flutter's interpolation simulation ends strictly after its duration.
      await tester.pump(const Duration(microseconds: 1));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(
        _host('b', _box, motion: motion, direction: TextDirection.rtl),
      );
      expect(_opacity(tester), 1);
      await tester.pumpWidget(
        _host('c', _box, motion: motion, direction: TextDirection.rtl),
      );
      expect(tester.getTopLeft(pane), origin + Offset(-from.dx, from.dy));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.binding.transientCallbackCount, 0);
    });
  }
}

void _interruptionTests() {
  for (final reduce in [true, false]) {
    final mode = reduce ? 'reduced motion' : 'hidden destination';
    testWidgets('$mode snaps and never replays the previous change', (
      tester,
    ) async {
      Widget host(String id, {bool stop = false}) => _host(
        id,
        _box,
        motion: FlareContentMotion.thread,
        reduce: stop && reduce,
        active: !stop || reduce,
      );
      await tester.pumpWidget(host('a', stop: true));
      final origin = tester.getTopLeft(find.byWidget(_box));
      await tester.pumpWidget(host('b', stop: true));
      expect(_opacity(tester), 1);
      await tester.pumpWidget(host('b'));
      expect(_opacity(tester), 1);
      await tester.pumpWidget(host('c'));
      await tester.pump(const Duration(milliseconds: 30));
      expect(_opacity(tester), inExclusiveRange(.48, 1));
      await tester.pumpWidget(host('d'));
      expect(_opacity(tester), .48);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(host('d', stop: true));
      expect(_opacity(tester), 1);
      expect(tester.getTopLeft(find.byWidget(_box)), origin);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(host('d'));
      expect(_opacity(tester), 1);
      expect(tester.binding.transientCallbackCount, 0);
    });
  }
}

void _inputTest() {
  testWidgets(
    'same selection preserves input, parent owns draft and focus node',
    (tester) async {
      final draft = TextEditingController();
      final focus = FocusNode();
      addTearDown(draft.dispose);
      addTearDown(focus.dispose);
      Widget host(String id) => MaterialApp(
        home: Material(
          child: _host(id, TextField(controller: draft, focusNode: focus)),
        ),
      );
      await tester.pumpWidget(host('a'));
      final field = find.byType(TextField);
      await tester.enterText(field, 'draft');
      final original = tester.state(field);
      await tester.pumpWidget(host('a'));
      expect(tester.state(field), same(original));
      expect(focus.hasFocus, isTrue);
      expect(draft.text, 'draft');
      await tester.pumpWidget(host('b'));
      expect(field, findsOneWidget);
      expect(draft.text, 'draft');
      await tester.tap(field);
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.enterText(field, 'edited');
      expect(draft.text, 'edited');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

Widget _target(String id, List<String> selected) => _host(
  id,
  Focus(
    autofocus: true,
    child: Semantics(
      label: id,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => selected.add(id),
        child: const SizedBox.square(dimension: 64),
      ),
    ),
  ),
);

void main() {
  _motionTests();
  _interruptionTests();
  _inputTest();

  testWidgets('a null destination skips entry and cancels an active fade', (
    tester,
  ) async {
    Widget host(String? id) => Directionality(
      textDirection: TextDirection.ltr,
      child: FlareContentTransition(
        enter: true,
        changeKey: id,
        child: Text(id ?? 'empty'),
      ),
    );
    await tester.pumpWidget(host(null));
    expect(_opacity(tester), 1);
    await tester.pumpWidget(host('ready'));
    expect(_opacity(tester), FlareOpacity.peer);
    await tester.pump(FlareMotion.fast ~/ 2);
    await tester.pumpWidget(host(null));
    expect(find.text('ready', skipOffstage: false), findsNothing);
    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rapid changes leave only the latest focus and semantics', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(_target('A', selected));
    await tester.pump();
    final first = FocusManager.instance.primaryFocus;
    await tester.pumpWidget(_target('B', selected));
    await tester.pump(const Duration(milliseconds: 24));
    final second = FocusManager.instance.primaryFocus;
    await tester.pumpWidget(_target('C', selected));
    await tester.pump();
    final current = FocusManager.instance.primaryFocus;
    expect(
      find.byWidgetPredicate((w) => w is Focus && w.autofocus),
      findsOneWidget,
    );
    expect(current, isNot(same(first)));
    expect(current, isNot(same(second)));
    expect(
      current,
      same(Focus.of(tester.element(find.byType(GestureDetector)))),
    );
    expect(find.bySemanticsLabel('A'), findsNothing);
    expect(find.bySemanticsLabel('B'), findsNothing);
    expect(find.bySemanticsLabel('C'), findsOneWidget);
    await tester.tap(find.byType(GestureDetector));
    expect(selected, ['C']);
  });

  testWidgets(
    'a release from the previous target cannot select its replacement',
    (tester) async {
      final selected = <String>[];
      await tester.pumpWidget(_target('A', selected));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GestureDetector)),
      );
      await tester.pumpWidget(_target('B', selected));
      await gesture.up();
      await tester.pump();
      expect(selected, isEmpty);
      await tester.tap(find.byType(GestureDetector));
      expect(selected, ['B']);
    },
  );
}
