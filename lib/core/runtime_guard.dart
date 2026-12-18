import 'dart:async';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'feedback_service.dart';
import 'models.dart';
import 'storage_service.dart';

typedef FinishCallback = void Function(
  Map<String, double> metrics, {
  String? message,
});

/// Shared runtime controller passed into every one of the 16 games.
/// Handles pause/resume, double-finish protection, progress/hint updates,
/// and guaranteed cleanup of timers on exit or restart.
class GameRuntime {
  final TestSpec test;
  final ModeSpec mode;
  final AppController controller;
  final FeedbackService feedback;
  final ValueChanged<double> onProgress;
  final ValueChanged<List<TextSpan>> onHint;
  final FinishCallback onFinish;
  final VoidCallback onExitToLobby;

  bool _disposed = false;
  bool _done = false;
  bool _paused = false;
  final _timers = <Timer>{};
  final _pending = <GameDelay>{};
  final _watches = <Stopwatch>[];
  final _running = <Stopwatch>[];
  bool Function(KeyEvent)? _keys;

  Stopwatch stopwatch() {
    final watch = clock.stopwatch();
    _watches.add(watch);
    return watch;
  }

  // Only the current round receives physical input. Ignore OS key repeat.
  void bindKeys(bool Function(LogicalKeyboardKey key, bool down) handler) {
    assert(_keys == null);
    _keys = (event) {
      if (_done ||
          _disposed ||
          _paused ||
          event is KeyRepeatEvent ||
          event.synthesized) {
        return false;
      }
      return handler(event.logicalKey, event is KeyDownEvent);
    };
    HardwareKeyboard.instance.addHandler(_keys!);
  }

  void bindAction(VoidCallback action, {VoidCallback? release}) {
    bindKeys((key, down) {
      if (key != LogicalKeyboardKey.space && key != LogicalKeyboardKey.enter) {
        return false;
      }
      if (down) {
        action();
      } else {
        release?.call();
      }
      return true;
    });
  }

  final List<VoidCallback> _pauseListeners = [];

  GameRuntime({
    required this.test,
    required this.mode,
    required this.controller,
    required this.feedback,
    required this.onProgress,
    required this.onHint,
    required this.onFinish,
    required this.onExitToLobby,
  });

  bool get isDisposed => _disposed;
  bool get isDone => _done;
  bool get isPaused => _paused;
  AppSettings get settings => controller.state.settings;

  void addPauseListener(VoidCallback cb) => _pauseListeners.add(cb);

  void setPaused(bool value) {
    if (_paused == value) return;
    if (_disposed || _done) return;
    _paused = value;
    if (value) {
      for (final w in _watches.where((w) => w.isRunning)) {
        _running.add(w..stop());
      }
      for (final d in _pending) {
        d.pause();
      }
    } else {
      for (final w in _running) {
        w.start();
      }
      _running.clear();
      for (final d in _pending) {
        d.resume();
      }
    }
    for (final cb in List<VoidCallback>.from(_pauseListeners)) {
      cb();
    }
  }

  void setProgress(double fraction) {
    if (_disposed) return;
    onProgress(fraction.clamp(0.0, 1.0));
  }

  void setHint(List<TextSpan> spans) {
    if (_disposed) return;
    onHint(spans);
  }

  GameDelay later(Duration delay, VoidCallback fn) {
    late final GameDelay task;
    task = GameDelay(delay, () {
      _pending.remove(task);
      if (!_disposed && !_done) fn();
    });
    if (!_disposed && !_done) {
      _pending.add(task);
      if (!_paused) task.resume();
    }
    return task;
  }

  Timer every(Duration period, VoidCallback fn) {
    final t = Timer.periodic(period, (_) {
      if (!_disposed && !_done && !_paused) fn();
    });
    _timers.add(t);
    return t;
  }

  void cancelTimer(GameDelay? t) {
    if (t == null) return;
    t.cancel();
    _pending.remove(t);
  }

  void play(Sfx sfx) => feedback.play(sfx, settings);
  void hapticLight() => feedback.hapticLight(settings);
  void hapticMedium() => feedback.hapticMedium(settings);
  void hapticHeavy() => feedback.hapticHeavy(settings);

  void finish(Map<String, double> metrics, {String? message}) {
    if (_disposed || _done) return;
    _done = true;
    _stopTasks();
    onFinish(metrics, message: message);
  }

  void dispose() {
    _disposed = true;
    _stopTasks();
  }

  void _stopTasks() {
    if (_keys != null) HardwareKeyboard.instance.removeHandler(_keys!);
    _keys = null;
    for (final delay in _pending) {
      delay.cancel();
    }
    _pending.clear();
    for (final w in _watches) {
      w.stop();
    }
    _watches.clear();
    _running.clear();
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _pauseListeners.clear();
  }
}

/// A one-shot cue retains its remaining time across any number of pauses.
class GameDelay {
  GameDelay(this.remaining, this.callback);
  Duration remaining;
  final VoidCallback callback;
  final _elapsed = clock.stopwatch();
  Timer? _timer;

  void resume() {
    _elapsed
      ..reset()
      ..start();
    _timer = Timer(remaining, callback);
  }

  void pause() {
    cancel();
    remaining -= _elapsed.elapsed;
    if (remaining.isNegative) remaining = Duration.zero;
  }

  void cancel() {
    _elapsed.stop();
    _timer?.cancel();
  }
}

List<TextSpan> buildHintSpans(
    List<(String, bool)> parts, Color normal, Color accent) {
  return parts
      .map(
        (p) => TextSpan(
          text: p.$1,
          style: TextStyle(
            color: p.$2 ? accent : normal,
            fontWeight: p.$2 ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      )
      .toList();
}
