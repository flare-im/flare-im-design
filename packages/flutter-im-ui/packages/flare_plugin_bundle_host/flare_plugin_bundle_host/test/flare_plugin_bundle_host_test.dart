import 'dart:async';
import 'dart:convert';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_plugin_bundle_host/flare_plugin_bundle_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();

  tearDown(() {
    FlarePluginBundleBindings.uninstall();
    messenger.setMockMethodCallHandler(FlarePluginBundleBindings.channel, null);
  });

  /// A native host calling the engine through Dart.
  Future<Object?> nativeCall(
    String method,
    Object? arguments, {
    String? channel,
  }) async {
    final reply = Completer<ByteData?>();
    await messenger.handlePlatformMessage(
      channel ?? FlarePluginBundleBindings.channel.name,
      codec.encodeMethodCall(MethodCall(method, arguments)),
      reply.complete,
    );
    return codec.decodeEnvelope((await reply.future)!);
  }

  group('open request', () {
    test('a flow entry keeps its binding at the top level', () {
      const request = FlarePluginBundleOpenRequest(
        pluginId: 'example.provider',
        contributionId: 'example.provider.entry',
        arguments: {
          'flowId': 'journey',
          'input': {'item': 7},
        },
        flowId: 'journey',
      );
      expect(request.toJson()['flowId'], 'journey');
      expect(request.toJson()['presentation'], 'page');
      expect(request.copyWith(locale: 'en-US').flowId, 'journey');
      expect(
        jsonDecode(
          flarePluginBundleCreationParams(
                request,
                dark: false,
                navigable: true,
                resizable: false,
              )['request']!
              as String,
        ),
        request.toJson(),
      );
    });
    test(
      'carries the conversation only with an id, the route only when set',
      () {
        const request = FlarePluginBundleOpenRequest(
          pluginId: 'acme.task',
          contributionId: 'task.page.dashboard',
          route: ' ',
          arguments: {'filter': 'mine'},
          conversationId: 'c1',
          conversationType: 'group',
          locale: 'zh-CN',
        );
        expect(request.toJson(), {
          'pluginId': 'acme.task',
          'contributionId': 'task.page.dashboard',
          'arguments': {'filter': 'mine'},
          'presentation': 'page',
          'conversation': {'id': 'c1', 'type': 'group'},
          'locale': 'zh-CN',
        });
        const bare = FlarePluginBundleOpenRequest(
          pluginId: 'acme.task',
          contributionId: 'task.form',
          route: '/new',
          presentation: FlarePluginBundlePresentation.composerForm,
          conversationId: '',
        );
        expect(bare.toJson(), {
          'pluginId': 'acme.task',
          'contributionId': 'task.form',
          'route': '/new',
          'arguments': <String, Object?>{},
          'presentation': 'composerForm',
          'locale': '',
        });
        expect(
          const FlarePluginBundleOpenRequest(
            pluginId: 'p',
            contributionId: 'c',
            conversationId: 'c1',
          ).toJson()['conversation'],
          {'id': 'c1', 'type': 'single'},
        );
      },
    );

    test('a locale change keeps the page, anything else opens another', () {
      const request = FlarePluginBundleOpenRequest(
        pluginId: 'p',
        contributionId: 'c',
        locale: 'zh-CN',
      );
      expect(request.copyWith(locale: 'en').identity, request.identity);
      expect(request.copyWith(locale: 'en'), isNot(request));
      expect(request.copyWith(route: '/b').identity, isNot(request.identity));
    });

    test('creation params name the native copy by the locale', () {
      const zh = FlarePluginBundleOpenRequest(
        pluginId: 'p',
        contributionId: 'c',
        locale: 'zh-Hans',
      );
      final params = flarePluginBundleCreationParams(
        zh,
        dark: true,
        navigable: true,
        resizable: false,
      );
      expect(jsonDecode(params['request']! as String), zh.toJson());
      expect(params['dark'], isTrue);
      expect(params['english'], isFalse);
      expect(params['navigable'], isTrue);
      expect(params['resizable'], isFalse);
      expect(
        flarePluginBundleCreationParams(
          zh.copyWith(locale: 'en-US'),
          dark: false,
          navigable: false,
          resizable: true,
        )['english'],
        isTrue,
      );
    });
  });

  group('host requests', () {
    test('navigation names a page or a bundle route, never both', () {
      expect(
        FlarePluginBundleNavigation.of({
          'pluginId': 'acme.target',
          'page': 'acme.target.detail',
          'arguments': {'id': 1},
        }),
        const FlarePluginBundlePageTarget(
          'acme.target.detail',
          pluginId: 'acme.target',
          arguments: {'id': 1},
        ),
      );
      expect(
        FlarePluginBundleNavigation.of({'bundleRoute': '/stats'}),
        const FlarePluginBundleRouteTarget('/stats'),
      );
      expect(
        FlarePluginBundleNavigation.of({'page': 'a', 'bundleRoute': '/b'}),
        isNull,
      );
      expect(FlarePluginBundleNavigation.of({'page': ' '}), isNull);
      expect(
        FlarePluginBundleNavigation.of({'page': 'acme.target.detail'}),
        isNull,
      );
      expect(FlarePluginBundleNavigation.of(const {}), isNull);
    });

    test('confirm copy is bounded and needs a title', () {
      final ask = FlarePluginBundleConfirm.of({
        'title': 'T' * 80,
        'message': 'M' * 600,
        'confirmLabel': 'L' * 20,
      })!;
      expect(ask.title.length, 64);
      expect(ask.message!.length, 512);
      expect(ask.confirmLabel!.length, 16);
      expect(FlarePluginBundleConfirm.of({'title': '  '}), isNull);
      expect(FlarePluginBundleConfirm.of({'message': 'm'}), isNull);
    });

    test('external links are https with a host and no credentials', () {
      expect(
        flarePluginBundleExternalUrl('https://help.example.com/a?b=1'),
        Uri.parse('https://help.example.com/a?b=1'),
      );
      for (final url in [
        'http://example.com',
        'javascript:alert(1)',
        'https://user:pass@example.com',
        'https:///path',
        'flare-plugin://abc/index.html',
        'https://example.com/${'a' * 2048}',
        42,
        null,
      ]) {
        expect(flarePluginBundleExternalUrl(url), isNull, reason: '$url');
      }
    });

    test('answers are a result object or an error code', () {
      expect(flarePluginBundleHostAnswer(), {'result': '{}'});
      expect(flarePluginBundleHostAnswer(result: {'confirmed': true}), {
        'result': '{"confirmed":true}',
      });
      expect(flarePluginBundleHostAnswer(error: 'cancelled'), {
        'error': 'cancelled',
      });
    });

    test('toast kinds map to the kit toast', () {
      expect(
        flarePluginBundleToastVariant('success'),
        FlareToastVariant.success,
      );
      expect(flarePluginBundleToastVariant('error'), FlareToastVariant.error);
      expect(
        flarePluginBundleToastVariant('warning'),
        FlareToastVariant.warning,
      );
      expect(flarePluginBundleToastVariant(null), FlareToastVariant.info);
    });

    test('every bridge error code has words in both languages', () {
      const codes = [
        'invalid_envelope',
        'unsupported_bridge',
        'not_ready',
        'method_not_found',
        'invalid_params',
        'payload_too_large',
        'permission_denied',
        'rate_limited',
        'cancelled',
        'gesture_required',
        'quota_exceeded',
        'not_found',
        'unavailable',
        'timeout',
        'operation_failed',
        'revoked',
      ];
      for (final strings in [const FlareStrings(), flareStringsEnglish]) {
        final internal = flarePluginBridgeErrorText('internal', strings);
        final words = {
          for (final code in codes) flarePluginBridgeErrorText(code, strings),
        };
        expect(words.length, codes.length);
        expect(words, isNot(contains(internal)));
        expect(
          flarePluginBridgeErrorText('plugin.bridge.permissionDenied', strings),
          flarePluginBridgeErrorText('permission_denied', strings),
        );
      }
    });
  });

  ({List<String> channels, List<bool> visibility}) platformViews() {
    final channels = <String>[];
    final visibility = <bool>[];
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
      for (final name in channels) {
        messenger.setMockMethodCallHandler(MethodChannel(name), null);
      }
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'resize') {
        final args = call.arguments as Map;
        return {'width': args['width'], 'height': args['height']};
      }
      if (call.method != 'create') return null;
      final id = (call.arguments as Map)['id'];
      final channel = '$flarePluginBundleViewType/view_$id';
      channels.add(channel);
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (call.method == 'attach') return {'state': 'ready'};
        if (call.method == 'setVisible') {
          visibility.add(call.arguments['visible'] as bool);
        }
        return null;
      });
      return 0;
    });
    return (channels: channels, visibility: visibility);
  }

  testWidgets('host forwards page navigation and restores bundle visibility', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final (:channels, :visibility) = platformViews();
    final navigator = GlobalKey<NavigatorState>();
    FlarePluginBundleNavigation? target;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: FlarePluginBundleHost(
          request: const FlarePluginBundleOpenRequest(
            pluginId: 'acme.source',
            contributionId: 'acme.source.entry',
          ),
          title: 'Example',
          onNavigate: (value) {
            target = value;
            unawaited(
              navigator.currentState!.push<void>(
                PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => const SizedBox.shrink(),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              ),
            );
            return true;
          },
          onFallback: (reason) => fail(reason),
          onClose: (_) {},
        ),
      ),
    );
    await tester.pump();
    final channel = channels.single;
    final reply = await nativeCall('hostRequest', {
      'method': 'ui.navigate',
      'params': '{"pluginId":"acme.target","page":"acme.target.detail"}',
    }, channel: channel);
    expect(reply, {'result': '{}'});
    expect(
      target,
      const FlarePluginBundlePageTarget(
        'acme.target.detail',
        pluginId: 'acme.target',
      ),
    );
    await tester.pumpAndSettle();
    expect(visibility, [false]);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(visibility, [false, true]);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'offline bundle waits to open and resumes the same page after reconnect',
    (tester) async {
      final (:channels, :visibility) = platformViews();
      var reconnects = 0;
      var closes = 0;
      Future<void> show({required bool offline}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: FlarePluginBundleHost(
              request: const FlarePluginBundleOpenRequest(
                pluginId: 'acme.source',
                contributionId: 'acme.source.entry',
              ),
              title: 'Example',
              offline: offline,
              onReconnect: () => reconnects++,
              onNavigate: (_) => fail('offline navigation'),
              onFallback: (reason) => fail(reason),
              onClose: (_) => closes++,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(offline: true);
      expect(find.text('Example'), findsOneWidget);
      await tester.tap(find.text(const FlareStrings().connectionRetry));
      await tester.pumpAndSettle();
      expect(reconnects, 1);
      expect(channels, isEmpty);
      await show(offline: false);
      final channel = channels.single;
      expect(find.byType(AndroidView), findsOneWidget);
      await show(offline: true);
      expect(find.byKey(FlarePluginPage.offlineKey), findsOneWidget);
      expect(find.byType(AndroidView), findsNothing);
      expect(find.byType(AndroidView, skipOffstage: false), findsOneWidget);
      expect(visibility, [false]);
      const params = '{"page":"acme.target.detail","title":"Confirm?"}';
      for (final method in ['ui.navigate', 'ui.confirm']) {
        final reply = await nativeCall('hostRequest', {
          'method': method,
          'params': params,
        }, channel: channel);
        expect(reply, {'error': 'unavailable'});
      }
      expect(
        await nativeCall('navigate', {'params': params}, channel: channel),
        isFalse,
      );
      await show(offline: false);
      expect(channels, [channel]);
      expect(visibility, [false, true]);
      expect(find.byType(AndroidView), findsOneWidget);
      await show(offline: true);
      await nativeCall('close', {}, channel: channel);
      expect(closes, 1);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'gentle top update banner shows when ready without remounting view and invokes onRefreshUpdate on tap',
    (tester) async {
      final (:channels, :visibility) = platformViews();
      var refreshed = 0;
      Future<void> show({required bool updateAvailable}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: FlarePluginBundleHost(
              request: const FlarePluginBundleOpenRequest(
                pluginId: 'acme.source',
                contributionId: 'acme.source.entry',
              ),
              title: 'Example',
              updateAvailable: updateAvailable,
              onRefreshUpdate: () => refreshed++,
              onFallback: (reason) => fail(reason),
              onClose: (_) => fail('unexpected close'),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(updateAvailable: false);
      expect(channels, hasLength(1));
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsNothing,
      );
      await show(updateAvailable: true);
      // Toggling the banner must keep the live platform view mounted.
      expect(channels, hasLength(1));
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('flare_plugin_bundle_update_refresh')),
      );
      await tester.pumpAndSettle();
      expect(refreshed, 1);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'native updateReady event shows top banner without remounting and clears on reload or conversation switch',
    (tester) async {
      final (:channels, :visibility) = platformViews();
      final calls = <String>[];
      Future<void> show({required String conversationId}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: FlarePluginBundleHost(
              request: FlarePluginBundleOpenRequest(
                pluginId: 'acme.source',
                contributionId: 'acme.source.entry',
                conversationId: conversationId,
              ),
              title: 'Example',
              onFallback: (reason) => fail(reason),
              onClose: (_) => fail('unexpected close'),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(conversationId: 'conv-1');
      expect(channels, hasLength(1));
      final channel1 = channels.first;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel1),
        (call) async {
          calls.add('${call.method}@1');
          if (call.method == 'attach') return {'state': 'ready'};
          return null;
        },
      );
      await nativeCall('updateReady', null, channel: channel1);
      await tester.pumpAndSettle();
      expect(channels, hasLength(1));
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsOneWidget,
      );

      // Tapping Refresh without custom callback clears banner and triggers reload on active view.
      await tester.tap(
        find.byKey(const ValueKey('flare_plugin_bundle_update_refresh')),
      );
      await tester.pump();
      expect(calls, contains('reload@1'));
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsNothing,
      );

      // Raise updateReady again after ready, then switch conversation: old view detaches and banner clears.
      await nativeCall('state', {'state': 'ready'}, channel: channel1);
      await tester.pump();
      await nativeCall('updateReady', null, channel: channel1);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsOneWidget,
      );
      await show(conversationId: 'conv-2');
      expect(channels, hasLength(2));
      expect(
        find.byKey(const ValueKey('flare_plugin_bundle_update_banner')),
        findsNothing,
      );
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'offline bundle detail follows chat connectivity while open',
    (tester) async {
      final (:channels, :visibility) = platformViews();
      final online = ValueNotifier(true);
      addTearDown(online.dispose);
      const anchor = ValueKey('card');
      await tester.pumpWidget(
        const MaterialApp(home: SizedBox.shrink(key: anchor)),
      );
      final result = FlarePluginBundleSheet.show(
        tester.element(find.byKey(anchor)),
        request: const FlarePluginBundleOpenRequest(
          pluginId: 'acme.source',
          contributionId: 'acme.source.card',
          presentation: FlarePluginBundlePresentation.detail,
        ),
        title: 'Detail',
        online: online,
        onFallback: (reason) => fail(reason),
      );
      await tester.pumpAndSettle();
      final channel = channels.single;
      online.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(AndroidView), findsNothing);
      expect(
        find.text(const FlareStrings().pluginViewAvailableOnline),
        findsOneWidget,
      );
      online.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(AndroidView), findsOneWidget);
      expect(channels, [channel]);
      expect(visibility, [false, true]);
      await nativeCall('close', {}, channel: channel);
      await tester.pumpAndSettle();
      expect((await result).fellBack, isFalse);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  group('engine bindings', () {
    test('refusal reasons come out of the SDK error text', () {
      expect(
        flarePluginBundleFailureReason(
          StateError('sdk.plugin_bundle.not_offered: no bundle'),
        ),
        'not_offered',
      );
      expect(
        flarePluginBundleFailureReason(PlatformException(code: 'unsupported')),
        'unsupported',
      );
      expect(flarePluginBundleFailureReason(Exception('boom')), 'unavailable');
      expect(flarePluginBundleFailureReason(null), 'unavailable');
    });

    test('a native engine call runs the installed engine', () async {
      final calls = <(String, Map<String, Object?>)>[];
      FlarePluginBundleBindings.install((route, payload) async {
        calls.add((route, payload));
        return {'envelope': '{"id":"1"}'};
      });
      final answer = await nativeCall('engine', {
        'route': 'plugin_bundle_bridge',
        'payload': jsonEncode({'sessionId': 's', 'envelope': '{}'}),
      });
      expect(jsonDecode(answer! as String), {'envelope': '{"id":"1"}'});
      expect(calls.single.$1, 'plugin_bundle_bridge');
      expect(calls.single.$2, {'sessionId': 's', 'envelope': '{}'});
    });

    test('refusals reach the native host as their reason', () async {
      FlarePluginBundleBindings.install(
        (route, payload) async =>
            throw StateError('sdk.plugin_bundle.not_offered'),
      );
      await expectLater(
        nativeCall('engine', {
          'route': 'plugin_bundle_open',
          'payload': '{"pluginId":"p"}',
        }),
        throwsA(
          isA<PlatformException>().having((e) => e.code, 'code', 'not_offered'),
        ),
      );
    });

    test('only the bundle routes and object payloads are run', () async {
      var ran = false;
      FlarePluginBundleBindings.install((route, payload) async {
        ran = true;
        return const {};
      });
      for (final args in [
        {'route': 'plugin_ui_invoke', 'payload': '{}'},
        {'route': 'plugin_bundle_open', 'payload': '[1]'},
        {'route': 'plugin_bundle_open', 'payload': 'not json'},
        {'route': 'plugin_bundle_open'},
      ]) {
        await expectLater(
          nativeCall('engine', args),
          throwsA(
            isA<PlatformException>().having(
              (e) => e.code,
              'code',
              'invalid_request',
            ),
          ),
        );
      }
      expect(ran, isFalse);
    });

    test('without an engine every call is unavailable', () async {
      FlarePluginBundleBindings.install((route, payload) async => const {});
      FlarePluginBundleBindings.uninstall();
      expect(FlarePluginBundleBindings.installed, isFalse);
      await expectLater(
        FlarePluginBundleBindings.handle(
          const MethodCall('engine', {
            'route': 'plugin_bundle_close',
            'payload': '{"sessionId":"s"}',
          }),
        ),
        throwsA(
          isA<PlatformException>().having((e) => e.code, 'code', 'unavailable'),
        ),
      );
      expect(await FlarePluginBundleBindings.prefetch(), 0);
    });

    test('prefetch asks for Wi-Fi and idle and reads the count', () async {
      Map<String, Object?>? sent;
      FlarePluginBundleBindings.install((route, payload) async {
        expect(route, 'plugin_bundle_prefetch');
        sent = payload;
        return {'fetched': 2};
      });
      expect(await FlarePluginBundleBindings.prefetch(), 2);
      expect(sent, {'wifi': true, 'idle': true});
    });
  });

  group('native host', () {
    test('the runtime profile is what the native host reports', () async {
      messenger.setMockMethodCallHandler(FlarePluginBundleBindings.channel, (
        call,
      ) async {
        if (call.method == 'runtime') {
          return '{"bridge":1,"engine":"webview","engineMajor":128}';
        }
        return null;
      });
      expect(await FlarePluginBundleRuntime.profile(), {
        'bridge': 1,
        'engine': 'webview',
        'engineMajor': 128,
      });
    });

    test('no native host, or below the floor, reports no runtime', () async {
      expect(await FlarePluginBundleRuntime.profile(), isNull);
      messenger.setMockMethodCallHandler(
        FlarePluginBundleBindings.channel,
        (call) async => null,
      );
      expect(await FlarePluginBundleRuntime.profile(), isNull);
      expect(await FlarePluginBundleRuntime.unmeteredNetwork(), isFalse);
    });

    test('engine events go to the native host as JSON text', () async {
      Object? sent;
      messenger.setMockMethodCallHandler(FlarePluginBundleBindings.channel, (
        call,
      ) async {
        if (call.method != 'event') return null;
        sent = (call.arguments as Map)['payload'];
        return true;
      });
      final payload = {'sessionId': 's1', 'close': 'withdrawn'};
      expect(await FlarePluginBundleEvents.dispatch(payload), isTrue);
      expect(jsonDecode(sent! as String), payload);
      expect(await FlarePluginBundleEvents.dispatch({'close': 'x'}), isFalse);
      expect(await FlarePluginBundleEvents.dispatch('nope'), isFalse);
    });

    test('a resumed journey event reaches the native bundle unchanged', () async {
      const envelope =
          '{"bridge":1,"type":"event","event":"flow.result","payload":{"status":"cancelled"}}';
      Object? forwarded;
      messenger.setMockMethodCallHandler(FlarePluginBundleBindings.channel, (
        call,
      ) async {
        if (call.method != 'event') return null;
        forwarded = jsonDecode((call.arguments as Map)['payload'] as String);
        return true;
      });
      expect(
        await FlarePluginBundleEvents.dispatch({
          'sessionId': 'resumed-caller',
          'envelope': envelope,
        }),
        isTrue,
      );
      expect(forwarded, {'sessionId': 'resumed-caller', 'envelope': envelope});
    });

    test('bundle storage follows the signed-in user', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(FlarePluginBundleBindings.channel, (
        call,
      ) async {
        calls.add(call);
        return true;
      });
      expect(await FlarePluginBundleStorage.signedIn('prod|0|1001'), isTrue);
      expect(await FlarePluginBundleStorage.signedIn(''), isFalse);
      expect(await FlarePluginBundleStorage.signedOut(), isTrue);
      expect(calls.map((call) => call.method), ['signedIn', 'signedOut']);
      expect(calls.first.arguments, {'scope': 'prod|0|1001'});
    });

    test('without a native host bundle storage is a no-op', () async {
      expect(await FlarePluginBundleStorage.signedIn('prod|0|1001'), isFalse);
      expect(await FlarePluginBundleStorage.signedOut(), isFalse);
    });
  });

  testWidgets('falls back at once where no native host runs', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    String? reason;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FlarePluginBundleHost(
          request: const FlarePluginBundleOpenRequest(
            pluginId: 'p',
            contributionId: 'c',
            presentation: FlarePluginBundlePresentation.detail,
          ),
          title: 'Tasks',
          onFallback: (value) => reason = value,
          onClose: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(reason, 'unsupported');
    debugDefaultTargetPlatformOverride = null;
  });

  test('a sheet bundle opens at 480 and resizes within 1 to 720', () {
    expect(FlarePluginBundleSheet.initialHeight, 480);
    expect(FlarePluginBundleSheet.heightOf(320), 320);
    expect(
      FlarePluginBundleSheet.heightOf(5000),
      FlarePluginBundleSheet.maxHeight,
    );
    expect(FlarePluginBundleSheet.heightOf(0), 1);
  });
}
