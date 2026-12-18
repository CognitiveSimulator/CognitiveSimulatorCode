import 'package:cognitive_simulator/modules/floating_bubble/floating_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const url = 'https://demo.example.com/activity.html';
  final config = FloatingBubbleConfig(
      bubbleUrl: 'https://demo.example.com/bubble.html',
      contentHost: 'demo.example.com');
  final m = FloatingBubbleManager.instance;
  bool send(String action, [String raw = '{}']) =>
      m.dispatch(action, raw, content: false);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    m.dispose();
    FloatingBubbleHost.testBrowser = null;
  });
  test('default bubble can open the sibling activity page', () {
    final settings = FloatingBubbleConfig();
    final activity = Uri.parse(settings.bubbleUrl).resolve('activity.html');
    expect(settings.allows(activity.toString(), content: true), isTrue);
  });

  bool sendContent(String action, [String raw = '{}']) {
    m.attachContentForTest(url);
    return m.dispatch(action, raw, content: true);
  }

  test('paper wings bridge on content', () {
    m.initialize(config);
    send('ready');
    send('show');
    expect(sendContent('facebook_config', '{"enabled":false}'), isTrue);
    expect(sendContent('maximize'), isTrue);
    expect(sendContent('minimize'), isTrue);
    expect(sendContent('openwindow', '{"url":"https://example.com/privacy"}'),
        isTrue);
    expect(
        sendContent('openwindow',
            '{"url":"mailto:support@cognitivesimulator.com?subject=Support"}'),
        isTrue);
    expect(sendContent('openwindow', '{"url":"mailto:not-an-email"}'), isFalse);
    expect(sendContent('ActivityPageView', '{"value":2}'), isTrue);
    expect(sendContent('openwindow', '{"url":"javascript:alert(1)"}'), isFalse);
    expect(
        sendContent('facebook_config', '{"enabled":true,"extra":1}'), isTrue);
    m.closeWindow();
  });

  test('strict navigation and bridge', () {
    expect(config.allows(url, content: true), isTrue);
    expect(config.allowsBridge(url, content: true), isTrue);
    expect(
        config.allowsBridge('https://other.example.org/landing', content: true),
        isTrue);
    expect(
        config.allowsBridge('http://15.197.252.203:8080/page', content: true),
        isTrue);
    expect(config.allowsBridge(config.bubbleUrl, content: false), isTrue);
    expect(config.allowsBridge('https://other.example.org/', content: false),
        isFalse);
    for (final allowed in [
      'http://15.197.252.203:8080/page#section',
      'https://other.example.org/landing'
    ]) {
      expect(config.allows(allowed, content: true), isTrue);
    }
    for (final bad in ['file:///activity.html', 'javascript:alert(1)', '']) {
      expect(config.allows(bad, content: true), isFalse);
    }
    m.initialize(config);
    expect(send('show'), isFalse);
    send('ready');
    expect(send('setSize', '{"width":400,"height":80}'), isFalse);
    expect(send('setBadge', '{"count":-1}'), isFalse);
    expect(send('notify', '[]'), isFalse);
    expect(send('show', '{'), isFalse);
    expect(send('eval'), isFalse);
    expect(send('show', '{"enabled":true}'), isFalse);
    expect(send('show'), isTrue);
    expect(send('openactivity', '{"url":"$url"}'), isFalse);
    expect(send('OpenActivity', '{"url":"$url"}'), isFalse);
  });
  test('only explicit auto opens without a tap after ready', () {
    const auto = '{"url":"$url","auto":true}';
    m.initialize(config);
    expect(send('facebook_config', '{"enabled":false}'), isTrue);
    expect(send('openactivity', auto), isFalse);
    send('ready');
    send('show');
    expect(send('openactivity', '{"url":"$url","auto":false}'), isFalse);
    expect(send('openactivity', '{"url":"$url","auto":"true"}'), isFalse);
    expect(send('openactivity', '{"url":"file:///x","auto":true}'), isFalse);
    expect(
        send('openactivity',
            '{"url":"$url","auto":true,"width":120,"height":300}'),
        isFalse);
    m.suspend();
    expect(send('openactivity', auto), isFalse);
    m.resume();
    expect(send('openactivity', auto), isTrue);
    expect(m.state, BubbleState.expanded);
    expect(send('openactivity', auto), isFalse);
    m.closeWindow();
    expect(send('openactivity', '{"url":"$url"}'), isFalse);
  });

  testWidgets('auto open survives an app permission dialog', (t) async {
    FloatingBubbleHost.testBrowser =
        (content) => SizedBox(key: ValueKey(content));
    await t.pumpWidget(MaterialApp(
      home: FloatingBubbleHost(settings: config, child: const SizedBox()),
    ));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    send('ready');
    send('show');
    expect(send('openactivity', '{"url":"$url","auto":true}'), isTrue);
    expect(m.state, BubbleState.suspended);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(m.state, BubbleState.expanded);
    expect(find.byKey(const ValueKey(true)), findsOneWidget);
    m.closeWindow();
    expect(m.visible, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('minimized content window uses 80% of the viewport',
      (t) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    FloatingBubbleHost.testBrowser =
        (content) => SizedBox(key: ValueKey(content));
    await t.pumpWidget(MaterialApp(
      home: FloatingBubbleHost(settings: config, child: const SizedBox()),
    ));
    send('ready');
    send('show');
    expect(send('openactivity', '{"url":"$url","auto":true}'), isTrue);
    await t.pump();
    expect(m.dispatch('minimize', '{}', content: true), isTrue);
    await t.pump();

    final rendered = t.getSize(find.byKey(const ValueKey(true)));
    expect(rendered.width, closeTo(375 * 0.8, 0.01));
    expect(rendered.height, closeTo(812 * 0.8, 0.01));

    m.closeWindow();
    await t.pumpWidget(const SizedBox());
  });

  test('safe bounds and body visibility across sizes', () {
    for (final size in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(1024, 1366)
    ]) {
      final rect = Rect.fromLTWH(42, 36, size.width - 84, size.height - 70);
      final bounds = BubbleBounds(rect, const Size(120, 80), config);
      expect(bounds.position(true, .4, true).dx + 60, rect.right);
      expect(bounds.position(false, .4, true).dx + 60, rect.left);
      expect(bounds.clamp(const Offset(-1, 9999)),
          Offset(rect.left, rect.bottom - 80));
      expect(
          bounds.position(false, .4, false).dy, rect.top + bounds.travel * .4);
    }
  });
  testWidgets(
      'preload, gestures, timer, notification, suspension, content and storage',
      (t) async {
    int game = 0;
    FloatingBubbleHost.testBrowser =
        (content) => SizedBox(key: ValueKey(content));
    const ball = ValueKey(false);
    final finder = find.byKey(ball);
    await t.pumpWidget(MaterialApp(
        home: FloatingBubbleHost(
            settings: config,
            child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => game++))));
    expect(m.state, BubbleState.preloading);
    expect(finder, findsNothing);
    final element = t.element(find.byKey(ball, skipOffstage: false));
    send('ready');
    expect(m.state, BubbleState.hidden);
    send('show');
    await t.pump();
    await t.tapAt(const Offset(200, 200));
    expect(game, 1);
    for (final right in [false, true, false]) {
      final finger = await t.startGesture(t.getCenter(finder));
      await finger.moveTo(Offset(right ? 750 : 50, 320));
      expect(m.state, BubbleState.dragging);
      m.notify(messageId: 'drag');
      expect(m.state, BubbleState.dragging);
      await finger.up();
      expect(m.state, BubbleState.snapping);
      await t.pumpAndSettle();
      expect(m.right, right);
      expect(m.openWindow(url), isFalse);
      expect(t.getTopLeft(finder).dx, right ? 716 : 4);
    }
    expect(game, 1);
    await t.pump(const Duration(seconds: 8));
    await t.pumpAndSettle();
    expect(m.state, BubbleState.collapsed);
    expect(t.getTopLeft(finder).dx, -40);
    await t.tapAt(const Offset(20, 320));
    await t.pumpAndSettle();
    expect(m.openWindow(url), isFalse);
    m.collapse();
    m.notify(messageId: 'abc', count: 8);
    expect(m.state, BubbleState.notifying);
    m.notify(messageId: 'abc', count: 1);
    expect(m.badge, 8);
    m.suspend();
    await t.pump(const Duration(seconds: 10));
    m.resume();
    expect(m.state, BubbleState.collapsed);
    m.restore();
    await t.pumpAndSettle();
    for (int i = 0; i < 100; i++) {
      await t.tapAt(t.getCenter(finder));
      expect(m.openWindow(url), isTrue);
      await t.pump();
      expect(find.byKey(const ValueKey(true)), findsOneWidget);
      m.closeWindow();
      await t.pumpAndSettle();
      expect(t.element(finder), same(element));
    }
    expect(m.badge, 0);
    final y = m.vertical;
    await t.pumpWidget(const SizedBox());
    m.initialize(config);
    await t.pump();
    expect(m.right, isFalse);
    expect(m.vertical, y);
    m.dispose();
  });
}
