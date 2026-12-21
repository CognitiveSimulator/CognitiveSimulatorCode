import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

class BootView extends StatefulWidget {
  final bool reduceMotion;
  final Future<void>? ready;
  final VoidCallback onComplete;

  const BootView({
    super.key,
    required this.reduceMotion,
    required this.onComplete,
    this.ready,
  });

  @override
  State<BootView> createState() => _BootViewState();
}

class _BootViewState extends State<BootView> with TickerProviderStateMixin {
  late final AnimationController _timeline;
  late final AnimationController _ambient;
  late final AnimationController _exit;

  bool _storageReady = false;
  bool _timelineDone = false;
  bool _finishing = false;
  bool _completed = false;
  Timer? _holdTimer;

  @override
  void initState() {
    super.initState();
    _timeline = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.reduceMotion ? 360 : 1550),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _exit = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.reduceMotion ? 120 : 280),
    );

    if (!widget.reduceMotion) {
      _ambient.repeat();
    }

    _timeline.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _timelineDone = true;
        _tryFinish();
      }
    });

    _exit.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_completed) {
        _completed = true;
        if (mounted) widget.onComplete();
      }
    });

    final readyFuture = widget.ready;
    if (readyFuture == null) {
      _storageReady = true;
    } else {
      readyFuture.then(
        (_) => _markReady(),
        onError: (_) => _markReady(),
      );
    }

    _timeline.forward();
  }

  @override
  void didUpdateWidget(covariant BootView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion && _ambient.isAnimating) {
      _ambient.stop();
    } else if (!widget.reduceMotion && !_ambient.isAnimating && !_finishing) {
      _ambient.repeat();
    }
  }

  void _markReady() {
    if (!mounted || _storageReady) return;
    setState(() => _storageReady = true);
    _tryFinish();
  }

  void _tryFinish() {
    if (!mounted || _finishing || !_storageReady || !_timelineDone) return;
    _finishing = true;
    setState(() {});
    _holdTimer = Timer(
      Duration(milliseconds: widget.reduceMotion ? 60 : 220),
      () {
        if (!mounted || _completed) return;
        _exit.forward();
      },
    );
  }

  void _skipIfReady() {
    if (!_storageReady || _finishing || _completed) return;
    _timeline.value = 1.0;
    _timelineDone = true;
    _finishing = true;
    setState(() {});
    _exit.forward();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _timeline.dispose();
    _ambient.dispose();
    _exit.dispose();
    super.dispose();
  }

  double get _progress {
    final eased = Curves.easeInOutCubic.transform(_timeline.value);
    if (_storageReady) return eased;
    // Hold smoothly near 92% until storage initialization finishes.
    return (eased * 0.92).clamp(0.0, 0.92);
  }

  String _statusLabel(double progress) {
    if (progress >= 0.995 && _storageReady) return 'READY';
    if (progress >= 0.62) return 'SYNCING PROFILE';
    return 'CALIBRATING MODULES';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('boot-splash'),
      behavior: HitTestBehavior.opaque,
      onTap: _skipIfReady,
      child: AnimatedBuilder(
        animation: Listenable.merge([_timeline, _ambient, _exit]),
        builder: (context, _) {
          final t = _timeline.value;
          final amb = widget.reduceMotion ? 0.0 : _ambient.value;
          final exitT = Curves.easeInCubic.transform(_exit.value);
          final progress = _progress;
          final pct = (progress * 100).round().clamp(0, 100);

          final badgeIn = widget.reduceMotion
              ? 1.0
              : Curves.easeOutCubic
                  .transform(((t - 0.05) / 0.30).clamp(0.0, 1.0));
          final titleIn = widget.reduceMotion
              ? 1.0
              : Curves.easeOutCubic
                  .transform(((t - 0.14) / 0.34).clamp(0.0, 1.0));
          final subIn = widget.reduceMotion
              ? 1.0
              : Curves.easeOutCubic
                  .transform(((t - 0.28) / 0.30).clamp(0.0, 1.0));
          final barIn = widget.reduceMotion
              ? 1.0
              : Curves.easeOutCubic
                  .transform(((t - 0.10) / 0.28).clamp(0.0, 1.0));

          final floatDy =
              widget.reduceMotion ? 0.0 : math.sin(amb * math.pi * 4) * 3.5;
          final breatheScale = widget.reduceMotion
              ? 1.0
              : 0.985 + 0.025 * math.sin(amb * math.pi * 4);
          final exitScale = widget.reduceMotion ? 1.0 : 1.0 + 0.03 * exitT;
          final contentOpacity = (1.0 - exitT).clamp(0.0, 1.0);

          return Opacity(
            opacity: contentOpacity,
            child: Transform.scale(
              scale: exitScale,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final h = constraints.maxHeight;
                  final w = constraints.maxWidth;
                  final compact = h < 620;
                  final emblemWidth =
                      (math.min(w * 0.56, compact ? 168.0 : 200.0))
                          .clamp(140.0, 210.0);
                  final emblemHeight = emblemWidth * (1122 / 1402);
                  final ringExtent = (emblemWidth * 1.46).clamp(210.0, 296.0);

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: compact ? 22 : 34,
                    ),
                    child: Column(
                      children: [
                        // Top subtle brand capsule
                        Opacity(
                          opacity: badgeIn,
                          child: Transform.translate(
                            offset: Offset(0, (1 - badgeIn) * -8),
                            child: _BrandCapsule(),
                          ),
                        ),
                        const Spacer(flex: 3),
                        // Centerpiece brain + telemetry rings + synapses
                        SizedBox(
                          width: ringExtent,
                          height: ringExtent,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: Size.square(ringExtent),
                                painter: _BootRingsPainter(
                                  ambient: amb,
                                  progress: progress,
                                  reduceMotion: widget.reduceMotion,
                                ),
                              ),
                              Transform.translate(
                                offset: Offset(0, floatDy),
                                child: Transform.scale(
                                  scale: breatheScale,
                                  child: SizedBox(
                                    width: emblemWidth,
                                    height: emblemHeight,
                                    child: CustomPaint(
                                      foregroundPainter: widget.reduceMotion
                                          ? null
                                          : _BootSynapsesPainter(amb),
                                      child: Image.asset(
                                        'assets/ui/brain.png',
                                        width: emblemWidth,
                                        height: emblemHeight,
                                        fit: BoxFit.contain,
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 10 : 18),
                        // Stacked metallic brand title
                        Opacity(
                          opacity: titleIn,
                          child: Transform.translate(
                            offset: Offset(0, (1 - titleIn) * 14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Colors.white, AppColors.tx],
                                    ).createShader(bounds),
                                    child: Text(
                                      'COGNITIVE',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: compact ? 27 : 31,
                                        fontWeight: FontWeight.w900,
                                        height: 1.02,
                                        letterSpacing: 3.4,
                                        color: Colors.white,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black54,
                                            offset: Offset(0, 3),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xFFFFF8D4),
                                        Color(0xFFFFDA6B),
                                        Color(0xFFE98402),
                                        Color(0xFFFFDB66),
                                      ],
                                    ).createShader(bounds),
                                    child: Text(
                                      'SIMULATOR',
                                      style: TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: compact ? 25 : 29,
                                        fontWeight: FontWeight.w900,
                                        height: 1.04,
                                        letterSpacing: 3.8,
                                        color: Colors.white,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black54,
                                            offset: Offset(0, 3),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 10 : 12),
                        // Tagline
                        Opacity(
                          opacity: subIn,
                          child: Transform.translate(
                            offset: Offset(0, (1 - subIn) * 8),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'MIND  ·  MEASURE  ·  IMPROVE',
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 3.2,
                                  color: AppColors.mut,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Spacer(flex: 4),
                        // Bottom calibration progress rail
                        Opacity(
                          opacity: barIn,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          _statusLabel(progress),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontFamily:
                                                AppTypography.fontFamily,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 2.0,
                                            color: AppColors.mut2,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '$pct%',
                                      style: const TextStyle(
                                        fontFamily: AppTypography.fontFamily,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                        color: AppColors.cy2,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  height: 6,
                                  padding: const EdgeInsets.all(1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xCC041B24),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color:
                                          AppColors.cy.withValues(alpha: 0.34),
                                      width: 0.9,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: progress.clamp(0.02, 1.0),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFF42D6CC),
                                                AppColors.cy,
                                                Color(0xFFFFF8D4),
                                              ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.cy
                                                    .withValues(alpha: 0.65),
                                                blurRadius: 10,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 16),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BrandCapsule extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x88031E29),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: AppColors.cy.withValues(alpha: 0.42),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cy,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cy.withValues(alpha: 0.8),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '6-DOMAIN NEURAL SUITE',
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.2,
                color: AppColors.cy2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BootRingsPainter extends CustomPainter {
  final double ambient;
  final double progress;
  final bool reduceMotion;

  const _BootRingsPainter({
    required this.ambient,
    required this.progress,
    required this.reduceMotion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.46;
    final innerR = size.width * 0.38;

    // Soft teal-gold radial aura behind brain
    final pulse = reduceMotion ? 0.5 : 0.5 + 0.5 * math.sin(ambient * math.pi * 4);
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.teal.withValues(alpha: 0.22 + 0.06 * pulse),
          AppColors.cy.withValues(alpha: 0.09 + 0.04 * pulse),
          Colors.transparent,
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.5));
    canvas.drawCircle(center, size.width * 0.5, auraPaint);

    // Subtle outer hairline track
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.teal.withValues(alpha: 0.20);
    canvas.drawCircle(center, outerR, trackPaint);

    // Rotating precision dashed gold outer ring
    final spin = reduceMotion ? 0.0 : ambient * math.pi * 2;
    const dashCount = 36;
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cy.withValues(alpha: 0.34);
    for (int i = 0; i < dashCount; i++) {
      final a = spin + (i / dashCount) * math.pi * 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: outerR),
        a,
        (math.pi * 2 / dashCount) * 0.36,
        false,
        dashPaint,
      );
    }

    // Counter-rotating champagne-gold calibration arcs
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cy.withValues(alpha: 0.58);
    final counterSpin = reduceMotion ? -0.4 : -ambient * math.pi * 2 * 1.4;
    for (int i = 0; i < 2; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: innerR),
        counterSpin + i * math.pi,
        0.72,
        false,
        arcPaint,
      );
    }

    // 6 domain calibration nodes around the outer ring lighting up with progress
    for (int i = 0; i < 6; i++) {
      final angle = -math.pi / 2 + (i / 6) * math.pi * 2;
      final pt = center + Offset(math.cos(angle) * outerR, math.sin(angle) * outerR);
      final threshold = (i + 1) / 6.5;
      final active = progress >= threshold;
      if (active) {
        canvas.drawCircle(
          pt,
          6.5,
          Paint()
            ..shader = RadialGradient(
              colors: [
                AppColors.cy.withValues(alpha: 0.65),
                AppColors.cy.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: pt, radius: 6.5)),
        );
      }
      canvas.drawCircle(
        pt,
        active ? 2.4 : 1.6,
        Paint()
          ..color = active
              ? AppColors.cy2
              : AppColors.mut2.withValues(alpha: 0.38),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BootRingsPainter old) =>
      old.ambient != ambient ||
      old.progress != progress ||
      old.reduceMotion != reduceMotion;
}

class _BootSynapsesPainter extends CustomPainter {
  final double t;
  const _BootSynapsesPainter(this.t);

  static const _points = [
    Offset(512, 266),
    Offset(842, 222),
    Offset(997, 464),
    Offset(669, 662),
    Offset(333, 479),
  ];

  static final _orbit = (Path()
        ..moveTo(125, 794)
        ..cubicTo(76, 1050, 1338, 535, 1300, 289))
      .computeMetrics()
      .first;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1402);

    void glow(Offset p, double r) {
      if (r <= 1) return;
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = const RadialGradient(
            colors: [
              Colors.white,
              Color(0xB8FFD956),
              Color(0x00FFAC27),
            ],
          ).createShader(Rect.fromCircle(center: p, radius: r)),
      );
    }

    for (var i = 0; i < _points.length; i++) {
      glow(_points[i], 36 + 24 * math.sin(t * math.pi * 8 + i * 1.6));
    }

    final phase = (t * 3) % 1;
    if (phase > 0) {
      final tangent = _orbit.getTangentForOffset(phase * _orbit.length);
      if (tangent != null) {
        glow(tangent.position, 44 * math.sin(math.pi * phase) + 1);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BootSynapsesPainter old) => old.t != t;
}
