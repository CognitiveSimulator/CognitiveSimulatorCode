import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class ObjectTrackingGame extends StatefulWidget {
  final GameRuntime rt;
  const ObjectTrackingGame({super.key, required this.rt});

  @override
  State<ObjectTrackingGame> createState() => _ObjectTrackingGameState();
}

enum _TrackPhase { show, move, pick, judge }

class _Dot {
  double x;
  double y;
  double vx;
  double vy;
  bool distractBlue = false;

  _Dot(this.x, this.y, this.vx, this.vy);
}

class _ObjectTrackingGameState extends State<ObjectTrackingGame>
    with SingleTickerProviderStateMixin {
  final _rng = math.Random();
  late final bool _distraction;
  int _round = 0;
  int _passed = 0;
  List<_Dot> _dots = [];
  Set<int> _targets = {};
  final Set<int> _selected = {};
  _TrackPhase _phase = _TrackPhase.show;
  Size _boardSize = const Size(340, 420);
  double _moveElapsed = 0;
  double _moveDuration = 2.8;
  bool _distractFired = false;
  Ticker? _ticker;
  Duration _prevTick = Duration.zero;
  static const double _dotSize = 40;

  @override
  void initState() {
    super.initState();
    _distraction = (widget.rt.mode.cfg['distraction'] as bool?) ?? false;
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _setupRound());
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _setupRound() {
    if (!mounted || widget.rt.isDone) return;
    final n = math.min(12, 8 + (_round ~/ 4));
    final tn = math.min(3, 2 + (_round ~/ 8));
    final w = math.max(180.0, _boardSize.width);
    final h = math.max(220.0, _boardSize.height);
    final speedBase = 48.0 + _round * 4.2;

    // Jitter one centre per cell so the initial targets are always visible.
    final slots = List.generate(12, (i) => i)..shuffle(_rng);
    final dots = List.generate(n, (i) {
      final slot = slots[i];
      final a = _rng.nextDouble() * math.pi * 2;
      final sp = speedBase * (0.7 + _rng.nextDouble() * 0.6);
      return _Dot(
        (slot % 3 + .35 + .30 * _rng.nextDouble()) * w / 3,
        36 + (slot ~/ 3 + .35 + .30 * _rng.nextDouble()) * (h - 36) / 4,
        math.cos(a) * sp,
        math.sin(a) * sp,
      );
    });
    final idx = List.generate(n, (i) => i)..shuffle(_rng);
    _moveDuration = 2.8 + _round * 0.07;
    _moveElapsed = 0;
    _distractFired = false;

    setState(() {
      _dots = dots;
      _targets = idx.take(tn).toSet();
      _selected.clear();
      _phase = _TrackPhase.show;
    });

    widget.rt.setProgress(_round / 16.0);
    widget.rt.setHint(buildHintSpans(
      const [
        ('Track the marked orbs. When they stop, select ', false),
        ('the original targets', true),
        ('.', false),
      ],
      AppColors.mut,
      AppColors.gold,
    ));

    widget.rt.later(const Duration(milliseconds: 1200), () {
      if (!mounted || widget.rt.isDone) return;
      setState(() => _phase = _TrackPhase.move);
    });
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.rt.isPaused || widget.rt.isDone) {
      _prevTick = elapsed;
      return;
    }
    final dt = ((elapsed - _prevTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _prevTick = elapsed;
    if (_phase != _TrackPhase.move) return;

    _moveElapsed += dt;
    if (_distraction &&
        !_distractFired &&
        _moveElapsed >= _moveDuration * 0.5) {
      _distractFired = true;
      for (final d in _dots) {
        d.distractBlue = _rng.nextDouble() < 0.45;
      }
      widget.rt.later(const Duration(milliseconds: 320), () {
        if (!mounted) return;
        setState(() {
          for (final d in _dots) {
            d.distractBlue = false;
          }
        });
      });
    }

    final w = math.max(100.0, _boardSize.width);
    final h = math.max(100.0, _boardSize.height);
    for (final d in _dots) {
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      if (d.x < 22 || d.x > w - 22) {
        d.vx = -d.vx;
        d.x = d.x.clamp(22.0, w - 22);
      }
      if (d.y < 52 || d.y > h - 22) {
        d.vy = -d.vy;
        d.y = d.y.clamp(52.0, h - 22);
      }
    }

    // Equal-mass elastic contacts preserve the paths and separate tap areas.
    for (int i = 0; i < _dots.length; i++) {
      final a = _dots[i];
      for (int j = i + 1; j < _dots.length; j++) {
        final b = _dots[j];
        final delta = Offset(b.x - a.x, b.y - a.y);
        final distance = delta.distance;
        if (distance >= _dotSize + 3) continue;
        final axis = distance == 0 ? const Offset(1, 0) : delta / distance;
        final push = axis * ((_dotSize + 3 - distance) / 2);
        a.x = (a.x - push.dx).clamp(22.0, w - 22);
        a.y = (a.y - push.dy).clamp(52.0, h - 22);
        b.x = (b.x + push.dx).clamp(22.0, w - 22);
        b.y = (b.y + push.dy).clamp(52.0, h - 22);
        final closing = (a.vx - b.vx) * axis.dx + (a.vy - b.vy) * axis.dy;
        if (closing > 0) {
          a.vx -= closing * axis.dx;
          a.vy -= closing * axis.dy;
          b.vx += closing * axis.dx;
          b.vy += closing * axis.dy;
        }
      }
    }
    if (_moveElapsed >= _moveDuration) {
      _phase = _TrackPhase.pick;
      widget.rt.setHint(buildHintSpans(
        const [
          ('Orbs stopped. ', false),
          ('Tap the original targets.', true),
        ],
        AppColors.mut,
        AppColors.gold,
      ));
    }
    setState(() {});
  }

  void _choose(int i) {
    if (_phase != _TrackPhase.pick || widget.rt.isPaused || widget.rt.isDone) {
      return;
    }
    setState(() {
      if (_selected.contains(i)) {
        _selected.remove(i);
      } else {
        _selected.add(i);
      }
    });
    widget.rt.play(Sfx.tap);

    if (_selected.length == _targets.length) {
      final ok = _selected.every(_targets.contains);
      setState(() => _phase = _TrackPhase.judge);
      if (ok) {
        _passed++;
        widget.rt.play(Sfx.hit);
        widget.rt.hapticLight();
      } else {
        widget.rt.play(Sfx.miss);
        widget.rt.hapticHeavy();
      }
      widget.rt.later(const Duration(milliseconds: 1250), () {
        if (!mounted || widget.rt.isDone) return;
        if (!ok || _round >= 15) {
          widget.rt.finish(
            {'rounds': _passed.toDouble()},
            message: 'Passed $_passed of up to 16 rounds.',
          );
        } else {
          _round++;
          _setupRound();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        _boardSize = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: Colors.white.withValues(alpha: 0.05),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(
                  'ROUND ${_round + 1}/16  ·  ${_phase == _TrackPhase.pick ? "PICK ${_selected.length}/" : _phase == _TrackPhase.show ? "REMEMBER " : _phase == _TrackPhase.judge ? "FOUND ${_selected.intersection(_targets).length}/" : "TRACK "}${_targets.length}',
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: AppColors.gold,
                  ),
                ),
              ),
            ),
            for (int i = 0; i < _dots.length; i++)
              Positioned(
                left: (_dots[i].x - _dotSize / 2)
                    .clamp(0, math.max(0, _boardSize.width - _dotSize)),
                top: (_dots[i].y - _dotSize / 2)
                    .clamp(0, math.max(0, _boardSize.height - _dotSize)),
                child: Listener(
                  onPointerDown: (_) => _choose(i),
                  child: _buildOrb(i),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildOrb(int i) {
    final isTarget = _targets.contains(i);
    final isSelected = _selected.contains(i);
    final showLock = _phase == _TrackPhase.show && isTarget;

    Color coreColor = const Color(0xFF36778B);
    IconData? badgeIcon;
    if (_phase == _TrackPhase.show && isTarget) {
      coreColor = AppColors.gold;
    } else if (_phase == _TrackPhase.move && _dots[i].distractBlue) {
      coreColor = AppColors.pink;
    } else if (_phase == _TrackPhase.pick && isSelected) {
      coreColor = AppColors.cy;
    } else if (_phase == _TrackPhase.judge) {
      if (isTarget) {
        coreColor = isSelected ? AppColors.ok : AppColors.gold;
        badgeIcon =
            isSelected ? Icons.check_rounded : Icons.radio_button_unchecked;
      } else if (isSelected) {
        coreColor = AppColors.bad;
        badgeIcon = Icons.close_rounded;
      }
    }

    return Container(
      key: Key('track-dot-$i'),
      width: _dotSize,
      height: _dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            Colors.white.withValues(alpha: 0.78),
            coreColor,
            Color.alphaBlend(Colors.black.withValues(alpha: 0.45), coreColor),
          ],
          stops: const [0.0, 0.42, 1.0],
        ),
        border: Border.all(
          color: showLock || isSelected
              ? Colors.white.withValues(alpha: 0.85)
              : AppColors.line2,
          width: showLock || isSelected ? 2.2 : 1.2,
        ),
        boxShadow:
            (showLock || isSelected || _phase == _TrackPhase.judge && isTarget)
                ? [
                    BoxShadow(
                      color: coreColor.withValues(alpha: 0.6),
                      blurRadius: 14,
                    ),
                  ]
                : null,
      ),
      alignment: Alignment.center,
      child: badgeIcon != null
          ? Icon(badgeIcon, size: 18, color: const Color(0xFF051A23))
          : (showLock
              ? Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                )
              : null),
    );
  }
}
