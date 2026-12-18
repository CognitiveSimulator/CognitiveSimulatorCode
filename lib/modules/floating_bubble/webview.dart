part of 'floating_bubble.dart';

/// Temporary: emit H5 bridge logs in release. Set to false before shipping.
const _kBubbleBridgeLog = false;

void _bubbleBridgeLog(String message) {
  if (_kBubbleBridgeLog) debugPrint('[bubble-bridge] $message');
}

extension BubbleBridge on FloatingBubbleManager {
  bool dispatch(String action, String raw, {required bool content}) {
    bool reject(String reason) {
      _bubbleBridgeLog(
        'dispatch reject content=$content action=$action reason=$reason',
      );
      return false;
    }

    if (!_active) return reject('inactive');
    if (raw.length > 4096) return reject('params too long len=${raw.length}');
    if (content && _url == null) return reject('no content url');
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return reject('bad json');
    }
    if (decoded is! Map<String, dynamic>) return reject('not object');
    final data = Map<String, dynamic>.from(decoded);
    final resolved = _resolveBridgeAction(action);
    if (resolved == 'facebook_config') {
      final appId = data['appId'];
      final clientToken = data['clientToken'];
      unawaited(FacebookService.instance.applyActivityFacebookConfig(
        enabled: data['enabled'] == true,
        appId: appId is String ? appId : null,
        clientToken: clientToken is String ? clientToken : null,
      ));
      return true;
    }
    if (content && _url != null) {
      if (resolved == 'ready') return true;
      return dispatchPaper(resolved, data, eventName: action.trim());
    }
    if (resolved == 'ready') {
      if (!content) _ready();
      return true;
    }
    final keys = switch (resolved) {
      'hide' || 'close' || 'maximize' || 'clearbadge' => <String>[],
      'show' || 'setbadge' => ['count'],
      'notify' => ['messageId', 'count'],
      'openactivity' => ['url', 'width', 'height', 'auto'],
      'openwindow' => ['url'],
      'setsize' => ['width', 'height'],
      _ => null,
    };
    if (keys == null) return reject('unknown action');
    final extra = data.keys.where((key) => !keys.contains(key)).toList();
    if (extra.isNotEmpty) return reject('extra keys=$extra');
    if (!_loaded) return reject('not loaded');
    final count = data['count'], id = data['messageId'];
    if (data.containsKey('count') &&
        (count is! int || count < 0 || count > 9999)) {
      return reject('bad count type=${count.runtimeType} value=$count');
    }
    if (data.containsKey('messageId') &&
        (id is! String || id.isEmpty || id.length > 128)) {
      final len = id is String ? id.length : -1;
      return reject('bad messageId type=${id.runtimeType} len=$len');
    }
    Size? requested;
    if (data.containsKey('width') || data.containsKey('height')) {
      final w = data['width'], h = data['height'];
      if (w is! num || h is! num || !w.isFinite || !h.isFinite) {
        return reject('bad size width=$w height=$h');
      }
      requested = Size(w.toDouble(), h.toDouble());
    }
    switch (resolved) {
      case 'show':
        if (count != null) setBadge(count);
        show();
      case 'hide':
        hide();
      case 'notify':
        notify(messageId: id, count: count ?? 1);
      case 'setbadge':
        if (count == null) return reject('missing count');
        setBadge(count);
      case 'clearbadge':
        clearBadge();
      case 'close':
        if (!content) return reject('bubble cannot close');
        closeWindow();
      case 'maximize':
        if (!content) return reject('bubble cannot maximize');
        _setContentFullscreen(true);
      case 'openactivity':
        if (content) return reject('content cannot openactivity');
        final target = data['url'];
        if (target is! String) {
          return reject('openactivity url type=${target.runtimeType}');
        }
        final auto = data['auto'];
        if (auto != null && auto is! bool) {
          return reject('openactivity bad auto type=${auto.runtimeType}');
        }
        if (openWindow(target, window: requested, requireTap: auto != true)) {
          return true;
        }
        final tap = _tapEnd?.isAfter(clock.now()) ?? false;
        final sizeOk = requested == null ||
            (requested.shortestSide >= 160 && requested.longestSide <= 2048);
        return reject(
          'openactivity denied visible=$visible moving=$_moving down=$_down '
          'tap=$tap auto=${auto == true} allowed=${config.allows(target, content: true)} '
          'sizeOk=$sizeOk',
        );
      case 'openwindow':
        final external = data['url'];
        if (external is! String || external.trim().isEmpty) {
          return reject('openwindow empty url');
        }
        if (!config.allowsExternal(external.trim())) {
          return reject('url denied');
        }
        unawaited(_openExternalUrl(external.trim()));
        return true;
      case 'setsize':
        if (requested == null) return reject('missing size');
        if (_moving || _down) return reject('moving');
        if (content) {
          if (requested.shortestSide < 160 || requested.longestSide > 2048) {
            return reject(
              'size rejected ${requested.width}x${requested.height}',
            );
          }
          _window = requested;
          _full = false;
        } else {
          if (!config.validSize(requested)) {
            return reject(
              'size rejected ${requested.width}x${requested.height}',
            );
          }
          size = requested;
        }
        _refresh();
    }
    return true;
  }
}

