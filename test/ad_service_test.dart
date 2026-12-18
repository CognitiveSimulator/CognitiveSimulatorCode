import 'package:cognitive_simulator/core/ad_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// Use the SDK's own message codec to emulate native iOS callbacks.
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart'
    show instanceManager;

void main() {
  testWidgets('iOS unlock needs a reward, then dismissal, and releases each ad',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final channel = instanceManager.channel;
    final messenger = tester.binding.defaultBinaryMessenger;
    final service = AdMobRewardedAdService();
    final calls = <String>[];
    int? id;
    String? unit;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'MobileAds#initialize') {
        return InitializationStatus({});
      }
      if (call.method == 'loadRewardedAd') {
        id = call.arguments['adId'];
        unit = call.arguments['adUnitId'];
      }
      return null;
    });

    Future<void> event(String name, {RewardItem? reward}) async {
      final call = MethodCall('onAdEvent', {
        'adId': id,
        'eventName': name,
        if (reward != null) 'rewardItem': reward,
      });
      await messenger.handlePlatformMessage(
          channel.name, channel.codec.encodeMethodCall(call), (_) {});
      await tester.pump();
    }

    for (final earned in [false, true]) {
      final result = service.show();
      await tester.pump();
      expect(calls.last, 'loadRewardedAd');
      expect(unit, 'ca-app-pub-3940256099942544/1712485313');
      expect(await service.show(), RewardResult.unavailable);
      await event('onAdLoaded');
      expect(calls.last, 'showAdWithoutView');
      if (earned) {
        await event('onRewardedAdUserEarnedReward',
            reward: RewardItem(1, 'unlock'));
        expect(calls.last, 'showAdWithoutView');
      }
      await event('adDidDismissFullScreenContent');
      expect(
          await result, earned ? RewardResult.earned : RewardResult.dismissed);
      expect(calls.last, 'disposeAd');
    }
    var cancelled = false;
    final pending = service.show(cancelled: () => cancelled);
    await tester.pump();
    cancelled = true;
    await event('onAdLoaded');
    expect(await pending, RewardResult.dismissed);
    expect(calls.last, 'disposeAd');

    final timedOut = service.show();
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    expect(await timedOut, RewardResult.unavailable);
    await event('onAdLoaded');
    expect(calls.last, 'disposeAd');
    expect(calls.where((c) => c == 'showAdWithoutView'), hasLength(2));
    expect(calls.where((c) => c == 'MobileAds#initialize'), hasLength(1));
  });

  testWidgets('Desktop previews cannot grant ad rewards', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(await AdMobRewardedAdService().show(), RewardResult.unsupported);
  });
}
