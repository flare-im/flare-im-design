import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// §4.1: the "+" panel opens at once; while the plugin items load, a row of
// skeleton squares holds their place.
Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.topCenter, child: child),
  ),
);

void main() {
  testWidgets('reduce motion finishes a newly loaded tile without replay', (
    tester,
  ) async {
    Widget host(bool loaded) => _host(
      FlareComposerActionPanel(
        actions: [
          const FlareComposerAction(id: 'file', icon: 'file'),
          if (loaded)
            const FlareComposerAction(id: 'poll', icon: 'vote', label: 'Poll'),
        ],
      ),
    );
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    double alpha() => tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.text('Poll'),
            matching: find.byType(FadeTransition),
          ),
        )
        .first
        .opacity
        .value;
    expect(alpha(), 0);
    await tester.pump(FlareMotion.fast ~/ 2);
    expect(alpha(), inExclusiveRange(0, 1));
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    await tester.pump();
    expect(alpha(), 1);
    platform.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    expect(alpha(), 1);
  });

  testWidgets('loading adds one row of skeleton squares after the tiles', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const FlareComposerActionPanel(
          formFactor: FlareComposerPanelFormFactor.desktop,
          loading: true,
        ),
      ),
    );
    expect(find.byKey(FlareComposerActionPanel.skeletonKey), findsNWidgets(4));
    expect(
      find.byWidgetPredicate(
        (w) => w is FlareSkeleton && w.variant == FlareSkeletonVariant.tile,
      ),
      findsNWidgets(4),
    );
    expect(
      tester.getSize(find.byKey(FlareComposerActionPanel.skeletonKey).first),
      const Size.square(FlareSizes.componentActionTileSize),
    );
    expect(
      find.descendant(
        of: find.byType(FlareComposerActionPanel),
        matching: find.byType(InkWell),
      ),
      findsNWidgets(FlareComposerActionPanel.defaultActions.length),
    );
    expect(find.bySemanticsLabel('加载中'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the squares go once the items arrive', (tester) async {
    await tester.pumpWidget(
      _host(
        const FlareComposerActionPanel(
          formFactor: FlareComposerPanelFormFactor.desktop,
        ),
      ),
    );
    expect(find.byKey(FlareComposerActionPanel.skeletonKey), findsNothing);
  });
}
