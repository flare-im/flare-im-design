import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

const _moment = FlareMoment(
  id: 'm1',
  author: FlareMomentAuthor(id: 'alice', name: 'Alice — 很长的用户名称仍然完整换行显示'),
  text: '一条连续阅读的动态，不再用卡片嵌套卡片。\nLong text and emoji 🌿 stay readable.',
  time: '2026年10月18日 下午 12:30',
  likes: [
    FlareMomentLike(id: 'bob', name: 'Bob — 很长的点赞用户名称'),
    FlareMomentLike(id: 'carol', name: 'Carol'),
  ],
  comments: [
    FlareMomentComment(
      id: 'c1',
      author: FlareMomentAuthor(id: 'carol', name: 'Carol'),
      text: '长评论自然换行，内容和互动在同一个平面。',
    ),
  ],
);

Widget _host(Widget child, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );

BoxDecoration _surface(WidgetTester tester) =>
    tester
            .widget<Container>(
              find
                  .descendant(
                    of: find.byType(FlareMomentCard),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

void main() {
  testWidgets('feed height changes above the viewport keep the reading line', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget feed(double height) => MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          controller: scroll,
          slivers: [
            FlareFeedSliver(
              itemCount: 30,
              findChildIndexCallback: (key) => (key as ValueKey<int>).value,
              itemBuilder: (_, index) => SizedBox(
                key: ValueKey(index),
                height: index == 1 ? height : 100,
                child: Text('Row $index'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(feed(80));
    scroll.jumpTo(210);
    await tester.pumpAndSettle();
    final anchor = find.text('Row 2');
    final line = tester.getTopLeft(anchor);
    // A late image can push the post beyond the viewport and its cache.
    final post = tester.element(anchor);
    await tester.pumpWidget(feed(1400));
    expect(anchor, findsOneWidget);
    expect(tester.element(anchor), same(post));
    expect(tester.getTopLeft(anchor), line);
    await tester.pumpWidget(feed(180));
    expect(tester.getTopLeft(anchor), line);
    await tester.pumpWidget(feed(40));
    expect(tester.getTopLeft(anchor), line);
    scroll.jumpTo(0);
    await tester.pumpWidget(feed(140));
    expect(scroll.offset, 0);
  });

  testWidgets('a pending feed refresh survives reduction without a spinner', (
    tester,
  ) async {
    final gate = Completer<void>();
    var refreshes = 0;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareConversationListContainer(
            onRefresh: () {
              refreshes++;
              return gate.future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [FlareMomentCard(moment: _moment)],
            ),
          ),
        ),
      ),
    );
    final list = find.byType(ListView);
    final state = tester.state(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    );
    await tester.fling(list, const Offset(0, 350), 1200);
    await tester.pump();
    await tester.pump(FlareMotion.slow);
    expect(refreshes, 1);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(find.text(const FlareStrings().loading), findsOneWidget);
    expect(
      tester.state(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      ),
      same(state),
    );
    await tester.fling(list, const Offset(0, 350), 1200);
    await tester.pump(FlareMotion.slow);
    expect(refreshes, 1);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(const FlareStrings().loading), findsNothing);
    expect(refreshes, 1);
  });

  for (final width in [320.0, 390.0, 768.0, 1360.0]) {
    for (final dark in [false, true]) {
      testWidgets('continuous feed fits $width, dark=$dark, large text', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var likes = 0, comments = 0;
        await tester.pumpWidget(
          _host(
            FlareMomentCard(
              moment: _moment,
              presentation: FlareMomentPresentation.feed,
              canDelete: true,
              onLike: () => likes++,
              onComment: () => comments++,
              onDelete: () {},
            ),
            dark: dark,
            scale: 1.3,
          ),
        );
        final colors = FlareColors.of(
          tester.element(find.byType(FlareMomentCard)),
        );
        expect(_surface(tester).color, colors.bgPrimary);
        expect(_surface(tester).borderRadius, isNull);
        expect(_surface(tester).boxShadow, isNull);
        expect(_surface(tester).border, isNotNull);
        // No nested dark engagement card, even when both likes and comments exist.
        final engagement = tester.widget<Container>(
          find
              .ancestor(
                of: find.byType(FlareCommentThread),
                matching: find.byType(Container),
              )
              .first,
        );
        final engagementSurface = engagement.decoration! as BoxDecoration;
        expect(engagementSurface.color, colors.bgPrimary);
        expect(engagementSurface.borderRadius, isNull);
        expect(tester.takeException(), isNull);
        // Like and Comment are keys under the post; ··· holds Delete only.
        for (final label in [
          const FlareStrings().like,
          const FlareStrings().comment,
        ]) {
          final action = find.text(label);
          await tester.ensureVisible(action);
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect((likes, comments), (1, 1));
        const strings = FlareStrings();
        final more = find.byTooltip(strings.momentActions);
        await tester.ensureVisible(more);
        await tester.tap(more);
        await tester.pumpAndSettle();
        expect(find.text(strings.delete), findsOneWidget);
        expect(
          find.byType(FlareBottomSheet),
          width < 600 ? findsOneWidget : findsNothing,
        );
        expect(
          tester
              .widget<FlareActionMenu>(find.byType(FlareActionMenu))
              .items
              .single
              .id,
          'delete',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a feed post keeps the prototype rhythm: text 14 under the '
      'author, 13 over the keys, 赞 padded 10, bottom line #E8E9ED (R6)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        FlareMomentCard(
          moment: const FlareMoment(
            id: 'm2',
            author: FlareMomentAuthor(id: 'tang', name: '唐果'),
            text: '六点出门的人，收到了湖面上第一束光。',
            time: '今天 08:30',
          ),
          presentation: FlareMomentPresentation.feed,
          onLike: () {},
          onComment: () {},
        ),
      ),
    );
    final head = tester.getRect(
      find
          .ancestor(of: find.byType(FlareAvatar), matching: find.byType(Row))
          .first,
    );
    final text = tester.getRect(find.text('六点出门的人，收到了湖面上第一束光。'));
    expect(text.top - head.bottom, closeTo(14, 1));
    const s = FlareStrings();
    final like = find.ancestor(
      of: find.text(s.like),
      matching: find.byType(InkWell),
    );
    // 13 under the text, then the keys' 8.
    expect(tester.getRect(like).top - text.bottom, closeTo(13 + 8, 1));
    expect(tester.getSize(like).height, FlareSizes.touchTargetMin);
    final glyph = find.descendant(of: like, matching: strokeGlyph('heart'));
    expect(tester.getTopLeft(glyph).dx - tester.getTopLeft(like).dx, 10);
    expect(
      (_surface(tester).border! as Border).bottom.color,
      FlareColors.light.borderPrimary,
    );
  });

  testWidgets('isolated detail keeps the elevated card by default', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FlareMomentCard(moment: _moment)));
    expect(_surface(tester).boxShadow, isNotEmpty);
    expect(_surface(tester).borderRadius, isNotNull);
  });

  testWidgets('unavailable actions are not offered', (tester) async {
    await tester.pumpWidget(
      _host(
        const FlareMomentCard(
          moment: _moment,
          presentation: FlareMomentPresentation.feed,
        ),
      ),
    );
    // No option behind the ··· key: it is not drawn (the Vue kit's rule).
    expect(find.byTooltip(const FlareStrings().momentActions), findsNothing);
    expect(find.text(const FlareStrings().like), findsNothing);
    await tester.pumpWidget(
      _host(
        FlareMomentCard(
          moment: _moment,
          presentation: FlareMomentPresentation.feed,
          onComment: () {},
        ),
      ),
    );
    expect(find.byTooltip(const FlareStrings().momentActions), findsNothing);
    expect(find.text(const FlareStrings().like), findsNothing);
    expect(find.text(const FlareStrings().comment), findsOneWidget);
  });
}