class _Browser extends StatefulWidget {
  const _Browser(this.manager, this.content);
  final FloatingBubbleManager manager;
  final bool content;
  @override
  State<_Browser> createState() => _BrowserState();
}

class _BrowserState extends State<_Browser> with WidgetsBindingObserver {
  FloatingBubbleManager get m => widget.manager;
  bool get content => widget.content;
  late final url = content ? m._url! : m.config.bubbleUrl;
  late final generation = m._generation;
  late final token =
      base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
  final random = Random.secure();
  InAppWebViewController? controller;
  Timer? watchdog, retry;
  int attempts = 0;
  bool ready = false, failed = false;
  bool get live =>
      mounted && generation == m._generation && (!content || m._url == url);
  bool allowed(WebUri? u) =>
      u != null && m.config.allows(u.toString(), content: content);
  // The pinned plugin exposes a raw handler to every frame. Only the
  // trusted top document receives this instance's capability in a closure.
  String _bridgeScript(String locationGuard) => '''
  (()=>{
    if(self!==top||$locationGuard){
      try{console.log('[bubble-bridge] drop script guard top='+(self===top));}catch(e){}
      return;
    }
    const token=${jsonEncode(token)};
    let unlock;
    let chain=new Promise(resolve=>{unlock=resolve;});
    let pending=0;
    let active=false;
    function trace(reason,action,params){
      let line='';
      try{
        const text=typeof params==='string'?params:'';
        line=reason+' action='+action+' pending='+pending+' active='+active+' len='+text.length+' params='+text.slice(0,200);
        const bridge=window.flutter_inappwebview;
        if(bridge&&typeof bridge.callHandler==='function'){
          Promise.resolve(bridge.callHandler('bubbleTrace',token,line)).catch(()=>{
            try{console.log('[bubble-bridge] '+line);}catch(e){}
          });
          return;
        }
      }catch(e){}
      try{console.log('[bubble-bridge] '+line);}catch(e){}
    }
    function postMessage(action,params='{}'){
      if(typeof action!=='string'||action.trim()===''){
        trace('drop invalid',action,params);
        return Promise.resolve(false);
      }
      let body=params;
      let ok=typeof body==='string'&&body.length<=4096;
      if(ok){
        try{
          const decoded=JSON.parse(body);
          ok=decoded!==null&&typeof decoded==='object'&&!Array.isArray(decoded);
        }catch(e){ok=false;}
      }
      if(!ok){
        trace('coerce params',action,params);
        body='{}';
      }
      if(pending>=32){
        trace('drop queue full',action,body);
        return Promise.resolve(false);
      }
      pending++;
      trace('enqueue',action,body);
      chain=chain.then(()=>{
        trace('send',action,body);
        return window.flutter_inappwebview.callHandler('bubble',token,action,body);
      }).catch(error=>{
        trace('callHandler failed '+error,action,body);
        return false;
      }).finally(()=>{pending--;});
      return chain;
    }
    Object.defineProperty(window,'iosapp',{value:Object.freeze({postMessage})});
    function flush(){
      if(active){
        trace('flush skipped','','');
        return;
      }
      if(!window.flutter_inappwebview?.callHandler){
        trace('flush waiting','','');
        return;
      }
      active=true;
      trace('flush','','');
      unlock();
      window.dispatchEvent(new Event('iosappready'));
      postMessage('ready','{}');
    }
    window.addEventListener('flutterInAppWebViewPlatformReady',flush);
    document.addEventListener('DOMContentLoaded',flush);
  })();
  ''';

  String get _bubbleBridgeScript =>
      _bridgeScript('location.href!==${jsonEncode(url)}');

  String get _contentBridgeScript => _bridgeScript(
      "location.protocol!=='https:'&&location.protocol!=='http:'");

