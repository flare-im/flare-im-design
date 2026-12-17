import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _longName = '小唐的名字很长很长很长很长很长很长很长很长很长';
const _members = [
  FlareContact(id: 'first', name: '小赵'),
  FlareContact(id: 'second', name: '小陈'),
  FlareContact(id: 'a', name: _longName),
  FlareContact(id: 'o', name: '小吴'),
];
FlareGroupDetailModel _model({
  String owner = 'o',
  List<String> admins = const ['a'],
}) => FlareGroupDetailModel(
  groupId: 'g',
  name: '设计组',
  memberCount: _members.length,
  members: _members,
  ownerId: owner,
  adminIds: admins,
);

Widget _host(Widget body, {double scale = 1}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(375, 812),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(body: SizedBox(width: 375, child: body)),
  ),
);

Finder _sheet(Finder of) =>
    find.descendant(of: find.byType(BottomSheet), matching: of);

List<String> _roster(WidgetTester tester) => tester
    .widgetList<FlareContactItem>(_sheet(find.byType(FlareContactItem)))
    .map((e) => e.item.id)
    .toList();

void main() {
  testWidgets('brand and neutral tags preserve type, contrast and size', (
    tester,
  ) async {
    for (final colors in [FlareColors.light, FlareColors.dark]) {
      await tester.pumpWidget(
        _host(
          FlareTheme(
            colors: colors,
            child: const Row(
              children: [
                FlareTag(label: 'Owner', tone: FlareTagTone.brand),
                FlareTag(label: 'Admin', tone: FlareTagTone.neutral),
              ],
            ),
          ),
        ),
      );
      for (final (label, fg, bg) in [
        (
          'Owner',
          colors.primaryText,
          Color.lerp(colors.bgPrimary, colors.primary, .08)!,
        ),
        ('Admin', colors.textSecondary, colors.bgTertiary),
      ]) {
        final word = find.text(label);
        final style = tester.widget<Text>(word).style!;
        expect(style.fontSize, 12);
        expect(style.fontWeight, FontWeight.w500);
        expect(style.color, fg);
        final box = find
            .ancestor(of: word, matching: find.byType(DecoratedBox))
            .first;
        expect(
          (tester.widget<DecoratedBox>(box).decoration as BoxDecoration).color,
          bg,
        );
        final ink = Color.alphaBlend(fg, bg).computeLuminance() + .05;
        final fill = bg.computeLuminance() + .05;
        expect(ink > fill ? ink / fill : fill / ink, greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets(
    'English grid pins before its preview limit and caps scaled badges at half the avatar',
    (tester) async {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          _host(
            FlareStringsScope(
              strings: flareStringsEnglish,
              child: FlareGroupMemberGrid(
                members: [
                  for (var i = 0; i < 20; i++)
                    FlareContact(id: 'm$i', name: 'Member $i'),
                  ..._members,
                ],
                roles: _model(),
                showAdd: false,
                onSelect: (_) {},
              ),
            ),
            scale: scale,
          ),
        );
        expect(find.text('小赵'), findsNothing);
        expect(find.bySemanticsLabel('小吴, Owner'), findsOneWidget);
        expect(find.bySemanticsLabel('$_longName, Admin'), findsOneWidget);
        for (final label in ['O', 'A']) {
          final word = find.text(label);
          expect(tester.widget<Text>(word).style!.fontSize, 11);
          final box = find
              .ancestor(of: word, matching: find.byType(DecoratedBox))
              .first;
          final decoration =
              tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
          expect(decoration.shape, BoxShape.circle);
          expect((decoration.border! as Border).top.width, 2);
          expect(tester.getSize(box), Size.square(scale == 1 ? 18 : 20));
          expect(
            1.05 / (decoration.color!.computeLuminance() + .05),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    },
  );

  testWidgets(
    'grid pins owner and admins and announces each marked cell once',
    (tester) async {
      await tester.pumpWidget(_host(FlareGroupDetail(model: _model())));
      final grid = find.byType(FlareGroupMemberGrid);
      final avatars = tester.widgetList<FlareAvatar>(
        find.descendant(of: grid, matching: find.byType(FlareAvatar)),
      );
      expect(avatars.map((e) => e.userId), ['o', 'a', 'first', 'second']);
      expect(avatars.first.size, 40);
      expect(find.text('主'), findsOneWidget);
      expect(find.text('管'), findsOneWidget);
      expect(find.bySemanticsLabel('小吴，群主'), findsOneWidget);
      expect(find.bySemanticsLabel('$_longName，管理员'), findsOneWidget);
      expect(find.bySemanticsLabel('主'), findsNothing);
      expect(find.bySemanticsLabel('管'), findsNothing);
    },
  );
  testWidgets(
    'member list keeps join order inside ranks, search order and live role changes',
    (tester) async {
      await tester.pumpWidget(_host(FlareGroupDetail(model: _model())));
      await tester.tap(find.text('设计组'));
      await tester.pumpAndSettle();
      expect(_roster(tester), ['o', 'a', 'first', 'second']);
      expect(_sheet(find.byType(FlareTag)), findsNWidgets(2));
      expect(_sheet(find.bySemanticsLabel('小吴，群主')), findsOneWidget);
      await tester.enterText(_sheet(find.byType(TextField)), '小');
      await tester.pumpAndSettle();
      expect(_roster(tester), ['first', 'second', 'a', 'o']);
      expect(_sheet(find.text('管理员')), findsOneWidget);
      await tester.pumpWidget(
        _host(
          FlareGroupDetail(
            model: _model(owner: 'second', admins: []),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_sheet(find.bySemanticsLabel('小陈，群主')), findsOneWidget);
      expect(_sheet(find.text('管理员')), findsNothing);
      await tester.enterText(_sheet(find.byType(TextField)), '');
      await tester.pumpAndSettle();
      expect(_roster(tester), ['second', 'first', 'a', 'o']);
    },
  );
  testWidgets(
    'member sheet preserves the admin tag at large text and ellipsizes the name',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMemberRoleSheet(
            member: FlareGroupMemberSnapshot(
              id: 'a',
              name: _longName,
              role: FlareGroupMemberRole.admin,
            ),
          ),
          scale: 2,
        ),
      );
      expect(
        tester.widget<FlareTag>(find.byType(FlareTag)).tone,
        FlareTagTone.neutral,
      );
      final name = tester.renderObject<RenderParagraph>(find.text(_longName));
      final tag = tester.renderObject<RenderParagraph>(find.text('管理员'));
      expect(name.didExceedMaxLines, isTrue);
      expect(tag.didExceedMaxLines, isFalse);
      expect(
        tester.getCenter(find.text('管理员')).dy,
        closeTo(tester.getCenter(find.text(_longName)).dy, 1),
      );
    },
  );

  testWidgets(
    'the mention list pins people below Everyone and keeps query order',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMentionPicker(
            allowEveryone: true,
            candidates: [
              FlareMentionCandidate(id: 'first', name: '小赵'),
              FlareMentionCandidate(
                id: 'a',
                name: _longName,
                role: FlareGroupMemberRole.admin,
              ),
              FlareMentionCandidate(
                id: 'o',
                name: '小吴',
                role: FlareGroupMemberRole.owner,
              ),
            ],
          ),
        ),
      );
      List<String> order() => tester
          .widgetList<FlareAvatar>(find.byType(FlareAvatar))
          .map((e) => e.userId)
          .toList();
      expect(order(), ['o', 'a', 'first']);
      expect(
        tester.getCenter(find.text(const FlareStrings().everyone)).dy,
        lessThan(tester.getCenter(find.text('小吴')).dy),
      );
      expect(find.bySemanticsLabel('小吴，群主'), findsOneWidget);
      expect(
        tester.widgetList<FlareTag>(find.byType(FlareTag)).map((e) => e.tone),
        [FlareTagTone.brand, FlareTagTone.neutral],
      );
      await tester.enterText(find.byType(TextField), '小');
      await tester.pumpAndSettle();
      expect(order(), ['first', 'a', 'o']);
      expect(find.text('管理员'), findsOneWidget);
    },
  );

  testWidgets(
    'contact profile uses the current group role only when supplied',
    (tester) async {
      await tester.pumpWidget(
        _host(
          FlareContactDetail(
            contact: _members.last,
            memberRole: FlareGroupMemberRole.owner,
          ),
        ),
      );
      expect(find.bySemanticsLabel('小吴，群主'), findsOneWidget);
      expect(
        tester.widget<FlareTag>(find.byType(FlareTag)).tone,
        FlareTagTone.brand,
      );
      await tester.pumpWidget(
        _host(FlareContactDetail(contact: _members.last)),
      );
      expect(find.byType(FlareTag), findsNothing);
    },
  );

  testWidgets(
    'every incoming group message has its sender and role around the unread divider',
    (tester) async {
      Widget chat(FlareConversationKind kind) => _host(
        FlareMessageList(
          messages: [
            for (final id in ['1', '2', '3'])
              FlareMessageData(
                id: id,
                senderId: 'o',
                senderName: '小吴',
                senderRole: FlareGroupMemberRole.owner,
                content: FlareTextContent('消息$id'),
              ),
          ],
          unreadFromId: '3',
          currentUserId: 'me',
          conversationKind: kind,
        ),
      );
      await tester.pumpWidget(chat(FlareConversationKind.group));
      await tester.pumpAndSettle();
      expect(find.text('小吴'), findsNWidgets(3));
      expect(find.text('群主'), findsNWidgets(3));
      expect(find.bySemanticsLabel(RegExp('小吴，群主')), findsNWidgets(3));
      await tester.pumpWidget(chat(FlareConversationKind.single));
      await tester.pumpAndSettle();
      expect(find.byType(FlareTag), findsNothing);
      expect(find.bySemanticsLabel(RegExp('群主')), findsNothing);
    },
  );
}
