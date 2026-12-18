import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

// World coordinates are shared by the renderer and the fixed-step simulation.
// Even 15 initial pins leave space for two more per sector at this radius.
const _orbit = 123.0;
const _tip = 7.5;
const _launchY = 326.0;

bool coreballOverlap(double angle, double distance) {
  final dx = math.sin(angle) * _orbit;
  final dy = math.cos(angle) * _orbit - distance;
  return dx * dx + dy * dy < 4 * _tip * _tip;
}

class _CoreballLevelCfg {
  final int pinsN;
  final int queueN;
  final double speed;
  final bool rev;
  final bool wave;
  final bool pause;

  const _CoreballLevelCfg({
    required this.pinsN,
    required this.queueN,
    required this.speed,
    required this.rev,
    required this.wave,
    required this.pause,
  });
}

class CoreballGame extends StatefulWidget {
  final GameRuntime rt;
  const CoreballGame({super.key, required this.rt});

  @override
  State<CoreballGame> createState() => _CoreballGameState();
}

class _CoreballGameState extends State<CoreballGame>
    with SingleTickerProviderStateMixin {
  static const double _cy = 152;
  double get _speed => widget.rt.controller.state.coreballSpeed;
  int get _unlocked => widget.rt.controller.state.coreballUnlocked;

  void _save() {
    final controller = widget.rt.controller;
    controller.storage.save(controller.state);
  }

  int _level = 1;
  double _angle = 0;
  List<double> _pins = [];
  int _queued = 0;
  double? _shotY;
  bool _failed = false;
  int _cleared = 0;
  int _highest = 0;
  int _shots = 0;
  double _reversal = 0;
  bool _warning = false;
  double _pauseRemaining = 0;
  bool _reversedDir = false;
  double _impactPulse = 0;

  Ticker? _ticker;
  Duration _prevTick = Duration.zero;

  _CoreballLevelCfg _cfg(int l) {
    if (l <= 10) {
      return _CoreballLevelCfg(
        pinsN: 3 + l - 1,
        queueN: 4 + l - 1,
        speed: 0.72 + l * 0.046,
        rev: false,
        wave: false,
        pause: false,
      );
    } else if (l <= 20) {
      return _CoreballLevelCfg(
        pinsN: 6 + (l - 11),
        queueN: 8 + (l - 11),
        speed: 1.22 + (l - 11) * 0.036,
        rev: false,
        wave: false,
        pause: false,
      );
    } else if (l <= 35) {
      return _CoreballLevelCfg(
        pinsN: 7 + (l - 21) % 4,
        queueN: 9 + (l - 21) % 4,
        speed: 1.27 + (l - 21) * 0.027,
        rev: true,
        wave: false,
        pause: false,
      );
    } else if (l <= 50) {
      return _CoreballLevelCfg(
        pinsN: 9 + (l - 36) % 3,
        queueN: 10 + (l - 36) % 4,
        speed: 1.53 + (l - 36) * 0.027,
        rev: true,
        wave: true,
        pause: false,
      );
    } else if (l <= 65) {
      return _CoreballLevelCfg(
        pinsN: 10 + (l - 51) % 2,
        queueN: 12 + (l - 51) % 3,
        speed: 1.79 + (l - 51) * 0.02,
        rev: true,
        wave: true,
        pause: true,
      );
    } else {
      return _CoreballLevelCfg(
        pinsN: 11 + (l - 66) % 3,
        queueN: 14 + (l - 66) % 3,
        speed: 2.05 + (l - 66) * 0.02,
        rev: true,
        wave: true,
        pause: true,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _level = _unlocked;
    widget.rt.bindAction(_fire);
    _setupLevel(notifyHint: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateHint());
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _updateHint() {
    final k = _cfg(_level);
    widget.rt.setProgress((_level - 1) / 80.0);
    widget.rt.setHint(buildHintSpans(
      [
        (
          'Level $_level · ${k.queueN} orbs queued · ${k.pinsN} locked. ',
          false
        ),
        ('Tap to launch.', true),
      ],
      AppColors.mut,
      AppColors.gold,
    ));
  }

  void _setupLevel({bool notifyHint = true}) {
    final k = _cfg(_level);
    _angle = math.pi / k.pinsN;
    _failed = false;
    _shotY = null;
    _cleared = 0;
    _queued = k.queueN;
    _pins = List.generate(k.pinsN, (i) => (i / k.pinsN) * math.pi * 2);
    _reversal = 0;
    _warning = false;
    _pauseRemaining = 0;
    _reversedDir = false;
    _impactPulse = 0;
    if (notifyHint) _updateHint();
  }

  void _fire() {
    if (_failed ||
        _shotY != null ||
        _queued <= 0 ||
        widget.rt.isPaused ||
        widget.rt.isDone) {
      return;
    }
    setState(() {
      _shotY = _launchY;
      _queued--;
      _shots++;
    });
    widget.rt.play(Sfx.shoot);
    widget.rt.hapticLight();
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.rt.isPaused || widget.rt.isDone) {
      _prevTick = elapsed;
      return;
    }
    if (_failed) return;
    final dt = ((elapsed - _prevTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _prevTick = elapsed;
    // Bound movement per contact test at high speed and on slow frames.
    final count = math.max(1, (dt * _speed * 240).ceil());
    for (int i = 0; i < count && !_failed && !widget.rt.isDone; i++) {
      _advance(dt * _speed / count);
    }
    setState(() {});
  }

  void _advance(double dt) {
    if (_impactPulse > 0) _impactPulse = math.max(0.0, _impactPulse - dt * 3.0);
    if (_failed) return;

    final k = _cfg(_level);
    if (k.rev) {
      _reversal += dt;
      if (k.pause &&
          _reversal > 3.6 &&
          _reversal < 3.7 &&
          _pauseRemaining <= 0) {
        _pauseRemaining = 0.35;
      }
      if (_reversal > 4.6 && _shotY == null) {
        _reversal = 0;
        _reversedDir = !_reversedDir;
      }
      _warning = _reversal > 3.9 && _reversal < 4.6;
    } else {
      _warning = false;
    }

    double sp = k.speed;
    if (k.wave) sp *= 1.0 + 0.16 * math.sin(_reversal * 1.4);
    if (_pauseRemaining > 0) {
      _pauseRemaining = math.max(0.0, _pauseRemaining - dt);
      sp = 0;
    }

    _angle += sp * dt * (_reversedDir ? -1.0 : 1.0);

    if (_shotY != null) {
      _shotY = math.max(_cy + _orbit, _shotY! - 420 * dt);
      final hit = _pins.any((p) => coreballOverlap(p + _angle, _shotY! - _cy));
      if (hit || _shotY! <= _cy + _orbit) {
        if (hit) {
          _failed = true;
          widget.rt.play(Sfx.miss);
          widget.rt.hapticHeavy();
          widget.rt.later(const Duration(milliseconds: 680), () {
            widget.rt.finish(
              {'level': _highest.toDouble(), 'shots': _shots.toDouble()},
              message:
                  'Reached level $_level · $_cleared orbs placed before collision.',
            );
          });
        } else {
          _pins.add(-_angle);
          _cleared++;
          _shotY = null;
          _impactPulse = 1.0;
          widget.rt.play(Sfx.hit);
          if (_queued <= 0) {
            _highest = math.max(_highest, _level);
            if (_level == 80) {
              widget.rt.setProgress(1);
              widget.rt.finish({'level': 80, 'shots': _shots.toDouble()},
                  message: 'All 80 levels cleared.');
              return;
            }
            _level++;
            if (_level > _unlocked) {
              widget.rt.controller.state.coreballUnlocked = _level;
              _save();
            }
            widget.rt.play(Sfx.levelUp);
            widget.rt.controller.showToast('Level cleared');
            _setupLevel();
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GlassIconButton(
              onPressed: _failed || _shotY != null || _level <= 1
                  ? null
                  : () {
                      setState(() {
                        _level--;
                        _setupLevel();
                      });
                    },
              icon: const Icon(Icons.remove, color: AppColors.tx, size: 18),
            ),
            SizedBox(
              width: 118,
              child: Text(
                'LEVEL $_level',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: AppColors.gold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            GlassIconButton(
              onPressed: _failed || _shotY != null || _level >= _unlocked
                  ? null
                  : () {
                      setState(() {
                        _level++;
                        _setupLevel();
                      });
                    },
              icon: const Icon(Icons.add, color: AppColors.tx, size: 18),
            ),
          ],
        ),
        Row(children: [
          const SizedBox(width: 12),
          Text('${_speed.toStringAsFixed(2)}×', style: AppTypography.navTitle),
          Expanded(
              child: Slider(
                  key: const Key('coreball-speed'),
                  min: .5,
                  max: 2.35,
                  divisions: 37,
                  activeColor: AppColors.gold,
                  thumbColor: AppColors.cy2,
                  value: _speed,
                  onChanged: _failed
                      ? null
                      : (v) => setState(
                          () => widget.rt.controller.state.coreballSpeed = v),
                  onChangeEnd: (_) => _save())),
          Icon(_reversedDir ? Icons.rotate_left : Icons.rotate_right,
              color: _warning ? AppColors.bad : AppColors.cy),
          const SizedBox(width: 12)
        ]),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 340 / 420,
              child: Listener(
                onPointerDown: (_) => _fire(),
                child: ClipRRect(
                  key: const Key('coreball-canvas'),
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    painter: _CoreballPainter(
                      angle: _angle,
                      pins: _pins,
                      queued: _queued,
                      shotY: _shotY,
                      warning: _warning,
                      failed: _failed,
                      impactPulse: _impactPulse,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CoreballPainter extends CustomPainter {
  final double angle;
  final List<double> pins;
  final int queued;
  final double? shotY;
  final bool warning;
  final bool failed;
  final double impactPulse;

  _CoreballPainter({
    required this.angle,
    required this.pins,
    required this.queued,
    required this.shotY,
    required this.warning,
    required this.failed,
    required this.impactPulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 340.0;
    final sy = size.height / 420.0;
    canvas.save();
    canvas.scale(sx, sy);

    // Static orbit field
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 340, 420),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.0,
          colors: [Color(0xff06616b), Color(0xff002633)],
        ).createShader(const Rect.fromLTWH(0, 0, 340, 420)),
    );

    const centre = Offset(170, 152);
    final trim = Paint()
      ..color = AppColors.cy.withValues(alpha: .32)
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(centre, 139, trim);
    // Launch guide
    canvas.drawLine(
      const Offset(170, 282),
      const Offset(170, 410),
      Paint()
        ..color = AppColors.cy.withValues(alpha: 0.16)
        ..strokeWidth = 1.4,
    );

    // Impact shockwave ring
    if (impactPulse > 0) {
      canvas.drawCircle(
        const Offset(170, 152),
        58 + (1 - impactPulse) * 32,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * impactPulse
          ..color = AppColors.cy.withValues(alpha: 0.65 * impactPulse),
      );
    }

    // Pins attached to spinning core
    canvas.save();
    canvas.translate(170, 152);
    canvas.rotate(angle);
    final rodPaint = Paint()
      ..color = const Color(0xFFC49B3E)
      ..strokeWidth = 3.0;
    for (final p in pins) {
      canvas.save();
      canvas.rotate(p);
      canvas.drawLine(Offset.zero, const Offset(0, _orbit), rodPaint);
      // 3D-shaded glowing orb tip
      canvas.drawCircle(
        const Offset(0, _orbit),
        _tip,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.35),
            colors: [Color(0xFFFFF5DB), AppColors.crimson, Color(0xFF7D0E1B)],
            stops: [0.0, 0.45, 1.0],
          ).createShader(
              Rect.fromCircle(center: const Offset(0, _orbit), radius: _tip)),
      );
      canvas.restore();
    }
    canvas.restore();

    // The core displays the remaining shots.
    final coreColor =
        failed ? AppColors.bad : (warning ? AppColors.gold : AppColors.cy);
    canvas.drawCircle(
      const Offset(170, 152),
      64,
      Paint()
        ..shader = RadialGradient(
          colors: [coreColor.withValues(alpha: 0.28), Colors.transparent],
        ).createShader(
            Rect.fromCircle(center: const Offset(170, 152), radius: 64)),
    );
    canvas.drawCircle(
      const Offset(170, 152),
      46,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          colors: [Color(0xff0d939d), Color(0xff003d4a)],
        ).createShader(
            Rect.fromCircle(center: const Offset(170, 152), radius: 46)),
    );
    canvas.drawCircle(
      const Offset(170, 152),
      46,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = coreColor,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: '$queued',
        style: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: AppColors.tx,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(170 - tp.width / 2, 152 - tp.height / 2));

    // Active flying orb with laser trail
    if (shotY != null) {
      canvas.drawLine(
        Offset(170, shotY!),
        Offset(170, math.min(400, shotY! + 32)),
        Paint()
          ..strokeWidth = 3.0
          ..color = AppColors.cy.withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        Offset(170, shotY!),
        _tip,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.3),
            colors: [Colors.white, AppColors.cy, Color(0xFF9C6D14)],
          ).createShader(
              Rect.fromCircle(center: Offset(170, shotY!), radius: _tip)),
      );
    }

    // Waiting orb queue
    for (int i = 0; i < math.min(queued, 4); i++) {
      final oy = _launchY + i * 23;
      final c = Offset(170, oy);
      canvas.drawCircle(
          c, 9.5, Paint()..color = i == 0 ? AppColors.cy2 : AppColors.gold);
      final count = TextPainter(
          text: TextSpan(
              text: '${queued - i}',
              style: const TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  color: AppColors.bg,
                  fontSize: 10,
                  fontWeight: FontWeight.w900)),
          textDirection: TextDirection.ltr)
        ..layout();
      count.paint(canvas, c - Offset(count.width / 2, count.height / 2));
    }

    if (failed) {
      final fp = TextPainter(
        text: const TextSpan(
          text: 'COLLISION',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppColors.bad,
            letterSpacing: 2.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fp.paint(canvas, Offset(170 - fp.width / 2, 289));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CoreballPainter old) => true;
}
