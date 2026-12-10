import 'dart:ui' as ui;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('protected preview exposes only close and disposes the image', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(2, 2);
    picture.dispose();
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (inner) {
            context = inner;
            return const Scaffold();
          },
        ),
      ),
    );
    var opened = 0;
    ModalRoute<Object?>? route;
    final view = FlareProtectedImageViewer.show(
      context,
      image: image,
      onOpened: () => opened++,
      onRoute: (value) => route = value,
    );
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(route!.isCurrent, isTrue);
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, same(image));
    expect(image.debugDisposed, isFalse);
    final controls = tester.widgetList<FlareIconButton>(
      find.byType(FlareIconButton),
    );
    expect(controls.map((control) => control.icon), ['close']);
    await tester.tap(find.byType(FlareIconButton));
    await tester.pumpAndSettle();
    await view;
    expect(route, isNull);
    expect(find.byType(RawImage), findsNothing);
    expect(image.debugDisposed, isTrue);
  });
}
