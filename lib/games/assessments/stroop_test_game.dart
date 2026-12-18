import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class StroopTestGame extends StatefulWidget {
  final GameRuntime rt;
  const StroopTestGame({super.key, required this.rt});

  @override
  State<StroopTestGame> createState() => _StroopTestGameState();
}

class _StroopTestGameState extends State<StroopTestGame> {
  static const _colors = [
    ('RED', Color(0xFFFF565F)),
    ('BLUE', Color(0xFF529BFF)),
    ('GREEN', AppColors.ok),
    ('ORANGE', AppColors.gold),
  ];

  final _rng = math.Random();
  late final _sw = widget.rt.stopwatch();
  late final bool _switchMode;

  int _idx = 0;
  int _correct = 0;
  final List<double> _rts = [];
  bool _busy = false;
  String _rule = 'INK COLOUR';
  String _word = 'RED';
  Color _ink = AppColors.bl;
  String _need = 'BLUE';
  String? _feedbackKey;
  bool? _feedbackOk;

  @override
  void initState() {
    super.initState();
    widget.rt.bindKeys((key, down) {
      final digit = int.tryParse(key.keyLabel);
      if (digit == null || digit < 1 || digit > 4) return false;
      if (down) _answer(_colors[digit - 1].$1);
      return true;
    });
    _switchMode = (widget.rt.mode.cfg['switch'] as bool?) ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        _switchMode
            ? const [
                ('Follow the rule. ', false),
                ('WORD', true),
                (' means meaning, ', false),
                ('COLOUR', true),
                (' means ink.', false),
              ]
            : const [
                ('Name the ', false),
                ('ink colour', true),
                (', ignore the word.', false),
              ],
        AppColors.mut,
        AppColors.gold,
      ));
      _showNext();
    });
  }

  void _showNext() {
    if (!mounted || widget.rt.isDone) return;
    final inkIdx = _rng.nextInt(4);
    final wordIdx = (inkIdx + 1 + _rng.nextInt(3)) % 4;
    final mode =
        _switchMode ? (_rng.nextBool() ? 'WORD' : 'INK COLOUR') : 'INK COLOUR';

    widget.rt.setProgress(_idx / 24.0);
    _sw
      ..reset()
      ..start();

    setState(() {
      _rule = _switchMode ? 'RULE · $mode' : 'RULE · INK COLOUR';
      _word = _colors[wordIdx].$1;
      _ink = _colors[inkIdx].$2;
      _need = mode == 'WORD' ? _colors[wordIdx].$1 : _colors[inkIdx].$1;
      _feedbackKey = null;
      _feedbackOk = null;
      _busy = false;
    });
  }

  void _answer(String choice) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    _sw.stop();
    final ok = choice == _need;
    if (ok) {
      _correct++;
      _rts.add(_sw.elapsedMilliseconds.toDouble());
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
    } else {
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
    }
    setState(() {
      _busy = true;
      _feedbackKey = choice;
      _feedbackOk = ok;
    });
    _idx++;
    widget.rt.later(Duration(milliseconds: ok ? 280 : 720), () {
      if (!mounted || widget.rt.isDone) return;
      if (_idx >= 24) {
        final avgRt = _rts.isEmpty
            ? 0.0
            : (_rts.reduce((a, b) => a + b) / _rts.length).roundToDouble();
        widget.rt.finish(
          {
            'accuracy': (_correct / 24.0 * 100.0).roundToDouble(),
            if (_rts.isNotEmpty) 'avgRt': avgRt,
          },
          message: '$_correct / 24 correct.',
        );
        return;
      }
      _showNext();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Elevated stimulus showcase card
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 324),
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _ink.withValues(alpha: 0.32)),
            gradient: RadialGradient(
              center: const Alignment(0, 0),
              radius: 0.95,
              colors: [
                _ink.withValues(alpha: 0.14),
                const Color(0xE60C3040),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: _ink.withValues(alpha: 0.12),
                blurRadius: 28,
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: AppColors.wine,
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Text(
                  _busy
                      ? (_feedbackOk! ? 'CORRECT' : 'ANSWER  ·  $_need')
                      : '$_rule  ·  ${_idx + 1} / 24',
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                    color: AppColors.cy2,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _word,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 50,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4.0,
                      color: _ink,
                      shadows: [
                        Shadow(
                            color: _ink.withValues(alpha: 0.55),
                            blurRadius: 26),
                      ],
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 324,
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.45,
            children: _colors.map((c) {
              final isPicked = _feedbackKey == c.$1;
              final answer = _busy && _need == c.$1;
              final borderColor = answer
                  ? AppColors.cy2
                  : isPicked
                      ? (_feedbackOk == true ? AppColors.ok : AppColors.bad)
                      : c.$2.withValues(alpha: 0.72);
              return Listener(
                onPointerDown: (_) => _answer(c.$1),
                child: Container(
                  key: Key('stroop-opt-${c.$1}'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor, width: 1.8),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        (isPicked ? borderColor : c.$2)
                            .withValues(alpha: isPicked ? 0.24 : 0.12),
                        const Color(0xE6092C3B),
                      ],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (answer || isPicked)
                        Icon(answer ? Icons.check_circle : Icons.cancel,
                            size: 18, color: borderColor)
                      else
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c.$2,
                            boxShadow: [
                              BoxShadow(
                                color: c.$2.withValues(alpha: 0.7),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(width: 9),
                      Text(
                        c.$1,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                          color: c.$2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
