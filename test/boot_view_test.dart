import 'dart:async';

import 'package:cognitive_simulator/app.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedStorage extends StorageService {
  final Completer<SaveData> completer = Completer<SaveData>();
  SaveData _mem = SaveData();

  @override
  Future<SaveData> load() async {
    _mem = await completer.future;
    return _mem;
  }

  @override
  Future<void> save(SaveData data) async {
    _mem = SaveData.fromJsonString(data.toJsonString());
  }
}

class _InstantStorage extends StorageService {
  SaveData _mem;
  _InstantStorage(this._mem);

  @override
  Future<SaveData> load() async => _mem;

  @override
  Future<void> save(SaveData data) async {
    _mem = SaveData.fromJsonString(data.toJsonString());
  }
}

void main() {
  testWidgets('Splash waits for storage init before routing returning user to lobby',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _DelayedStorage();
    final ctrl = AppController(storage: storage);

    await tester.pumpWidget(
      CognitiveSimulatorApp(
        controller: ctrl,
        feedback: FeedbackService(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('boot-splash')), findsOneWidget);
    expect(find.text('COGNITIVE'), findsOneWidget);
    expect(find.text('SIMULATOR'), findsOneWidget);

    // Even after the timeline completes and user taps, splash waits for storage.
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('boot-splash')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('boot-splash')), findsOneWidget);

    // Once storage resolves with profileSet=true, splash finishes cleanly into Lobby.
    storage.completer.complete(
      SaveData(
        profileSet: true,
        settings: const AppSettings(sound: false, haptics: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('boot-splash')), findsNothing);
    expect(find.text('My Progress'), findsOneWidget);
  });

  testWidgets('Splash can be tapped to skip once storage is ready (new user -> StartView)',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final data = SaveData(
      profileSet: false,
      settings: const AppSettings(sound: false, haptics: false, reduceMotion: true),
    );
    final ctrl = AppController(storage: _InstantStorage(data), initial: data);

    await tester.pumpWidget(
      CognitiveSimulatorApp(
        controller: ctrl,
        feedback: FeedbackService(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('boot-splash')), findsOneWidget);

    await tester.tap(find.byKey(const Key('boot-splash')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('boot-splash')), findsNothing);
    expect(find.byKey(const Key('btn-start-session')), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(1032, 1376),
  ]) {
    testWidgets('Splash renders cleanly without overflow on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final data = SaveData(
        profileSet: false,
        settings: const AppSettings(sound: false, haptics: false),
      );
      final ctrl = AppController(storage: _InstantStorage(data), initial: data);

      await tester.pumpWidget(
        CognitiveSimulatorApp(
          controller: ctrl,
          feedback: FeedbackService(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byKey(const Key('boot-splash')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Let splash complete naturally to avoid pending timers on teardown.
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('btn-start-session')), findsOneWidget);
    });
  }
}
