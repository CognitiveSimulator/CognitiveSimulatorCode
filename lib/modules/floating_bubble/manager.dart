part of 'floating_bubble.dart';

class FloatingBubbleManager {
  static final instance = FloatingBubbleManager();
  final _changes = ValueNotifier(0);
  Listenable get changes => _changes;
  BubbleState _state = BubbleState.disposed;
  BubbleState get state => _state;
  late FloatingBubbleConfig config;
  late Size size;
  late bool right;
  late double vertical;
  int badge = 0, _generation = 0, _positionVersion = 0;
  bool _enabled = false,
      _wanted = false,
      _loaded = false,
      _mounted = false,
      _down = false;
  final _pauses = <String>{};
  final _seen = <String>{};
  DateTime? _alertEnd, _tapEnd;
  DateTime _last = clock.now();
  Timer? _timer;
  String? _url;
  Size? _window;
  bool _full = true;
  void Function(String, Map<String, dynamic>)? _send;
  VoidCallback? _tap;
  bool get _active => _enabled && _mounted && _state != BubbleState.disposed;
  bool get _alert => _alertEnd?.isAfter(clock.now()) ?? false;
  bool get _moving =>
      state == BubbleState.dragging || state == BubbleState.snapping;
  bool get visible =>
      _active && _loaded && _wanted && _pauses.isEmpty && _url == null;
  void _emit(String action, [Map<String, dynamic> data = const {}]) =>
      _send?.call(action, data);
  void _refresh() => _changes.value++;
  void initialize([FloatingBubbleConfig? settings]) {
    if (state != BubbleState.disposed) return;
    config = settings ?? FloatingBubbleConfig();
    size = config.container;
    right = config.defaultRight;
    vertical = config.defaultVerticalPosition;
    _wanted = config.initiallyVisible;
    _last = clock.now();
    _state = BubbleState.hidden;
    setEnabled(config.enabled);
    if (config.rememberPosition) _readPosition(_generation, _positionVersion);
  }

  Future<void> _readPosition(int generation, int version) async {
    try {
      final value = (await SharedPreferences.getInstance())
          .getString('bubble.position')
          ?.split(',');
      if (value == null ||
          value.length != 2 ||
          generation != _generation ||
          version != _positionVersion ||
          _moving) {
        return;
      }
      final y = double.tryParse(value.last);
      if (y == null || !(y >= 0 && y <= 1)) return;
      right = value.first == 'R';
      vertical = y;
      _refresh();
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!config.rememberPosition) return;
    final value = "${right ? 'R' : 'L'},$vertical";
    try {
      await (await SharedPreferences.getInstance())
          .setString('bubble.position', value);
    } catch (_) {}
  }

  void setEnabled(bool enabled) {
    if (state == BubbleState.disposed) return;
    _enabled = enabled && config.allows(config.bubbleUrl, content: false);
    if (!_enabled) {
      _reset();
    } else if (config.preload || _wanted) {
      preload();
    }
    _sync();
  }

  void _reset() {
    _generation++;
    _timer?.cancel();
    _down = false;
    _mounted = false;
    _loaded = false;
    _tapEnd = null;
    _url = null;
    _send = null;
    _tap = null;
    _alertEnd = null;
  }

  void preload() {
    if (!_enabled || _mounted) return;
    _mounted = true;
    _sync();
  }

  void reload() {
    if (!_enabled) return;
    _reset();
    preload();
  }

  void dispose() {
    _reset();
    _enabled = false;
    _pauses.clear();
    _seen.clear();
    badge = 0;
    _state = BubbleState.disposed;
    _refresh();
  }

  void _sync([BubbleState? motion]) {
    if (state == BubbleState.disposed) return;
    _timer?.cancel();
    final now = clock.now();
    final idle = _last.add(config.idleTimeout);
    if (!_active) {
      _state = BubbleState.hidden;
    } else if (_pauses.isNotEmpty) {
      _state = BubbleState.suspended;
    } else if (_url != null) {
      _state = BubbleState.expanded;
    } else if (!_loaded) {
      _state = BubbleState.preloading;
    } else if (!_wanted) {
      _state = BubbleState.hidden;
    } else if (motion != null) {
      _state = motion;
    } else if (_alert) {
      _state = BubbleState.notifying;
      if (!_down) _timer = Timer(_alertEnd!.difference(now), () => _sync());
    } else if (config.autoCollapse && !idle.isAfter(now) && !_down) {
      _state = BubbleState.collapsed;
    } else {
      _state = BubbleState.normal;
      if (config.autoCollapse && !_down) {
        _timer = Timer(idle.difference(now), () => _sync());
      }
    }
    if (!visible) {
      _down = false;
      _tapEnd = null;
    }
    _visual();
    _refresh();
  }

