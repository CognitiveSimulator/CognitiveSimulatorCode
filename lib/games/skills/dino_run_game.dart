import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../core/scoring.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class _Obstacle {
  double x;
  final double y;
  final double w;
  final double h;
  final bool fly;
  final int variant;

  _Obstacle({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.fly,
    required this.variant,
  });
}

class _Dust {
  double x;
  double y;
  double vx;
  double vy;
  double life;
  _Dust(this.x, this.y, this.vx, this.vy, this.life);
}

class DinoRunGame extends StatefulWidget {
  final GameRuntime rt;
  const DinoRunGame({super.key, required this.rt});

  @override
  State<DinoRunGame> createState() => _DinoRunGameState();
}

class _DinoRunGameState extends State<DinoRunGame>
    with SingleTickerProviderStateMixin {
  static const double _ground = 286;
  final _rng = math.Random();
  double _y = _ground;
  double _vy = 0;
  bool _duck = false;
  final List<_Obstacle> _obs = [];
  final List<_Dust> _dust = [];
  double _score = 0;
  double _speed = 3.2;
  double _spawn = 0;
  double _worldDist = 0;
  double _animTime = 0;
  bool _ended = false;
  bool _running = false;
  double _gap = 170;
  late final int _best;
  int _cleared = 0;
  int _milestone = 0;
  Ticker? _ticker;
  Duration _prevTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _best = bestRecord(widget.rt.controller.state, widget.rt.test)
            ?.metrics['score']
            ?.toInt() ??
        0;
    widget.rt.bindKeys((key, down) {
      if (key == LogicalKeyboardKey.arrowDown) {
        setState(() => _duck = down);
      } else if (key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.arrowUp) {
        if (down) _jump();
      } else {
        return false;
      }
      return true;
    });
    widget.rt.addPauseListener(() {
      if (widget.rt.isPaused) _duck = false;
    });
    // Pre-populate a distant cactus so the desert feels alive immediately
    _obs.add(_Obstacle(
        x: 310, y: _ground - 34, w: 26, h: 34, fly: false, variant: 0));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        const [
          ('Tap ', false),
          ('Jump', true),
          (' over cacti, hold ', false),
          ('Duck', true),
          (' under flyers. Speed rises over time.', false),
        ],
        AppColors.mut,
        AppColors.gold,
      ));
      widget.rt.setProgress(0);
    });
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _spawnDust(int count) {
    for (int i = 0; i < count; i++) {
      _dust.add(_Dust(
        60 + _rng.nextDouble() * 14,
        _ground - 2,
        -40 - _rng.nextDouble() * 70,
        -18 - _rng.nextDouble() * 42,
        1.0,
      ));
    }
  }

  void _jump() {
    if (_ended || widget.rt.isPaused || widget.rt.isDone) return;
    if (!_running) {
      setState(() => _running = true);
      widget.rt.play(Sfx.tap);
      return;
    }
    if (!_duck && _vy == 0 && (_y - _ground).abs() < 0.5) {
      _vy = -530;
      _spawnDust(6);
      widget.rt.play(Sfx.jump);
      widget.rt.hapticLight();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.rt.isPaused || widget.rt.isDone) {
      _prevTick = elapsed;
      return;
    }
    final dt = ((elapsed - _prevTick).inMicroseconds / 1e6).clamp(0.0, 0.04);
    _prevTick = elapsed;
    if (_ended || !_running) return;

    _animTime += dt;
    _speed = math.min(8.0, 3.2 + _score / 900.0);
    if (_score ~/ 500 > _milestone) {
      _milestone++;
      widget.rt.play(Sfx.levelUp);
    }
    _score += _speed * dt * 18.0;
    _worldDist += _speed * dt * 60.0;

    final wasAir = _y < _ground - 1;
    if (_duck && wasAir) _vy = math.max(_vy, 360);
    _vy += 1560.0 * dt;
    _y += _vy * dt;
    if (_y > _ground) {
      _y = _ground;
      _vy = 0;
      if (wasAir) _spawnDust(5);
    }

    // Update dust particles
    for (final d in _dust) {
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      d.life -= dt * 2.4;
    }
    _dust.removeWhere((d) => d.life <= 0);

    _spawn += _speed * dt * 60.0;
    if (_spawn > _gap) {
      _spawn = 0;
      // Allow a complete jump and recovery even at maximum speed.
      _gap = math.max(180.0, _speed * 60 * .90) + _rng.nextDouble() * 76;
      final fly = _score > 95 && _rng.nextDouble() < .34;
      final pair = !fly && _score > 180 && _rng.nextDouble() < .35;
      _obs.add(_Obstacle(
        x: 376,
        y: fly ? (_rng.nextBool() ? 242 : 207) : _ground - 34,
        w: fly
            ? 38
            : pair
                ? 48
                : 26,
        h: fly ? 20 : 34,
        fly: fly,
        variant: pair ? 2 : 1,
      ));
    }

    for (final o in _obs) {
      final right = o.x + o.w;
      o.x -= _speed * dt * 60.0;
      if (right >= 54 && o.x + o.w < 54) _cleared++;
    }
    _obs.removeWhere((o) => o.x < -50);

    // Forgiving hitbox matching visual T-Rex silhouette
    final dz = _duck && _y == _ground ? 20.0 : 36.0;
    final dy = _y - dz;
    final hit = _obs.any(
      (o) =>
          o.x + 4 < 84 &&
          o.x + o.w - 4 > 54 &&
          o.y + 3 < dy + dz &&
          o.y + o.h - 3 > dy,
    );

    if (hit) {
      _ended = true;
      widget.rt.play(Sfx.miss);
      widget.rt.hapticHeavy();
      widget.rt.later(const Duration(milliseconds: 560), () {
        final finalScore = _score.floor();
        widget.rt.finish(
          {'score': finalScore.toDouble()},
          message:
              '$_cleared obstacles passed  ·  ${(_speed / 3.2).toStringAsFixed(2)}× speed.',
        );
      });
    }

    widget.rt.setProgress((_score / 3000.0).clamp(0.0, 1.0));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Listener(
                onPointerDown: (_) => _jump(),
                child: ClipRRect(
                  key: const Key('dino-canvas'),
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    painter: _DinoScenePainter(
                      y: _y,
                      duck: _duck && _y == _ground,
                      best: math.max(_best, _score.floor()),
                      obs: _obs,
                      dust: _dust,
                      score: _score.floor(),
                      speed: _speed / 3.2,
                      worldDist: _worldDist,
                      animTime: _animTime,
                      ended: _ended,
                    ),
                    child: _running
                        ? const SizedBox.expand()
                        : Center(
                            child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                decoration: BoxDecoration(
                                    gradient: AppColors.enamel,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.cy)),
                                child: const Text('TAP TO RUN',
                                    style: AppTypography.navTitle))),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Listener(
                onPointerDown: (_) => _jump(),
                child: Container(
                  key: const Key('dino-jump-btn'),
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: AppColors.cy.withValues(alpha: 0.7)),
                    gradient: AppColors.enamel,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.arrow_upward_rounded,
                          color: AppColors.cy2, size: 18),
                      SizedBox(width: 6),
                      Text(
                        _running ? 'JUMP' : 'START',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                          color: AppColors.cy2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Listener(
                onPointerDown: (_) => setState(() => _duck = true),
                onPointerUp: (_) => setState(() => _duck = false),
                onPointerCancel: (_) => setState(() => _duck = false),
                child: Container(
                  key: const Key('dino-duck-btn'),
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _duck ? AppColors.gold : AppColors.line2,
                    ),
                    gradient: _duck ? AppColors.panel : AppColors.keyFace,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.arrow_downward_rounded,
                        color: _duck ? AppColors.gold : AppColors.tx,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'DUCK',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.6,
                          color: _duck ? AppColors.gold : AppColors.tx,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DinoScenePainter extends CustomPainter {
  final double y;
  final bool duck;
  final List<_Obstacle> obs;
  final List<_Dust> dust;
  final int score;
  final int best;
  final double speed;
  final double worldDist;
  final double animTime;
  final bool ended;

  _DinoScenePainter({
    required this.y,
    required this.duck,
    required this.obs,
    required this.dust,
    required this.score,
    required this.best,
    required this.speed,
    required this.worldDist,
    required this.animTime,
    required this.ended,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 360.0;
    canvas.save();
    canvas.scale(s, s);

    // 1. Twilight cosmic desert sky
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 360, 360),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF051C29),
            Color(0xFF174C63),
            Color(0xFFA93950),
            Color(0xFF061923)
          ],
          stops: [0.0, 0.55, 0.79, 0.80],
        ).createShader(const Rect.fromLTWH(0, 0, 360, 360)),
    );

    // 2. Stars + crescent moon
    const stars = [
      Offset(38, 42),
      Offset(92, 28),
      Offset(146, 56),
      Offset(210, 32),
      Offset(265, 68),
      Offset(318, 44),
      Offset(176, 94),
      Offset(72, 108),
    ];
    for (int i = 0; i < stars.length; i++) {
      final twinkle =
          0.4 + 0.6 * (0.5 + 0.5 * math.sin(animTime * 3.0 + i * 1.3));
      canvas.drawCircle(
        stars[i],
        i.isEven ? 1.4 : 1.0,
        Paint()..color = Colors.white.withValues(alpha: 0.55 * twinkle),
      );
    }

    // Glowing synthwave moon
    canvas.drawCircle(
      const Offset(296, 74),
      26,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.gold.withValues(alpha: 0.35),
            Colors.transparent,
          ],
        ).createShader(
            Rect.fromCircle(center: const Offset(296, 74), radius: 26)),
    );
    canvas.drawCircle(
      const Offset(296, 74),
      14,
      Paint()..color = const Color(0xFFFFDF9B),
    );
    canvas.drawCircle(
      const Offset(302, 70),
      12.5,
      Paint()..color = const Color(0xFF0B2E40),
    );

    // A slower second parallax layer behind the track.
    for (int i = 0; i < 14; i++) {
      final x = i * 30.0 - (worldDist * .065) % 420;
      final left = x < -30 ? x + 420 : x;
      final h = (i * 43 % 71) + 54.0;
      final top = 266 - h;
      final block = Paint()..color = const Color(0xFF103347);
      canvas.drawRect(Rect.fromLTWH(left, top, 29, h), block);
      canvas.drawRect(Rect.fromLTWH(left + 5, top - 5, 19, 6), block);
      canvas.drawLine(Offset(left, top), Offset(left + 29, top),
          Paint()..color = AppColors.gold.withValues(alpha: .66));
      for (int j = 0; j < 3; j++) {
        for (int k = 0; k < 6; k++) {
          if ((j * 5 + k + i) % 3 == 0) continue;
          canvas.drawRect(
              Rect.fromLTWH(left + 4 + j * 8, top + 6 + k * 9, 4, 3),
              Paint()
                ..color = (i.isEven ? AppColors.cy : AppColors.pink)
                    .withValues(alpha: .46));
        }
      }
    }

    // 3. Parallax distant mountains
    final mShift = (worldDist * 0.14) % 360;
    final mountainPath = Path()..moveTo(-mShift, 286);
    for (int k = 0; k < 2; k++) {
      final ox = k * 360.0 - mShift;
      mountainPath
        ..lineTo(ox + 45, 232)
        ..lineTo(ox + 95, 260)
        ..lineTo(ox + 155, 214)
        ..lineTo(ox + 218, 255)
        ..lineTo(ox + 280, 224)
        ..lineTo(ox + 360, 286);
    }
    mountainPath.close();
    canvas.drawPath(mountainPath, Paint()..color = const Color(0xFF0A2531));

    // 4. Desert floor + glowing horizon + scrolling pebbles
    canvas.drawRect(
      const Rect.fromLTWH(0, 286, 360, 74),
      Paint()..color = const Color(0xFF061720),
    );
    canvas.drawLine(
      const Offset(0, 286),
      const Offset(360, 286),
      Paint()
        ..color = AppColors.cy.withValues(alpha: 0.55)
        ..strokeWidth = 1.8,
    );

    final pebblePaint = Paint()
      ..color = AppColors.bl.withValues(alpha: 0.28)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0;
    for (int i = 0; i < 14; i++) {
      final px = ((i * 34.0 - worldDist) % 380 + 380) % 380 - 10;
      final py = 296.0 + (i % 4) * 12.0;
      canvas.drawLine(
          Offset(px, py), Offset(px + (i.isEven ? 10 : 5), py), pebblePaint);
    }

    // 5. Dust trail particles
    for (final d in dust) {
      canvas.drawCircle(
        Offset(d.x, d.y),
        2.5 * d.life.clamp(0.2, 1.0),
        Paint()
          ..color =
              AppColors.cy2.withValues(alpha: 0.5 * d.life.clamp(0.0, 1.0)),
      );
    }

    // 6. Obstacles: detailed Saguaro Cacti & flapping Pterodactyls
    for (final o in obs) {
      if (o.fly) {
        _drawPterodactyl(canvas, o);
      } else {
        _drawCactus(canvas, o, o.x + 13);
        if (o.variant == 2) _drawCactus(canvas, o, o.x + 35);
      }
    }

    // 7. Detailed Vector T-Rex (Running / Jumping / Aerodynamic Ducking)
    _drawTRex(canvas);

    // 8. Clean HUD badge
    final scoreTp = TextPainter(
      text: TextSpan(
        children: [
          const TextSpan(
            text: 'DIST ',
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.mut,
              letterSpacing: 1.2,
            ),
          ),
          TextSpan(
            text: score.toString().padLeft(5, '0'),
            style: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.cy2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text:
                '    BEST  ${best.toString().padLeft(5, "0")}    ·    ${speed.toStringAsFixed(1)}×',
            style: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.gold,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    scoreTp.paint(canvas, const Offset(14, 14));

    canvas.restore();
  }

  void _drawTRex(Canvas canvas) {
    final mainCol = ended ? AppColors.bad : AppColors.cy;
    final bellyCol = ended ? const Color(0xFFFFB4C2) : AppColors.cy2;
    final fill = Paint()..color = mainCol;
    final hi = Paint()..color = bellyCol;
    final eyePaint = Paint()..color = const Color(0xFF051A23);
    final step = math.sin(animTime * 18.0);
    final onGround = (y - 286.0).abs() < 1.0;

    canvas.save();
    if (duck) {
      // Low crouched aerodynamic running T-Rex
      final base = 286.0;
      final body = Path()
        ..moveTo(42, base - 12) // tail tip
        ..quadraticBezierTo(52, base - 18, 66, base - 20) // back
        ..lineTo(82, base - 21) // neck
        ..lineTo(96, base - 20) // top snout
        ..quadraticBezierTo(100, base - 16, 97, base - 11) // front snout
        ..lineTo(84, base - 11) // jaw
        ..lineTo(78, base - 8) // chest
        ..lineTo(54, base - 8) // belly
        ..close();
      canvas.drawPath(body, fill);
      // Glowing eye
      canvas.drawCircle(Offset(89, base - 16.5), 2.1, eyePaint);
      // Running legs
      final l1 = step * 5.0;
      final l2 = -step * 5.0;
      canvas.drawLine(
        Offset(64, base - 8),
        Offset(64 + l1, base),
        Paint()
          ..color = mainCol
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(73, base - 8),
        Offset(73 + l2, base),
        Paint()
          ..color = bellyCol
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    } else {
      // Upright sleek T-Rex
      final base = y;
      // Tail + torso + head silhouette
      final body = Path()
        ..moveTo(44, base - 18) // tail tip
        ..quadraticBezierTo(52, base - 21, 58, base - 26)
        ..quadraticBezierTo(64, base - 36, 70, base - 41) // neck
        ..lineTo(84, base - 41) // head top
        ..quadraticBezierTo(88, base - 37, 86, base - 31) // snout
        ..lineTo(76, base - 31) // open mouth notch
        ..lineTo(76, base - 27)
        ..lineTo(81, base - 27) // lower jaw
        ..lineTo(74, base - 22) // chest
        ..lineTo(74, base - 12) // belly
        ..quadraticBezierTo(64, base - 10, 56, base - 13)
        ..close();
      canvas.drawPath(body, fill);

      // Spine ridge accent
      canvas.drawLine(
        Offset(58, base - 25),
        Offset(68, base - 38),
        Paint()
          ..color = bellyCol
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );

      // Tiny T-Rex arm
      canvas.drawLine(
        Offset(73, base - 22),
        Offset(79, base - 19),
        Paint()
          ..color = bellyCol
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );

      // Eye
      canvas.drawCircle(Offset(76, base - 36.5), 2.1, eyePaint);
      canvas.drawCircle(Offset(76.6, base - 37.0), 0.7, hi);

      // Animated legs
      final l1 = onGround ? step * 5.5 : 3.0;
      final l2 = onGround ? -step * 5.5 : -2.0;
      final legP1 = Paint()
        ..color = mainCol
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round;
      final legP2 = Paint()
        ..color = bellyCol
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(62, base - 12), Offset(62 + l1, base - 1), legP1);
      canvas.drawLine(Offset(70, base - 12), Offset(70 + l2, base - 1), legP2);
    }
    canvas.restore();
  }

  void _drawCactus(Canvas canvas, _Obstacle o, double cx) {
    final bot = o.y + o.h;
    final stemPaint = Paint()
      ..color = AppColors.gold
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    final armPaint = Paint()
      ..color = const Color(0xFFFFCB75)
      ..strokeWidth = 4.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Main vertical trunk
    canvas.drawLine(Offset(cx, bot - 2), Offset(cx, o.y + 4), stemPaint);

    // Left saguaro arm
    final leftArm = Path()
      ..moveTo(cx - 2, bot - 14)
      ..lineTo(cx - 9, bot - 14)
      ..lineTo(cx - 9, bot - 24);
    canvas.drawPath(leftArm, armPaint);

    // Right saguaro arm
    final rightArm = Path()
      ..moveTo(cx + 2, bot - 18)
      ..lineTo(cx + 9, bot - 18)
      ..lineTo(cx + 9, bot - 27);
    canvas.drawPath(rightArm, armPaint);

    // Highlight rib
    canvas.drawLine(
      Offset(cx - 1, bot - 6),
      Offset(cx - 1, o.y + 7),
      Paint()
        ..color = AppColors.cy2.withValues(alpha: 0.45)
        ..strokeWidth = 1.4,
    );
  }

  void _drawPterodactyl(Canvas canvas, _Obstacle o) {
    final flap = math.sin(animTime * 16.0) * 9.0;
    final x = o.x;
    final y = o.y + o.h / 2;

    final body = Path()
      ..moveTo(x, y) // sharp beak tip
      ..lineTo(x + 12, y - 4) // head
      ..lineTo(x + 18, y - 8) // head crest
      ..lineTo(x + 16, y - 2)
      ..lineTo(x + 34, y) // tail
      ..lineTo(x + 15, y + 4)
      ..close();
    canvas.drawPath(body, Paint()..color = AppColors.pink);

    // Animated sweeping wing
    final wing = Path()
      ..moveTo(x + 14, y - 1)
      ..lineTo(x + 24, y - 10 + flap)
      ..lineTo(x + 28, y + 1)
      ..close();
    canvas.drawPath(wing, Paint()..color = AppColors.gold);

    // Eye
    canvas.drawCircle(
        Offset(x + 10, y - 1.5), 1.4, Paint()..color = AppColors.bg);
  }

  @override
  bool shouldRepaint(covariant _DinoScenePainter old) => true;
}
