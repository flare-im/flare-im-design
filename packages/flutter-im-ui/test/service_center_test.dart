import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderConstrainedBox, RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _groups = {
  '钱包': FlareServiceGroup.assets,
  '任务': FlareServiceGroup.collaboration,
  '签到': FlareServiceGroup.activity,
  '认证': FlareServiceGroup.identity,
  '日程': FlareServiceGroup.collaboration,
};
const _pins = ['钱包', '任务', '签到', '认证'];

FlareMeServices _services({
  Map<String, FlareServiceGroup> groups = _groups,
  List<String> pins = _pins,
  List<String> hidden = const [],
}) => flareMePage(
  FlareMeMenu(
    items: [
      for (final name in [..._groups.keys, '已撤销'])
        FlareMeMenuItem(
          id: name,
          kind: FlareMeMenuItemKind.plugin,
          title: name,
        ),
    ],
  ),
  layout: FlareServiceLayout(
    groups: groups,
    pinnedIds: pins,
    hiddenIds: hidden,
  ),
).services!;

Widget _host(
  Widget child, {
  double width = 390,
  bool still = false,
  double scale = 1,
  bool english = false,
}) => FlareAppStringsScope(
  strings: english ? FlareAppStrings.enUS : FlareAppStrings.zhCN,
  child: MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(scale),
          ),
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  ),
);

Widget _manage(
  FlareMeServices services, {
  void Function(FlareServiceAction, String)? onAction,
  bool busy = false,
  String? error,
}) => FlareServiceManagement(
  services: services,
  onAction: onAction ?? (_, _) {},
  busy: busy,
  error: error,
);

