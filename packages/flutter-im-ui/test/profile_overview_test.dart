import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

// The wide 我 pane's 个人资料 (M18): a 112 avatar beside the name, the Flare
// ID and 编辑资料, then 个人信息 with the signature row. Each key acts only
// when the host handles it.

const _user = FlareUserProfile(
  id: 'u_lin',
  name: '林夏',
  signature: '保持好奇',
  flareId: 'linxia',
);

const _app = FlareAppStrings.zhCN;

Future<void> _pump(WidgetTester tester, FlareProfileOverview overview) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: overview)),
      ),
    );

void main() {
  testWidgets('the overview shows the identity and raises edit and signature', (
    tester,
  ) async {
    final events = <String>[];
    await _pump(
      tester,
      FlareProfileOverview(
        user: _user,
        onEdit: () => events.add('edit'),
        onSignature: () => events.add('signature'),
      ),
    );
    expect(
      tester.widget<FlareAvatar>(find.byType(FlareAvatar)).size,
      FlareProfileOverview.avatarSize,
    );
    expect(find.text('Flare ID · linxia'), findsOneWidget);
    expect(find.text('u_lin'), findsNothing);
    expect(find.text(_app.mePersonalInfo), findsOneWidget);
    expect(find.text('保持好奇'), findsOneWidget);

    await tester.tap(find.widgetWithText(FlareButton, _app.meEditProfile));
    await tester.tap(find.text(_app.profileBio));
    expect(events, ['edit', 'signature']);
  });

  testWidgets('without callbacks there is no edit key', (tester) async {
    await _pump(tester, const FlareProfileOverview(user: _user));
    expect(find.byType(FlareButton), findsNothing);
    expect(find.text('林夏'), findsOneWidget);
  });

  test('a tile takes the tone its icon names, violet otherwise', () {
    expect(flareTileTone('person-add'), FlareTileTone.blue);
    // The ＋ panel's task tile.
    expect(flareTileTone('check'), FlareTileTone.blue);
    expect(flareTileTone('people'), FlareTileTone.green);
    expect(flareTileTone('tags'), FlareTileTone.amber);
    expect(flareTileTone('location'), FlareTileTone.red);
    expect(flareTileTone('key'), FlareTileTone.violet);
    expect(flareTileTone(null), FlareTileTone.violet);
  });

  testWidgets(
    'a tile draws a 20 glyph in a row, 24 in a ＋ panel or quick tile',
    (tester) async {
      for (final (size, glyph) in [
        (FlareSizes.componentIconTileSize, FlareSizes.iconSizeMd),
        (FlareSizes.componentActionTileSize, FlareSizes.iconSizeLg),
        (FlareSizes.componentQuickTileSize, FlareSizes.iconSizeLg),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: FlareIconTile(icon: 'image', size: size),
            ),
          ),
        );
        expect(
          tester.getSize(strokeGlyph('image')),
          Size.square(glyph),
          reason: '$size',
        );
      }
    },
  );
}
