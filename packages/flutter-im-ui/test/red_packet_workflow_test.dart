import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'red_packet_page_test.dart'
    show
        composeJson,
        composerOf,
        detailJson,
        detailsJson,
        host,
        tall,
        view,
        reviewJson;

void main() {
  testWidgets('an uncertain send can only ask about the existing command', (
    tester,
  ) async {
    final calls = <String>[];
    final json = reviewJson(
      journal: {
        'commandId': 'carry',
        'known': false,
        'capabilityId': 'plugin.redpacket.commit',
      },
      actions: [
        {'id': 'recovery', 'label': '查询原操作结果'},
        {'id': 'commit', 'label': '发送红包'},
      ],
      bound: {'observe': 'recovery', 'submit': 'commit'},
    );
    ((json['presentation'] as Map)['props'] as Map)['commandId'] = 'carry';
    ((json['presentation'] as Map)['props'] as Map)['conversationName'] =
        '远足小组';
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(json),
          onAction: (id, _) => calls.add(id),
        ),
      ),
    );
    expect(find.textContaining('远足小组'), findsOneWidget);
    expect(find.textContaining('¥8.88'), findsOneWidget);
    expect(find.text('发送红包'), findsNothing);
    await tester.tap(find.text('查询原操作结果'));
    expect(calls, ['recovery']);
    ((json['presentation'] as Map)['props'] as Map)['commandId'] = 'other';
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(json),
          onAction: (id, _) => calls.add(id),
        ),
      ),
    );
    expect(find.textContaining('远足小组'), findsNothing);
    expect(find.textContaining('¥8.88'), findsNothing);
  });

  testWidgets('sender card receives share progress without amounts', (
    tester,
  ) async {
    final model = view({
      'available': true,
      'title': '',
      'actions': [
        {'id': 'open', 'label': '打开'},
      ],
      'presentation': {
        'renderer': 'redPacket.card',
        'props': {
          'blessing': '恭喜',
          'brandName': '红包',
          'kind': 'lucky',
          'status': 'open',
          'owner': true,
          'claimedCount': 3,
          'shareCount': 5,
          'canClaim': false,
          'amountMinor': '24153',
        },
        'actions': {'open': 'open'},
      },
    });
    await tester.pumpWidget(
      host(FlarePluginView(view: model, onAction: (_, _) {})),
    );
    expect(find.text('已领取 3/5 份'), findsOneWidget);
    expect(find.textContaining('241'), findsNothing);
  });

  testWidgets('each lucky share requires one minor unit before review', (
    tester,
  ) async {
    tall(tester);
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(composeJson()),
          onAction: (id, _) => calls.add(id),
        ),
      ),
    );
    composerOf(tester).onAmountChange!('2.23');
    composerOf(tester).onKindChange!(FlareRedPacketKind.lucky);
    await tester.pump();
    expect(composerOf(tester).amount, isEmpty);
    composerOf(tester).onAmountChange!('0.02');
    composerOf(tester).onCountChange!(3);
    await tester.pump();
    expect(composerOf(tester).error, contains('¥0.01'));
    composerOf(tester).onSubmit!();
    await tester.pump();
    expect(calls, isEmpty);
    expect(find.byType(FlareRedPacketReview), findsNothing);
  });

  testWidgets(
    'group cap includes current membership and action locks prevent prepare',
    (tester) async {
      tall(tester);
      final json = composeJson(props: {'memberCount': 3, 'maxRecipients': 10});
      Widget page() => host(
        FlareRedPacketPage(
          view: view(json),
          memberCount: 5,
          onAction: (_, _) => fail('No prepare'),
        ),
      );
      await tester.pumpWidget(page());
      composerOf(tester).onAmountChange!('1.00');
      composerOf(tester).onCountChange!(4);
      await tester.pump();
      expect(composerOf(tester).errorField, FlareRedPacketField.count);
      composerOf(tester).onCountChange!(2);
      ((json['actions'] as List).first as Map)['disabledReason'] = '暂停发放';
      await tester.pumpWidget(page());
      expect(composerOf(tester).locked, isTrue);
      expect(find.text('暂停发放'), findsOneWidget);
      composerOf(tester).onSubmit?.call();
      await tester.pumpAndSettle();
      expect(find.byType(FlareRedPacketReview), findsNothing);
    },
  );

  testWidgets('a disabled claim cannot dispatch and tells the member why', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(
            detailJson(
              actions: [
                {'id': 'claim', 'label': '领取', 'disabledReason': '暂停领取'},
              ],
            ),
          ),
          onAction: (_, _) => fail('No claim'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(FlareRedPacketOpenSheet.coinKey), findsNothing);
    expect(find.text('暂停领取'), findsOneWidget);
  });

  testWidgets('review the current target and exact draft before prepare', (
    tester,
  ) async {
    tall(tester);
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(
            composeJson(
              props: {'conversationName': '远足小组', 'fundingLabel': '零钱'},
            ),
          ),
          onAction: (id, _) => calls.add(id),
        ),
      ),
    );
    composerOf(tester).onAmountChange!('0.29');
    composerOf(tester).onCountChange!(3);
    await tester.pump();
    await tester.tap(find.text('塞钱进红包'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.text('确认付款'), findsOneWidget);
    final review = find.byType(FlareRedPacketReview);
    for (final label in [
      '远足小组',
      '¥0.87',
      '¥0.29',
      '恭喜发财',
      '普通红包',
      '3 份',
      '零钱',
    ]) {
      expect(
        find.descendant(of: review, matching: find.textContaining(label)),
        findsWidgets,
      );
    }
    await tester.tap(find.byKey(FlareRedPacketReview.submitKey));
    await tester.pumpAndSettle();
    expect(calls, ['prepare']);
  });

  testWidgets('exclusive picker excludes self and clears selection on change', (
    tester,
  ) async {
    tall(tester);
    await tester.pumpWidget(
      host(
        FlareRedPacketPage(
          view: view(composeJson()),
          viewerId: 'me',
          members: const [
            FlarePluginMember(userId: 'me', name: '阿甲'),
            FlarePluginMember(userId: 'other', name: '阿乙'),
          ],
        ),
      ),
    );
    composerOf(tester).onKindChange!(FlareRedPacketKind.exclusive);
    composerOf(tester).onAmountChange!('0.50');
    await tester.pump();
    expect(composerOf(tester).errorField, FlareRedPacketField.recipient);
    await tester.tap(find.byKey(FlareRedPacketPage.recipientKey));
    await tester.pumpAndSettle();
    expect(find.text('阿甲'), findsNothing);
    await tester.tap(find.text('阿乙'));
    await tester.pumpAndSettle();
    expect(find.text('阿乙'), findsOneWidget);
    composerOf(tester).onKindChange!(FlareRedPacketKind.normal);
    await tester.pump();
    composerOf(tester).onKindChange!(FlareRedPacketKind.exclusive);
    await tester.pump();
    expect(find.text('阿乙'), findsNothing);
    expect(composerOf(tester).amount, isEmpty);
  });

  testWidgets(
    'the host content width determines preview and the receipt refresh never claims twice',
    (tester) async {
      tester.view.physicalSize = const Size(830, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final calls = <String>[];
      Widget page(Map<String, Object?> json) => MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.transparent,
          body: FlarePluginPage(
            page: const FlarePluginPageRef(pluginId: 'demo', page: 'packet'),
            view: FlarePluginPageViewModel.fromJson(json),
            onAction: (id, _) => calls.add(id),
          ),
        ),
      );
      await tester.pumpWidget(page(composeJson()));
      await tester.pumpAndSettle();
      expect(find.byType(FlareRedPacketCard), findsOneWidget);
      await tester.pumpWidget(page(detailJson()));
      await tester.pumpAndSettle();
      expect(find.byType(FlareScreen), findsNothing);
      final open = tester
          .widget<FlareRedPacketOpenSheet>(find.byType(FlareRedPacketOpenSheet))
          .onOpen!;
      open();
      open();
      expect(calls, ['claim']);
      await tester.pumpWidget(
        page(
          detailJson(
            journal: {
              'known': false,
              'commandId': 'carry',
              'capabilityId': 'plugin.redpacket.ui.claim',
            },
            actions: [
              {'id': 'observe', 'label': '查询原操作结果'},
            ],
            bound: {'observe': 'observe'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('查看领取结果'));
      expect(calls, ['claim', 'observe']);
      for (final role in ['claimer', 'sender']) {
        await tester.pumpWidget(
          page(
            detailJson(
              actions: [],
              details: detailsJson({
                'viewerRole': role,
                'totalMinor': '576',
                if (role == 'claimer') 'myAmountMinor': '112',
                'claimsListed': true,
              }),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FlareRedPacketOpenSheet), findsNothing);
        final surface = find
            .descendant(
              of: find.byType(FlareScreen),
              matching: find.byType(DecoratedBox),
            )
            .first;
        final decoration =
            tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
        expect(decoration.color?.a, 1);
        expect(tester.getSize(surface), const Size(830, 1000));
      }
    },
  );

  testWidgets('wide preview updates blessing and never quotes an amount', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(830, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(FlareRedPacketPage(view: view(composeJson()))),
    );
    composerOf(tester).onAmountChange!('0.35');
    composerOf(tester).onGreetingChange!('周末见');
    await tester.pump();
    final preview = find.byType(FlareRedPacketCard);
    expect(preview, findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.text('周末见')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: preview, matching: find.textContaining('0.35')),
      findsNothing,
    );
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(preview, findsNothing);
    expect(composerOf(tester).amount, '0.35');
  });

  for (final (role, status, state) in [
    ('eligible', 'closing', FlareRedPacketOpenState.refunded),
    ('eligible', 'expired', FlareRedPacketOpenState.expired),
    ('eligible', 'completed', FlareRedPacketOpenState.finished),
    ('ineligible', 'open', FlareRedPacketOpenState.notEligible),
  ]) {
    testWidgets('$role $status is a sealed notice', (tester) async {
      await tester.pumpWidget(
        host(
          FlareRedPacketPage(
            view: view(
              detailJson(
                actions: [],
                details: detailsJson({
                  'viewerRole': role,
                  'status': status,
                  'kind': 'exclusive',
                  'designatedUserIds': ['bob'],
                }),
              ),
            ),
            members: const [FlarePluginMember(userId: 'bob', name: 'Bob')],
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .widget<FlareRedPacketOpenSheet>(
              find.byType(FlareRedPacketOpenSheet),
            )
            .state,
        state,
      );
      expect(find.byKey(FlareRedPacketOpenSheet.coinKey), findsNothing);
      expect(find.textContaining('Bob'), findsNothing);
      if (status == 'closing') {
        expect(find.text('退款处理中'), findsOneWidget);
        expect(find.text('红包已退回'), findsNothing);
      }
    });
  }

  testWidgets('confirming claim only refreshes until a paid receipt arrives', (
    tester,
  ) async {
    final calls = <String>[];
    Widget page(bool paid) => host(
      FlareRedPacketPage(
        view: view(
          detailJson(
            journal: {
              'known': false,
              'commandId': 'ref',
              'capabilityId': 'plugin.redpacket.ui.claim',
            },
            details: detailsJson(
              paid
                  ? {
                      'viewerRole': 'claimer',
                      'myAmountMinor': '123',
                      'totalMinor': '532',
                      'claimsListed': true,
                    }
                  : {},
            ),
            claims: paid
                ? [
                    {
                      'id': 'bob',
                      'claimedAtMs': 1000,
                      'amountMinor': '409',
                      'best': true,
                    },
                  ]
                : [],
          ),
        ),
        onAction: (id, _) => calls.add(id),
        onRefresh: () => calls.add('read'),
      ),
    );
    await tester.pumpWidget(page(false));
    await tester.pump();
    expect(find.byKey(FlareRedPacketOpenSheet.coinKey), findsNothing);
    await tester.tap(find.text('查看领取结果'));
    await tester.pump();
    expect(calls, ['read']);
    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(find.byType(FlareRedPacketOpenSheet), findsNothing);
    for (final amount in ['¥1.23', '¥5.32', '¥4.09']) {
      expect(find.text(amount), findsOneWidget);
    }
  });

  testWidgets(
    'refund uses the projected remainder and closing only allows a read',
    (tester) async {
      tall(tester);
      final calls = <String>[];
      Widget page(String status) => host(
        FlareRedPacketPage(
          view: view(
            detailJson(
              actions: [
                {'id': 'cancel', 'label': '退回未领取部分', 'confirm': '退款'},
              ],
              bound: {'cancel': 'cancel'},
              details: detailsJson({
                'viewerRole': 'sender',
                'totalMinor': '1000',
                'claimedMinor': '400',
                'status': status,
                'claimsListed': true,
                if (status == 'refunded')
                  'refundedMinor': '510'
                else
                  'remainingMinor': '510',
              }),
            ),
          ),
          onAction: (id, _) => calls.add(id),
          onRefresh: () => calls.add('read'),
        ),
      );
      await tester.pumpWidget(page('open'));
      await tester.pump();
      await tester.tap(find.text('退回未领取部分'));
      await tester.pumpAndSettle();
      expect(find.textContaining('¥5.10'), findsOneWidget);
      expect(find.textContaining('原付款账户'), findsOneWidget);
      expect(calls, isEmpty);
      await tester.tap(find.text('暂不退回'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('退回未领取部分'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退回'));
      await tester.pumpAndSettle();
      expect(calls, ['cancel']);
      await tester.pumpWidget(page('closing'));
      await tester.pump();
      expect(find.text('退回未领取部分'), findsNothing);
      expect(find.text('退款处理中'), findsOneWidget);
      expect(find.text('¥5.10'), findsOneWidget);
      await tester.tap(find.text('刷新退款状态'));
      expect(calls, ['cancel', 'read']);
      await tester.pumpWidget(page('refunded'));
      await tester.pump();
      expect(find.text('刷新退款状态'), findsNothing);
      expect(find.text('退回未领取部分'), findsNothing);
      expect(find.textContaining('已领取金额不变'), findsOneWidget);
    },
  );
}
