import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/ad_service.dart';
import 'core/facebook_service.dart';
import 'core/feedback_service.dart';
import 'core/models.dart';
import 'core/runtime_guard.dart';
import 'core/storage_service.dart';
import 'core/theme.dart';
import 'modules/floating_bubble/floating_bubble.dart';
import 'games/game_registry.dart';
import 'sheets/dock_sheets.dart';
import 'sheets/mode_and_ad_sheets.dart';
import 'sheets/result_sheet.dart';
import 'views/boot_view.dart';
import 'views/lobby_view.dart';
import 'views/privacy_policy_view.dart';
import 'views/start_view.dart';
import 'views/test_view.dart';

enum _AppView { boot, start, lobby, test }

/// Keep the available aspect ratio while enlarging controls on tablets.
/// A wide system window still gets a portrait play area.
class _PortraitStage extends StatelessWidget {
  const _PortraitStage({required this.reduceMotion, required this.child});

  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return LayoutBuilder(builder: (context, bounds) {
      final height = bounds.maxHeight;
      final width = math.min(bounds.maxWidth, height * .8);
      if (width <= 0 || height <= 0) return const SizedBox.shrink();

      // Leave room for three cards and a full game board on iPad. Only
      // scale down in windows smaller than a compact phone's safe area.
      final tabletScale = math.min(width / 600, height / 840);
      final compactScale = math.min(width / 320, height / 548);
      final scale = math.min(compactScale, math.max(1.0, tabletScale));
      final size = Size(width, height) / scale;
      return SizedBox.expand(
        child: FittedBox(
          child: SizedBox.fromSize(
            size: size,
            child: MediaQuery(
              data: media.copyWith(
                size: size,
                disableAnimations: media.disableAnimations || reduceMotion,
              ),
              child: child,
            ),
          ),
        ),
      );
    });
  }
}

enum _OverlayType {
  none,
  mode,
  rewardAd,
  result,
  pause,
  profile,
  records,
  settings,
  howTo,
}

class CognitiveSimulatorApp extends StatefulWidget {
  final AppController? controller;
  final FeedbackService? feedback;
  final RewardedAdService? adService;
  final bool skipBoot;

  const CognitiveSimulatorApp({
    super.key,
    this.controller,
    this.feedback,
    this.adService,
    this.skipBoot = false,
  });

  @override
  State<CognitiveSimulatorApp> createState() => _CognitiveSimulatorAppState();
}

