import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

void main() {
  Future<void> mount(
    WidgetTester tester,
    double width, {
    List<String> selected = const ['a'],
    ValueChanged<String>? remove,
    VoidCallback? selectAll,
    VoidCallback? clear,
    VoidCallback? exit,
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 780);
    addTearDown(tester.view.reset);
    Widget screen(BuildContext context, StateSetter update) {
      final batch = FlareMessageBatchToolbar(
        selectedIds: selected,
        total: 3,
        reviewSummary: (id) => '消息 $id',
        onRemove: (id) {
          remove?.call(id);
          update(() => selected = selected.where((key) => key != id).toList());
        },
        capabilities: const FlareMessageBatchCapabilities(
          forwardEach: true,
          forwardMerged: true,
          delete: true,
        ),
        onSelectAll: selectAll ?? () {},
        onClearSelection: clear ?? () {},
        onExit: exit ?? () {},
        onAction: (_, _) {},
      );
      return Scaffold(
        appBar: batch.header,
        body: Align(alignment: Alignment.bottomCenter, child: batch),
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: StatefulBuilder(builder: screen),
      ),
    );
  }

  for (final width in [320.0, 1024.0]) {
    testWidgets('one header row and one action row at $width', (tester) async {
      await mount(tester, width);
      final heading = tester.getCenter(find.text('已选 1 条'));
      expect(heading.dx, closeTo(width / 2 - 9.5, 1));
      expect(heading.dy, lessThan(40));
      for (final label in ['取消', '全选']) {
        expect(tester.getCenter(find.text(label)).dy, closeTo(heading.dy, 1));
      }
      expect(find.text('清除选择'), findsNothing);
      expect(strokeGlyph('close'), findsNothing);
      final y = tester.getCenter(find.text('逐条转发')).dy;
      expect(y, greaterThan(700));
      for (final (name, label) in [
        ('forward', '逐条转发'),
        ('merge-forward', '合并转发'),
        ('delete', '删除'),
      ]) {
        final text = tester.getCenter(find.text(label));
        final icon = tester.getCenter(strokeGlyph(name));
        expect(tester.getSize(strokeGlyph(name)), const Size.square(22));
        expect(text.dy, closeTo(y, 1));
        if (width == 320) {
          expect(icon.dx, closeTo(text.dx, 1));
          expect(icon.dy, lessThan(text.dy));
        } else {
          expect(icon.dx, lessThan(text.dx));
          expect(icon.dy, closeTo(text.dy, 1));
        }
      }
      expect(strokeColor(tester, 'delete'), const Color(0xffc62828));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('announces the action scope and eligible count', (tester) async {
    await mount(tester, 390);
    expect(find.bySemanticsLabel('逐条转发 · 共 1 条消息'), findsOneWidget);
    expect(find.bySemanticsLabel('为自己删除 · 共 1 条消息'), findsOneWidget);
  });

  testWidgets('disabled merge gives the minimum and has no tap', (
    tester,
  ) async {
    await mount(tester, 390);
    final node = tester.getSemantics(
      find.bySemanticsLabel(RegExp('至少选择 2 条可转发消息')),
    );
    expect(
      node,
      isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
    );
  });

  testWidgets(
    'count reviews messages, removes one, then clears without exiting',
    (tester) async {
      final log = <String>[];
      await mount(
        tester,
        390,
        selected: ['a', 'b'],
        remove: log.add,
        clear: () => log.add('clear'),
        exit: () => log.add('exit'),
      );
      await tester.tap(find.text('已选 2 条'));
      await tester.pumpAndSettle();
      expect(find.byType(FlareBottomSheet), findsOneWidget);
      await tester.tap(find.text('消息 b'));
      await tester.pumpAndSettle();
      expect(find.text('消息 b'), findsNothing);
      expect(find.text('消息 a'), findsOneWidget);
      await tester.tap(find.text('清空选择'));
      await tester.pumpAndSettle();
      expect(log, ['b', 'clear']);
      expect(find.byType(FlareBottomSheet), findsNothing);
    },
  );

  testWidgets('desktop review takes Escape first, Ctrl/Cmd+A select all', (
    tester,
  ) async {
    var exits = 0, all = 0;
    await mount(tester, 1000, selectAll: () => all++, exit: () => exits++);
    for (final key in [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.controlLeft,
    ]) {
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(key);
    }
    expect(all, 2);
    await tester.tap(find.text('已选 1 条'));
    await tester.pumpAndSettle();
    expect(find.byType(FlareModal), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(exits, 0);
    expect(find.byType(FlareModal), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(exits, 1);
  });

  testWidgets('all toggles to clear, empty count has no review', (
    tester,
  ) async {
    var cleared = 0;
    await mount(tester, 390, selected: ['a', 'b', 'c'], clear: () => cleared++);
    await tester.tap(find.text('清空'));
    expect(cleared, 1);
    await mount(tester, 390, selected: []);
    expect(find.text('选择消息'), findsOneWidget);
    expect(strokeGlyph('chevron-down'), findsNothing);
    expect(find.text('全选'), findsOneWidget);
  });

  testWidgets('large text wraps within the three action columns', (
    tester,
  ) async {
    await mount(tester, 320, scale: 2);
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(find.text('删除')).dx,
      greaterThan(tester.getCenter(find.text('合并转发')).dx),
    );
    expect(
      tester.getTopLeft(find.text('逐条转发')).dy,
      tester.getTopLeft(find.text('合并转发')).dy,
    );
  });
}
