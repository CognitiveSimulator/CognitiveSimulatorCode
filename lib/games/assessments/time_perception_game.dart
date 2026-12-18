import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class TimePerceptionGame extends StatefulWidget {
  final GameRuntime rt;
  const TimePerceptionGame({super.key, required this.rt});

  @override
  State<TimePerceptionGame> createState() => _TimePerceptionGameState();
}

class _TimePerceptionGameState extends State<TimePerceptionGame> {
  static const _targets = [3.0, 5.0, 4.0, 6.0, 5.0];
  static const _durs = [2.0, 3.5, 2.5, 4.0, 3.0];
  static const _pairs = [
    [2.2, 1.2],
    [3.0, 2.3],
    [2.6, 2.1],
    [3.2, 2.9],
    [2.8, 2.6],
  ];

  final _longerFirst = [true, false, true, false, math.Random().nextBool()]
    ..shuffle();
  late List<double> _pair;
  late final String _kind;
  late final _sw = widget.rt.stopwatch();
  int _round = 0;
  final List<double> _errs = [];
  int _correct = 0;
  String _phase = 'idle'; // idle | watch | run | choose | done
  String _msg = '';
  String _circleText = '?';
  double _circleOpacity = 0.45;

  @override
  void initState() {
    super.initState();
    _kind = (widget.rt.mode.cfg['kind'] as String?) ?? 'target';
    widget.rt.bindAction(() {
      if (_kind != 'compare') {
        if (_phase == 'run') {
          _onSecondary();
        } else {
          _onPrimary();
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _setupRound());
  }

  void _setupRound() {
    if (!mounted || widget.rt.isDone) return;
    widget.rt.setProgress(_round / 5.0);

    if (_kind == 'target') {
      widget.rt.setHint(buildHintSpans(
        const [
          ('No counter. Tap ', false),
          ('Start', true),
          (', then ', false),
          ('Stop', true),
          (' at the target.', false),
        ],
        AppColors.mut,
        AppColors.cy,
      ));
      setState(() {
        _phase = 'idle';
        _msg = 'Stop at ${_targets[_round].toStringAsFixed(0)} seconds';
        _circleText = '?';
        _circleOpacity = 0.45;
      });
    } else if (_kind == 'reproduce') {
      widget.rt.setHint(buildHintSpans(
        const [
          ('Watch the duration, then ', false),
          ('reproduce it', true),
          ('.', false),
        ],
        AppColors.mut,
        AppColors.cy,
      ));
      setState(() {
        _phase = 'watch';
        _msg = 'Watch the circle';
        _circleText = '●';
        _circleOpacity = 1.0;
      });
      widget.rt.later(Duration(milliseconds: (_durs[_round] * 1000).round()),
          () {
        if (!mounted || widget.rt.isDone) return;
        setState(() {
          _phase = 'idle';
          _circleOpacity = 0.28;
          _msg = 'Now reproduce it';
        });
      });
    } else {
      widget.rt.setHint(buildHintSpans(
        const [('Choose the ', false), ('longer', true), (' duration.', false)],
        AppColors.mut,
        AppColors.cy,
      ));
      setState(() {
        _phase = 'watch';
        _msg = 'Watch A';
        _circleText = 'A';
        _circleOpacity = 1.0;
      });
      _pair = _longerFirst[_round]
          ? _pairs[_round]
          : _pairs[_round].reversed.toList();
      final aMs = (_pair[0] * 1000).round();
      final bMs = (_pair[1] * 1000).round();
      widget.rt.later(Duration(milliseconds: aMs), () {
        if (!mounted || widget.rt.isDone) return;
        setState(() {
          _circleOpacity = 0;
          _msg = 'Get ready for B';
        });
        widget.rt.later(const Duration(milliseconds: 450), () {
          setState(() {
            _circleOpacity = 1;
            _circleText = 'B';
            _msg = 'Watch B';
          });
          widget.rt.later(Duration(milliseconds: bMs), () {
            if (!mounted || widget.rt.isDone) return;
            setState(() {
              _phase = 'choose';
              _circleOpacity = 0.25;
              _msg = 'Which was longer?';
            });
          });
        });
      });
    }
  }

  void _finishRound() {
    widget.rt.setProgress((_round + 1) / 5.0);
    widget.rt.later(const Duration(milliseconds: 1500), () {
      _round++;
      if (_round >= 5) {
        final mean =
            _errs.isEmpty ? 0.0 : _errs.reduce((a, b) => a + b) / _errs.length;
        final score = _kind == 'compare'
            ? (_correct / 5.0 * 100.0).roundToDouble()
            : (100.0 - mean).clamp(0.0, 100.0).roundToDouble();
        final errRounded = (mean * 10).round() / 10.0;
        widget.rt.finish(
          {'score': score, 'err': errRounded},
          message: _kind == 'compare'
              ? '$_correct / 5 correct'
              : 'Mean absolute error ${mean.toStringAsFixed(1)}%.',
        );
        return;
      }
      _setupRound();
    });
  }

  void _onPrimary() {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    if (_kind == 'compare') {
      if (_phase != 'choose') return;
      _answerCompare('A');
      return;
    }
    if (_phase == 'idle') {
      _sw
        ..reset()
        ..start();
      widget.rt.play(Sfx.tap);
      setState(() {
        _phase = 'run';
        _circleOpacity = 1.0;
        _circleText = '●';
      });
    }
  }

  void _onSecondary() {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    if (_kind == 'compare') {
      if (_phase != 'choose') return;
      _answerCompare('B');
      return;
    }
    if (_phase != 'run') return;
    _sw.stop();
    final want = _kind == 'target' ? _targets[_round] : _durs[_round];
    final got = _sw.elapsedMilliseconds / 1000.0;
    _errs.add(((got - want).abs() / want) * 100.0);
    widget.rt.play(Sfx.hit);
    widget.rt.hapticLight();
    setState(() {
      _phase = 'done';
      final delta = (got - want).abs();
      final feedback = delta < .005
          ? 'On target'
          : '${delta.toStringAsFixed(2)}s ${got < want ? "early" : "late"}';
      _msg =
          '${got.toStringAsFixed(2)}s of ${want.toStringAsFixed(2)}s\n$feedback';
      _circleText = '${_errs.last.toStringAsFixed(1)}%';
    });
    _finishRound();
  }

  void _answerCompare(String which) {
    final ok = which == (_pair[0] > _pair[1] ? 'A' : 'B');
    if (ok) {
      _correct++;
      widget.rt.play(Sfx.hit);
    } else {
      widget.rt.play(Sfx.miss);
    }
    _errs.add(ok ? 0 : 100);
    setState(() {
      _phase = 'done';
      _circleOpacity = 1;
      _circleText = ok ? '✓' : '×';
      _msg =
          '${ok ? "Correct" : "Look again"}\nA  ${_pair[0]} s    ·    B  ${_pair[1]} s';
    });
    _finishRound();
  }

  @override
  Widget build(BuildContext context) {
    final canA = _kind == 'compare' ? _phase == 'choose' : _phase == 'idle';
    final canB = _kind == 'compare' ? _phase == 'choose' : _phase == 'run';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'ROUND ${math.min(_round + 1, 5)} / 5',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.0,
            color: AppColors.mut,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _msg.toUpperCase(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            color: AppColors.tx,
          ),
        ),
        const SizedBox(height: 22),
        GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _kind == 'compare'
                ? null
                : canB
                    ? _onSecondary
                    : _onPrimary,
            child: Opacity(
              opacity: _circleOpacity,
              child: Container(
                width: 124,
                height: 124,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.cy, width: 2),
                  gradient: RadialGradient(
                    colors: [
                      AppColors.cy.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _circleText,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.cy2,
                      ),
                    )),
              ),
            )),
        const SizedBox(height: 26),
        SizedBox(
          width: 300,
          child: Row(
            children: [
              Expanded(
                child: NeonButton(
                  key: const Key('time-btn-a'),
                  label: _kind == 'compare' ? 'A longer' : 'Start',
                  onPressed: canA ? _onPrimary : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NeonButton(
                  key: const Key('time-btn-b'),
                  label: _kind == 'compare' ? 'B longer' : 'Stop',
                  variant: _kind == 'compare'
                      ? NeonButtonVariant.primary
                      : NeonButtonVariant.danger,
                  onPressed: canB ? _onSecondary : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
