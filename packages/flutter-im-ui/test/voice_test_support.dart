import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

class FakeCapture extends RecordPlatform {
  late final data = StreamController<Uint8List>.broadcast();
  int creates = 0, starts = 0, pauses = 0, resumes = 0, stops = 0, disposes = 0;
  int permissionChecks = 0, permissionRequests = 0;
  bool granted = true;
  Completer<bool>? permission;
  @override
  Future<void> create(String id) async {
    creates++;
  }

  @override
  Future<bool> hasPermission(String id, {bool request = true}) async {
    permissionChecks++;
    if (!request) return granted;
    permissionRequests++;
    return permission == null ? granted : permission!.future;
  }

  @override
  Future<Stream<Uint8List>> startStream(String id, RecordConfig config) async {
    starts++;
    return data.stream;
  }

  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  Future<void> pause(String id) async {
    pauses++;
  }

  @override
  Future<void> resume(String id) async {
    resumes++;
  }

  @override
  Future<String?> stop(String id) async {
    stops++;
    return null;
  }

  @override
  Future<void> dispose(String id) async {
    disposes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Directory> installCapture(FakeCapture capture) async {
  final original = RecordPlatform.instance;
  RecordPlatform.instance = capture;
  final temp = await Directory.systemTemp.createTemp('flare-voice-test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => temp.path,
      );
  addTearDown(() async {
    RecordPlatform.instance = original;
    await capture.data.close();
    if (await temp.exists()) await temp.delete(recursive: true);
  });
  return temp;
}

Future<void> settleIO(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });
  await tester.pump();
}

Future<void> waitFor(
  WidgetTester tester,
  bool Function() done, {
  int tries = 100,
}) async {
  for (var i = 0; i < tries && !done(); i++) {
    await settleIO(tester);
  }
  expect(
    done(),
    isTrue,
    reason: tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .join(' | '),
  );
}
