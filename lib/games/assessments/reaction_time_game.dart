import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class ReactionTimeGame extends StatefulWidget {
  final GameRuntime rt;
  const ReactionTimeGame({super.key, required this.rt});

  @override
  State<ReactionTimeGame> createState() => _ReactionTimeGameState();
}

enum _ReactionPhase { idle, wait, go, penalty, between }

class _ReactionTimeGameState extends State<ReactionTimeGame> {
  final _rng = math.Random();
  late final _sw = widget.rt.stopwatch();
  late final int _rounds;
  int _index = 0;
  final List<int> _times = [];
  _ReactionPhase _phase = _ReactionPhase.idle;
  GameDelay? _waitTimer;
  String _label = 'Ready';
  String _msg = 'Tap to begin';

  @override
  void initState() {
    super.initState();
    widget.rt.bindAction(_onTapDown);
    _rounds = (widget.rt.mode.cfg['rounds'] as int?) ?? 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        const [
          ('Tap or press Space the instant it flashes ', false),
          ('green', true),
          ('. Early taps do not count.', false),
        ],
        AppColors.mut,
        AppColors.cy,
      ));
      widget.rt.setProgress(0);
    });
  }

  void _startWait() {
    if (!mounted || widget.rt.isDone) return;
    setState(() {
      _phase = _ReactionPhase.wait;
      _label = 'Wait';
      _msg = 'Hold steady…';
    });
    final delayMs = 1000 + _rng.nextInt(1800);
    _waitTimer = widget.rt.later(Duration(milliseconds: delayMs), () {
      if (!mounted || widget.rt.isDone) return;
      _sw
        ..reset()
        ..start();
      widget.rt.play(Sfx.cueGo);
      setState(() {
        _phase = _ReactionPhase.go;
        _label = 'Now';
        _msg = 'TAP!';
      });
      _waitTimer = widget.rt.later(const Duration(seconds: 4), () {
        _sw.stop();
        setState(() {
          _phase = _ReactionPhase.penalty;
          _label = 'Timed out';
          _msg = 'Tap to retry';
        });
      });
    });
  }

  void _advance() {
    _index++;
    widget.rt.setProgress(_index / _rounds);
    if (_index >= _rounds) {
      final avg = _times.reduce((a, b) => a + b) / _times.length;
      final best = _times.reduce(math.min);
      widget.rt.finish(
        {
          'avg': avg.roundToDouble(),
          'best': best.toDouble(),
          'slowest': _times.reduce(math.max).toDouble(),
          for (var i = 0; i < _times.length; i++)
            'round$i': _times[i].toDouble()
        },
        message: _rounds > 1
            ? 'Rounds  ·  ${_times.join('  /  ')} ms'
            : 'One valid response.',
      );
      return;
    }
    _startWait();
  }

  void _onTapDown() {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    switch (_phase) {
      case _ReactionPhase.penalty:
      case _ReactionPhase.idle:
        widget.rt.play(Sfx.tap);
        _startWait();
        break;
      case _ReactionPhase.wait:
        widget.rt.cancelTimer(_waitTimer);
        widget.rt.play(Sfx.miss);
        widget.rt.hapticHeavy();
        setState(() {
          _phase = _ReactionPhase.penalty;
          _label = 'Too early';
          _msg = 'Tap to retry';
        });
        break;
      case _ReactionPhase.go:
        widget.rt.cancelTimer(_waitTimer);
        _sw.stop();
        final ms = math.max(1, _sw.elapsedMilliseconds);
        _times.add(ms);
        widget.rt.play(Sfx.hit);
        widget.rt.hapticLight();
        setState(() {
          _phase = _ReactionPhase.between;
          _label = 'Locked in';
          _msg = '$ms ms';
        });
        widget.rt.later(const Duration(milliseconds: 620), _advance);
        break;
      case _ReactionPhase.between:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    Color accent;
    IconData icon;
    switch (_phase) {
      case _ReactionPhase.go:
        accent = AppColors.ok;
        icon = Icons.bolt_rounded;
        break;
      case _ReactionPhase.penalty:
        accent = AppColors.bad;
        icon = Icons.warning_amber_rounded;
        break;
      case _ReactionPhase.between:
        accent = AppColors.cy;
        icon = Icons.check_circle_outline_rounded;
        break;
      case _ReactionPhase.wait:
        accent = AppColors.bad;
        icon = Icons.hourglass_top_rounded;
        break;
      case _ReactionPhase.idle:
        accent = AppColors.cy;
        icon = Icons.touch_app_rounded;
        break;
    }

    return Listener(
      onPointerDown: (_) => _onTapDown(),
      child: AnimatedContainer(
        key: const Key('reaction-pad'),
        duration: Duration.zero,
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: accent.withValues(alpha: 0.8), width: 1.6),
          gradient: RadialGradient(
            center: const Alignment(0, -0.05),
            radius: 0.92,
            colors: [
              _phase == _ReactionPhase.go
                  ? const Color(0xFF0F895C)
                  : _phase == _ReactionPhase.wait ||
                          _phase == _ReactionPhase.penalty
                      ? AppColors.wine
                      : const Color(0xff114257),
              const Color(0xEB062431),
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outline the response area.
            CustomPaint(
              size: const Size(260, 260),
              painter: _SonarRingsPainter(color: accent),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.16),
                    border: Border.all(
                        color: accent.withValues(alpha: 0.65), width: 1.8),
                  ),
                  child: Icon(icon, size: 24, color: accent),
                ),
                const SizedBox(height: 8),
                Text(
                  _label.toUpperCase(),
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.4,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                    width: 178,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _msg.toUpperCase(),
                          style: const TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.6,
                            color: AppColors.tx,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ))),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: Colors.white.withValues(alpha: 0.06),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  child: Text(
                    'ROUND ${math.min(_index + 1, _rounds)} / $_rounds',
                    style: const TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      color: AppColors.cy2,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SonarRingsPainter extends CustomPainter {
  final Color color;
  _SonarRingsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    paintHighlightRing(canvas, c, 128, color);
  }

  @override
  bool shouldRepaint(covariant _SonarRingsPainter old) => old.color != color;
}
