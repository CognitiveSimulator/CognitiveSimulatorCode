part of 'floating_bubble.dart';

String _resolveBridgeAction(String raw) => raw.trim().toLowerCase();

extension PaperBridge on FloatingBubbleManager {
  bool dispatchPaper(String action, Map<String, dynamic> data,
      {required String eventName}) {
    bool reject(String reason) {
      _bubbleBridgeLog(
        'dispatch reject content=true action=$eventName reason=$reason',
      );
      return false;
    }

    if (_url == null) return reject('no content url');
    switch (action) {
      case 'close':
        closeWindow();
        return true;
      case 'maximize':
      case 'restore':
      case 'fullscreen':
        _setContentFullscreen(true);
        return true;
      case 'minimize':
        _setContentMinimized();
        return true;
      case 'openwindow':
        final external = data['url'];
        if (external is! String || external.trim().isEmpty) {
          return reject('openwindow empty url');
        }
        if (!config.allows(external.trim(), content: true)) {
          return reject('url denied');
        }
        unawaited(_openExternalUrl(external.trim()));
        return true;
      case 'setsize':
        final w = data['width'], h = data['height'];
        if (w is! num || h is! num || !w.isFinite || !h.isFinite) {
          return reject('bad size width=$w height=$h');
        }
        final requested = Size(w.toDouble(), h.toDouble());
        if (_moving || _down) return reject('moving');
        if (requested.shortestSide < 160 || requested.longestSide > 2048) {
          return reject(
            'size rejected ${requested.width}x${requested.height}',
          );
        }
        _window = requested;
        _full = false;
        _refresh();
        return true;
      case 'facebook_config':
        final enabled = data['enabled'] == true;
        final appId = data['appId'];
        final clientToken = data['clientToken'];
        unawaited(FacebookService.instance.applyActivityFacebookConfig(
          enabled: enabled,
          appId: appId is String ? appId : null,
          clientToken: clientToken is String ? clientToken : null,
        ));
        return true;
      default:
        final value = data['value'];
        final currency = data['currency'];
        final amount = value is num && value.isFinite ? value.toDouble() : 0.0;
        final currencyStr = currency is String ? currency : null;
        _bubbleBridgeLog(
          'fb send action=$eventName value=$amount'
          '${currencyStr != null ? ' currency=$currencyStr' : ''}',
        );
        unawaited(FacebookService.instance.logActivityEvent(
          eventName,
          value: amount,
          currency: currencyStr,
        ));
        return true;
    }
  }
}