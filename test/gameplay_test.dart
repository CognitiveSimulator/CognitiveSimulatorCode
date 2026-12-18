import 'dart:io';
import 'dart:ui' as ui;
import 'package:cognitive_simulator/core/catalog.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/runtime_guard.dart';
import 'package:cognitive_simulator/core/scoring.dart';
import 'package:cognitive_simulator/core/storage_service.dart';
import 'package:cognitive_simulator/core/theme.dart';
import 'package:cognitive_simulator/games/game_registry.dart';
import 'package:cognitive_simulator/games/skills/coreball_game.dart';
import 'package:cognitive_simulator/views/test_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'screenshots_test.dart' show loadRealFonts;

class _Storage extends StorageService {
  @override
  Future<void> save(SaveData data) async {}
}

class _Session {
  final ctrl = AppController(
      storage: _Storage(),
      initial: SaveData(
          settings: const AppSettings(
              sound: false, haptics: false, reduceMotion: true)));
  final feedback = FeedbackService();
  final boundary = GlobalKey();
  GameRuntime? rt;
  Map<String, double>? result;
  String? detail;
  Future<void> open(WidgetTester tester, String id, [String? mode]) async {
    rt?.dispose();
    final t = kTestMap[id]!;
    result = null;
    detail = null;
    final hints = ValueNotifier<List<TextSpan>>([]);
    final progress = ValueNotifier<double>(0);
    final run = rt = GameRuntime(
        test: t,
        mode: t.modeById(mode ?? t.modes.first.id),
        controller: ctrl,
        feedback: feedback,
        onProgress: (p) => progress.value = p,
        onHint: (v) => hints.value = v,
        onExitToLobby: () {},
        onFinish: (values, {message}) {
          result = values;
          detail = message;
        });
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: RepaintBoundary(
            key: boundary,
            child: Scaffold(
                body: AmbientBackdrop(
                    child: ValueListenableBuilder<List<TextSpan>>(
                      valueListenable: hints,
                      builder: (_, spans, game) => TestView(
                          test: t,
                          mode: run.mode,
                          progress: progress,
                          hintSpans: spans,
                          gameWidget: game!,
                          onPause: () {},
                          onRestart: () {},
                          onBack: () {}),
                      child: buildGameWidget(run, UniqueKey()),
                    ))))));
    await tester.pump();
  }

  void close() {
    rt?.dispose();
    feedback.dispose();
  }
}

