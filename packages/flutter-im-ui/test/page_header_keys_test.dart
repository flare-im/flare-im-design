import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The prototype's page header keys (R4, R5), root title and notice strip (R9).

Widget _host(Widget child) => MaterialApp(
  home: FlareTheme(
    mode: FlareThemeMode.light,
    child: Scaffold(body: child),
  ),
);

void _size(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Widget _page({VoidCallback? onBack}) => FlareScreen(
  title: '圈子',
  onBack: onBack,
  actions: [
    FlareIconButton(icon: 'search', semanticLabel: '搜索', onPressed: () {}),
    FlareButton(
      icon: 'compose',
      appearance: FlareButtonAppearance.text,
      onPressed: () {},
      child: const Text('发表'),
    ),
  ],
  child: const SizedBox(),
);

Finder _box(Finder of) =>
    find.descendant(of: of, matching: find.byType(AnimatedContainer)).first;

void main() {
  testWidgets('single-pane chat back key uses the phone header size', (
    tester,
  ) async {
    _size(tester, const Size(320, 800));
    await tester.pumpWidget(
      _host(
        FlareResponsiveLayout(
          list: const SizedBox(),
          chat: const SizedBox(),
          activePane: FlarePane.chat,
          onPaneChange: (_) {},
        ),
      ),
    );
    expect(
      tester.getSize(find.byIcon(Icons.arrow_back)),
      const Size.square(24),
    );
    expect(
      tester.getSize(find.byType(TextButton)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets(
    'phone screen header keeps its height and the solid action disc',
    (tester) async {
      _size(tester, const Size(320, 844));
      await tester.pumpWidget(
        _host(
          const FlareScreenHeader(
            title: '消息',
            leading: FlareIconButton(icon: 'back', semanticLabel: '返回'),
            actions: [
              FlareIconButton(
                icon: 'add',
                semanticLabel: '新建',
                variant: FlareIconButtonVariant.solid,
                customSize: FlareSizes.componentHeaderNewSize,
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(FlareScreenHeader)).height, 56);
      for (final action in ['back', 'add']) {
        final icon = find.byIcon(flareIconMap[action]!);
        expect(tester.getSize(icon), const Size.square(24));
        expect(
          tester.getSize(
            find.ancestor(of: icon, matching: find.byType(FlareIconButton)),
          ),
          const Size.square(48),
        );
      }
      expect(
        tester.getSize(_box(find.byType(FlareIconButton).last)),
        const Size.square(FlareSizes.componentHeaderNewSize),
      );
    },
  );

  testWidgets('phone: 48 header keys with 24 glyphs and the title at 52', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_host(_page(onBack: () {})));

    final back = find.byType(IconButton).first;
    expect(
      tester.getSize(find.byIcon(Icons.arrow_back)),
      const Size.square(24),
    );
    expect(tester.getSize(back), const Size.square(48));
    expect(tester.getCenter(back).dx, 27);
    expect(tester.getTopLeft(find.text('圈子')).dx, closeTo(52, 1));

    final search = find.byType(FlareIconButton);
    expect(tester.getSize(_box(search)), const Size.square(48));
    final glyph = tester.widget<Icon>(
      find.descendant(of: search, matching: find.byType(Icon)),
    );
    expect(glyph.size, FlareSizes.iconSizeLg);
    expect(glyph.color, FlareColors.light.textPrimary);

    final link = find.byType(FlareButton);
    expect(tester.getSize(_box(link)).height, FlareSizes.touchTarget);
    final label = tester.widget<DefaultTextStyle>(
      find
          .ancestor(
            of: find.text('发表'),
            matching: find.byType(DefaultTextStyle),
          )
          .first,
    );
    expect(label.style.fontSize, FlareSizes.fontSizeXl);
    expect(label.style.fontWeight, FontWeight.w500);
    expect(label.style.color, FlareColors.light.primaryText);
    expect(
      tester
          .widget<Icon>(find.descendant(of: link, matching: find.byType(Icon)))
          .size,
      FlareSizes.iconSizeLg,
    );
  });

  testWidgets('wide: 38 × 36 keys and the link as words only, 36 high', (
    tester,
  ) async {
    _size(tester, const Size(1440, 900));
    await tester.pumpWidget(_host(_page(onBack: () {})));

    expect(
      tester.getSize(find.byIcon(Icons.arrow_back)),
      const Size.square(20),
    );
    expect(
      tester.getSize(find.byIcon(flareIconMap['search']!)),
      const Size.square(20),
    );
    expect(tester.getSize(find.byType(IconButton).first), const Size(38, 36));
    expect(
      tester.getSize(_box(find.byType(FlareIconButton))),
      const Size(38, 36),
    );
    final link = find.byType(FlareButton);
    expect(
      find.descendant(of: link, matching: find.byType(Icon)),
      findsNothing,
    );
    expect(tester.getSize(_box(link)).height, FlareSizes.controlHeightMd);
  });

  testWidgets('a phone root page titles at 24 from x19', (tester) async {
    _size(tester, const Size(390, 844));
    await tester.pumpWidget(_host(_page()));

    final title = find.text('圈子');
    expect(tester.getTopLeft(title).dx, 19);
    expect(
      tester.widget<Text>(title).style?.fontSize,
      FlareTextRoles.screenTitleMobile.fontSize,
    );
  });

  for (final (width, height, hit) in [
    (390.0, 62.0, 44.0),
    (1440.0, 54.0, 36.0),
  ]) {
    testWidgets('the notice strip at $width is $height high with a 48 × $hit '
        'reconnect link (R9)', (tester) async {
      _size(tester, Size(width, 844));
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.topCenter,
            child: FlareStatusBanner(
              text: '离线中 · 显示本机消息',
              strip: true,
              tone: FlareStatusTone.neutral,
              actionText: '重连',
              onAction: () {},
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(FlareStatusBanner)).height, height);
      final link = find.byType(TextButton);
      expect(tester.getSize(link), Size(48, hit));
    });
  }
}
