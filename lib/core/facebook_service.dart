import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Facebook SDK wrapper for activity H5 and optional app-wide use.
///
/// Native defaults come from Info.plist (`FACEBOOK_APP_ID` /
/// `FACEBOOK_CLIENT_TOKEN` in ios/Flutter/*.xcconfig). Activity H5
/// `facebook_config` overrides those when non-empty, applied via iOS
/// [Settings] before the SDK initializes. Info.plist sets
/// `FacebookAutoInitEnabled` to false, so the native SDK stays dormant at
/// launch until [initialize] is called.
class FacebookService {
  FacebookService._();

  static final FacebookService instance = FacebookService._();

  /// Fallback when H5 omits fields; keep in sync with ios/Flutter/*.xcconfig.
  static const String nativeAppId = '1899769634516757';
  static const String nativeClientToken = 'ddd8dfb525bbe84b81fd0bb212a76475';

  static const _credentialsChannel =
      MethodChannel('cognitive_simulator/facebook_credentials');

  final FacebookAppEvents _fb = FacebookAppEvents();

  Future<bool>? _initialization;
  Future<TrackingStatus>? _trackingRequest;

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool get isInitialized => _initialized;
  bool _initialized = false;

  String? _pendingAppId;
  String? _pendingClientToken;
  String? _activeAppId;
  String? _activeClientToken;

  // ---------------------------------------------------------------------------
  // ATT
  // ---------------------------------------------------------------------------

  Future<TrackingStatus> trackingStatus() async {
    if (!_supported) return TrackingStatus.notSupported;
    try {
      return await AppTrackingTransparency.trackingAuthorizationStatus;
    } catch (error) {
      debugPrint('ATT status failed: $error');
      return TrackingStatus.notSupported;
    }
  }

  /// Shows the ATT prompt safely (only once per process, concurrent callers
  /// share the same request). Call after the UI is up, never from `main()`.
  Future<TrackingStatus> requestTracking({
    Duration settleDelay = const Duration(milliseconds: 1200),
    int maxAttempts = 3,
  }) {
    if (!_supported) return Future.value(TrackingStatus.notSupported);
    final request = _trackingRequest ??= _requestTracking(settleDelay, maxAttempts);
    request.then((status) {
      if (status == TrackingStatus.notDetermined) _trackingRequest = null;
    });
    return request;
  }

  Future<TrackingStatus> _requestTracking(
      Duration settleDelay, int maxAttempts) async {
    var status = await trackingStatus();
    for (var attempt = 0;
        attempt < maxAttempts && status == TrackingStatus.notDetermined;
        attempt++) {
      await _waitUntilForeground();
      await _waitForFrame();
      await Future<void>.delayed(settleDelay);
      if (!_isResumed) continue;
      try {
        status = await AppTrackingTransparency.requestTrackingAuthorization();
      } catch (error) {
        debugPrint('ATT request failed: $error');
        return TrackingStatus.notSupported;
      }
      if (status == TrackingStatus.notDetermined) {
        await _waitForNextResume();
      }
    }
    return status;
  }

