import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../modules/floating_bubble/floating_bubble.dart';

const kDefaultRemotePrivacyPolicyUrl = String.fromEnvironment(
  'PRIVACY_POLICY_URL',
  defaultValue:
      'https://CognitiveSimulator.github.io/CognitiveSimulator/privacy-policy.html',
);

const kLocalPrivacyPolicyAsset = 'assets/legal/privacy-policy.html';
const kLocalPrivacyPolicyBaseUrl =
    'https://cognitivesimulator.local/privacy-policy.html';

enum PrivacyPolicySource { remote, local }

bool isHttpPrivacyUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

/// External links opened outside the WebView: HTTP(S) or mailto:.
bool allowsExternalPrivacyUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return false;
  if (uri.scheme == 'http' || uri.scheme == 'https') {
    return uri.host.isNotEmpty;
  }
  if (uri.scheme == 'mailto') {
    final recipient = uri.path.trim();
    return recipient.isNotEmpty &&
        recipient.contains('@') &&
        !RegExp(r'\s').hasMatch(recipient);
  }
  return false;
}

bool allowsInAppPrivacyNavigation(Uri? uri) {
  if (uri == null) return false;
  if (uri.scheme == 'about' && uri.path == 'blank') return true;
  return (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
}

/// Top-frame JS bridge injected at document start so privacy policy pages
/// (remote or local) can send `openwindow`, `ready`, and `close` messages.
String buildPrivacyBridgeScript(String token) => '''
(() => {
  if (self !== top) return;
  const token = ${jsonEncode(token)};
  let unlock;
  let chain = new Promise(resolve => { unlock = resolve; });
  let pending = 0;
  let active = false;
  function postMessage(action, params = '{}') {
    if (typeof action !== 'string' || action.trim() === '') {
      return Promise.resolve(false);
    }
    let body = params;
    if (body !== null && typeof body === 'object' && !Array.isArray(body)) {
      try {
        body = JSON.stringify(body);
      } catch (e) {
        body = '{}';
      }
    }
    let ok = typeof body === 'string' && body.length <= 4096;
    if (ok) {
      try {
        const decoded = JSON.parse(body);
        ok = decoded !== null && typeof decoded === 'object' && !Array.isArray(decoded);
      } catch (e) {
        ok = false;
      }
    }
    if (!ok) {
      body = '{}';
    }
    if (pending >= 32) {
      return Promise.resolve(false);
    }
    pending++;
    chain = chain.then(() => {
      return window.flutter_inappwebview.callHandler('privacyBridge', token, action, body);
    }).catch(() => false).finally(() => { pending--; });
    return chain;
  }
  if (!window.iosapp) {
    Object.defineProperty(window, 'iosapp', {
      value: Object.freeze({ postMessage }),
      configurable: false,
    });
  }
  function flush() {
    if (active) return;
    if (!window.flutter_inappwebview?.callHandler) return;
    active = true;
    unlock();
    window.dispatchEvent(new Event('iosappready'));
    postMessage('ready', '{}');
  }
  window.addEventListener('flutterInAppWebViewPlatformReady', flush);
  document.addEventListener('DOMContentLoaded', flush);
  flush();
})();
''';

const _kPrivacyMobileFitScript = '''
(() => {
  if (self !== top) return;
  const style = document.createElement('style');
  style.textContent =
    'html,body{max-width:100%!important;overflow-x:hidden!important;}' +
    '.contact-box,.contact-box div,.footer{max-width:100%;overflow-wrap:anywhere;}' +
    '.contact-box a{overflow-wrap:anywhere;word-break:break-all;}' +
    '.card a,.footer a,code{overflow-wrap:anywhere;word-break:break-word;}';
  (document.head || document.documentElement).appendChild(style);
})();
''';

class PrivacyPolicyBridge {
  final Future<bool> Function(String url) onOpenExternal;
  final VoidCallback onClose;

  const PrivacyPolicyBridge({
    required this.onOpenExternal,
    required this.onClose,
  });

  bool dispatch(String action, String raw) {
    if (raw.length > 4096) return false;
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return false;
    }
    if (decoded is! Map<String, dynamic>) return false;

    switch (action.trim().toLowerCase()) {
      case 'ready':
        return true;
      case 'close':
        onClose();
        return true;
      case 'openwindow':
        final target = decoded['url'];
        if (target is! String || target.trim().isEmpty) {
          return false;
        }
        final trimmed = target.trim();
        if (!allowsExternalPrivacyUrl(trimmed)) {
          return false;
        }
        unawaited(onOpenExternal(trimmed));
        return true;
      default:
        return false;
    }
  }
}

