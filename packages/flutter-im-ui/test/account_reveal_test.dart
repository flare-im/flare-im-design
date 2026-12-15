import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'account_view_test.dart' show host, page, surface;

void main() {
  testWidgets('X136 a missing verification capability cannot reveal money', (
    tester,
  ) async {
    surface(tester);
    await tester.pumpWidget(host(page(onRevealBalance: null)));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('显示余额'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('¥1,288.66'), findsNothing);
    expect(find.bySemanticsLabel('¥1,288.66'), findsNothing);
  });
  testWidgets('X136 only a fresh approval reveals values, once per tap', (
    tester,
  ) async {
    surface(tester);
    var calls = 0;
    var approval = Completer<FlarePluginViewModel?>();
    FlarePluginViewModel? masked;
    Widget account(String viewer) => host(
      page(
        viewerId: viewer,
        onRevealBalance: (view) {
          calls++;
          masked = view;
          return approval.future;
        },
      ),
    );
    Future<void> request() async {
      approval = Completer();
      await tester.tap(find.bySemanticsLabel('显示余额'));
      await tester.pump();
    }

    void hidden() {
      expect(find.text('¥1,288.66'), findsNothing);
      expect(find.bySemanticsLabel('¥1,288.66'), findsNothing);
    }

    await tester.pumpWidget(account('a'));
    await tester.pumpAndSettle();
    await request();
    await tester.tap(find.bySemanticsLabel('显示余额'), warnIfMissed: false);
    expect(calls, 1);
    hidden();
    approval.complete(null);
    await tester.pumpAndSettle();
    hidden();
    await request();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    approval.complete(masked);
    await tester.pumpAndSettle();
    hidden();
    await request();
    await tester.pumpWidget(account('b'));
    approval.complete(masked);
    await tester.pumpAndSettle();
    hidden();
    await request();
    approval.complete(masked);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('¥1,288.66'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('隐藏余额'));
    await tester.pumpAndSettle();
    hidden();
    await request();
    expect(calls, 5);
    hidden();
    approval.complete(null);
    await tester.pumpAndSettle();
  });
}
