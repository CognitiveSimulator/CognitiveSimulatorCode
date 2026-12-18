import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Player extends Fake implements AudioPlayer {
  @override
  PlayerState state = PlayerState.stopped;
  final events = <String>[];
  Completer<void>? loading;
  Completer<void>? stopping;

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async => events.add(mode.name);

  @override
  Future<void> setVolume(double volume) async => events.add('volume $volume');

  @override
  Future<void> setSource(Source source) async {
    events.add((source as AssetSource).path);
    await loading?.future;
  }

  @override
  Future<void> resume() async {
    events.add('resume');
    state = PlayerState.playing;
  }

  @override
  Future<void> stop() async {
    events.add('stopping');
    await stopping?.future;
    state = PlayerState.stopped;
    events.add('stopped');
  }

  @override
  Future<void> dispose() async => events.add('disposed');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const enabled = AppSettings();
  const muted = AppSettings(sound: false);
  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test('all bundled WAV cues share the playback graph format', () async {
    for (final sound in Sfx.values) {
      final data = await rootBundle.load('assets/${sound.assetPath}');
      expect(data.lengthInBytes, greaterThan(44), reason: sound.name);
      expect(data.getUint32(8), 0x57415645, reason: sound.name); // WAVE
      expect(data.getUint32(12), 0x666d7420, reason: sound.name); // fmt
      expect(data.getUint16(22, Endian.little), 1, reason: sound.name);
      expect(data.getUint32(24, Endian.little), 44100, reason: sound.name);
    }
  });

  test(
      'iOS preloads each bundled cue once and sends play/stop/dispose in order',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const channel = MethodChannel('cognitive_simulator/sfx');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final service = FeedbackService();
    service.prepare(muted);
    service.play(Sfx.tap, muted);
    expect(calls, isEmpty);
    service.prepare(enabled);
    service.prepare(enabled);
    service.play(Sfx.tap, enabled);
    service.play(Sfx.hit, enabled);
    service.stopAll();
    service.dispose();
    service.dispose();
    service.play(Sfx.jump, enabled);
    await flush();
    expect(calls.where((c) => c.method == 'preload').map((c) => c.arguments),
        Sfx.values.map((s) => s.assetPath));
    expect(calls.skip(Sfx.values.length).map((c) => c.method),
        ['play', 'play', 'stop', 'dispose']);
    expect(calls.where((c) => c.method == 'play').map((c) => c.arguments),
        [Sfx.tap.assetPath, Sfx.hit.assetPath]);
  });

  test('four concurrent voices wait for stop before reusing a player',
      () async {
    final players = <_Player>[];
    final service = FeedbackService(createPlayer: () {
      final player = _Player();
      players.add(player);
      return player;
    });
    for (var i = 0; i < 4; i++) {
      service.play(Sfx.tap, enabled);
    }
    await flush();
    expect(players, hasLength(4));
    final first = players.first;
    first.stopping = Completer<void>();
    service.play(Sfx.hit, enabled);
    await flush();
    expect(first.events,
        ['stop', 'volume 0.85', Sfx.tap.assetPath, 'resume', 'stopping']);
    first.stopping!.complete();
    await flush();
    expect(first.events.skip(5), ['stopped', Sfx.hit.assetPath, 'resume']);
    expect(players, hasLength(4));
    service.dispose();
    await flush();
    expect(players.every((p) => p.events.last == 'disposed'), isTrue);
  });

  test('muting cancels an in-flight load without playing a late cue', () async {
    final player = _Player()..loading = Completer<void>();
    final service = FeedbackService(createPlayer: () => player);
    service.play(Sfx.tap, enabled);
    await flush();
    expect(player.events.last, Sfx.tap.assetPath);
    service.stopAll();
    player.loading!.complete();
    await flush();
    expect(player.events, isNot(contains('resume')));
    expect(player.events.last, 'stopped');
    service.dispose();
  });

  test('a failed load does not block later playback on the same voice',
      () async {
    final players = List.generate(4, (_) => _Player());
    var index = 0;
    final service = FeedbackService(createPlayer: () => players[index++]);
    final first = players.first..loading = Completer<void>();
    for (var i = 0; i < 4; i++) {
      service.play(Sfx.hit, enabled);
    }
    await flush();
    expect(players.last.events.last, 'resume');
    first.loading!.completeError(PlatformException(code: 'unavailable'));
    await flush();
    first.loading = null;
    service.play(Sfx.jump, enabled);
    await flush();
    expect(first.events.last, 'resume');
    expect(first.events.where((e) => e == 'resume'), hasLength(1));
    service.dispose();
  });
}