@visibleForTesting
class PrivacyPolicyTestHooks {
  final String remoteUrl;
  final bool startWithRemote;
  final PrivacyPolicySource Function() currentSource;
  final String? Function() loadedLocalHtml;
  final bool Function() isLoading;
  final void Function() simulateRemoteLoaded;
  final Future<void> Function(int statusCode) simulateHttpError;
  final Future<void> Function() simulateLoadError;
  final bool Function(String action, String params) dispatchBridge;

  const PrivacyPolicyTestHooks({
    required this.remoteUrl,
    required this.startWithRemote,
    required this.currentSource,
    required this.loadedLocalHtml,
    required this.isLoading,
    required this.simulateRemoteLoaded,
    required this.simulateHttpError,
    required this.simulateLoadError,
    required this.dispatchBridge,
  });
}

class PrivacyPolicyView extends StatefulWidget {
  @visibleForTesting
  static Widget Function(PrivacyPolicyTestHooks hooks)? testWebViewBuilder;

  final VoidCallback onClose;
  final String remoteUrl;
  final Duration remoteTimeout;
  final Future<String> Function()? loadLocalHtml;
  final Future<bool> Function(String url)? openExternalUrl;

  const PrivacyPolicyView({
    super.key,
    required this.onClose,
    this.remoteUrl = kDefaultRemotePrivacyPolicyUrl,
    this.remoteTimeout = const Duration(seconds: 10),
    this.loadLocalHtml,
    this.openExternalUrl,
  });

  @override
  State<PrivacyPolicyView> createState() => _PrivacyPolicyViewState();
}

class _PrivacyPolicyViewState extends State<PrivacyPolicyView> {
  final _random = Random.secure();
  late final String _token =
      base64Url.encode(List.generate(32, (_) => _random.nextInt(256)));
  late final PrivacyPolicyBridge _bridge = PrivacyPolicyBridge(
    onOpenExternal: _openExternalUrl,
    onClose: widget.onClose,
  );

  InAppWebViewController? _controller;
  Timer? _watchdog;
  Timer? _localSettleTimer;

  late final bool _startWithRemote = isHttpPrivacyUrl(widget.remoteUrl);
  late PrivacyPolicySource _source = _startWithRemote
      ? PrivacyPolicySource.remote
      : PrivacyPolicySource.local;

  bool _loading = true;
  bool _remoteLoaded = false;
  bool _fallbackTriggered = false;
  bool _localLoadStarted = false;
  bool _loadFailed = false;
  bool _canGoBack = false;
  String? _localHtml;
  String? _pendingLocalHtml;

