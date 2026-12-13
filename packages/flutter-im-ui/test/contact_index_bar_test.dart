import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// P4-7: every index target is at least the touch target minimum, reads
/// 跳到 {letter}, keeps its letter whole at a large text scale, and when the
/// letters do not fit a target stands for a run that its actions and a drag
/// reach.
final _letters = [
  for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++)
    String.fromCharCode(c),
];

List<FlareContact> _contacts(Iterable<String> letters) => [
  for (final letter in letters)
    FlareContact(id: letter, name: letter == '#' ? '1$letter' : '${letter}x'),
];

Future<void> _pump(
  WidgetTester tester,
  List<FlareContact> items, {
  double height = 800,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(400, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(400, height),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(body: FlareContactList(items: items)),
      ),
    ),
  );
}

String _jumpTo(String letter) =>
    FlareAppStrings.zhCN.contactsIndexLetter(letter: letter);

/// The index target that reads [label].
Finder _target(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);

Set<String> _actions(WidgetTester tester, String label) {
  final data = tester.getSemantics(_target(label)).getSemanticsData();
  return {
    for (final id in data.customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!,
  };
}

void main() {
  testWidgets('each letter has a 44 target named 跳到 {letter}', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _contacts(['A', 'B', 'Z']));
    for (final letter in ['A', 'B', 'Z']) {
      final size = tester.getSize(_target(_jumpTo(letter)));
      expect(size.width, greaterThanOrEqualTo(FlareSizes.touchTargetMin));
      expect(size.height, greaterThanOrEqualTo(FlareSizes.touchTargetMin));
      expect(_actions(tester, _jumpTo(letter)), isEmpty);
    }
    semantics.dispose();
  });

  testWidgets('letters that do not fit share targets; actions and a drag '
      'reach every one', (tester) async {
    final semantics = tester.ensureSemantics();
    final letters = [..._letters, '#'];
    await _pump(tester, _contacts(letters), height: 300);
    final targets = tester
        .widgetList<Semantics>(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label ?? '').startsWith(_jumpTo('')),
          ),
        )
        .toList();
    expect(targets.length, lessThan(letters.length));
    expect(targets.first.properties.label, _jumpTo('A'));
    expect(targets.last.properties.label, _jumpTo('#'));
    final reached = <String>{};
    for (final target in targets) {
      final label = target.properties.label!;
      expect(
        tester.getSize(_target(label)).height,
        greaterThanOrEqualTo(FlareSizes.touchTargetMin),
      );
      reached
        ..add(label)
        ..addAll(_actions(tester, label));
    }
    expect(reached, {for (final letter in letters) _jumpTo(letter)});

    // A drag over the bar jumps the list to a letter under the finger.
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.pixels, 0);
    final first = tester.getRect(_target(_jumpTo('A')));
    await tester.dragFrom(first.center, Offset(0, first.height * 1.1));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    semantics.dispose();
  });

  testWidgets('a large text scale grows the target, never cuts the letter', (
    tester,
  ) async {
    await _pump(tester, _contacts(['A', 'B']), textScale: 3.2);
    final target = tester.getSize(_target(_jumpTo('A')));
    final letter = tester.getSize(
      find.descendant(of: _target(_jumpTo('A')), matching: find.text('A')),
    );
    expect(target.height, greaterThan(FlareSizes.touchTargetMin));
    expect(letter.height, lessThanOrEqualTo(target.height));
    expect(letter.width, lessThanOrEqualTo(target.width));
  });
}
