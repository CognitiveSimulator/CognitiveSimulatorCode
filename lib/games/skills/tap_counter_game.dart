import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class TapCounterGame extends StatefulWidget {
  final GameRuntime rt;
  const TapCounterGame({super.key, required this.rt});

  @override
  State<TapCounterGame> createState() => _TapCounterGameState();
}

class _TapCounterGameState extends State<TapCounterGame> {
  late final int _sec;
  late final _sw = widget.rt.stopwatch();
  int _taps = 0;
  bool _started = false;
  bool _ended = false;
  double _timeLeft = 0;
  double _liveSps = 0;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _sec = (widget.rt.mode.cfg['sec'] as int?) ?? 5;
    _timeLeft = _sec.toDouble();
    widget.rt.bindAction(_onTapDown,
        release: () => setState(() => _pressed = false));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        const [
          ('Each ', false),
          ('tap or Space press', true),
          (' counts once. Holding does not repeat.', false),
        ],
        AppColors.mut,
        AppColors.gold,
      ));
      widget.rt.setProgress(0);
    });

    widget.rt.every(const Duration(milliseconds: 40), () {
      if (!_started || _ended || widget.rt.isDone) return;
      final el = _sw.elapsedMilliseconds / 1000.0;
      final left = math.max(0.0, _sec - el);
      widget.rt.setProgress(el / _sec);
      setState(() {
        _timeLeft = left;
        _liveSps = _taps / math.max(el, .25);
      });
      if (left <= 0) _endRun();
    });
  }

  void _endRun() {
    if (_ended) return;
    _sw.stop();
    setState(() {
      _ended = true;
      _timeLeft = 0;
      _liveSps = _taps / _sec;
    });
    final sps = ((_taps / _sec) * 100).round() / 100.0;
    widget.rt.finish(
      {'sps': sps, 'taps': _taps.toDouble()},
      message: '$_sec s · $_taps taps.',
    );
  }

  void _onTapDown() {
    if (widget.rt.isPaused || widget.rt.isDone || _ended) return;
    if (_sw.elapsedMilliseconds >= _sec * 1000) {
      _endRun();
      return;
    }
    if (!_started) {
      _started = true;
      _sw.start();
    }
    _taps++;
    widget.rt.play(Sfx.tap);
    widget.rt.hapticLight();
    final el = _sw.elapsedMilliseconds / 1000.0;
    setState(() {
      _pressed = true;
      _liveSps = _taps / math.max(el, .25);
    });
    if (el >= _sec) _endRun();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _liveSps.toStringAsFixed(2),
          style: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: AppColors.gold,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const Text(
          'TAPS / SEC',
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.2,
            color: AppColors.mut,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _stat('$_taps', 'TAPS'),
            const SizedBox(width: 32),
            _stat(_timeLeft.toStringAsFixed(2), 'SECONDS'),
          ],
        ),
        const SizedBox(height: 26),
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
                    child: Opacity(
                      opacity: _ended ? 0.72 : 1.0,
                      child: Container(
                        key: const Key('tap-counter-btn'),
                        width: 204,
                        height: 204,
                        decoration: AppColors.tapPad,
                        alignment: Alignment.center,
                        child: Text(
                          _ended
                              ? 'TIME UP'
                              : (_started ? 'KEEP\nTAPPING' : 'TAP'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 18,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                            color: AppColors.tx,
                          ),
                        ),
                      ),
                    ),
                  ),
                ))),
      ],
    );
  }

  Widget _stat(String val, String label) {
    return Column(
      children: [
        Text(
          val,
          style: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppColors.tx,
            fontFeatures: [FontFeature.tabularFigures()],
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