Finder _button(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('reducing motion mid-swap settles without replay', (tester) async {
    final swapped = _manage(_services(pins: ['任务', '钱包', '签到', '认证']));
    await tester.pumpWidget(_host(_manage(_services())));
    final target = tester.getCenter(find.text('钱包'));
    await tester.pumpWidget(_host(swapped));
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(tester.getCenter(find.text('任务')), isNot(target));
    await tester.pumpWidget(_host(swapped, still: true));
    expect(tester.getCenter(find.text('任务')), target);
    await tester.pumpWidget(_host(swapped));
    expect(tester.getCenter(find.text('任务')), target);
    await tester.pump(FlareMotion.fast);
    expect(tester.getCenter(find.text('任务')), target);
  });

  testWidgets(
    'filled filter changes only color and obeys live reduced motion',
    (tester) async {
      Future<void> pump(String selected, {bool reduced = false}) =>
          tester.pumpWidget(
            _host(
              FlareFilterTabs(
                selected: selected,
                onSelect: (_) {},
                options: const [
                  FlareFilterTabOption(value: 'a', label: 'All'),
                  FlareFilterTabOption(value: 'b', label: 'Tasks'),
                ],
              ),
              still: reduced,
            ),
          );
      final label = find.text('Tasks');
      Color fill() =>
          (tester
                      .widget<Container>(
                        find
                            .ancestor(
                              of: label,
                              matching: find.byType(Container),
                            )
                            .first,
                      )
                      .decoration!
                  as BoxDecoration)
              .color!;

      await pump('a');
      final before = fill();
      await pump('b');
      expect(fill(), before);
      expect(
        find.byKey(const ValueKey('flare-filter-indicator')),
        findsNothing,
      );
      await tester.pump(FlareMotion.fast ~/ 2);
      final middle = fill();
      expect(middle, isNot(before));
      await pump('a');
      expect(fill(), middle);
      await pump('a', reduced: true);
      expect(fill(), before);
      await pump('b', reduced: true);
    final ink = tester.widget<InkWell>(find.byType(InkWell).last);
    expect(ink.splashFactory, NoSplash.splashFactory);
      final after = fill();
      expect(after, isNot(anyOf(before, middle)));
      await pump('b');
      expect(fill(), after);
    },
  );

  testWidgets('only a new category fades the filtered directory', (
    tester,
  ) async {
    final open = <String>[];
    await tester.pumpWidget(
      _host(
        FlareServiceCenter(
          services: _services(pins: []),
          onOpen: (item) => open.add(item.key),
        ),
        width: 760,
      ),
    );
    final tab = find.descendant(
      of: find.byType(FlareFilterTabs),
      matching: find.text('资产与记录'),
    );
    double opacity() => tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.byType(FlareSettingsList),
            matching: find.byType(FadeTransition),
          ),
        )
        .first
        .opacity
        .value;
    await tester.tap(tab);
    await tester.pump();
    expect(find.text('任务'), findsNothing);
    expect(opacity(), FlareOpacity.peer);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(opacity(), inExclusiveRange(FlareOpacity.peer, 1));
    await tester.tap(tab);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(opacity(), 1);
    await tester.tap(find.text('钱包'));
    expect(open, ['钱包']);
    await tester.enterText(find.byType(EditableText), '任务');
    await tester.pump();
    expect(opacity(), 1);
  });

  testWidgets(
    'only a confirmed pin fades its star and leaves other rows still',
    (tester) async {
      final calls = <FlareServiceAction>[];
      Future<void> show(
        List<String> pins, {
        String? error,
        bool still = false,
      }) => tester.pumpWidget(
        _host(
          _manage(
            _services(pins: pins),
            error: error,
            onAction: (action, _) => calls.add(action),
          ),
          still: still,
        ),
      );
      double star(String label) => tester
          .widget<FadeTransition>(
            find.descendant(
              of: _button(label),
              matching: find.byType(FadeTransition),
            ),
          )
          .opacity
          .value;

      const initial = ['钱包', '任务', '签到'];
      await show(initial);
      await tester.tap(_button('固定认证'));
      await show(initial, error: 'Failed');
      expect(_button('固定认证'), findsOneWidget);
      await tester.tap(_button('固定认证'));
      await show(_pins);
      expect(_button('固定认证'), findsNothing);
      expect(star('取消固定认证'), FlareOpacity.peer);
      expect(star('取消固定任务'), 1);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(star('取消固定认证'), inExclusiveRange(FlareOpacity.peer, 1));
      await show(_pins, still: true);
      expect(star('取消固定认证'), 1);
      await show(_pins);
      expect(star('取消固定认证'), 1);
      expect(calls, [FlareServiceAction.pin, FlareServiceAction.pin]);
    },
  );

  testWidgets('removing a pin never slides remaining rows through a group', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_manage(_services())));
    final top = tester.getCenter(find.text('钱包')).dy;
    await tester.tap(_button('取消固定钱包'));
    await tester.pumpWidget(
      _host(_manage(_services(pins: _pins.skip(1).toList()))),
    );
    expect(tester.getCenter(find.text('任务')).dy, top);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(tester.getCenter(find.text('任务')).dy, top);
  });

  testWidgets('unequal rows settle at once and keep the moved arrow focused', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_manage(_services())));
    // Model a taller localized row without relying on platform fallback fonts.
    final box = tester.renderObject<RenderConstrainedBox>(
      find
          .ancestor(
            of: find.text('钱包'),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is ConstrainedBox &&
                  w.constraints.minHeight ==
                      FlareSizes.componentListRowMinHeight,
            ),
          )
          .first,
    );
    box.additionalConstraints = const BoxConstraints(minHeight: 110);
    await tester.pump();
    expect(box.size.height, 110);
    await tester.tap(_button('上移任务'));
    await tester.pumpWidget(
      _host(_manage(_services(pins: ['任务', '钱包', '签到', '认证']))),
    );
    final firstFrame = tester.getCenter(find.text('任务'));
    await tester.pump(FlareMotion.fast);
    expect(tester.getCenter(find.text('任务')), firstFrame);
    expect(tester.getSemantics(_button('下移任务')), isSemantics(isFocused: true));
  });

  testWidgets(
    'recent services use visible rows, reopen and clear independently of pins',
    (tester) async {
      String? opened;
      var cleared = 0;
      await tester.pumpWidget(
        _host(
          FlareServiceCenter(
            services: _services(pins: [], hidden: ['任务']),
            recentIds: const ['已撤销', '任务', '签到', '日程'],
            onOpen: (row) => opened = row.key,
            onClearRecent: () => cleared++,
          ),
        ),
      );
      expect(find.text('最近使用'), findsOneWidget);
      expect(find.text('任务'), findsNothing);
      expect(find.text('已撤销'), findsNothing);
      expect(find.text('签到'), findsNWidgets(2));
      await tester.tap(find.text('签到').first);
      expect(opened, '签到');
      await tester.tap(find.text('清除'));
      expect(cleared, 1);
      await tester.enterText(find.byType(EditableText), '任务');
      await tester.pumpAndSettle();
      expect(find.text('最近使用'), findsNothing);
      expect(find.text('清除'), findsNothing);
      expect(find.text('任务'), findsOneWidget); // Only the query itself.
    },
  );
  testWidgets(
    'X134 only a displayed authorized row resolves its directory subtitle',
    (tester) async {
      var reads = 0;
      final page = flareMePage(
        FlareMeMenu(
          items: [
            for (var i = 0; i < 24; i++)
              FlareMeMenuItem(
                id: '$i',
                title: '服务 $i',
                kind: FlareMeMenuItemKind.plugin,
              ),
            const FlareMeMenuItem(
              id: 'old',
              title: '旧服务',
              kind: FlareMeMenuItemKind.plugin,
              upgrade: FlareMeMenuUpgrade(),
            ),
          ],
        ),
        serviceSummaries: {
          '23': () async {
            reads++;
            return '  今日已签到  ';
          },
          'old': () async => '不应请求',
        },
      );
      await tester.pumpWidget(
        _host(FlareServiceCenter(services: page.services!, onOpen: (_) {})),
      );
      await tester.pumpAndSettle();
      expect(reads, 0);
      await tester.enterText(find.byType(EditableText), '服务 23');
      await tester.pumpAndSettle();
      expect(reads, 1);
      expect(find.text('今日已签到'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '旧服务');
      await tester.pumpAndSettle();
      expect(find.text('不应请求'), findsNothing);
      expect(find.text('今日已签到'), findsNothing);
    },
  );

  testWidgets(
    'X100 directory appends rows in group order without losing position',
    (tester) async {
      final services = FlareMeServices(
        items: const [],
        catalog: [
          for (var i = 0; i < 42; i++)
            FlareSettingsItem(key: '$i', label: '服务 $i'),
        ],
        groups: {
          for (var i = 0; i < 42; i++)
            '$i': i.isEven
                ? FlareServiceGroup.assets
                : FlareServiceGroup.activity,
        },
      );
      await tester.pumpWidget(
        _host(FlareServiceCenter(services: services, onOpen: (_) {})),
      );
      expect(find.byType(FlareSettingsRow), findsNWidgets(20));
      expect(find.text('服务 38'), findsOneWidget);
      expect(find.text('服务 1'), findsNothing);
      final more = find.text('加载更多');
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      final anchor = tester.getTopLeft(find.text('服务 38'));
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('服务 38')), anchor);
      expect(find.byType(FlareSettingsRow), findsNWidgets(40));
      expect(find.text('服务 40'), findsOneWidget);
      expect(find.text('服务 1'), findsOneWidget);
      final tab = find.descendant(
        of: find.byType(FlareFilterTabs),
        matching: find.text('资产与记录'),
      );
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(find.byType(FlareSettingsRow), findsNWidgets(20));
      expect(find.text('服务 1'), findsNothing);
      await tester.enterText(find.byType(EditableText), '服务 41');
      await tester.pumpAndSettle();
      expect(find.text('服务 41'), findsNWidgets(2));
      expect(more, findsNothing);
      await tester.enterText(find.byType(EditableText), '');
      await tester.pumpAndSettle();
      expect(find.text('服务 1'), findsNothing);
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('服务 40'), findsOneWidget);
      expect(find.byType(FlareSettingsRow), findsNWidgets(21));
      expect(more, findsNothing);
    },
  );

  test(
    'the supplied service order is preserved and only granted IDs appear',
    () {
      final services = _services(
        pins: ['日程', '已撤销', '签到', '日程', '钱包'],
        hidden: ['认证', '已撤销', '签到'],
      );
      expect(services.items.map((item) => item.key), ['日程', '钱包']);
      expect(services.catalog.map((item) => item.key), ['钱包', '任务', '日程']);
      expect(services.hidden.map((item) => item.key), ['签到', '认证']);
      expect(_services(pins: []).items, isEmpty);
      final incomplete = flareMePage(
        const FlareMeMenu(
          complete: false,
          items: [
            FlareMeMenuItem(id: '钱包', kind: FlareMeMenuItemKind.plugin),
            FlareMeMenuItem(id: 'settings', kind: FlareMeMenuItemKind.builtin),
          ],
        ),
        layout: const FlareServiceLayout(
          groups: {},
          pinnedIds: ['钱包'],
          hiddenIds: [],
        ),
      );
      expect(incomplete.services, isNull);
      expect(incomplete.settings?.key, 'settings');
    },
  );

  testWidgets(
    'profile keeps management reachable with one service or all hidden',
    (tester) async {
      var opens = 0;
      Widget profile(FlareMeServices services) => _host(
        FlareProfilePanel(
          user: const FlareUserProfile(id: 'id', name: '林夏'),
          services: services,
          onManageServices: () => opens++,
          sections: const [],
        ),
      );
      await tester.pumpWidget(
        profile(_services(groups: {'钱包': FlareServiceGroup.assets})),
      );
      expect(find.text('钱包'), findsOneWidget);
      await tester.tap(_button('管理服务'));
      await tester.pumpWidget(
        profile(_services(pins: [], hidden: _groups.keys.toList())),
      );
      expect(find.text('钱包'), findsNothing);
      await tester.tap(find.text('管理隐藏服务'));
      expect(opens, 2);
    },
  );

  testWidgets(
    'fixed quarter-width slots, entire button, full name, wide leading column',
    (tester) async {
      const name = '一个非常长的服务名称';
      String? opened;
      Widget grid(int count, double width) => _host(
        FlareQuickTiles(
          items: [
            const FlareSettingsItem(key: 'one', label: name),
            for (var i = 1; i < count; i++)
              FlareSettingsItem(key: '$i', label: '$i'),
          ],
          onSelect: (item) => opened = item.key,
        ),
        width: width,
      );
      await tester.pumpWidget(grid(4, 360));
      final first = tester.getRect(_button(name));
      expect(first.width, 90);
      expect(first.height, greaterThanOrEqualTo(44));
      expect(tester.getRect(_button('3')).top, first.top);
      final text = tester.widget<Text>(find.text(name));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
      await tester.tapAt(first.bottomRight - const Offset(3, 3));
      expect(opened, 'one');
      await tester.pumpWidget(grid(1, 360));
      expect(tester.getRect(_button(name)), first);
      await tester.pumpWidget(grid(1, 800));
      final wide = tester.getRect(_button(name));
      expect(wide.left, 0);
      expect(wide.width, 140);
    },
  );

  testWidgets(
    'directory tabs filter, search spans categories and preserves the filter',
    (tester) async {
      final opened = <String>[];
      await tester.pumpWidget(
        _host(
          FlareServiceCenter(
            services: _services(pins: ['日程'], hidden: ['认证', '签到']),
            onOpen: (item) => opened.add(item.key),
            onPermissions: () => opened.add('permissions'),
          ),
        ),
      );
      expect(find.text('我的常用'), findsOneWidget);
      expect(find.text('日程'), findsNWidgets(2));
      expect(find.text('认证'), findsNothing);
      final tab = find.descendant(
        of: find.byType(FlareFilterTabs),
        matching: find.text('资产与记录'),
      );
      Focus.of(tester.element(tab)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('我的常用'), findsNothing);
      expect(find.text('日程'), findsNothing);
      await tester.enterText(find.byType(EditableText), ' 日 ');
      await tester.pumpAndSettle();
      expect(find.byType(FlareFilterTabs), findsNothing);
      expect(find.text('钱包'), findsNothing);
      await tester.tap(find.text('日程'));
      await tester.tap(find.text('服务权限'));
      expect(opened, ['日程', 'permissions']);
      await tester.enterText(find.byType(EditableText), '认证');
      await tester.pumpAndSettle();
      expect(find.text('没有匹配的服务'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '');
      await tester.pumpAndSettle();
      expect(find.text('钱包'), findsOneWidget);
      expect(find.text('日程'), findsNothing);
    },
  );

  testWidgets(
    'overflow opens all categories, clear pins and all-hidden retain no shortcuts',
    (tester) async {
      Widget center(FlareMeServices services) =>
          _host(FlareServiceCenter(services: services, onOpen: (_) {}));
      await tester.pumpWidget(center(_services(pins: [])));
      expect(find.text('我的常用'), findsNothing);
      await tester.tap(_button('全部分类'));
      await tester.pumpAndSettle();
      expect(find.text('服务分类'), findsOneWidget);
      await tester.tap(find.text('身份与安全').last);
      await tester.pumpAndSettle();
      expect(find.text('认证'), findsOneWidget);
      expect(find.text('钱包'), findsNothing);
      await tester.pumpWidget(
        center(_services(pins: [], hidden: _groups.keys.toList())),
      );
      expect(find.text('换个关键词，或在「管理」恢复隐藏的服务。'), findsOneWidget);
      expect(find.byType(FlareQuickTiles), findsNothing);
      expect(find.byType(FlareFilterTabs), findsNothing);
    },
  );

  testWidgets(
    'the management notice fits one line at 402 pt',
    (tester) async {
      await tester.pumpWidget(_host(_manage(_services()), width: 402));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(FlareSettingsNotice),
          matching: find.byType(Text),
        ),
      );
      final notice = paragraph.text.toPlainText();
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: notice.length),
      );
      expect(boxes.map((box) => box.top).toSet(), hasLength(1));
      expect(notice, '最多固定 4 项。点星标固定，点箭头排序。');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'management groups, arrows, full feedback, hide/restore and unpin',
    (tester) async {
      final calls = <(FlareServiceAction, String)>[];
      Widget manage(FlareMeServices services) => _host(
        _manage(services, onAction: (action, id) => calls.add((action, id))),
        width: 320,
      );
      await tester.pumpWidget(manage(_services()));
      expect(find.text('常用 4/4'), findsOneWidget);
      expect(
        tester.getSemantics(_button('已固定 4 项，最多 4 项')),
        isSemantics(isHeader: true),
      );
      expect(
        tester.getSemantics(find.text('其他服务')),
        isSemantics(isHeader: true),
      );
      expect(find.text('已隐藏'), findsNothing);
      expect(find.text('协作'), findsNWidgets(2));
      expect(_button('上移钱包'), findsNothing);
      expect(_button('下移认证'), findsNothing);
      expect(_button('上移日程'), findsNothing);
      expect(
        tester.getSemantics(_button('取消固定任务')),
        isSemantics(isSelected: true, isButton: true),
      );
      for (final label in ['取消固定任务', '上移任务', '下移任务', '隐藏任务', '固定日程']) {
        final target = tester.getSize(_button(label));
        expect(target.width, greaterThanOrEqualTo(44), reason: label);
        expect(target.height, greaterThanOrEqualTo(44), reason: label);
      }
      await tester.tap(_button('固定日程'));
      await tester.pump();
      final hint = find.text('最多固定 4 项，请先取消一项');
      expect(hint, findsOneWidget);
      expect(
        tester.getTopLeft(hint).dy,
        greaterThan(tester.getTopLeft(find.text('日程')).dy),
      );
      expect(calls, isEmpty);
      await tester.tap(_button('隐藏任务'));
      await tester.pumpWidget(
        manage(_services(pins: ['钱包', '签到', '认证'], hidden: ['任务'])),
      );
      expect(hint, findsNothing);
      expect(_button('固定任务'), findsNothing);
      expect(_button('隐藏任务'), findsNothing);
      expect(_button('取消固定任务'), findsNothing);
      expect(
        tester.getSemantics(find.text('已隐藏')),
        isSemantics(isHeader: true),
      );
      await tester.tap(_button('恢复任务'));
      await tester.pumpWidget(manage(_services(pins: ['钱包', '签到', '认证'])));
      await tester.tap(_button('固定任务'));
      await tester.tap(_button('取消固定钱包'));
      expect(calls, [
        (FlareServiceAction.hide, '任务'),
        (FlareServiceAction.restore, '任务'),
        (FlareServiceAction.pin, '任务'),
        (FlareServiceAction.unpin, '钱包'),
      ]);
    },
  );

  testWidgets('full notice below the last row scrolls into a short viewport', (
    tester,
  ) async {
    Widget viewport(FlareMeServices services) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 235,
          width: 320,
          child: SingleChildScrollView(child: _manage(services)),
        ),
      ),
    );
    await tester.pumpWidget(viewport(_services()));
    await tester.ensureVisible(_button('固定日程'));
    await tester.tap(_button('固定日程'));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('最多固定 4 项，请先取消一项')).dy,
      lessThanOrEqualTo(235),
    );
    await tester.pumpWidget(viewport(_services(pins: ['任务'])));
    await tester.pumpAndSettle();
    expect(find.text('最多固定 4 项，请先取消一项'), findsNothing);
  });

  testWidgets(
    'keyboard traverses in row order and follows the moved service through a busy update',
    (tester) async {
      final calls = <(FlareServiceAction, String)>[];
      Widget manage(List<String> pins, {bool busy = false}) => _host(
        _manage(
          _services(pins: pins),
          busy: busy,
          onAction: (action, id) => calls.add((action, id)),
        ),
      );
      void focused(String label) => expect(
        tester.getSemantics(_button(label)),
        isSemantics(isFocused: true),
        reason: label,
      );
      await tester.pumpWidget(manage(_pins));
      for (final label in [
        '取消固定钱包',
        '下移钱包',
        '隐藏钱包',
        '取消固定任务',
        '上移任务',
        '下移任务',
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        focused(label);
      }
      final before = tester.getCenter(find.text('任务')).dy;
      final after = tester.getCenter(find.text('签到')).dy;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpWidget(manage(_pins, busy: true));
      await tester.pumpWidget(manage(['钱包', '签到', '任务', '认证']));
      await tester.pump(FlareMotion.fast ~/ 2);
      final during = tester.getCenter(find.text('任务')).dy;
      expect(during, greaterThan(before));
      expect(during, lessThan(after));
      await tester.pumpAndSettle();
      focused('下移任务');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpWidget(manage(['钱包', '签到', '认证', '任务']));
      await tester.pumpAndSettle();
      focused('上移任务');
      expect(calls, [
        (FlareServiceAction.moveDown, '任务'),
        (FlareServiceAction.moveDown, '任务'),
      ]);
    },
  );

  testWidgets(
    'screen reader custom actions and reduced motion, including edge arrows',
    (tester) async {
      final calls = <(FlareServiceAction, String)>[];
      Widget manage(List<String> pins) => _host(
        _manage(
          _services(pins: pins),
          onAction: (action, id) => calls.add((action, id)),
        ),
        still: true,
      );
      await tester.pumpWidget(manage(_pins));
      final node = tester.getSemantics(find.text('任务'));
      final actions = {
        for (final id in node.getSemanticsData().customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!.label!: id,
      };
      expect(actions.keys, unorderedEquals(['上移', '下移']));
      final top = tester.getCenter(find.text('钱包')).dy;
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actions['上移'],
      );
      expect(calls, [(FlareServiceAction.moveUp, '任务')]);
      await tester.pumpWidget(manage(['任务', '钱包', '签到', '认证']));
      expect(tester.getCenter(find.text('任务')).dy, top);
      expect(
        tester
            .getSemantics(find.text('任务'))
            .getSemanticsData()
            .customSemanticsActionIds,
        [actions['下移']],
      );
    },
  );

  testWidgets('English, large text, busy and error preserve labels and rows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _manage(_services(), busy: true, error: 'Try again'),
        width: 320,
        scale: 2,
        english: true,
      ),
    );
    expect(find.text('Pinned 4/4'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(
      tester.getSemantics(_button('Unpin 钱包')),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );
    expect(find.text('Other services'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