  String get script => content ? _contentBridgeScript : _bubbleBridgeScript;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    arm();
  }

  void arm() {
    watchdog?.cancel();
    watchdog = Timer(const Duration(seconds: 20), fail);
  }

  void fail() {
    if (!live || failed) return;
    failed = true;
    ready = false;
    watchdog?.cancel();
    if (content) {
      m.closeWindow();
      return;
    }
    m._failed();
    if (attempts >= 2) {
      m._mounted = false;
      m._sync();
      return;
    }
    retry = Timer(Duration(seconds: 2 << attempts++), recover);
  }

  Future<void> recover() async {
    if (!live || m._pauses.contains('app')) return;
    failed = false;
    arm();
    try {
      if (controller == null) {
        fail();
        return;
      }
      await controller!.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    } catch (_) {
      fail();
    }
  }

  Future<void> evaluate(String source) async {
    if (!live || failed) return;
    try {
      await controller?.evaluateJavascript(source: source);
    } catch (_) {
      fail();
    }
  }

  void send(String action, Map<String, dynamic> data) {
    if (ready) {
      evaluate(
          'window.onFlutterMessage?.(${jsonEncode(action)},${jsonEncode(data)});');
    }
  }

  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed) {
      if (content) send('pause', {});
      return;
    }
    if (failed) {
      retry?.cancel();
      recover();
      return;
    }
    if (!ready || content) return;
    try {
      final ok = await controller
          ?.evaluateJavascript(
              source: 'typeof window.iosapp?.postMessage==="function"')
          .timeout(const Duration(seconds: 3));
      if (!live) return;
      if (ok != true) {
        fail();
      } else if (content) {
        send('resume', {});
      } else {
        m._visual();
      }
    } catch (_) {
      fail();
    }
  }

  @override
  void dispose() {
    watchdog?.cancel();
    retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (!content && generation == m._generation) {
      m._send = null;
      m._tap = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(url)),
      initialUserScripts: UnmodifiableListView([
        UserScript(
            source: script,
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            forMainFrameOnly: true)
      ]),
      initialSettings: InAppWebViewSettings(
        transparentBackground: !content,
        incognito: false,
        isInspectable: kDebugMode,
        useShouldOverrideUrlLoading: true,
        useOnNavigationResponse: true,
        javaScriptCanOpenWindowsAutomatically: false,
        allowsBackForwardNavigationGestures: false,
        allowsLinkPreview: false,
        disableContextMenu: true,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
      ),
      onWebViewCreated: (c) {
        controller = c;
        if (!content) {
          m._send = send;
          m._tap = () => evaluate('window.onBubbleTap?.();');
        }
        c.addJavaScriptHandler(
            handlerName: 'bubbleTrace',
            callback: (args) {
              if (args.length != 2 || args[0] != token || args[1] is! String) {
                return false;
              }
              _bubbleBridgeLog('js ${args[1]}');
              return true;
            });
        c.addJavaScriptHandler(
            handlerName: 'bubble',
            callback: (args) async {
              if (!live ||
                  failed ||
                  args.length != 3 ||
                  args[0] != token ||
                  args[1] is! String ||
                  args[2] is! String) {
                _bubbleBridgeLog(
                  'reject invalid args live=$live failed=$failed len=${args.length}',
                );
                return false;
              }
              final action = args[1] as String;
              final params = args[2] as String;
              try {
                final current = (await c.getUrl())?.toString();
                if (!m.config.allowsBridge(current ?? '', content: content) ||
                    !live ||
                    failed) {
                  _bubbleBridgeLog(
                    'reject bridge disallowed content=$content action=$action url=$current',
                  );
                  return false;
                }
                final resolved = _resolveBridgeAction(action);
                final preReady =
                    resolved == 'ready' || resolved == 'facebook_config';
                if (!preReady && !ready) {
                  _bubbleBridgeLog(
                    'reject not ready content=$content action=$action',
                  );
                  return false;
                }
                _bubbleBridgeLog(
                  'recv content=$content action=$action params=$params url=$current',
                );
                // A bubble config message alone must not cancel the ready timeout.
                final first = !ready && (content || resolved == 'ready');
                if (first) ready = true;
                final ok = m.dispatch(action, params, content: content);
                _bubbleBridgeLog(
                  'dispatch ok=$ok content=$content action=$action',
                );
                if (first && !ok) ready = false;
                if (ready) watchdog?.cancel();
                return ok;
              } catch (error, stack) {
                _bubbleBridgeLog(
                  'error content=$content action=$action error=$error\n$stack',
                );
                return false;
              }
            });
      },
      shouldOverrideUrlLoading: (_, a) async {
        final target = a.request.url;
        if (allowed(target)) return NavigationActionPolicy.ALLOW;
        final raw = target?.toString() ?? '';
        if (content &&
            target?.scheme == 'mailto' &&
            m.config.allowsExternal(raw)) {
          unawaited(m._openExternalUrl(raw));
        }
        return NavigationActionPolicy.CANCEL;
      },
      onNavigationResponse: (_, response) async {
        final destination = response.response?.url;
        if (!response.isForMainFrame) return NavigationResponseAction.ALLOW;
        if (!response.canShowMIMEType || !allowed(destination)) {
          fail();
          return NavigationResponseAction.CANCEL;
        }
        return NavigationResponseAction.ALLOW;
      },
      onLoadStart: (_, u) {
        if (!live || failed) return;
        if (!allowed(u)) {
          fail();
          return;
        }
        if (ready && !content) m._failed();
        ready = false;
        arm();
      },
      onLoadStop: (_, u) {
        if (!allowed(u)) {
          fail();
        } else if (content) {
          watchdog?.cancel();
        }
      },
      onReceivedError: (_, r, e) {
        if (r.isForMainFrame == true) fail();
      },
      onReceivedHttpError: (_, r, e) {
        if (r.isForMainFrame == true) fail();
      },
      onConsoleMessage: (_, message) {
        if (message.message.contains('[bubble-bridge]')) {
          _bubbleBridgeLog('console ${message.message}');
        }
      },
      onWebContentProcessDidTerminate: (_) => fail(),
      onCreateWindow: (_, a) async => false,
      onPermissionRequest: (_, r) async => PermissionResponse(
          resources: r.resources, action: PermissionResponseAction.DENY),
    );
  }
}