  bool get _isResumed =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> _waitForFrame() {
    final done = Completer<void>();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => done.complete())
      ..scheduleFrame();
    return done.future;
  }

  Future<void> _waitUntilForeground() =>
      _isResumed ? Future.value() : _waitForNextResume();

  Future<void> _waitForNextResume() {
    final done = Completer<void>();
    late final AppLifecycleListener listener;
    listener = AppLifecycleListener(onResume: () {
      listener.dispose();
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  // ---------------------------------------------------------------------------
  // SDK
  // ---------------------------------------------------------------------------

  static String _resolveCredential(String? fromH5, String nativeFallback) {
    final trimmed = fromH5?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : nativeFallback;
  }

  Future<void> _pushNativeCredentials(String appId, String clientToken) async {
    if (!_supported) return;
    try {
      await _credentialsChannel.invokeMethod<void>('setCredentials', {
        'appId': appId,
        'clientToken': clientToken,
      });
    } on PlatformException catch (error) {
      if (error.code == 'already_configured') return;
      debugPrint(
          '[Facebook] Native credentials not applied: ${error.code} ${error.message}');
      rethrow;
    }
  }

  /// Requests ATT (safely) first, then initializes the Facebook SDK with the
  /// IDFA collection matching the user's choice. Idempotent.
  Future<bool> initialize({bool requestAtt = true}) {
    if (!_supported) return Future.value(false);
    final init = _initialization ??= _initialize(requestAtt);
    init.then((ok) {
      if (!ok) _initialization = null;
    });
    return init;
  }

  Future<bool> _initialize(bool requestAtt) async {
    try {
      final appId = _pendingAppId ?? nativeAppId;
      final clientToken = _pendingClientToken ?? nativeClientToken;
      if (_pendingAppId != null && _pendingClientToken != null) {
        await _pushNativeCredentials(appId, clientToken);
      }
      final status =
          requestAtt ? await requestTracking() : await trackingStatus();
      final authorized = status == TrackingStatus.authorized;
      await _fb.initializeSdk();
      await _fb.setAdvertiserIdCollectionEnabled(authorized);
      await _fb.setAutoLogAppEventsEnabled(true);
      await _fb.activateApp();
      _initialized = true;
      _activeAppId = appId;
      _activeClientToken = clientToken;
      return true;
    } catch (error) {
      debugPrint('Facebook SDK init failed: $error');
      return false;
    }
  }

  Future<void> _run(Future<void> Function(FacebookAppEvents fb) action) async {
    if (!_initialized) return;
    try {
      await action(_fb);
    } catch (error) {
      debugPrint('Facebook event failed: $error');
    }
  }

  // ---------------------------------------------------------------------------
  // Events
  // ---------------------------------------------------------------------------

  Future<void> activateApp() => _run((fb) => fb.activateApp());

  Future<void> logEvent(String name,
          {Map<String, dynamic>? parameters, double? valueToSum}) =>
      _run((fb) => fb.logEvent(
          name: name, parameters: parameters, valueToSum: valueToSum));

  Future<void> logPurchase(double amount, String currency,
          {Map<String, dynamic>? parameters}) =>
      _run((fb) => fb.logPurchase(
          amount: amount, currency: currency, parameters: parameters));

  Future<void> logAdImpression(String adType) =>
      _run((fb) => fb.logAdImpression(adType: adType));

  Future<void> logAdClick(String adType) =>
      _run((fb) => fb.logAdClick(adType: adType));

  Future<void> logCompletedRegistration({String? method}) =>
      _run((fb) => fb.logCompletedRegistration(registrationMethod: method));

  Future<void> logViewContent({String? id, String? type}) =>
      _run((fb) => fb.logViewContent(id: id, type: type));

  /// Matches Paper_Wings [FBApi] event names from activity H5.
  Future<void> logActivityEvent(String action,
      {double value = 0, String? currency}) async {
    if (action.trim().isEmpty) return;
    if (!_initialized) {
      await initialize(requestAtt: false);
      if (!_initialized) {
        debugPrint('[Facebook] drop activity event (SDK not ready): $action');
        return;
      }
    }
    final normalized = action.trim().toLowerCase();
    final resolvedCurrency =
        currency != null && currency.trim().isNotEmpty ? currency.trim() : 'USD';
    final parameters = currency != null && currency.trim().isNotEmpty
        ? <String, dynamic>{'fb_currency': resolvedCurrency}
        : null;

    final sdkTarget = switch (normalized) {
      'purchased' => 'logPurchase',
      'addtocart' => 'fb_mobile_add_to_cart',
      'addtowishlist' => 'fb_mobile_add_to_wishlist',
      'completeregistration' => 'logCompletedRegistration',
      'rated' => 'fb_mobile_rate',
      _ => action.trim(),
    };
    debugPrint(
      '[Facebook] send activity event h5=$action sdk=$sdkTarget '
      'value=$value currency=$resolvedCurrency',
    );

    switch (normalized) {
      case 'purchased':
        await logPurchase(value, resolvedCurrency, parameters: parameters);
      case 'addtocart':
        await logEvent('fb_mobile_add_to_cart',
            valueToSum: value, parameters: parameters);
      case 'addtowishlist':
        await logEvent('fb_mobile_add_to_wishlist',
            valueToSum: value, parameters: parameters);
      case 'completeregistration':
        await logCompletedRegistration();
      case 'rated':
        await logEvent('fb_mobile_rate', valueToSum: value, parameters: parameters);
      default:
        await logEvent(action.trim(),
            valueToSum: value, parameters: parameters);
    }
  }

  /// H5 `facebook_config`: H5 `appId` / `clientToken` win when non-empty.
  Future<void> applyActivityFacebookConfig({
    required bool enabled,
    String? appId,
    String? clientToken,
  }) async {
    if (!enabled) {
      debugPrint('[Facebook] Disabled by activity facebook_config.');
      return;
    }

    final effectiveAppId = _resolveCredential(appId, nativeAppId);
    final effectiveToken = _resolveCredential(clientToken, nativeClientToken);

    if (_initialized) {
      if (_activeAppId != effectiveAppId ||
          _activeClientToken != effectiveToken) {
        debugPrint(
            '[Facebook] Ignoring new facebook_config; SDK already initialized '
            '(active appId=$_activeAppId).');
      }
      return;
    }

    _pendingAppId = effectiveAppId;
    _pendingClientToken = effectiveToken;
    debugPrint(
        '[Facebook] Using activity facebook_config '
        '(appId=$effectiveAppId, clientToken from H5=${clientToken?.trim().isNotEmpty == true}).');

    await initialize(requestAtt: false);
  }

  Future<void> setUserId(String id) => _run((fb) => fb.setUserID(id));

  Future<void> clearUserId() => _run((fb) => fb.clearUserID());

  Future<void> flush() => _run((fb) => fb.flush());

  Future<void> setDebugLogging(bool enabled) =>
      _run((fb) => fb.setDebugLoggingEnabled(enabled));
}