_Session _prepare(WidgetTester tester, [Size size = const Size(390, 844)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final s = _Session();
  addTearDown(s.close);
  return s;
}

void main() {
  testWidgets('Every mode lays out on a compact phone', (tester) async {
    await tester.runAsync(loadRealFonts);
    final errors = <String>[];
    final s = _prepare(tester, const Size(320, 568));
    for (final t in kAllTests) {
      for (final m in t.modes) {
        await s.open(tester, t.id, m.id);
        if (t.id == 'schulte') {
          await tester.tap(find.byKey(const Key('schulte-begin')));
        }
        await tester.pump(const Duration(milliseconds: 200));
        final error = tester.takeException();
        if (error != null) errors.add('${t.id} ${m.id} $error');
      }
    }
    s.rt?.dispose();
    expect(errors, isEmpty);
  });

  testWidgets('Flash delay and stopwatches use active time across pauses',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'number');
    final run = s.rt!;
    final watch = run.stopwatch()..start();
    await tester.pump(const Duration(milliseconds: 600));
    run.setPaused(true);
    await tester.pump(const Duration(seconds: 10));
    expect(watch.elapsedMilliseconds, 600);
    expect(find.text('•••'), findsNothing);
    run.setPaused(false);
    await tester.pump(const Duration(milliseconds: 610));
    expect(find.text('•••'), findsOneWidget);
    expect(watch.elapsedMilliseconds, 1210);
    await tester.tap(find.byKey(const Key('num-key-OK')));
    await tester.pump(const Duration(seconds: 1));
    expect(s.result, isNull);
    run.dispose();
  });

  testWidgets(
      'A wrong first sequence scores zero, rapid taps cannot advance twice',
      (tester) async {
    final s = _prepare(tester);
    for (final correct in [false, true]) {
      await s.open(tester, 'sequence');
      await tester.pump(const Duration(milliseconds: 430));
      final idx = List.generate(9, (i) => i).singleWhere((i) =>
          tester
              .widget<AnimatedContainer>(find.byKey(Key('seq-cell-$i')))
              .decoration is BoxDecoration &&
          (tester
                      .widget<AnimatedContainer>(find.byKey(Key('seq-cell-$i')))
                      .decoration! as BoxDecoration)
                  .boxShadow !=
              null);
      await tester.pump(const Duration(milliseconds: 500));
      final cell = find.byKey(Key('seq-cell-${correct ? idx : (idx + 1) % 9}'));
      await tester.tap(cell);
      await tester.tap(cell);
      await tester.pump(const Duration(milliseconds: 600));
      if (correct) {
        expect(find.textContaining('LEVEL 2'), findsOneWidget);
      } else {
        expect(s.result?['level'], 0);
      }
    }
    s.rt?.dispose();
  });

  testWidgets('All 30 targets contribute to the mean, including the first',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'aim');
    await tester.tap(find.byKey(const Key('aim-start')));
    for (int i = 0; i < 30; i++) {
      await tester.pump(Duration(milliseconds: i == 0 ? 1200 : 300));
      await tester.tap(find.byKey(const Key('aim-target')));
    }
    expect(s.result?['hits'], 30);
    expect(s.result?['avgMs'], 330);
    expect(s.result?['accuracy'], 100);
  });

  testWidgets('Reaction rejects early and expired inputs without finishing',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'reaction');
    final pad = find.byKey(const Key('reaction-pad'));
    await tester.tap(pad);
    await tester.tap(pad);
    await tester.pump();
    expect(find.text('TOO EARLY'), findsOneWidget);
    await tester.tap(pad);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('TIMED OUT'), findsOneWidget);
    expect(s.result, isNull);
    await tester.tap(pad);
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(pad);
    await tester.pump(const Duration(milliseconds: 650));
    expect(s.result?['avg'], greaterThan(0));
    expect(s.result?['avg'], s.result?['slowest']);
  });

  testWidgets('Compare varies the longer side and scores all five answers',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'time', 'compare');
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 7));
      await tester.tap(find.byKey(const Key('time-btn-a')));
      await tester.pump(const Duration(milliseconds: 1550));
    }
    expect(s.result?['score'], anyOf(40, 60));
    expect(s.result!['err']! + s.result!['score']!, 100);
  });

  testWidgets('Descending grid records mistakes without adding time',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'schulte');
    await tester.tap(find.text('DESCENDING'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('schulte-begin')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('schulte-1')));
    for (int i = 16; i > 0; i--) {
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(Key('schulte-$i')));
    }
    expect(s.result?['errors'], 1);
    expect(s.result?['sec'], 4.8);
  });

  testWidgets('Runner waits for input and can finish after a missed jump',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'dino');
    for (int i = 0; i < 55; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text('TAP TO RUN'), findsOneWidget);
    expect(s.result, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    for (int i = 0; i < 55; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(s.result?['score'], greaterThan(0));
  });

  testWidgets(
      'Timed aim expires idle targets and keeps an incomplete round off the board',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'aim', 'timed');
    await tester.tap(find.byKey(const Key('aim-start')));
    await tester.pump();
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 2150));
    }
    expect(s.result?['misses'], 3);
    expect(s.result?['complete'], 0);
    final saved = await s.ctrl.recordRun(kTestMap['aim']!, 'timed', s.result!);
    expect(saved.isPersonalBest, isFalse);
    expect(rankedLocalBoard(s.ctrl.state, kTestMap['aim']!, saved.record),
        isEmpty);
  });

  testWidgets('Free Explore requires all 36 different keys, holds never repeat',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'keyboard', 'free');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(find.textContaining('HELD  1'), findsOneWidget);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    for (final key in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ012345678'.split('')) {
      await tester.tap(find.byKey(Key('qkey-$key')));
    }
    expect(s.result, isNull);
    await tester.tap(find.byKey(const Key('qkey-9')));
    expect(s.result?['accuracy'], 100);
  });

  testWidgets('Counter registers one key per down-up and excludes paused time',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'counter');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(seconds: 2));
    s.rt!.setPaused(true);
    await tester.pump(const Duration(seconds: 6));
    s.rt!.setPaused(false);
    await tester.tap(find.byKey(const Key('tap-counter-btn')));
    await tester.pump(const Duration(seconds: 3));
    expect(s.result?['taps'], 2);
  });

  testWidgets('Rhythm challenge scores each two-second interval',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'cps', 'steady');
    for (int i = 0; i < 5; i++) {
      for (int j = 0; j < 9; j++) {
        await tester.tap(find.byKey(const Key('cps-pad')));
      }
      await tester.pump(const Duration(seconds: 2));
    }
    expect(s.result?['clicks'], 45);
    expect(s.detail, contains('Challenge cleared'));
  });

  testWidgets('Maximum purchase includes increasing unit costs',
      (tester) async {
    final s = _prepare(tester);
    s.ctrl.state.idle.points = 100;
    await s.open(tester, 'clicker');
    await tester.tap(find.byKey(const Key('buy-0')));
    await tester.pump();
    await tester.tap(find.text('BUY').first);
    await tester.pump();
    expect(s.ctrl.state.idle.assistants['monkey'], 3);
    expect(s.ctrl.state.idle.points, closeTo(.7, .001));
    s.rt?.dispose();
  });

  test('Coreball contact follows the rendered pin and preserves speed/unlocks',
      () {
    expect(coreballOverlap(0, 123), isTrue);
    expect(coreballOverlap(1.5708, 123), isFalse);
    expect(coreballOverlap(.13, 123), isFalse);
    expect(coreballOverlap(0, 139), isFalse);
    final saved = SaveData.fromJsonString(
        SaveData(coreballSpeed: 1.65, coreballUnlocked: 25).toJsonString());
    expect(saved.coreballSpeed, 1.65);
    expect(saved.coreballUnlocked, 25);
  });

  test('Mode records use the correct objective and break accuracy ties by time',
      () async {
    final s = _Session();
    final aim = kTestMap['aim']!, stroop = kTestMap['stroop']!;
    await s.ctrl
        .recordRun(aim, 'targets', {'accuracy': 100, 'avgMs': 432, 'hits': 30});
    final faster = await s.ctrl
        .recordRun(aim, 'targets', {'accuracy': 90, 'avgMs': 420, 'hits': 30});
    expect(faster.isPersonalBest, isTrue);
    final timed = await s.ctrl
        .recordRun(aim, 'timed', {'hits': 16, 'accuracy': 88, 'complete': 1});
    expect(timed.isPersonalBest, isTrue);
    await s.ctrl.recordRun(stroop, 'classic', {'accuracy': 83, 'avgRt': 557});
    final improved = await s.ctrl
        .recordRun(stroop, 'classic', {'accuracy': 83, 'avgRt': 553});
    expect(improved.isPersonalBest, isTrue);
    s.close();
  });

  test('Schulte boards compare matching order and colour settings', () async {
    final s = _Session();
    final grid = kTestMap['schulte']!;
    await s.ctrl.recordRun(grid, 'g5', {'sec': 19, 'ascending': 1, 'multi': 1});
    await s.ctrl.recordRun(grid, 'g5', {'sec': 21, 'ascending': 0, 'multi': 0});
    final run = await s.ctrl
        .recordRun(grid, 'g5', {'sec': 24, 'ascending': 1, 'multi': 0});
    expect(run.isPersonalBest, isTrue);
    expect(rankedLocalBoard(s.ctrl.state, grid, run.record).single.isCurrent,
        isTrue);
    s.close();
  });

  testWidgets('Rotation accepts drags and keys for all 12 items',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'rotation');
    await tester.drag(
        find.byKey(const Key('rotation-reference')), const Offset(45, 0));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pump(const Duration(milliseconds: 900));
    }
    expect(s.result?['avgRt'], greaterThanOrEqualTo(250));
    expect(s.result?['accuracy'], isNotNull);
  });

  testWidgets('Colour disc skips reveal the answer and count once',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'color', 'animal');
    for (int i = 0; i < 20; i++) {
      await tester.tap(find.byKey(const Key('color-unsure')));
      await tester.pump();
      expect(find.textContaining('ANSWER'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1400));
    }
    expect(s.result?['correct'], 0);
    expect(s.detail, contains('Skipped 20'));
  });

  testWidgets('Coreball unlocks a level in play and restarts there',
      (tester) async {
    final s = _prepare(tester);
    await s.open(tester, 'coreball');
    for (int i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      for (int frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 45));
      }
    }
    await tester.pump(const Duration(seconds: 2));
    expect(s.ctrl.state.coreballUnlocked, 2);
    await s.open(tester, 'coreball');
    expect(find.text('LEVEL 2'), findsOneWidget);
    s.rt!.dispose();
  });

  if (const bool.fromEnvironment('GAME_PREVIEWS')) {
    testWidgets('Render the 16 gameplay screens', (tester) async {
      await tester.runAsync(loadRealFonts);
      final s = _prepare(tester);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      for (var i = 0; i < kAllTests.length; i++) {
        final id = kAllTests[i].id;
        await s.open(tester, id);
        if (id == 'schulte') {
          await tester.tap(find.byKey(const Key('schulte-begin')));
        }
        if (id == 'aim') await tester.tap(find.byKey(const Key('aim-start')));
        await tester.pump(const Duration(milliseconds: 470));
        await tester.pump(const Duration(milliseconds: 120));
        final boundary = s.boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          canvas.drawImage(
              image, Offset((i % 4) * 390.0, (i ~/ 4) * 844.0), Paint());
          image.dispose();
        });
      }
      await tester.runAsync(() async {
        final pic = recorder.endRecording();
        final image = await pic.toImage(1560, 3376);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('build/gameplay.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
        pic.dispose();
      });
      s.rt?.dispose();
    });
  }
}
