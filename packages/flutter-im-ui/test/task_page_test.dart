import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const source = FlarePluginMember(userId: 'g', name: '周末徒步小队');
const person = FlarePluginMember(userId: 'a', name: '林夏');
const item = FlareTaskItem(
  id: 'a',
  title: '确认集合地点',
  description: '请核对东门的集合位置和出发时间',
  creator: '唐果',
  deadline: '昨天 18:00',
  status: FlareTaskStatus.overdue,
  action: FlareTaskAction.complete,
  assignees: [(member: person, done: false, me: true)],
  doneCount: 0,
);

void main() {
  testWidgets('task rows use round controls, status dots and bold titles', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareTaskList(
            source: source,
            items: const [
              item,
              FlareTaskItem(
                id: 'b',
                title: '已归档',
                creator: '唐果',
                status: FlareTaskStatus.done,
                action: FlareTaskAction.reopen,
                doneCount: 1,
                assignees: [],
              ),
              FlareTaskItem(
                id: 'c',
                title: '已撤销',
                creator: '唐果',
                status: FlareTaskStatus.cancelled,
                action: FlareTaskAction.readOnly,
                doneCount: 0,
                assignees: [],
              ),
            ],
            outstanding: 1,
            overdue: 1,
            status: null,
            offline: false,
            onStatus: (_) {},
            onOpen: (_) {},
            onToggle: (_) {},
          ),
        ),
      ),
    );
    final controls = find.descendant(
      of: find.byType(FlareCheckbox),
      matching: find.byType(AnimatedContainer),
    );
    final boxes = tester
        .widgetList<AnimatedContainer>(controls)
        .map((c) => c.decoration! as BoxDecoration)
        .toList();
    final palette = FlareColors.of(tester.element(find.byType(FlareTaskList)));
    expect(boxes.map((d) => d.shape), [BoxShape.circle, BoxShape.circle]);
    expect(boxes.map((d) => d.color), [palette.bgPrimary, palette.primary]);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is FlareIcon && w.name == 'block'),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text(item.title)).style?.fontWeight,
      FontWeight.bold,
    );
    final dot = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle &&
          (w.decoration as BoxDecoration).color == palette.errorText,
    );
    expect(tester.getSize(dot), const Size.square(6));
  });

  testWidgets(
    'a task file has a tinted tile, stacked size and a muted chevron',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareTaskFiles(
              files: const [FlareTaskFile(id: 'a', name: '路线.txt', size: 40)],
              onPreview: (_) {},
            ),
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.text('40 B')).dy,
        greaterThan(tester.getTopLeft(find.text('路线.txt')).dy),
      );
      expect(
        tester.getTopLeft(find.text('40 B')).dx,
        tester.getTopLeft(find.text('路线.txt')).dx,
      );
      expect(
        tester.widget<Text>(find.text('路线.txt')).style?.fontWeight,
        FontWeight.bold,
      );
      expect(
        tester.widget<FlareIconTile>(find.byType(FlareIconTile)).tone,
        FlareTileTone.violet,
      );
      final arrow = tester.widget<FlareIcon>(
        find.byWidgetPredicate(
          (w) => w is FlareIcon && w.name == 'chevron-right',
        ),
      );
      expect(
        arrow.color,
        FlareColors.of(
          tester.element(find.byType(FlareTaskFiles)),
        ).textSecondary,
      );
    },
  );

  testWidgets(
    'history and recipient sheet use the fixed audience, attachments preview is explicit',
    (tester) async {
      final calls = <String>[];
      const file = FlareTaskFile(id: 'f1', name: '集合说明.txt', size: 1024);
      const log = FlareTaskRevision(
        actor: person,
        time: '今天 18:00',
        changes: [FlareTaskChange(field: 'title', before: '旧标题', after: '新标题')],
        recipients: [(member: person, kind: 'keep')],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareTaskDetail(
              item: item,
              source: source,
              offline: false,
              onToggle: calls.add,
              historyCount: 1,
              onHistory: () => calls.add('log'),
              onEdit: () => calls.add('edit'),
              files: const [file],
              onPreview: calls.add,
            ),
          ),
        ),
      );
      await tester.tap(find.text('集合说明.txt'));
      await tester.tap(find.text('编辑'));
      await tester.tap(find.text('修改记录'));
      expect(calls, ['f1', 'edit', 'log']);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareTaskHistory(
              source: source,
              item: item,
              historyCount: 1,
              entries: const [log],
              onBack: () {},
            ),
          ),
        ),
      );
      expect(find.text('旧标题'), findsOneWidget);
      expect(find.text('新标题'), findsOneWidget);
      await tester.tap(find.text('通知范围'));
      await tester.pumpAndSettle();
      expect(find.text('继续负责'), findsOneWidget);
      expect(find.text('可查看本次修改'), findsOneWidget);
    },
  );

  testWidgets(
    'pending attachment holds submit while remove and retry remain accessible',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlarePluginForm(
              inputs: const [],
              submitDisabled: true,
              beforeSubmit: FlareTaskFiles(
                files: const [
                  FlareTaskFile(
                    id: 'x',
                    name: 'test.txt',
                    size: 5,
                    failed: true,
                  ),
                ],
                onAdd: () {},
                onRetry: calls.add,
                onRemove: calls.add,
              ),
              onSubmit: (_) => calls.add('save'),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('flare-plugin-form-submit')),
        warnIfMissed: false,
      );
      await tester.tap(find.text('重试'));
      await tester.tap(find.byKey(const ValueKey('task-remove-x')));
      expect(calls, ['x', 'x']);
    },
  );

  testWidgets('invalid attachment limit highlights taskFileHint in error color', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareTaskFiles(
            files: const [],
            invalid: true,
            onAdd: () {},
            onRemove: (_) {},
          ),
        ),
      ),
    );
    final colors = FlareColors.of(tester.element(find.byType(FlareTaskFiles)));
    final hint = tester.widget<Text>(find.text('最多添加 5 个附件，每个不超过 5 MiB'));
    expect(hint.style?.color, colors.errorText);
  });

  testWidgets('offline disables manage and reopen even for the creator', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareTaskDetail(
            source: source,
            item: const FlareTaskItem(
              id: 'done',
              title: '签到',
              creator: '林夏',
              status: FlareTaskStatus.done,
              action: FlareTaskAction.reopen,
              assignees: [(member: person, done: true, me: true)],
              doneCount: 1,
            ),
            offline: true,
            onToggle: calls.add,
            onEdit: () => calls.add('edit'),
            onAdjust: () => calls.add('adjust'),
            onCancel: () => calls.add('cancel'),
          ),
        ),
      ),
    );
    final buttons = tester.widgetList<FlareButton>(find.byType(FlareButton));
    expect(buttons.length, greaterThanOrEqualTo(4));
    for (final button in buttons) {
      expect(button.disabled, isTrue);
    }
    expect(calls, isEmpty);
  });

  testWidgets('offline task list keeps tabs and detail, disables all writes', (
    tester,
  ) async {
    final calls = <String>[];
    Widget list(bool offline) => MaterialApp(
      home: Scaffold(
        body: FlareTaskList(
          source: source,
          items: const [item],
          outstanding: 1,
          overdue: 1,
          status: null,
          offline: offline,
          onStatus: (status) => calls.add('filter ${status?.name}'),
          onOpen: calls.add,
          onToggle: (id) => calls.add('toggle $id'),
          onCreate: () => calls.add('create'),
        ),
      ),
    );
    await tester.pumpWidget(list(true));
    expect(find.text('1 项待办 · 1 项已逾期'), findsOneWidget);
    expect(find.text('分配给我 · 1 项'), findsOneWidget);
    await tester.tap(find.text('已逾期').first);
    await tester.tap(find.text(item.title));
    await tester.tap(find.text('新建'), warnIfMissed: false);
    await tester.tap(find.byType(FlareCheckbox), warnIfMissed: false);
    expect(calls, ['filter overdue', 'a']);
    await tester.pumpWidget(list(false));
    await tester.tap(find.byType(FlareCheckbox));
    await tester.tap(find.text('新建'));
    expect(calls, ['filter overdue', 'a', 'toggle a', 'create']);
  });

  testWidgets(
    'a narrow task detail shows progress, source, deadline and creator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 675);
      addTearDown(tester.view.reset);
      final calls = <String>[];
      Widget detail(bool offline) => MaterialApp(
        home: Scaffold(
          body: FlareTaskDetail(
            source: source,
            item: item,
            offline: offline,
            onToggle: calls.add,
          ),
        ),
      );
      await tester.pumpWidget(detail(true));
      for (final text in [
        source.name,
        item.title,
        item.description!,
        '唐果创建',
        '昨天 18:00 截止',
        '负责人',
        '0 / 1 已完成',
        '林夏（我）',
        '待完成',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      await tester.tap(find.text('完成我的部分'), warnIfMissed: false);
      expect(calls, isEmpty);
      await tester.pumpWidget(detail(false));
      await tester.tap(find.text('完成我的部分'));
      expect(calls, [item.id]);
      expect(tester.takeException(), isNull);
    },
  );
}