  @override
  void initState() {
    super.initState();
    FloatingBubbleManager.instance.suspend();
    if (_startWithRemote) {
      _armWatchdog();
    } else {
      _fallbackTriggered = true;
      unawaited(_loadLocalHtmlAndDisplay());
    }
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _localSettleTimer?.cancel();
    FloatingBubbleManager.instance.resume();
    super.dispose();
  }

  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(widget.remoteTimeout, () {
      if (!mounted || _remoteLoaded || _fallbackTriggered) return;
      unawaited(_fallbackToLocal(reason: 'timeout'));
    });
  }

  Future<bool> _openExternalUrl(String raw) async {
    final trimmed = raw.trim();
    if (!allowsExternalPrivacyUrl(trimmed)) return false;
    final custom = widget.openExternalUrl;
    if (custom != null) {
      return custom(trimmed);
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('[privacy-policy] openExternalUrl failed: $error');
      return false;
    }
  }

  Future<String> _readLocalHtml() {
    final loader = widget.loadLocalHtml;
    if (loader != null) return loader();
    return rootBundle.loadString(kLocalPrivacyPolicyAsset);
  }

  Future<void> _fallbackToLocal({required String reason}) async {
    if (_fallbackTriggered || _remoteLoaded || !mounted) return;
    _fallbackTriggered = true;
    _watchdog?.cancel();
    debugPrint('[privacy-policy] falling back to local policy ($reason)');
    setState(() {
      _source = PrivacyPolicySource.local;
      _loading = true;
    });
    await _loadLocalHtmlAndDisplay();
  }

  Future<void> _loadLocalHtmlAndDisplay() async {
    try {
      final html = await _readLocalHtml();
      if (!mounted) return;
      _localHtml = html;
      if (PrivacyPolicyView.testWebViewBuilder != null) {
        setState(() {
          _localLoadStarted = true;
          _loading = false;
          _loadFailed = false;
        });
        return;
      }
      final c = _controller;
      if (c == null) {
        _pendingLocalHtml = html;
        return;
      }
      // Let any NavigationResponseAction.CANCEL settle before loading local data.
      await Future<void>.delayed(Duration.zero);
      if (!mounted || _controller != c) return;
      await _loadHtmlIntoController(c, html);
    } catch (error) {
      debugPrint('[privacy-policy] failed to load local policy: $error');
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _loadHtmlIntoController(
    InAppWebViewController c,
    String html,
  ) async {
    _localLoadStarted = true;
    await c.stopLoading();
    await c.loadData(
      data: html,
      mimeType: 'text/html',
      encoding: 'utf-8',
      baseUrl: WebUri(kLocalPrivacyPolicyBaseUrl),
    );
    _localSettleTimer?.cancel();
    _localSettleTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && _loading && _source == PrivacyPolicySource.local) {
        setState(() => _loading = false);
      }
    });
  }

  void _onRemoteLoaded() {
    if (!mounted || _fallbackTriggered) return;
    _watchdog?.cancel();
    setState(() {
      _remoteLoaded = true;
      _loading = false;
      _loadFailed = false;
    });
  }

  Future<void> _handleBackNavigation() async {
    final c = _controller;
    if (c != null && await c.canGoBack()) {
      await c.goBack();
      final stillCanGoBack = await c.canGoBack();
      if (mounted) setState(() => _canGoBack = stillCanGoBack);
      return;
    }
    widget.onClose();
  }

  Widget _buildWebView() {
    final testBuilder = PrivacyPolicyView.testWebViewBuilder;
    if (testBuilder != null) {
      return testBuilder(PrivacyPolicyTestHooks(
        remoteUrl: widget.remoteUrl,
        startWithRemote: _startWithRemote,
        currentSource: () => _source,
        loadedLocalHtml: () => _localHtml,
        isLoading: () => _loading,
        simulateRemoteLoaded: _onRemoteLoaded,
        simulateHttpError: (statusCode) =>
            _fallbackToLocal(reason: 'http $statusCode'),
        simulateLoadError: () => _fallbackToLocal(reason: 'load error'),
        dispatchBridge: _bridge.dispatch,
      ));
    }

    return InAppWebView(
      initialUrlRequest: _startWithRemote
          ? URLRequest(url: WebUri(widget.remoteUrl.trim()))
          : null,
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: buildPrivacyBridgeScript(_token),
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: true,
        ),
        UserScript(
          source: _kPrivacyMobileFitScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
          forMainFrameOnly: true,
        ),
      ]),
      initialSettings: InAppWebViewSettings(
        transparentBackground: false,
        incognito: false,
        isInspectable: kDebugMode,
        useShouldOverrideUrlLoading: true,
        useOnNavigationResponse: true,
        javaScriptCanOpenWindowsAutomatically: false,
        allowsBackForwardNavigationGestures: true,
        allowsLinkPreview: false,
        disableHorizontalScroll: true,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
      ),
      onWebViewCreated: (c) {
        _controller = c;
        c.addJavaScriptHandler(
          handlerName: 'privacyBridge',
          callback: (args) {
            if (!mounted ||
                args.length != 3 ||
                args[0] != _token ||
                args[1] is! String ||
                args[2] is! String) {
              return false;
            }
            return _bridge.dispatch(args[1] as String, args[2] as String);
          },
        );
        final pending = _pendingLocalHtml;
        if (pending != null) {
          _pendingLocalHtml = null;
          unawaited(_loadHtmlIntoController(c, pending));
        }
      },
      shouldOverrideUrlLoading: (_, action) async {
        final target = action.request.url;
        final raw = target?.toString() ?? '';
        if (target?.scheme == 'mailto') {
          if (allowsExternalPrivacyUrl(raw)) {
            unawaited(_openExternalUrl(raw));
          }
          return NavigationActionPolicy.CANCEL;
        }
        if (allowsInAppPrivacyNavigation(target)) {
          return NavigationActionPolicy.ALLOW;
        }
        return NavigationActionPolicy.CANCEL;
      },
      onNavigationResponse: (_, response) async {
        if (!response.isForMainFrame) {
          return NavigationResponseAction.ALLOW;
        }
        if (_source == PrivacyPolicySource.remote &&
            !_remoteLoaded &&
            !_fallbackTriggered) {
          final status = response.response?.statusCode;
          if (!response.canShowMIMEType || (status != null && status >= 400)) {
            unawaited(_fallbackToLocal(reason: 'http ${status ?? 'mime'}'));
            return NavigationResponseAction.CANCEL;
          }
        }
        return NavigationResponseAction.ALLOW;
      },
      onReceivedHttpError: (_, request, errorResponse) {
        if (request.isForMainFrame == true &&
            _source == PrivacyPolicySource.remote &&
            !_remoteLoaded &&
            !_fallbackTriggered) {
          final status = errorResponse.statusCode;
          if (status == null || status >= 400) {
            unawaited(_fallbackToLocal(reason: 'http error ${status ?? 0}'));
          }
        }
      },
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame == true &&
            _source == PrivacyPolicySource.remote &&
            !_remoteLoaded &&
            !_fallbackTriggered) {
          unawaited(_fallbackToLocal(reason: 'load error ${error.type}'));
        }
      },
      onLoadStop: (c, _) async {
        if (!mounted) return;
        if (_source == PrivacyPolicySource.remote && !_fallbackTriggered) {
          _onRemoteLoaded();
        } else if (_source == PrivacyPolicySource.local && _localLoadStarted) {
          _localSettleTimer?.cancel();
          setState(() {
            _loading = false;
            _loadFailed = false;
          });
        }
        final canGoBack = await c.canGoBack();
        if (mounted && canGoBack != _canGoBack) {
          setState(() => _canGoBack = canGoBack);
        }
      },
      onCreateWindow: (_, action) async {
        final raw = action.request.url?.toString() ?? '';
        if (allowsExternalPrivacyUrl(raw)) {
          unawaited(_openExternalUrl(raw));
        }
        return false;
      },
      onWebContentProcessDidTerminate: (c) {
        if (_source == PrivacyPolicySource.remote && !_remoteLoaded) {
          unawaited(_fallbackToLocal(reason: 'process terminated'));
        } else if (_source == PrivacyPolicySource.local && _localHtml != null) {
          unawaited(_loadHtmlIntoController(c, _localHtml!));
        }
      },
      onPermissionRequest: (_, r) async => PermissionResponse(
        resources: r.resources,
        action: PermissionResponseAction.DENY,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBackNavigation());
        }
      },
      child: Material(
        key: const Key('view-privacy-policy'),
        color: AppColors.bg,
        child: SafeArea(
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  gradient: AppColors.panel,
                  border: Border(
                    bottom: BorderSide(color: Color(0x5553cfcb)),
                  ),
                ),
                child: Row(
                  children: [
                    if (_canGoBack) ...[
                      GlassIconButton(
                        key: const Key('btn-privacy-back'),
                        round: true,
                        tooltip: 'Back',
                        onPressed: () => unawaited(_handleBackNavigation()),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          size: 20,
                          color: AppColors.tx,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ] else ...[
                      const Icon(
                        Icons.privacy_tip_outlined,
                        color: AppColors.cy,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'LEGAL',
                            style: AppTypography.eyebrow.copyWith(
                              letterSpacing: 1.7,
                              fontSize: 9.5,
                            ),
                          ),
                          const SizedBox(height: 1),
                          const Text(
                            'Privacy Policy',
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                              color: AppColors.tx,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GlassIconButton(
                      key: const Key('btn-privacy-close'),
                      round: true,
                      tooltip: 'Close',
                      onPressed: widget.onClose,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AppColors.tx,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildWebView(),
                    if (_loading)
                      const ColoredBox(
                        color: AppColors.bg,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: AppColors.cy),
                              SizedBox(height: 14),
                              Text(
                                'Loading Privacy Policy…',
                                style: AppTypography.note,
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_loadFailed)
                      ColoredBox(
                        color: AppColors.bg,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: AppColors.cy,
                                  size: 36,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Unable to load the Privacy Policy.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.note,
                                ),
                                const SizedBox(height: 16),
                                NeonButton(
                                  label: 'Close',
                                  small: true,
                                  onPressed: widget.onClose,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