  void _visual() {
    if (!_loaded) return;
    if (!visible) {
      _emit('hide');
      return;
    }
    if (state == BubbleState.collapsed) {
      _emit('collapse', {
        'opacity': config.collapsedOpacity,
        'side': right ? 'right' : 'left',
        'collapsedRatio':
            min(config.collapsedRatio, 1 - 30 / config.bubbleSize),
        'ms': config.collapseDuration.inMilliseconds
      });
    } else {
      _emit('restore', {
        'opacity': config.normalOpacity,
        'animated': !_moving,
        'ms': config.restoreDuration.inMilliseconds
      });
      _emit(state == BubbleState.notifying ? 'notify' : 'show', {
        'count': badge,
        'bubbleSize': config.bubbleSize,
        'remainingMs':
            _alert ? _alertEnd!.difference(clock.now()).inMilliseconds : 0
      });
    }
  }

  void _ready() {
    if (!_active || _loaded) return;
    _loaded = true;
    _sync();
    if (_pauses.isNotEmpty) _emit('pause');
  }

  void _failed() {
    _loaded = false;
    _url = null;
    _sync();
  }

  void show() {
    if (!_enabled) return;
    _wanted = true;
    _last = clock.now();
    preload();
    if (!_moving && !_down) _sync();
  }

  void hide() {
    if (!_enabled) return;
    _wanted = false;
    _alertEnd = null;
    _sync();
  }

  void collapse() {
    if (!visible || _moving || _down) return;
    _alertEnd = null;
    _timer?.cancel();
    _last = clock.now().subtract(config.idleTimeout);
    _state = BubbleState.collapsed;
    _visual();
    _refresh();
  }

  void restore() => show();
  void notify({String? messageId, int count = 1}) {
    if (!_enabled || count < 0 || count > 9999) return;
    if (messageId != null) {
      if (messageId.isEmpty ||
          messageId.length > 128 ||
          !_seen.add(messageId)) {
        return;
      }
      if (_seen.length > 256) _seen.remove(_seen.first);
    }
    _alertEnd = clock.now().add(config.notificationDuration);
    setBadge(count);
    show();
  }

  void setBadge(int count) {
    if (!_enabled || count < 0 || count > 9999) return;
    badge = count;
    _emit('setBadge', {'count': badge});
  }

  void clearBadge() => setBadge(0);
  void suspend() => _pause('game', true);
  void resume() => _pause('game', false);
  void _pause(String reason, bool value) {
    if (state == BubbleState.disposed) return;
    final was = _pauses.isNotEmpty;
    if (value) {
      _pauses.add(reason);
    } else {
      _pauses.remove(reason);
    }
    if (was == _pauses.isNotEmpty) return;
    _emit(value ? 'pause' : 'resume');
    _sync();
  }

  void setPosition({required bool isRight, required double fraction}) {
    if (!_enabled || _moving || !(fraction >= 0 && fraction <= 1)) return;
    right = isRight;
    vertical = fraction;
    _positionVersion++;
    _save();
    _refresh();
  }

  void _press() {
    _down = true;
    _timer?.cancel();
    _tapEnd = null;
  }

  void _drag() {
    _positionVersion++;
    _sync(BubbleState.dragging);
    _emit('dragStart');
  }

  void _release({bool cancel = false}) {
    _down = false;
    _last = clock.now();
    final wake = state == BubbleState.collapsed && config.restoreOnFirstTap;
    _sync();
    if (cancel || wake || !visible) return;
    _tapEnd = clock.now().add(const Duration(seconds: 2));
    _tap?.call();
  }

  void _snap(bool side, double y) {
    _down = false;
    right = side;
    vertical = y;
    _emit('dragEnd');
    _sync(BubbleState.snapping);
    _emit('snap', {'side': side ? 'right' : 'left'});
  }

  void _snapped() {
    if (state != BubbleState.snapping) return;
    _save();
    _last = clock.now();
    _sync();
  }

  bool openWindow(String url, {Size? window, bool requireTap = true}) {
    // An app permission dialog can temporarily suspend the bubble at startup.
    final canOpen = requireTap
        ? visible && (_tapEnd?.isAfter(clock.now()) ?? false)
        : _active && _loaded && _url == null && !_pauses.contains('game');
    if (!canOpen || _moving || _down || !config.allows(url, content: true)) {
      return false;
    }
    if (window != null &&
        !(window.shortestSide >= 160 && window.longestSide <= 2048)) {
      return false;
    }
    if (!requireTap) _wanted = true;
    _tapEnd = null;
    _url = url;
    _window = window;
    _full = window == null;
    _alertEnd = null;
    clearBadge();
    _emit('opened');
    _sync();
    return true;
  }

  void closeWindow() {
    if (_url == null) return;
    _url = null;
    _last = clock.now();
    _emit('closed');
    _sync();
  }

  void _setContentFullscreen(bool full) {
    if (_url == null) return;
    _full = full;
    if (full) _window = null;
    _refresh();
  }

  void _setContentMinimized() {
    if (_url == null) return;
    _full = false;
    _window = null;
    _refresh();
  }

  Future<void> _openExternalUrl(String url) async {
    if (!config.allowsExternal(url)) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('openExternalUrl failed: $error');
    }
  }

  @visibleForTesting
  void attachContentForTest(String url) {
    _url = url;
    _full = true;
    _window = null;
    _refresh();
  }
}
