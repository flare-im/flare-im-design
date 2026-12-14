import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _copy = FlareStrings();
const _author = FlareMomentAuthor(id: 'mine', name: 'Fixture');
const _moment = FlareMoment(
  id: 'post',
  author: _author,
  text: 'A walk',
  time: '10:00',
  likedBySelf: true,
  likes: [FlareMomentLike(id: 'mine', name: 'Fixture')],
  comments: [FlareMomentComment(id: 'c', author: _author, text: 'G8 comment')],
);

Future<List<String>> _pump(
  WidgetTester tester, {
  required double width,
  bool mine = true,
}) async {
  final actions = <String>[];
  tester.view.physicalSize = Size(width, 840);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: FlareMomentCard(
          moment: _moment,
          canDelete: mine,
          canReport: !mine,
          presentation: FlareMomentPresentation.feed,
          onOpen: () => actions.add('open'),
          onShare: () => actions.add('share'),
          onDelete: () => actions.add('delete'),
          onReport: () => actions.add('report'),
          onComment: () => actions.add('comment'),
          onLike: () => actions.add('unlike'),
          onSelectComment: (comment) => actions.add(comment.id),
        ),
      ),
    ),
  );
  return actions;
}

final _more = find.byTooltip(_copy.momentActions);
final _divider = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ActionMenuSeparator',
);

void main() {
  for (final width in [390.0, 1040.0]) {
    for (final mine in [true, false]) {
      testWidgets('moment options $width mine=$mine keep the post still', (
        tester,
      ) async {
        final actions = await _pump(tester, width: width, mine: mine);
        final body = find.text('A walk');
        final thread = find.byType(FlareCommentThread);
        final original = [tester.getRect(body), tester.getRect(thread)];
        final trigger = tester.getRect(_more);
        void checkSurface() {
          expect([tester.getRect(body), tester.getRect(thread)], original);
          final shadows = find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).boxShadow?.isNotEmpty == true,
          );
          expect(
            find.descendant(
              of: find.byType(FlareMomentCard),
              matching: shadows,
            ),
            findsNothing,
          );
        }

        await tester.tap(_more);
        await tester.pumpAndSettle();
        checkSurface();
        final share = find.text('分享');
        final last = find.text(mine ? '删除' : '举报');
        expect(find.text(mine ? '举报' : '删除'), findsNothing);
        expect(tester.getCenter(share).dy, lessThan(tester.getCenter(last).dy));
        expect(_divider, mine ? findsOneWidget : findsNothing);
        final colors = FlareColors.of(tester.element(last));
        expect(
          tester.widget<Text>(last).style?.color,
          mine ? colors.errorText : colors.textPrimary,
        );
        if (mine) {
          expect(
            tester.getCenter(_divider).dy,
            inInclusiveRange(
              tester.getBottomLeft(share).dy,
              tester.getTopLeft(last).dy,
            ),
          );
        }
        if (width < 600) {
          expect(find.byType(FlareBottomSheet), findsOneWidget);
          expect(find.text('动态选项'), findsOneWidget);
          expect(tester.getTopLeft(share).dy, greaterThan(420));
          await tester.tap(
            find.bySemanticsLabel(_copy.close).hitTestable().last,
          );
        } else {
          expect(find.byType(FlareBottomSheet), findsNothing);
          final row = tester.getRect(share);
          expect(
            row.top,
            inInclusiveRange(trigger.bottom, trigger.bottom + 48),
          );
          expect(
            row.right,
            inInclusiveRange(trigger.right - 120, trigger.right + 12),
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        }
        await tester.pumpAndSettle();
        checkSurface();
        expect(share, findsNothing);
        expect(actions, isEmpty);
        for (final item in [share, last]) {
          await tester.tap(_more);
          await tester.pumpAndSettle();
          await tester.tap(item);
          await tester.pumpAndSettle();
          checkSurface();
          expect(share, findsNothing);
        }
        expect(actions, ['share', mine ? 'delete' : 'report']);
      });
    }
  }

  testWidgets(
    'liked is a reversible state and body, comment and reply have distinct targets',
    (tester) async {
      final actions = await _pump(tester, width: 390);
      final liked = find.text('已赞');
      final colors = FlareColors.of(tester.element(liked));
      expect(tester.widget<Text>(liked).style?.color, colors.primaryText);
      expect(
        tester.getSemantics(liked),
        isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
      );
      expect(find.text('取消赞'), findsNothing);
      for (final target in [
        liked,
        find.text('评论'),
        find.textContaining('G8 comment'),
        find.text('A walk'),
      ]) {
        await tester.tap(target);
        await tester.pump();
      }
      expect(actions, ['unlike', 'comment', 'c', 'open']);
    },
  );
}
