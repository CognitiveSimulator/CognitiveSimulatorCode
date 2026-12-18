import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

enum Sfx {
  tap('audio/tap.wav'),
  cueGo('audio/cue_go.wav'),
  hit('audio/hit.wav'),
  miss('audio/miss.wav'),
  seqTone('audio/seq_tone.wav'),
  levelUp('audio/level_up.wav'),
  personalBest('audio/personal_best.wav'),
  unlock('audio/unlock.wav'),
  jump('audio/jump.wav'),
  shoot('audio/shoot.wav');

  final String assetPath;
  const Sfx(this.assetPath);
}

class FeedbackService {
  static const _channel = MethodChannel('cognitive_simulator/sfx');
  final bool _native = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  final AudioPlayer Function() _createPlayer;
  final List<_Voice> _pool = [];
  int _nextIdx = 0;
  bool _prepared = false;
  bool _disposed = false;

  FeedbackService({AudioPlayer Function()? createPlayer})
      : _createPlayer = createPlayer ?? AudioPlayer.new;

  void prepare(AppSettings settings) {
    if (_disposed || _prepared || !settings.sound) return;
    _prepared = true;
    for (final sfx in Sfx.values) {
      if (_native) {
        _send('preload', sfx);
      } else {
        unawaited(_guard(() async {
          await AudioCache.instance.load(sfx.assetPath);
        }));
      }
    }
  }

  void _send(String method, [Sfx? sound]) {
    unawaited(
        _guard(() => _channel.invokeMethod<void>(method, sound?.assetPath)));
  }

  void play(Sfx sfx, AppSettings settings) {
    if (_disposed || !settings.sound) return;
    if (_native) {
      _send('play', sfx);
      return;
    }
    if (_pool.length < 4) _pool.add(_Voice(_createPlayer));
    _pool[_nextIdx].play(sfx);
    _nextIdx = (_nextIdx + 1) % 4;
  }

  void stopAll() {
    if (_disposed) return;
    if (_native) {
      _send('stop');
    } else {
      for (final voice in _pool) {
        voice.stop();
      }
    }
  }

  void hapticLight(AppSettings settings) {
    if (!settings.haptics) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void hapticMedium(AppSettings settings) {
    if (!settings.haptics) return;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  void hapticHeavy(AppSettings settings) {
    if (!settings.haptics) return;
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  void hapticSelection(AppSettings settings) {
    if (!settings.haptics) return;
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_native) _send('dispose');
    for (final voice in _pool) {
      voice.dispose();
    }
    _pool.clear();
  }
}

Future<void> _guard(Future<void> Function() action) async {
  try {
    await action();
  } catch (error) {
    if (kDebugMode) debugPrint('Sound effect unavailable: $error');
  }
}

// Serialize work per voice, so a slow load never blocks the other three.
class _Voice {
  _Voice(this._createPlayer);
  final AudioPlayer Function() _createPlayer;
  AudioPlayer? _player;
  bool _configured = false;
  Future<void> _pending = Future.value();
  int _generation = 0;

  void play(Sfx sound) {
    final generation = ++_generation;
    _pending = _pending.then((_) => _guard(() async {
          if (generation != _generation) return;
          final player = _player ??= _createPlayer();
          if (!_configured) {
            await player.setReleaseMode(ReleaseMode.stop);
            await player.setVolume(0.85);
            _configured = true;
          }
          if (player.state == PlayerState.playing) await player.stop();
          if (generation != _generation) return;
          await player.setSource(AssetSource(sound.assetPath));
          if (generation == _generation) await player.resume();
        }));
  }

  void stop() {
    _generation++;
    _pending = _pending.then((_) => _guard(() async {
          await _player?.stop();
        }));
  }

  void dispose() {
    _generation++;
    _pending = _pending.then((_) => _guard(() async {
          await _player?.dispose();
        }));
  }
}