class _CognitiveSimulatorAppState extends State<CognitiveSimulatorApp>
    with WidgetsBindingObserver {
  late final AppController _ctrl;
  late final Future<void> _initFuture;
  late final RewardedAdService _ads;
  bool _showPrivacyOptions = false;

  Future<void> _checkPrivacyOptions() async {
    final required = await _ads.privacyOptionsRequired();
    if (mounted && required != _showPrivacyOptions) {
      setState(() => _showPrivacyOptions = required);
    }
  }

  late final FeedbackService _feedback;
  late final bool _ownsController;
  late final bool _ownsFeedback;

  _AppView _view = _AppView.boot;
  bool _fadeFromBoot = false;
  _OverlayType _overlay = _OverlayType.none;
  bool _showPrivacyPolicy = false;

  TestSpec? _activeTest;
  ModeSpec? _activeMode;
  GameRuntime? _runtime;
  int _runCounter = 0;
  final _testProgress = ValueNotifier<double>(0);
  List<TextSpan> _testHint = const [];

  RunRecord? _lastRecord;
  bool _lastIsBest = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _ownsFeedback = widget.feedback == null;
    _ctrl = widget.controller ?? AppController(storage: StorageService());
    _feedback = widget.feedback ?? FeedbackService();
    _ctrl.addListener(_onControllerChanged);
    _ads = widget.adService ?? AdMobRewardedAdService();
    _checkPrivacyOptions();

    if (widget.skipBoot) {
      _view = _ctrl.state.profileSet ? _AppView.lobby : _AppView.start;
    }
    _initFuture = _ctrl.init().then((_) {
      if (mounted) _feedback.prepare(_ctrl.state.settings);
    });
    // After the first frame. requestTracking waits until resumed, then
    // another frame plus a settle delay, so the system sheet is not swallowed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(FacebookService.instance.requestTracking());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _runtime?.dispose();
    _testProgress.dispose();
    _ctrl.removeListener(_onControllerChanged);
    if (_ownsController) _ctrl.dispose();
    if (_ownsFeedback) _feedback.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _feedback.stopAll();
    }
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive) &&
        _view == _AppView.test &&
        _overlay == _OverlayType.none &&
        _runtime != null &&
        !_runtime!.isDone) {
      _openPause();
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _disposeRuntime() {
    _runtime?.dispose();
    _runtime = null;
  }

  void _gotoLobby() {
    _disposeRuntime();
    setState(() {
      _overlay = _OverlayType.none;
      _showPrivacyPolicy = false;
      _view = _AppView.lobby;
    });
  }

  void _openPrivacyPolicy() {
    _feedback.play(Sfx.tap, _ctrl.state.settings);
    setState(() => _showPrivacyPolicy = true);
  }

  void _openTestCard(TestSpec test) {
    _feedback.play(Sfx.tap, _ctrl.state.settings);
    setState(() {
      _activeTest = test;
      _overlay =
          _ctrl.isUnlocked(test) ? _OverlayType.mode : _OverlayType.rewardAd;
    });
  }

  void _startRun(TestSpec test, String modeId) {
    _disposeRuntime();
    final mode = test.modeById(modeId);
    _runCounter++;
    late final GameRuntime rt;
    rt = GameRuntime(
      test: test,
      mode: mode,
      controller: _ctrl,
      feedback: _feedback,
      onProgress: (p) {
        if (!mounted || p == _testProgress.value) return;
        if (p == 0 || p == 1 || (p - _testProgress.value).abs() >= 0.003) {
          _testProgress.value = p;
        }
      },
      onHint: (spans) {
        if (mounted) setState(() => _testHint = spans);
      },
      onExitToLobby: _gotoLobby,
      onFinish: (metrics, {String? message}) async {
        final outcome =
            await _ctrl.recordRun(test, mode.id, metrics, message: message);
        if (!mounted || _runtime != rt || rt.isDisposed) return;
        _feedback.play(
          outcome.isPersonalBest ? Sfx.personalBest : Sfx.levelUp,
          _ctrl.state.settings,
        );
        _feedback.hapticMedium(_ctrl.state.settings);
        if (!mounted) return;
        setState(() {
          _lastRecord = outcome.record;
          _lastIsBest = outcome.isPersonalBest;
          _overlay = _OverlayType.result;
        });
      },
    );

    setState(() {
      _activeTest = test;
      _activeMode = mode;
      _runtime = rt;
      _testProgress.value = 0;
      _testHint = const [];
      _overlay = _OverlayType.none;
      _view = _AppView.test;
    });
  }

  void _openPause() {
    if (_runtime == null || _runtime!.isDone) return;
    _runtime?.setPaused(true);
    setState(() => _overlay = _OverlayType.pause);
  }

  void _resumeFromPause() {
    _runtime?.setPaused(false);
    setState(() => _overlay = _OverlayType.none);
  }

  void _handleDock(DockAction action) {
    _feedback.play(Sfx.tap, _ctrl.state.settings);
    setState(() {
      switch (action) {
        case DockAction.profile:
          _overlay = _OverlayType.profile;
          break;
        case DockAction.records:
          _overlay = _OverlayType.records;
          break;
        case DockAction.settings:
          _checkPrivacyOptions();
          _overlay = _OverlayType.settings;
          break;
        case DockAction.howTo:
          _overlay = _OverlayType.howTo;
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: (context, child) =>
          !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
              ? FloatingBubbleHost(child: child!)
              : child!,
      title: 'Cognitive Simulator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.bgOuter,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.cy,
          secondary: AppColors.crimson,
          surface: AppColors.bg,
        ),
      ),
      home: Scaffold(
        backgroundColor: AppColors.bgOuter,
        body: Stack(
          fit: StackFit.expand,
          children: [
            AmbientBackdrop(
              child: SafeArea(
                child: _PortraitStage(
                  reduceMotion: _ctrl.state.settings.reduceMotion,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildActiveView(),
                      if (_overlay != _OverlayType.none) _buildOverlay(),
                      if (_ctrl.toastMessage != null)
                        _buildToast(_ctrl.toastMessage!),
                    ],
                  ),
                ),
              ),
            ),
            if (_showPrivacyPolicy)
              PrivacyPolicyView(
                onClose: () => setState(() => _showPrivacyPolicy = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _wrapBootEntry(Widget child) {
    if (!_fadeFromBoot) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: uiDuration(context, 240),
      curve: Curves.easeOutCubic,
      onEnd: () {
        if (mounted && _fadeFromBoot) {
          setState(() => _fadeFromBoot = false);
        }
      },
      builder: (_, value, c) => Opacity(opacity: value, child: c),
      child: child,
    );
  }

  Widget _buildActiveView() {
    switch (_view) {
      case _AppView.boot:
        return BootView(
          reduceMotion: _ctrl.state.settings.reduceMotion,
          ready: _initFuture,
          onComplete: () {
            if (!mounted) return;
            setState(() {
              _fadeFromBoot = !_ctrl.state.settings.reduceMotion;
              _view = _ctrl.state.profileSet ? _AppView.lobby : _AppView.start;
            });
          },
        );
      case _AppView.start:
        return _wrapBootEntry(StartView(
          reduceMotion: _ctrl.state.settings.reduceMotion,
          onStartSession: () async {
            _feedback.play(Sfx.levelUp, _ctrl.state.settings);
            await _ctrl.markProfileStarted();
            if (mounted) setState(() => _view = _AppView.lobby);
          },
        ));
      case _AppView.lobby:
        return _wrapBootEntry(LobbyView(
          controller: _ctrl,
          onOpenTest: _openTestCard,
          onDockAction: _handleDock,
        ));
      case _AppView.test:
        final t = _activeTest!;
        final m = _activeMode!;
        final rt = _runtime!;
        return TestView(
          test: t,
          mode: m,
          progress: _testProgress,
          hintSpans: _testHint,
          gameWidget:
              buildGameWidget(rt, ValueKey('run-$_runCounter-${t.id}-${m.id}')),
          onBack: _gotoLobby,
          onPause: _openPause,
          onRestart: () => _startRun(t, m.id),
        );
    }
  }

  Widget _buildOverlay() {
    switch (_overlay) {
      case _OverlayType.mode:
        return ModeSheet(
          saveData: _ctrl.state,
          test: _activeTest!,
          onSelectTap: () => _feedback.play(Sfx.tap, _ctrl.state.settings),
          onCancel: () => setState(() => _overlay = _OverlayType.none),
          onStart: (modeId) => _startRun(_activeTest!, modeId),
        );
      case _OverlayType.rewardAd:
        final t = _activeTest!;
        return RewardAdSheet(
          test: t,
          adService: _ads,
          onCancel: () => setState(() => _overlay = _OverlayType.none),
          onUnlocked: () async {
            await _ctrl.unlockSkill(t.id);
            if (!mounted) return;
            _feedback.play(Sfx.unlock, _ctrl.state.settings);
            _feedback.hapticMedium(_ctrl.state.settings);
            _ctrl.showToast('Game unlocked');
            if (_overlay == _OverlayType.rewardAd && _activeTest == t) {
              setState(() => _overlay = _OverlayType.mode);
            }
          },
        );
      case _OverlayType.result:
        return ResultSheet(
          test: _activeTest!,
          record: _lastRecord!,
          isPersonalBest: _lastIsBest,
          saveData: _ctrl.state,
          reduceMotion: _ctrl.state.settings.reduceMotion,
          onLobby: _gotoLobby,
          onAgain: () => _startRun(_activeTest!, _lastRecord!.mode),
        );
      case _OverlayType.pause:
        return PauseSheet(
          onResume: _resumeFromPause,
          onQuit: _gotoLobby,
        );
      case _OverlayType.profile:
        return ProfileSheet(
          saveData: _ctrl.state,
          onClose: () => setState(() => _overlay = _OverlayType.none),
        );
      case _OverlayType.records:
        return RecordsSheet(
          saveData: _ctrl.state,
          onClose: () => setState(() => _overlay = _OverlayType.none),
        );
      case _OverlayType.settings:
        return SettingsSheet(
          settings: _ctrl.state.settings,
          onAdPrivacy: !_showPrivacyOptions
              ? null
              : () async {
                  final shown = await _ads.showPrivacyOptions();
                  if (mounted && !shown) {
                    _ctrl.showToast('Privacy options unavailable');
                  }
                },
          onPrivacyPolicy: _openPrivacyPolicy,
          onChanged: (next) {
            if (next.sound) {
              _feedback.prepare(next);
            } else if (_ctrl.state.settings.sound) {
              _feedback.stopAll();
            }
            _feedback.play(Sfx.tap, next);
            _ctrl.updateSettings(next);
          },
          onReset: () async {
            await _ctrl.resetAll();
            _ctrl.showToast('Progress reset');
            _gotoLobby();
          },
          onClose: () => setState(() => _overlay = _OverlayType.none),
        );
      case _OverlayType.howTo:
        return HowToSheet(
          onClose: () => setState(() => _overlay = _OverlayType.none),
        );
      case _OverlayType.none:
        return const SizedBox.shrink();
    }
  }

  Widget _buildToast(String msg) {
    return Positioned(
      left: 24,
      right: 24,
      bottom: 88,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: const Color(0xEB0C3040),
              border: Border.all(color: AppColors.cy.withValues(alpha: 0.65)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  offset: Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Text(
              msg.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.cy2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
