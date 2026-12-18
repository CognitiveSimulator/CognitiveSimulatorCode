import 'package:cognitive_simulator/app.dart';
import 'package:cognitive_simulator/core/ad_service.dart';
import 'package:cognitive_simulator/core/catalog.dart';
import 'package:cognitive_simulator/core/feedback_service.dart';
import 'package:cognitive_simulator/core/game_artwork.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStorage extends StorageService {
  SaveData _mem;
  _FakeStorage([SaveData? initial]) : _mem = initial ?? SaveData();

  @override
  Future<SaveData> load() async => _mem;

  @override
  Future<void> save(SaveData data) async {
    _mem = SaveData.fromJsonString(data.toJsonString());
  }
}

class _TestAds extends RewardedAdService {
  final results = [
    RewardResult.unavailable,
    RewardResult.dismissed,
    RewardResult.earned
  ];
  int privacyVisits = 0;

  @override
  Future<RewardResult> show({bool Function()? cancelled}) async =>
      results.removeAt(0);

  @override
  Future<bool> privacyOptionsRequired() async => true;

  @override
  Future<bool> showPrivacyOptions() async {
    privacyVisits++;
    return true;
  }
}

void main() {
  for (final reduced in [true, false]) {
    testWidgets('Small phone start and lobby, reduceMotion=$reduced',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final data = SaveData(
          profileSet: false,
          settings:
              AppSettings(sound: false, haptics: false, reduceMotion: reduced));
      final ctrl = AppController(storage: _FakeStorage(data), initial: data);
      await tester
          .pumpWidget(CognitiveSimulatorApp(controller: ctrl, skipBoot: true));
      await tester.pump(const Duration(milliseconds: 300));
      if (reduced) expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.tap(find.byKey(const Key('btn-start-session')));
      await tester.pumpAndSettle();
      expect(find.text('My Progress'), findsOneWidget);
      expect(find.text('0/6'), findsOneWidget);
      expect(find.byKey(const Key('card-reaction')), findsOneWidget);
      for (final game in kSkillTests) {
        final description = find.text(game.desc);
        await tester.ensureVisible(description);
        await tester.pumpAndSettle();
        expect(description.hitTestable(), findsOneWidget);
      }
    });
  }
  testWidgets(
      'Small phone can select the last mode and keep the start button visible',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final data = SaveData(
        profileSet: true,
        settings: const AppSettings(
            sound: false, haptics: false, reduceMotion: false));
    final ctrl = AppController(storage: _FakeStorage(data), initial: data);
    await tester
        .pumpWidget(CognitiveSimulatorApp(controller: ctrl, skipBoot: true));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('card-cps'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    final last = kTestMap['cps']!.modes.last;
    final option = find.byKey(Key('mode-${last.id}'));
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: option, matching: find.byIcon(Icons.check_circle_rounded)),
        findsOneWidget);
    await tester.tap(find.text('START TEST'));
    await tester.pumpAndSettle();
    expect(find.text(last.label), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn-test-back')));
    await tester.pumpAndSettle();
  });

  testWidgets('Pause, finish, view board, retry and return to the lobby',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sample = SaveData(
        profileSet: true,
        settings: const AppSettings(
            sound: false, haptics: false, reduceMotion: true));
    final ctrl = AppController(storage: _FakeStorage(sample), initial: sample);
    await tester
        .pumpWidget(CognitiveSimulatorApp(controller: ctrl, skipBoot: true));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('card-cps'));
    await tester.scrollUntilVisible(card, 180,
        scrollable: find.byType(Scrollable).first);
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(card);
    await tap(find.text('START TEST'));
    final pad = find.byKey(const Key('cps-pad'));
    await tester.tap(pad);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('btn-test-pause')));
    await tester.pump(const Duration(seconds: 3));
    expect(ctrl.state.runs, 0);
    await tester.tap(find.text('RESUME'));
    await tester.pump();
    await tester.tap(pad);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet-result')), findsOneWidget);
    expect(ctrl.state.results['cps']!['s1']!.single.metrics['clicks'], 2);
    expect(find.textContaining('Source:'), findsNothing);
    expect(find.byType(SelectableText), findsNothing);
    await tap(find.text('LOCAL BOARD'));
    expect(find.text('LOCAL BOARD · THIS DEVICE'), findsOneWidget);
    await tap(find.text('AGAIN'));
    await tester.tap(pad);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(ctrl.state.runs, 2);
    expect(find.textContaining('Previous'), findsOneWidget);
    await tap(find.text('LOBBY'));
    expect(find.byKey(const Key('dock-profile')), findsOneWidget);
  });

  testWidgets(
      'Full shell, 16 cards, 60% sheet constraint, and reward unlock flow',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final storage = _FakeStorage(
      SaveData(
        profileSet: false,
        settings:
            const AppSettings(sound: false, haptics: false, reduceMotion: true),
      ),
    );
    final ctrl = AppController(storage: storage);
    final ads = _TestAds();

    await tester.pumpWidget(
      CognitiveSimulatorApp(
        controller: ctrl,
        feedback: FeedbackService(),
        adService: ads,
        skipBoot: true,
      ),
    );
    await tester.pumpAndSettle();

    // Start view -> Lobby
    expect(find.byKey(const Key('btn-start-session')), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn-start-session')));
    await tester.pumpAndSettle();

    // All 16 cards exist (scrollable)
    for (final t in kAllTests) {
      await tester.scrollUntilVisible(
        find.byKey(Key('card-${t.id}')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final card = find.byKey(Key('card-${t.id}'));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(t.desc)),
          findsOneWidget);
    }

    // All 5 skill games start locked
    for (final s in kSkillTests) {
      expect(ctrl.isUnlocked(s), isFalse);
    }

    // Tap locked skill game -> opens RewardAdSheet <= 60% height
    await tester.tap(find.byKey(const Key('card-counter')));
    await tester.pumpAndSettle();
    final adCard = find.byKey(const Key('sheet-reward-ad'));
    expect(adCard, findsOneWidget);
    expect(tester.getSize(adCard).height, lessThanOrEqualTo(932 * 0.60 + 0.5));

    // Cancel does NOT unlock
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();
    expect(ctrl.isUnlocked(kTestMap['counter']!), isFalse);

    // A failed load and an early dismissal must leave the game locked.
    await tester.tap(find.byKey(const Key('card-counter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WATCH AD'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No ad available'), findsOneWidget);
    expect(ctrl.isUnlocked(kTestMap['counter']!), isFalse);
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ad closed'), findsOneWidget);
    expect(ctrl.isUnlocked(kTestMap['counter']!), isFalse);
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();

    expect(ctrl.isUnlocked(kTestMap['counter']!), isTrue);
    expect((await storage.load()).unlocked['counter'], isTrue);
    expect(ctrl.state.unlocked.values.where((v) => v), hasLength(1));
    final modeCard = find.byKey(const Key('sheet-mode'));
    expect(modeCard, findsOneWidget);
    expect(
        tester.getSize(modeCard).height, lessThanOrEqualTo(932 * 0.60 + 0.5));
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    // Verify all 4 Dock sheets obey <= 60% height constraint
    for (final entry in const [
      ('dock-profile', 'sheet-profile'),
      ('dock-records', 'sheet-records'),
      ('dock-settings', 'sheet-settings'),
      ('dock-how', 'sheet-how'),
    ]) {
      await tester.tap(find.byKey(Key(entry.$1)));
      await tester.pumpAndSettle();
      final sheet = find.byKey(Key(entry.$2));
      expect(sheet, findsOneWidget);
      expect(
        tester.getSize(sheet).height,
        lessThanOrEqualTo(932 * 0.60 + 0.5),
        reason: '${entry.$2} exceeded 60% max height',
      );
      if (entry.$1 == 'dock-settings') {
        expect(find.textContaining('Sources:'), findsNothing);
        await tester.ensureVisible(find.text('MANAGE'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('MANAGE'));
        await tester.pumpAndSettle();
        expect(ads.privacyVisits, 1);
      }
      if (entry.$1 == 'dock-records') {
        await tester.tap(find.text(kCoreTests.first.name).last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sheet-records-detail')), findsOneWidget);
        expect(find.textContaining('Source:'), findsNothing);
        await tester.tap(find.text('BACK'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }
  });

  for (final (size, top, bottom, columns) in const [
    (Size(320, 568), 20.0, 0.0, 2),
    (Size(375, 667), 20.0, 0.0, 2),
    (Size(375, 812), 50.0, 34.0, 2),
    (Size(430, 932), 59.0, 34.0, 2),
    (Size(744, 1133), 24.0, 20.0, 3),
    (Size(768, 1024), 24.0, 0.0, 3),
    (Size(834, 1194), 24.0, 20.0, 3),
    (Size(1032, 1376), 24.0, 20.0, 3),
  ]) {
    testWidgets('All 16 games show instructions, launch and return on $size',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      final insets = FakeViewPadding(top: top, bottom: bottom);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final unlocked = {for (final s in kSkillTests) s.id: true};
      final initData = SaveData(
        profileSet: false,
        unlocked: unlocked,
        settings:
            const AppSettings(sound: false, haptics: false, reduceMotion: true),
      );
      final storage = _FakeStorage(initData);
      final ctrl = AppController(storage: storage, initial: initData);

      await tester.pumpWidget(
        CognitiveSimulatorApp(
          controller: ctrl,
          feedback: FeedbackService(),
          skipBoot: true,
        ),
      );
      await tester.pumpAndSettle();

      final start = find.byKey(const Key('btn-start-session'));
      expect(tester.getBottomRight(start).dy,
          lessThanOrEqualTo(size.height - bottom));
      await tester.tap(start);
      await tester.pumpAndSettle();

      // Use global coordinates to check the painted, tappable bounds.
      final first = find.byKey(const Key('dock-profile'));
      final last = find.byKey(const Key('dock-how'));
      expect(tester.getTopLeft(first).dx, closeTo(0, .1));
      expect(tester.getBottomRight(last).dx, closeTo(size.width, .1));
      expect(tester.getBottomRight(last).dy, closeTo(size.height - bottom, .1));
      double cardTop(int index) =>
          tester.getTopLeft(find.byKey(Key('card-${kCoreTests[index].id}'))).dy;
      expect(cardTop(columns - 1), closeTo(cardTop(0), .1));
      expect(cardTop(columns), greaterThan(cardTop(0)));

      for (final t in kAllTests) {
        await tester.scrollUntilVisible(
          find.byKey(Key('card-${t.id}')),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(Key('card-${t.id}')));
        await tester.pumpAndSettle();
        final sheet = find.byKey(const Key('sheet-mode'));
        expect(tester.getSize(sheet).height,
            lessThanOrEqualTo(size.height * .60 + .5));
        expect(find.descendant(of: sheet, matching: find.text(t.desc)),
            findsOneWidget);
        expect(find.text('START TEST').hitTestable(), findsOneWidget);
        await tester.tap(find.text('START TEST'));
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byKey(const Key('btn-test-back')), findsOneWidget);
        expect(tester.getTopLeft(find.byKey(const Key('btn-test-back'))).dy,
            greaterThanOrEqualTo(top));
        expect(
            tester.getBottomRight(find.byKey(const Key('btn-test-restart'))).dy,
            lessThanOrEqualTo(size.height - bottom));
        expect(tester.widget<GameArtwork>(find.byType(GameArtwork)).id, t.id);
        expect(find.text(t.modes.first.label), findsWidgets);
        await tester.tap(find.byKey(const Key('btn-test-back')));
        await tester.pump(const Duration(milliseconds: 120));
      }
    });
  }
}
