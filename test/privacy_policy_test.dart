import 'package:cognitive_simulator/app.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/storage_service.dart';
import 'package:cognitive_simulator/views/privacy_policy_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemStorage extends StorageService {
  SaveData _data;
  _MemStorage(this._data);

  @override
  Future<SaveData> load() async => _data;

  @override
  Future<void> save(SaveData data) async => _data = data;
}

void main() {
  late String bundledPrivacyHtml;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    bundledPrivacyHtml = await rootBundle.loadString(kLocalPrivacyPolicyAsset);
  });

  tearDown(() {
    PrivacyPolicyView.testWebViewBuilder = null;
  });

  test(
      'PrivacyPolicyBridge handles openwindow, close, ready and rejects bad payloads',
      () {
    final opened = <String>[];
    var closed = 0;
    final bridge = PrivacyPolicyBridge(
      onOpenExternal: (url) async {
        opened.add(url);
        return true;
      },
      onClose: () => closed++,
    );

    expect(bridge.dispatch('ready', '{}'), isTrue);
    expect(
      bridge.dispatch(
        'openwindow',
        '{"url":"https://CognitiveSimulator.github.io/CognitiveSimulator/support.html"}',
      ),
      isTrue,
    );
    expect(
      bridge.dispatch(
        ' OpenWindow ',
        '{"url":"mailto:support@cognitivesimulator.com?subject=Privacy"}',
      ),
      isTrue,
    );
    expect(
      bridge.dispatch('openwindow', '{"url":"http://example.com/terms"}'),
      isTrue,
    );
    expect(opened, [
      'https://CognitiveSimulator.github.io/CognitiveSimulator/support.html',
      'mailto:support@cognitivesimulator.com?subject=Privacy',
      'http://example.com/terms',
    ]);

    expect(bridge.dispatch('openwindow', '{"url":""}'), isFalse);
    expect(bridge.dispatch('openwindow', '{"url":123}'), isFalse);
    expect(bridge.dispatch('openwindow', '{}'), isFalse);
    expect(
        bridge.dispatch('openwindow', '{"url":"javascript:alert(1)"}'), isFalse);
    expect(
        bridge.dispatch('openwindow', '{"url":"file:///etc/passwd"}'), isFalse);
    expect(
        bridge.dispatch('openwindow', '{"url":"mailto:not-an-email"}'), isFalse);
    expect(bridge.dispatch('openwindow', 'not-json'), isFalse);
    expect(bridge.dispatch('openwindow', '[]'), isFalse);
    expect(bridge.dispatch('unknown', '{}'), isFalse);
    expect(bridge.dispatch('openwindow', '{"url":"${'a' * 4100}"}'), isFalse);

    expect(bridge.dispatch('close', '{}'), isTrue);
    expect(closed, 1);
  });

  test('bundled local privacy policy asset loads cleanly', () {
    expect(bundledPrivacyHtml, contains('Privacy Policy'));
    expect(bundledPrivacyHtml, contains('com.cognitivesimulator.app'));
    expect(bundledPrivacyHtml, contains('openwindow'));
  });

  testWidgets('prioritizes remote URL and stays remote on success',
      (tester) async {
    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          loadLocalHtml: () async => bundledPrivacyHtml,
          onClose: () {},
        ),
      ),
    );

    expect(captured.startWithRemote, isTrue);
    expect(captured.remoteUrl, kDefaultRemotePrivacyPolicyUrl);
    expect(captured.currentSource(), PrivacyPolicySource.remote);
    expect(captured.isLoading(), isTrue);

    captured.simulateRemoteLoaded();
    await tester.pump();

    expect(captured.currentSource(), PrivacyPolicySource.remote);
    expect(captured.isLoading(), isFalse);
    expect(captured.loadedLocalHtml(), isNull);
  });

  testWidgets('falls back to bundled local asset on HTTP 404', (tester) async {
    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          onClose: () {},
        ),
      ),
    );

    expect(captured.currentSource(), PrivacyPolicySource.remote);
    await tester.runAsync(() => captured.simulateHttpError(404));
    await tester.pump();

    expect(captured.currentSource(), PrivacyPolicySource.local);
    expect(captured.isLoading(), isFalse);
    expect(captured.loadedLocalHtml(), contains('Privacy Policy'));
    expect(captured.loadedLocalHtml(), contains('com.cognitivesimulator.app'));
  });

  testWidgets('falls back to local privacy policy on network load error',
      (tester) async {
    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          loadLocalHtml: () async => bundledPrivacyHtml,
          onClose: () {},
        ),
      ),
    );

    expect(captured.currentSource(), PrivacyPolicySource.remote);
    await captured.simulateLoadError();
    await tester.pump();

    expect(captured.currentSource(), PrivacyPolicySource.local);
    expect(captured.isLoading(), isFalse);
    expect(captured.loadedLocalHtml(), contains('Privacy Policy'));
  });

  testWidgets('falls back to local privacy policy on remote timeout',
      (tester) async {
    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          remoteTimeout: const Duration(seconds: 3),
          loadLocalHtml: () async => bundledPrivacyHtml,
          onClose: () {},
        ),
      ),
    );

    expect(captured.currentSource(), PrivacyPolicySource.remote);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(captured.currentSource(), PrivacyPolicySource.local);
    expect(captured.isLoading(), isFalse);
    expect(captured.loadedLocalHtml(), contains('Privacy Policy'));
  });

  testWidgets('uses local privacy policy directly when remote URL is invalid',
      (tester) async {
    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          remoteUrl: '',
          loadLocalHtml: () async => bundledPrivacyHtml,
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(captured.startWithRemote, isFalse);
    expect(captured.currentSource(), PrivacyPolicySource.local);
    expect(captured.isLoading(), isFalse);
    expect(captured.loadedLocalHtml(), contains('Privacy Policy'));
  });

  testWidgets(
      'supports openwindow and close bridge messages inside PrivacyPolicyView',
      (tester) async {
    late PrivacyPolicyTestHooks captured;
    final opened = <String>[];
    var closed = false;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyPolicyView(
          loadLocalHtml: () async => bundledPrivacyHtml,
          openExternalUrl: (url) async {
            opened.add(url);
            return true;
          },
          onClose: () => closed = true,
        ),
      ),
    );

    expect(
      captured.dispatchBridge(
        'openwindow',
        '{"url":"https://policies.google.com/technologies/partner-sites"}',
      ),
      isTrue,
    );
    expect(opened, ['https://policies.google.com/technologies/partner-sites']);

    expect(captured.dispatchBridge('close', '{}'), isTrue);
    expect(closed, isTrue);
  });

  testWidgets('Settings sheet opens Privacy Policy WebView and returns on close',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late PrivacyPolicyTestHooks captured;
    PrivacyPolicyView.testWebViewBuilder = (hooks) {
      captured = hooks;
      return const SizedBox(key: Key('fake-privacy-webview'));
    };

    final initData = SaveData(
      profileSet: true,
      settings: const AppSettings(
        sound: false,
        haptics: false,
        reduceMotion: true,
      ),
    );
    final ctrl = AppController(storage: _MemStorage(initData), initial: initData);

    await tester.pumpWidget(
      CognitiveSimulatorApp(
        controller: ctrl,
        feedback: FeedbackService(),
        skipBoot: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dock-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet-settings')), findsOneWidget);

    final privacyBtn = find.byKey(const Key('btn-privacy-policy'));
    await tester.ensureVisible(privacyBtn);
    await tester.pumpAndSettle();
    await tester.tap(privacyBtn);
    await tester.pump();

    expect(find.byKey(const Key('view-privacy-policy')), findsOneWidget);
    expect(captured.remoteUrl, kDefaultRemotePrivacyPolicyUrl);
    captured.simulateRemoteLoaded();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn-privacy-close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('view-privacy-policy')), findsNothing);
    expect(find.byKey(const Key('sheet-settings')), findsOneWidget);
  });
}
