import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('off mode renders nothing at all', (tester) async {
    await tester.pumpWidget(
      _host(const FlareInviteCodeField(mode: FlareInviteCodeMode.off)),
    );
    expect(find.byType(TextField), findsNothing);
    expect(find.text('邀请码'), findsNothing);
  });

  testWidgets('only required mode marks the invite label', (tester) async {
    await tester.pumpWidget(_host(const FlareInviteCodeField()));
    expect(find.text('邀请码'), findsOneWidget);
    expect(find.text('选填'), findsNothing);
    expect(find.textContaining('*'), findsNothing);
    await tester.pumpWidget(
      _host(const FlareInviteCodeField(mode: FlareInviteCodeMode.required)),
    );
    expect(find.textContaining('*'), findsOneWidget);
    expect(find.text('选填'), findsNothing);
  });

  testWidgets(
    'normalizes without turning an overlong paste into a valid prefix',
    (tester) async {
      final controller = TextEditingController();
      final changes = <String>[];
      await tester.pumpWidget(
        _host(
          FlareInviteCodeField(controller: controller, onChanged: changes.add),
        ),
      );
      await tester.enterText(find.byType(TextField), ' ab-o1 li9u ');
      await tester.pump();
      expect(controller.text, 'AB01119V');
      expect(changes.last, 'AB01119V');
      await tester.enterText(find.byType(TextField), 'ABCDEF1234567');
      await tester.pump();
      expect(controller.text, 'ABCDEF1234567');
      expect(find.text('未能确认邀请码，请核对后提交。'), findsOneWidget);
    },
  );

  testWidgets(
    'asks for one check 400 ms after a complete code, never for a partial one',
    (tester) async {
      final checks = <String>[];
      await tester.pumpWidget(_host(FlareInviteCodeField(onCheck: checks.add)));
      await tester.enterText(find.byType(TextField), 'AB1');
      await tester.pump(const Duration(seconds: 1));
      expect(checks, isEmpty);
      await tester.enterText(find.byType(TextField), 'AB12');
      await tester.pump(const Duration(milliseconds: 399));
      expect(checks, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(checks, ['AB12']);
      await tester.enterText(find.byType(TextField), 'AB12CD345678');
      await tester.pump(const Duration(milliseconds: 400));
      expect(checks, ['AB12', 'AB12CD345678']);
      await tester.enterText(find.byType(TextField), 'AB12CD3456789');
      await tester.pump(const Duration(milliseconds: 400));
      expect(checks, ['AB12', 'AB12CD345678']);
    },
  );

  testWidgets('applies a deep-link prefill once and checks it like a paste', (
    tester,
  ) async {
    final controller = TextEditingController();
    final checks = <String>[];
    await tester.pumpWidget(
      _host(
        FlareInviteCodeField(
          controller: controller,
          prefill: 'ab12cd',
          onCheck: checks.add,
        ),
      ),
    );
    await tester.pump();
    expect(controller.text, 'AB12CD');
    await tester.pump(const Duration(milliseconds: 400));
    expect(checks, ['AB12CD']);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpWidget(
      _host(
        FlareInviteCodeField(
          controller: controller,
          prefill: 'zz99zz',
          onCheck: checks.add,
        ),
      ),
    );
    await tester.pump();
    expect(controller.text, '');
  });

  testWidgets(
    'walks the state vector: checking, inviter on valid, kit text on invalid, host error wins',
    (tester) async {
      final controller = TextEditingController(text: 'AB12CD');
      await tester.pumpWidget(
        _host(FlareInviteCodeField(controller: controller, checking: true)),
      );
      expect(find.text('正在检查邀请码…'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          FlareInviteCodeField(
            controller: controller,
            checkResult: const FlareInviteCodeCheckResult(
              valid: true,
              inviterDisplayName: 'A**n',
            ),
          ),
        ),
      );
      expect(find.text('A**n 邀请你加入'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          FlareInviteCodeField(
            controller: controller,
            checkResult: const FlareInviteCodeCheckResult(valid: false),
          ),
        ),
      );
      expect(find.text('未能确认邀请码，请核对后提交。'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          FlareInviteCodeField(
            controller: controller,
            error: '请填写邀请码后再提交',
            checkResult: const FlareInviteCodeCheckResult(
              valid: true,
              inviterDisplayName: 'Ann',
            ),
          ),
        ),
      );
      expect(find.text('请填写邀请码后再提交'), findsOneWidget);
      expect(find.text('Ann 邀请你加入'), findsNothing);
    },
  );

  testWidgets('a verdict for another code is not shown', (tester) async {
    final controller = TextEditingController(text: 'AB1');
    await tester.pumpWidget(
      _host(
        FlareInviteCodeField(
          controller: controller,
          checkResult: const FlareInviteCodeCheckResult(
            valid: true,
            inviterDisplayName: 'Ann',
          ),
        ),
      ),
    );
    expect(find.text('Ann 邀请你加入'), findsNothing);
  });

  testWidgets(
    'offers a scan button only with onScan, reports the press, and follows disabled',
    (tester) async {
      await tester.pumpWidget(_host(const FlareInviteCodeField()));
      expect(find.byType(FlareIconButton), findsNothing);
      expect(find.bySemanticsLabel('扫描邀请码'), findsNothing);

      var scans = 0;
      await tester.pumpWidget(
        _host(FlareInviteCodeField(onScan: () => scans++)),
      );
      final button = find.byType(FlareIconButton);
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: find.byType(FlareInput), matching: button),
        findsOneWidget,
      );
      final widget = tester.widget<FlareIconButton>(button);
      expect(widget.icon, 'scan');
      expect(widget.semanticLabel, '扫描邀请码');
      expect(widget.variant, FlareIconButtonVariant.tinted);
      expect(widget.disabled, isFalse);
      expect(find.bySemanticsLabel('扫描邀请码'), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      expect(scans, 1);

      await tester.pumpWidget(
        _host(FlareInviteCodeField(disabled: true, onScan: () => scans++)),
      );
      expect(tester.widget<FlareIconButton>(button).disabled, isTrue);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();
      expect(scans, 1);
    },
  );

  testWidgets('a host override changes the copy', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareStringsScope(
            strings: const FlareStrings().copyWith(
              inviteCodeLabel: 'Invite code',
            ),
            child: const FlareInviteCodeField(
              mode: FlareInviteCodeMode.required,
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('Invite code'), findsOneWidget);
  });
}
