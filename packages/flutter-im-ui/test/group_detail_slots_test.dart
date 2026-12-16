import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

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
  for (final width in [390.0, 1200.0]) {
    testWidgets('chat details at $width are flat: no hero, no group headings, '
        'and the member head is the name, the count and a chevron (R7)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(const FlareGroupDetail(model: _model)));

      for (final heading in ['群信息', '我在本群', '群管理', '群权限', '群成员']) {
        expect(find.text(heading), findsNothing, reason: heading);
      }
      final avatars = tester.widgetList<FlareAvatar>(find.byType(FlareAvatar));
      expect(avatars.where((a) => a.size == 52), isEmpty, reason: 'no hero');
      final grid = tester.widget<FlareGroupMemberGrid>(
        find.byType(FlareGroupMemberGrid),
      );
      expect(grid.title, 'Team');
      // The user's 12-16 report overrides R16: the head shows the way in.
      expect(grid.memberCountText, isNull);
      expect(grid.onOpenMembers, isNotNull);
      expect(find.text('Team'), findsOneWidget);
      expect(find.text(const FlareStrings().memberCount(2)), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FlareGroupMemberGrid),
          matching: find.byIcon(Icons.chevron_right),
        ),
        findsOneWidget,
      );
      expect(grid.showAdd, isTrue);
    });
  }

  testWidgets('afterInfo follows the group information section, at the rows\' '
      'inset, and scrolls with the page', (tester) async {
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
    // After the last row of 群信息, before the next rows; no group headings
    // (R7).
    final infoRow = find.ancestor(
      of: find.text(_labels.announcement),
      matching: find.byType(FlareSettingsRow),
    );
    expect(rect.top, greaterThanOrEqualTo(tester.getBottomLeft(infoRow).dy));
    expect(
      rect.bottom,
      lessThanOrEqualTo(tester.getTopLeft(find.text(_labels.myNickname)).dy),
    );
    for (final heading in ['群信息', '我在本群', '群管理', '群权限']) {
      expect(find.text(heading), findsNothing, reason: heading);
    }
    // The rows run full-bleed (G3); the slot takes their 18 text inset.
    expect(rect.left, flarePageInset);
    expect(rect.right, 800 - flarePageInset);
    expect(tester.getTopLeft(infoRow).dx, 0);
    expect(tester.getTopRight(infoRow).dx, 800);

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

  testWidgets('footer follows the leave rows, at the rows\' inset', (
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
    // The rows run full-bleed; the slot takes their 18 text inset.
    expect(slot.left, flarePageInset);
    expect(slot.left, leave.left + flarePageInset);
    expect(slot.right, leave.right - flarePageInset);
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
    // page's closing actions are a list of their own further down, out of
    // this first screen.
    final lists = tester.widgetList<FlareSettingsList>(
      find.byType(FlareSettingsList),
    );
    expect(lists.where((list) => list.sections.length > 1), hasLength(1));
    await _scrollToEnd(tester);
    final leave = tester.getRect(
      find.widgetWithText(FlareSettingsRow, _labels.dissolve),
    );
    // Nothing after the leave row: no card border, margin or padding.
    expect(tester.getRect(_page).bottom - leave.bottom, closeTo(0, 0.01));
  });

  testWidgets('a host row carries its glyph; a band, then leaving as centred '
      'red text (D12)', (tester) async {
    await tester.pumpWidget(
      _host(
        FlareGroupDetail(
          model: _model,
          extraActions: const [
            FlareDetailExtraAction(id: 'report', label: '举报群聊', icon: 'report'),
          ],
        ),
      ),
    );
    await _scrollToEnd(tester);
    final report = tester.widget<FlareSettingsRow>(
      find.widgetWithText(FlareSettingsRow, '举报群聊'),
    );
    expect(report.item.icon, 'report');
    expect(
      find.descendant(
        of: find.widgetWithText(FlareSettingsRow, '举报群聊'),
        matching: strokeGlyph('report'),
      ),
      findsOneWidget,
    );
    final leaveRow = find.widgetWithText(FlareSettingsRow, _labels.dissolve);
    final leave = tester.widget<FlareSettingsRow>(leaveRow);
    expect(leave.item.centered, isTrue);
    expect(leave.item.danger, isTrue);
    expect(leave.item.icon, isNull);
    final band = tester.getRect(find.byType(FlareSectionBand).last);
    expect(
      band.top,
      greaterThanOrEqualTo(
        tester.getRect(find.widgetWithText(FlareSettingsRow, '举报群聊')).bottom,
      ),
    );
    expect(band.bottom, lessThanOrEqualTo(tester.getRect(leaveRow).top));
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

  testWidgets('查找聊天记录 follows 群公告 only when the host searches the chat (I6)', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(const FlareGroupDetail(model: _model)));
    final label = FlareAppStrings.zhCN.chatSearchHistory;
    expect(find.text(label), findsNothing);

    var searched = 0;
    await tester.pumpWidget(
      _host(FlareGroupDetail(model: _model, onSearchHistory: () => searched++)),
    );
    final row = find.widgetWithText(FlareSettingsRow, label);
    expect(row, findsOneWidget);
    expect(
      tester.getTopLeft(row).dy,
      greaterThan(tester.getTopLeft(find.text(_labels.announcement)).dy),
    );
    await tester.tap(row);
    expect(searched, 1);
  });
}
