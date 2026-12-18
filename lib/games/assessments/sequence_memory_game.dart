import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class SequenceMemoryGame extends StatefulWidget {
  final GameRuntime rt;
  const SequenceMemoryGame({super.key, required this.rt});

  @override
  State<SequenceMemoryGame> createState() => _SequenceMemoryGameState();
}

class _SequenceMemoryGameState extends State<SequenceMemoryGame> {
  final _rng = math.Random();
  late final bool _reverse;
  int _level = 1;
  List<int> _seq = [];
  final List<int> _input = [];
  bool _busy = true;
  int? _litIdx;
  int? _errIdx;
  final Set<int> _doneSet = {};

  @override
  void initState() {
    super.initState();
    _reverse = (widget.rt.mode.cfg['reverse'] as bool?) ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _playLevel());
  }

  void _playLevel() {
    if (!mounted || widget.rt.isDone) return;
    setState(() {
      _busy = true;
      _input.clear();
      _doneSet.clear();
      _litIdx = null;
      _errIdx = null;
      _seq = List.generate(_level, (_) => _rng.nextInt(9));
    });
    widget.rt.setProgress(((_level - 1) / 12.0).clamp(0.0, 1.0));
    widget.rt.setHint(buildHintSpans(
      const [('Watch the tiles light up in order.', false)],
      AppColors.mut,
      AppColors.pur,
    ));

    int stepIdx = 0;
    void step() {
      if (!mounted || widget.rt.isDone) return;
      if (stepIdx >= _seq.length) {
        setState(() {
          _litIdx = null;
          _busy = false;
        });
        widget.rt.setHint(buildHintSpans(
          _reverse
              ? const [
                  ('Your turn — tap ', false),
                  ('backwards', true),
                  ('.', false)
                ]
              : const [
                  ('Your turn — tap ', false),
                  ('forwards', true),
                  ('.', false)
                ],
          AppColors.mut,
          AppColors.pur,
        ));
        return;
      }
      setState(() => _litIdx = _seq[stepIdx]);
      widget.rt.play(Sfx.seqTone);
      stepIdx++;
      widget.rt.later(const Duration(milliseconds: 340), () {
        if (!mounted) return;
        setState(() => _litIdx = null);
        widget.rt.later(const Duration(milliseconds: 140), step);
      });
    }

    widget.rt.later(const Duration(milliseconds: 420), step);
  }

  void _onTapCell(int idx) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    final expectedOrder = _reverse ? _seq.reversed.toList() : _seq;
    final want = expectedOrder[_input.length];
    if (idx != want) {
      setState(() {
        _errIdx = idx;
        _litIdx = want;
        _busy = true;
      });
      widget.rt.play(Sfx.miss);
      widget.rt.hapticHeavy();
      widget.rt.later(const Duration(milliseconds: 520), () {
        final highest = math.max(0, _level - 1);
        widget.rt.finish(
          {'level': highest.toDouble()},
          message:
              'Step ${_input.length + 1} needed row ${want ~/ 3 + 1}, column ${want % 3 + 1}.',
        );
      });
      return;
    }

    widget.rt.play(Sfx.hit);
    widget.rt.hapticLight();
    setState(() {
      _input.add(idx);
      _doneSet.add(idx);
      _litIdx = idx;
    });
    final count = _input.length;
    widget.rt.later(const Duration(milliseconds: 115), () {
      if (mounted && _errIdx == null && _input.length == count) {
        setState(() => _litIdx = null);
      }
    });
    if (_input.length == _seq.length) {
      _busy = true;
      _level++;
      widget.rt.play(Sfx.levelUp);
      widget.rt.later(const Duration(milliseconds: 480), _playLevel);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: AppColors.pur.withValues(alpha: 0.14),
            border: Border.all(color: AppColors.pur.withValues(alpha: 0.4)),
          ),
          child: Text(
            _errIdx != null
                ? 'GOLD SHOWS THE NEXT TILE'
                : _input.isNotEmpty && _input.length == _seq.length
                    ? 'LEVEL ${_level - 1} CLEARED'
                    : 'LEVEL $_level · ${_busy ? 'WATCH' : '${_reverse ? "REVERSE" : "REPEAT"} (${_input.length}/${_seq.length})'}',
            style: const TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
              color: AppColors.cy2,
            ),
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: 288,
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 9,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
            ),
            itemBuilder: (_, i) {
              final lit = _litIdx == i;
              final err = _errIdx == i;
              final done = _doneSet.contains(i);
              return Listener(
                onPointerDown: (_) => _onTapCell(i),
                child: AnimatedContainer(
                  key: Key('seq-cell-$i'),
                  duration: const Duration(milliseconds: 110),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: lit
                          ? AppColors.cy2
                          : err
                              ? AppColors.bad
                              : done
                                  ? AppColors.pur.withValues(alpha: 0.7)
                                  : AppColors.line2,
                      width: lit ? 2.4 : 1.5,
                    ),
                    gradient: lit
                        ? const RadialGradient(
                            center: Alignment(-0.25, -0.25),
                            colors: [Colors.white, AppColors.cy, AppColors.pur],
                          )
                        : err
                            ? AppColors.dangerGrad
                            : const RadialGradient(
                                center: Alignment(-0.3, -0.3),
                                colors: [Color(0xff106370), Color(0xff032f39)],
                              ),
                    boxShadow: lit
                        ? [
                            BoxShadow(
                              color: AppColors.cy.withValues(alpha: 0.75),
                              blurRadius: 26,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Container(
                      width: lit ? 20 : 10,
                      height: lit ? 18 : 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: lit
                            ? Colors.white
                            : done
                                ? AppColors.pur.withValues(alpha: 0.65)
                                : Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
