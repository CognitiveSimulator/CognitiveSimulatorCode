import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class CpsClickGame extends StatefulWidget {
  final GameRuntime rt;
  const CpsClickGame({super.key, required this.rt});

  @override
  State<CpsClickGame> createState() => _CpsClickGameState();
}

class _CpsClickGameState extends State<CpsClickGame> {
  late final int _sec;
  late final _sw = widget.rt.stopwatch();
  int _clicks = 0;
  bool _started = false;
  double _timeLeft = 0;
  double _liveCps = 0;
  bool _pressed = false;
  final _splits = List<int>.filled(5, 0);
  bool get _steady => widget.rt.mode.id == 'steady';
  bool get _sprint => widget.rt.mode.id == 'sprint';
  int get _split => (_sw.elapsedMilliseconds ~/ 2000).clamp(0, 4);

  @override
  void initState() {
    super.initState();
    _sec = (widget.rt.mode.cfg['sec'] as int?) ?? 5;
    _timeLeft = _sec.toDouble();
    widget.rt.bindAction(_onTapDown,
        release: () => setState(() => _pressed = false));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        _steady
            ? const [
                ('Reach ', false),
                ('9 taps every 2 seconds', true),
                ('. Each segment counts.', false)
              ]
            : _sprint
                ? const [
                    ('Reach ', false),
                    ('30 taps in 5 seconds', true),
                    ('. Tap or press Space.', false)
                  ]
                : const [
                    ('The ', false),
                    ('first tap', true),
                    (
                      ' starts the timer and counts. Keep a steady rhythm.',
                      false
                    ),
                  ],
        AppColors.mut,
        AppColors.cy,
      ));
      widget.rt.setProgress(0);
    });

    widget.rt.every(const Duration(milliseconds: 50), () {
      if (!_started || widget.rt.isDone) return;
      final el = _sw.elapsedMilliseconds / 1000.0;
      final left = math.max(0.0, _sec - el);
      widget.rt.setProgress(el / _sec);
      setState(() {
        _timeLeft = left;
        _liveCps = _clicks / math.max(el, .25);
      });
      if (left <= 0) _endRun();
    });
  }

  void _endRun() {
    if (widget.rt.isDone) return;
    _sw.stop();
    final cps = ((_clicks / _sec) * 100).round() / 100.0;
    final won = _steady ? _splits.every((v) => v >= 9) : _clicks >= 30;
    final verdict = won ? 'Challenge cleared' : 'Try again';
    setState(() {
      _timeLeft = 0;
      _liveCps = cps;
    });
    widget.rt.finish(
      {'cps': cps, 'clicks': _clicks.toDouble()},
      message: _steady
          ? '$verdict  ·  2 s splits  ${_splits.join(" / ")}'
          : _sprint
              ? '$verdict  ·  $_clicks / 30 taps'
              : "$_sec s · $_clicks ${_clicks == 1 ? 'tap' : 'taps'}.",
    );
  }

  void _onTapDown() {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    if (!_started) {
      _started = true;
      _sw.start();
    }
    if (_sw.elapsedMilliseconds >= _sec * 1000) {
      _endRun();
      return;
    }
    _splits[_split]++;
    _clicks++;
    widget.rt.play(Sfx.tap);
    widget.rt.hapticLight();
    final el = _sw.elapsedMilliseconds / 1000.0;
    setState(() {
      _pressed = true;
      _liveCps = _clicks / math.max(el, .25);
    });
  }

  @override
  Widget build(BuildContext context) {
    final frac = _started ? ((_sec - _timeLeft) / _sec).clamp(0.0, 1.0) : 0.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _stat(_timeLeft.toStringAsFixed(1), 'SECONDS', AppColors.cy2),
            _stat('$_clicks', 'CLICKS', AppColors.tx),
            _stat(_liveCps.toStringAsFixed(2), 'CPS', AppColors.bl),
          ],
        ),
        const SizedBox(height: 22),
        if (_steady)
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 5; i++)
                      Text('${_splits[i]}/9',
                          style: AppTypography.navTitle.copyWith(
                              color: _splits[i] >= 9
                                  ? AppColors.cy2
                                  : _split == i
                                      ? AppColors.gold
                                      : _split > i
                                          ? AppColors.bad
                                          : AppColors.mut2))
                  ])),
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Listener(
                  onPointerDown: (_) => _onTapDown(),
                  onPointerUp: (_) => setState(() => _pressed = false),
                  onPointerCancel: (_) => setState(() => _pressed = false),
                  child: AnimatedScale(
                    scale: _pressed ? 0.94 : 1.0,
                    duration: uiDuration(context, 60),
                    child: SizedBox(
                      key: const Key('cps-pad'),
                      width: 230,
                      height: 230,
                      child: CustomPaint(
                        painter: _TurboRingPainter(
                          fraction: frac,
                          color: _started ? AppColors.cy : AppColors.bl,
                        ),
                        child: Center(
                          child: Container(
                            width: 154,
                            height: 154,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.enamel,
                              border: Border.all(
                                color:
                                    (_started ? AppColors.cy : AppColors.line2),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.cy.withValues(
                                      alpha: _started ? 0.35 : 0.14),
                                  blurRadius: 30,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 34,
                                  color:
                                      _started ? AppColors.cy2 : AppColors.bl,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _started
                                      ? (_steady
                                          ? '${_splits[_split]} / 9'
                                          : _sprint
                                              ? '$_clicks / 30'
                                              : 'TAP FAST')
                                      : 'TAP TO START',
                                  style: const TextStyle(
                                    fontFamily: AppTypography.fontFamily,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.8,
                                    color: AppColors.tx,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ))),
      ],
    );
  }

  Widget _stat(String val, String label, Color col) {
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: col,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            color: AppColors.mut,
          ),
        ),
      ],
    );
  }
}

class _TurboRingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  _TurboRingPainter({required this.fraction, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 6;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withValues(alpha: 0.08),
    );
    paintHighlightRing(canvas, c, r - 6, AppColors.cy);
    if (fraction > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TurboRingPainter old) =>
      old.fraction != fraction || old.color != color;
}
