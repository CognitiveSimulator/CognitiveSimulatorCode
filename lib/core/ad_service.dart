import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

enum RewardResult { earned, dismissed, unavailable, unsupported }

abstract class RewardedAdService {
  Future<RewardResult> show({bool Function()? cancelled});
  Future<bool> privacyOptionsRequired() async => false;
  Future<bool> showPrivacyOptions() async => false;
}

class AdMobRewardedAdService extends RewardedAdService {
  static const _testUnit = 'ca-app-pub-3940256099942544/1712485313';
  static const _unit = kReleaseMode
      ? String.fromEnvironment('ADMOB_IOS_REWARDED_ID', defaultValue: _testUnit)
      : _testUnit;

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool _busy = false;
  Future<bool>? _consentUpdate;
  Future<InitializationStatus>? _initialization;

  Future<bool> _updateConsent() async {
    final updated = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => updated.complete(true),
      (_) => updated.complete(false),
    );
    return updated.future
        .timeout(const Duration(seconds: 12), onTimeout: () => false);
  }

  Future<bool> _refreshConsent() async {
    final success = await (_consentUpdate ??= _updateConsent());
    if (!success) _consentUpdate = null;
    return success;
  }

  @override
  Future<bool> privacyOptionsRequired() async {
    if (!_supported || _unit == _testUnit) return false;
    try {
      await _refreshConsent();
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (error) {
      debugPrint('Ad privacy check failed: $error');
      return false;
    }
  }

  @override
  Future<bool> showPrivacyOptions() async {
    try {
      FormError? error;
      await ConsentForm.showPrivacyOptionsForm((e) => error = e);
      return error == null;
    } catch (error) {
      debugPrint('Ad privacy form failed: $error');
      return false;
    }
  }

  Future<bool> _canRequestAds(bool Function()? cancelled) async {
    // Google's sample app has no publisher consent messages.
    if (_unit == _testUnit) return true;
    if (await _refreshConsent() && cancelled?.call() != true) {
      await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
    }
    // On update failure UMP may still have valid consent from a prior session.
    return ConsentInformation.instance.canRequestAds();
  }

  Future<RewardedAd?> _load() async {
    final loaded = Completer<RewardedAd?>();
    await RewardedAd.load(
      adUnitId: _unit,
      request: const AdRequest(nonPersonalizedAds: true),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (loaded.isCompleted) {
            unawaited(ad.dispose());
          } else {
            loaded.complete(ad);
          }
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad load failed: $error');
          if (!loaded.isCompleted) loaded.complete(null);
        },
      ),
    );
    final timeout =
        Timer(const Duration(seconds: 20), () => loaded.complete(null));
    try {
      return await loaded.future;
    } finally {
      timeout.cancel();
    }
  }

  @override
  Future<RewardResult> show({bool Function()? cancelled}) async {
    if (!_supported) return RewardResult.unsupported;
    if (_busy) return RewardResult.unavailable;
    _busy = true;
    RewardedAd? ad;
    try {
      if (!await _canRequestAds(cancelled) || cancelled?.call() == true) {
        return RewardResult.unavailable;
      }
      await (_initialization ??= MobileAds.instance.initialize());
      if (cancelled?.call() == true) return RewardResult.dismissed;
      ad = await _load();
      if (cancelled?.call() == true) return RewardResult.dismissed;
      if (ad == null ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return RewardResult.unavailable;
      }
      final closed = Completer<RewardResult>();
      var earned = false;
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (_) {
          if (!closed.isCompleted) {
            closed.complete(
                earned ? RewardResult.earned : RewardResult.dismissed);
          }
        },
        onAdFailedToShowFullScreenContent: (_, error) {
          debugPrint('Rewarded ad presentation failed: $error');
          if (!closed.isCompleted) closed.complete(RewardResult.unavailable);
        },
      );
      await ad.show(onUserEarnedReward: (_, reward) => earned = true);
      return await closed.future;
    } catch (error) {
      _initialization = null;
      _consentUpdate = null;
      debugPrint('Rewarded ad unavailable: $error');
      return RewardResult.unavailable;
    } finally {
      _busy = false;
      if (ad != null) unawaited(ad.dispose());
    }
  }
}
