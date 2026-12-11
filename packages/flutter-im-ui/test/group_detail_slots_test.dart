import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _labels = FlareGroupDetailLabels();
const _afterInfo = ValueKey('after-info');
const _footer = ValueKey('footer');

const _model = FlareGroupDetailModel(
  groupId: 'g1',
  name: 'Team',
  memberCount: 2,
  members: [
    FlareContact(id: 'owner', name: 'Olivia'),
    FlareContact(id: 'u2', name: 'Bob'),
  ],
  ownerId: 'owner',
  capabilities: FlareGroupCapabilities(
    canManageInfo: true,
    canManageJoinSettings: true,
    canManageJoinRequests: true,
    canInvite: true,
    canDissolve: true,
  ),
  memberActions: {
    'u2': FlareMemberActions(
      canRemove: true,
      canMute: true,
      canChangeRole: true,
      canTransferOwner: true,
    ),
  },
);

Widget _host(FlareGroupDetail detail) =>
    MaterialApp(home: Scaffold(body: detail));

Finder get _page => find.byType(Scrollable).first;

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: _page);
  await tester.pumpAndSettle();
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  final position = tester.state<ScrollableState>(_page).position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('afterInfo follows the group information section, inset like '
      'its card, and scrolls with the page', (tester) async {
    // Tall enough to lay the whole page out at once.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    const detail = FlareGroupDetail(
      model: _model,
      afterInfo: SizedBox(key: _afterInfo, height: 40),
    );
    await tester.pumpWidget(_host(detail));
    final slot = find.byKey(_afterInfo);
    final rect = tester.getRect(slot);
    // After the last row of 群信息, before the next section's title.
    final infoRow = find.ancestor(
      of: find.text(_labels.announcement),
      matching: find.byType(FlareSettingsRow),
    );
    expect(rect.top, greaterThan(tester.getBottomLeft(infoRow).dy));
    expect(
      rect.bottom,
      lessThan(tester.getTopLeft(find.text(_labels.myInGroup)).dy),
    );
    expect(rect.left, FlareSizes.spacingMd);
    expect(rect.right, 800 - FlareSizes.spacingMd);
    // The section cards share that inset (their rows sit inside the cards'
    // hairline edge).
    expect(tester.getTopLeft(infoRow).dx, rect.left + 1);
    expect(tester.getTopRight(infoRow).dx, rect.right - 1);

    expect(find.descendant(of: _page, matching: slot), findsOneWidget);
    tester.view.physicalSize = const Size(800, 600);
    await tester.pumpWidget(_host(detail));
    // Brought to the top of the page, the slot moves when the page does.
    await _reveal(tester, slot);
    final before = tester.getTopLeft(slot).dy;
    await tester.drag(_page, const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(slot).dy, greaterThan(before));
  });

  testWidgets('footer follows the leave rows, inset like the section cards', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        FlareGroupDetail(
          model: _model,
          onOpenChat: (_, _) {},
          footer: const SizedBox(key: _footer, height: 40),
        ),
      ),
    );
    await _scrollToEnd(tester);
    final slot = tester.getRect(find.byKey(_footer));
    final leave = tester.getRect(
      find.widgetWithText(FlareSettingsRow, _labels.dissolve),
    );
    // 发消息 leads the page under the title (Vue), not the footer.
    expect(slot.top, greaterThanOrEqualTo(leave.bottom));
    // The rows sit inside their card's 1 px border; the slot lines up with the card.
    expect(slot.left, FlareSizes.spacingMd);
    expect(slot.left, leave.left - 1);
    expect(slot.right, leave.right + 1);
    expect(
      find.descendant(of: _page, matching: find.byKey(_footer)),
      findsOneWidget,
    );
    // The page still ends a spacing below its last content.
    expect(
      tester.getRect(_page).bottom - slot.bottom,
      closeTo(FlareSizes.spacingLg, 0.01),
    );
  });

  testWidgets('empty slots draw nothing', (tester) async {
    await tester.pumpWidget(
      _host(FlareGroupDetail(model: _model, onOpenChat: (_, _) {})),
    );
    // The settings stay one list (nothing is spliced in after 群信息); the
    // page's closing actions (leave, a host's report) are a one-section list
    // of their own further down.
    final lists = tester.widgetList<FlareSettingsList>(
      find.byType(FlareSettingsList),
    );
    expect(lists.where((list) => list.sections.length > 1), hasLength(1));
    await _scrollToEnd(tester);
    final leave = tester.getRect(
      find.widgetWithText(FlareSettingsRow, _labels.dissolve),
    );
    // Nothing after the leave row but its card's border, margin and the list's padding.
    expect(
      tester.getRect(_page).bottom - leave.bottom,
      closeTo(1 + FlareSizes.spacingLg + FlareSizes.spacingSm, 0.01),
    );
  });

  testWidgets('the message button is drawn only when the host opens chats', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FlareGroupDetail(model: _model)));
    expect(find.widgetWithText(FlareButton, _labels.message), findsNothing);
    await _scrollToEnd(tester);
    expect(
      find.widgetWithText(FlareSettingsRow, _labels.dissolve),
      findsOneWidget,
    );

    final opened = <(List<String>, String)>[];
    await tester.pumpWidget(
      _host(
        FlareGroupDetail(
          model: _model,
          onOpenChat: (ids, name) => opened.add((ids, name)),
        ),
      ),
    );
    // The action stays at the bottom of the viewport while the details scroll.
    tester.state<ScrollableState>(_page).position.jumpTo(0);
    await tester.pumpAndSettle();
    final message = find.widgetWithText(FlareButton, _labels.message);
    expect(message, findsOneWidget);
    expect(tester.widget<FlareButton>(message).block, isTrue);
    expect(tester.widget<FlareButton>(message).size, FlareControlSize.lg);
    expect(
      tester.getTopLeft(message).dy,
      greaterThan(tester.getTopLeft(find.text(_labels.announcement)).dy),
    );
    await tester.tap(message);
    await tester.pump();
    expect(opened, hasLength(1));
    expect(opened.single.$1, ['owner', 'u2']);
    expect(opened.single.$2, 'Team');
  });
}
