import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// A contact profile offers an intent only when the host handles it: a host
// without calls draws no call buttons, and a stranger's profile (no 备注与标签,
// 朋友的动态, 朋友权限 or remove handlers) shows no friend-only controls. The
// 账号 line shows the public handle the host passes; the account id is never
// shown.

const _labels = FlareContactDetailLabels();

Future<void> _pump(WidgetTester tester, FlareContactDetail detail) async {
  tester.view.physicalSize = const Size(320, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: detail)));
  expect(tester.takeException(), isNull);
}

List<String> _rowLabels(WidgetTester tester) => [
  for (final row in tester.widgetList<FlareSettingsRow>(
    find.byType(FlareSettingsRow),
  ))
    row.item.label,
];

Finder _button(String label) => find.widgetWithText(FlareButton, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets('a stranger profile shows only the intents the host handles', (
    tester,
  ) async {
    var opens = 0;
    await _pump(
      tester,
      FlareContactDetail(
        contact: const FlareContact(id: 'u_lin', name: '林夏'),
        onMessage: () => opens++,
      ),
    );

    expect(find.byType(FlareButton), findsOneWidget);
    expect(_button(_labels.message), findsOneWidget);
    expect(find.text(_labels.voice), findsNothing);
    expect(find.text(_labels.video), findsNothing);
    expect(find.text(_labels.block), findsNothing);
    expect(find.text(_labels.remove), findsNothing);
    // No public handle and nothing else to show: no 资料 card at all, and the
    // account id appears nowhere.
    expect(find.byType(FlareSettingsList), findsNothing);
    expect(find.text('u_lin'), findsNothing);
    expect(find.byType(FlareSwitch), findsNothing);

    await _tap(tester, _button(_labels.message));
    expect(opens, 1);
  });

  testWidgets(
    'a stranger page leads with the host primary action, Message following as secondary',
    (tester) async {
      final events = <String>[];
      await _pump(
        tester,
        FlareContactDetail(
          contact: const FlareContact(id: 'u_lin', name: '林夏'),
          primaryActionLabel: '添加到通讯录',
          onPrimaryAction: () => events.add('primary'),
          onMessage: () => events.add('message'),
          extraActions: const [
            FlareDetailExtraAction(id: 'report', label: '举报'),
          ],
          onExtraAction: events.add,
        ),
      );
      final primary = tester.widget<FlareButton>(
        find.byKey(const ValueKey('flare-contact-primary-action')),
      );
      expect(primary.variant, FlareButtonVariant.primary);
      final message = tester.widget<FlareButton>(_button(_labels.message));
      expect(message.variant, FlareButtonVariant.secondary);
      // It leads, ahead of Message: on a page it fills its own row (Vue
      // `block`), so Message follows under it.
      expect(primary.block, isTrue);
      expect(
        tester.getTopLeft(find.text('添加到通讯录')).dy,
        lessThan(tester.getTopLeft(find.text(_labels.message)).dy),
      );
      // Not a footer key: the footer keeps only the host's extra actions.
      expect(_button('举报'), findsOneWidget);
      await _tap(tester, find.text('添加到通讯录'));
      expect(events, ['primary']);
    },
  );

  testWidgets(
    'primaryActionBusy spins the primary key and takes its taps away, the rest stay usable',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final events = <String>[];
      FlareContactDetail page(bool busy) => FlareContactDetail(
        contact: const FlareContact(id: 'u_lin', name: '林夏'),
        primaryActionLabel: '添加到通讯录',
        primaryActionBusy: busy,
        onPrimaryAction: () => events.add('primary'),
        onMessage: () => events.add('message'),
        extraActions: const [FlareDetailExtraAction(id: 'report', label: '举报')],
        onExtraAction: events.add,
      );
      await _pump(tester, page(true));
      final primary = find.byKey(
        const ValueKey('flare-contact-primary-action'),
      );
      expect(
        find.descendant(
          of: primary,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: primary,
          matching: find.byIcon(Icons.person_add_alt_1_outlined),
        ),
        findsNothing,
      );
      // Full strength, read as an unavailable button.
      expect(
        find.descendant(
          of: primary,
          matching: find.byWidgetPredicate(
            (w) => w is Opacity && w.opacity < 1,
          ),
        ),
        findsNothing,
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('添加到通讯录')),
        matchesSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          label: '添加到通讯录',
        ),
      );
      await tester.tap(find.text('添加到通讯录'), warnIfMissed: false);
      await tester.pump();
      await _tap(tester, _button(_labels.message));
      await _tap(tester, _button('举报'));
      expect(events, ['message', 'report']);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page(false))));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _tap(tester, find.text('添加到通讯录'));
      expect(events, ['message', 'report', 'primary']);
      semantics.dispose();
    },
  );

  testWidgets('no primary action without both the label and the callback', (
    tester,
  ) async {
    await _pump(
      tester,
      FlareContactDetail(
        contact: const FlareContact(id: 'u_lin', name: '林夏'),
        primaryActionLabel: '添加到通讯录',
        onMessage: () {},
      ),
    );
    expect(find.text('添加到通讯录'), findsNothing);
    expect(
      tester.widget<FlareButton>(_button(_labels.message)).variant,
      FlareButtonVariant.primary,
    );
  });

  testWidgets('the identity is centred: an 86 avatar, the name and the 账号 '
      'line with no star mark; the account id never shows', (tester) async {
    await _pump(
      tester,
      const FlareContactDetail(
        contact: FlareContact(id: 'u_lin', name: '林夏', flareId: 'linxia'),
      ),
    );

    expect(find.byType(FlareButton), findsNothing, reason: 'no action row');
    expect(find.byType(FlareSettingsList), findsNothing, reason: 'no rows');
    expect(
      tester.widget<FlareAvatar>(find.byType(FlareAvatar)).size,
      FlareContactDetail.avatarSize,
    );
    expect(find.text('${_labels.account}\u3000linxia'), findsOneWidget);
    expect(find.text('u_lin'), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is FlareIcon && w.name == 'star'),
      findsNothing,
    );
    expect(
      tester.getCenter(find.text('林夏')).dx,
      closeTo(tester.getCenter(find.byType(FlareAvatar)).dx, 1),
    );
  });

  testWidgets('the identity keeps the prototype rhythm: rows start 178 under '
      'the avatar top (F3)', (tester) async {
    await _pump(
      tester,
      FlareContactDetail(
        contact: const FlareContact(id: 'u_lin', name: '林夏', flareId: 'linxia'),
        onRemarkAndTags: () {},
      ),
    );

    final avatarTop = tester.getTopLeft(find.byType(FlareAvatar)).dy;
    final rowsTop = tester.getTopLeft(find.byType(FlareSettingsList)).dy;
    expect(rowsTop - avatarTop, closeTo(178, 1.5));
  });

  testWidgets('a friend profile has its three rows, Message after them at '
      'the full width, and the danger zone', (tester) async {
    final events = <String>[];
    await _pump(
      tester,
      FlareContactDetail(
        contact: const FlareContact(id: 'u_lin', name: '林夏', flareId: 'linxia'),
        onMessage: () => events.add('message'),
        onRemarkAndTags: () => events.add('remarkAndTags'),
        onMoments: () => events.add('moments'),
        onPermissions: () => events.add('permissions'),
        onBlock: () => events.add('block'),
        onRemove: () => events.add('remove'),
      ),
    );

    expect(_rowLabels(tester), [
      _labels.remarkAndTags,
      _labels.moments,
      _labels.permissions,
    ]);
    expect(find.text('u_lin'), findsNothing);
    expect(find.byType(FlareSwitch), findsNothing);
    final message = _button(_labels.message);
    expect(tester.widget<FlareButton>(message).block, isTrue);
    expect(
      tester.getTopLeft(message).dy,
      greaterThan(tester.getBottomLeft(find.text(_labels.permissions)).dy),
    );

    await _tap(tester, find.text(_labels.remarkAndTags));
    await _tap(tester, find.text(_labels.moments));
    await _tap(tester, find.text(_labels.permissions));
    await _tap(tester, message);
    await _tap(tester, _button(_labels.block));
    await _tap(tester, _button(_labels.remove));
    expect(events, [
      'remarkAndTags',
      'moments',
      'permissions',
      'message',
      'block',
      'remove',
    ]);
  });

  testWidgets('each action and danger button needs its own callback', (
    tester,
  ) async {
    var calls = 0;
    await _pump(
      tester,
      FlareContactDetail(
        contact: const FlareContact(id: 'qa', name: 'QA Contact'),
        onCall: () => calls++,
        onVideo: () => calls++,
        onRemove: () {},
      ),
    );

    // Two actions share the narrow row without the message action.
    expect(find.text(_labels.message), findsNothing);
    expect(_button(_labels.voice), findsOneWidget);
    expect(_button(_labels.video), findsOneWidget);
    expect(_button(_labels.remove), findsOneWidget);
    expect(find.text(_labels.block), findsNothing);
    await _tap(tester, _button(_labels.voice));
    await _tap(tester, _button(_labels.video));
    expect(calls, 2);
  });

  testWidgets('the profile card shows the public handle and handled actions', (
    tester,
  ) async {
    const strings = FlareStrings();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: FlareProfileCard(
              user: FlareContact(id: 'u_lin', name: '林夏', region: '上海'),
            ),
          ),
        ),
      ),
    );
    expect(find.text('上海'), findsOneWidget);
    expect(find.textContaining('u_lin'), findsNothing);
    expect(find.textContaining('Flare ID'), findsNothing);
    expect(find.bySemanticsLabel(strings.sendMessage), findsNothing);
    expect(find.bySemanticsLabel(strings.contactDetailVoice), findsNothing);

    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FlareProfileCard(
              user: const FlareContact(
                id: 'u_lin',
                name: '林夏',
                flareId: 'linxia',
                region: '上海',
              ),
              onMessage: () => calls++,
              onCall: () => calls++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Flare ID · linxia · 上海'), findsOneWidget);
    for (final name in [strings.sendMessage, strings.contactDetailVoice]) {
      final node = tester.getSemantics(find.bySemanticsLabel(name));
      expect(
        node,
        isSemantics(isButton: true, hasTapAction: true),
        reason: name,
      );
      expect(node.rect.height, greaterThanOrEqualTo(FlareSizes.touchTarget));
      await tester.tap(find.bySemanticsLabel(name));
    }
    expect(find.bySemanticsLabel(strings.contactDetailVideo), findsNothing);
    expect(calls, 2);
    handle.dispose();
  });
}
