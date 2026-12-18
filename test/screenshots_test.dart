import 'dart:io';
import 'dart:ui' as ui;

import 'package:cognitive_simulator/app.dart';
import 'package:cognitive_simulator/core/catalog.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadRealFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? r'D:\src\flutter';
  final fontDir = '$flutterRoot/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  var loadedRoboto = false;
  for (final name in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf'
  ]) {
    final f = File('$fontDir/$name');
    if (f.existsSync()) {
      final bytes = await f.readAsBytes();
      roboto.addFont(Future.value(ByteData.sublistView(bytes)));
      loadedRoboto = true;
    }
  }
  if (loadedRoboto) await roboto.load();

  final iconsFile = File('$fontDir/MaterialIcons-Regular.otf');
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
}

class _MemStorage extends StorageService {
  SaveData _data;
  _MemStorage(this._data);
  @override
  Future<SaveData> load() async => _data;
  @override
  Future<void> save(SaveData data) async => _data = data;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image =
      await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
  expect(Size(image.width.toDouble(), image.height.toDouble()),
      tester.view.physicalSize);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final outDir = Directory(const String.fromEnvironment('SCREENSHOT_DIR',
      defaultValue: 'assets/store_screenshots'));
  if (!outDir.existsSync()) outDir.createSync(recursive: true);
  final file = File('${outDir.path}/$filename');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(byteData!.buffer.asUint8List());
}

void main() {
  for (final (device, pixels, ratio, prefix) in const [
    ('iPhone', Size(1290, 2796), 3.0, ''),
    ('iPad', Size(2064, 2752), 2.0, 'ipad/'),
  ]) {
    testWidgets('Export 6 portrait screenshots for $device', (tester) async {
      await tester.runAsync(loadRealFonts);
      tester.view.physicalSize = pixels;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Decode artwork on the real event loop before taking a frame in fake time.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      final context = tester.element(find.byType(ScaffoldMessenger));
      await tester.runAsync(() async {
        for (final file in ['brain', 'icons']) {
          await precacheImage(AssetImage('assets/ui/$file.png'), context,
              onError: (error, stack) => fail('Cannot load $file: $error'));
        }
      });
      final boundaryKey = GlobalKey();
      Future<void> capture(String name) async {
        await tester
            .runAsync(() => _capture(tester, boundaryKey, '$prefix$name'));
      }

      final sample = SaveData(
        profileSet: false,
        runs: 14,
        unlocked: {'dino': true},
        settings:
            const AppSettings(sound: false, haptics: false, reduceMotion: true),
      );
      sample.results['reaction'] = {
        'five': [
          const RunRecord(
              ts: 1765100000000,
              mode: 'five',
              metrics: {'avg': 242, 'best': 218}),
        ],
      };
      sample.results['aim'] = {
        'targets': [
          const RunRecord(
              ts: 1765100001000,
              mode: 'targets',
              metrics: {'accuracy': 94, 'hits': 30, 'avgMs': 390}),
        ],
      };
      sample.results['sequence'] = {
        'classic': [
          const RunRecord(
              ts: 1765100002000, mode: 'classic', metrics: {'level': 9}),
        ],
      };
      sample.results['stroop'] = {
        'classic': [
          const RunRecord(
              ts: 1765100003000,
              mode: 'classic',
              metrics: {'accuracy': 96, 'avgRt': 520}),
        ],
      };
      sample.results['time'] = {
        'target': [
          const RunRecord(
              ts: 1765100004000,
              mode: 'target',
              metrics: {'score': 91, 'err': 9.0}),
        ],
      };
      sample.results['rotation'] = {
        'match': [
          const RunRecord(
              ts: 1765100005000,
              mode: 'match',
              metrics: {'accuracy': 83, 'avgRt': 1420}),
        ],
      };

      final ctrl = AppController(storage: _MemStorage(sample), initial: sample);

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: CognitiveSimulatorApp(
            controller: ctrl,
            feedback: FeedbackService(),
            skipBoot: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 01 Start
      await capture('01_start.png');

      // 02 Lobby
      await tester.tap(find.byKey(const Key('btn-start-session')));
      await tester.pumpAndSettle();
      await capture('02_lobby.png');

      // 03 Profile radar
      await tester.tap(find.byKey(const Key('dock-profile')));
      await tester.pumpAndSettle();
      await capture('03_profile.png');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // 04 Assessment gameplay (Stroop)
      await tester.scrollUntilVisible(
        find.byKey(const Key('card-stroop')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('card-stroop')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('START TEST'));
      await tester.pumpAndSettle();
      await capture('04_stroop_test.png');
      await tester.tap(find.byKey(const Key('btn-test-back')));
      await tester.pumpAndSettle();

      // 05 Skill game locked reward sheet
      await tester.scrollUntilVisible(
        find.byKey(const Key('card-coreball')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('card-coreball')));
      await tester.pumpAndSettle();
      await capture('05_unlock_skill.png');
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      // 06 Mode sheet
      await tester.scrollUntilVisible(
        find.byKey(const Key('card-dino')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('card-dino')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('START TEST'));
      await tester.pump(const Duration(milliseconds: 250));
      await capture('06_dino_skill.png');
      await tester.tap(find.byKey(const Key('btn-test-back')));
      await tester.pump();

      expect(kAllTests.length, 16);
    });
  }
}
