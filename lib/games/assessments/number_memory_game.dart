import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class NumberMemoryGame extends StatefulWidget {
  final GameRuntime rt;
  const NumberMemoryGame({super.key, required this.rt});

  @override
  State<NumberMemoryGame> createState() => _NumberMemoryGameState();
}

class _NumberMemoryGameState extends State<NumberMemoryGame> {
  final _rng = math.Random();
  late final bool _reverse;
  late final bool _stepMode;
  int _len = 1;
  String _expected = '';
  String _display = '—';
  String _typed = '';
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    widget.rt.bindKeys((key, down) {
      final k = key == LogicalKeyboardKey.backspace
          ? '⌫'
          : key == LogicalKeyboardKey.enter ||
                  key == LogicalKeyboardKey.numpadEnter
              ? 'OK'
              : key.keyLabel;
      if (k != '⌫' && k != 'OK' && (k.length != 1 || int.tryParse(k) == null)) {
        return false;
      }
      if (down) _pressKey(k);
      return true;
    });
    _reverse = (widget.rt.mode.cfg['reverse'] as bool?) ?? false;
    _stepMode = (widget.rt.mode.cfg['step'] as bool?) ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        _reverse
            ? const [
                ('Type the digits ', false),
                ('backwards', true),
                ('.', false)
              ]
            : const [('Type the ', false), ('full number', true), ('.', false)],
        AppColors.mut,
        AppColors.cy,
      ));
      _playRound();
    });
  }

  void _playRound() {
    if (!mounted || widget.rt.isDone) return;
    final raw = List.generate(_len, (_) => _rng.nextInt(10).toString()).join();
    _expected = _reverse ? raw.split('').reversed.join() : raw;
    widget.rt.setProgress(((_len - 1) / 15.0).clamp(0.0, 1.0));

    setState(() {
      _busy = true;
      _typed = '';
      _display = _stepMode ? '' : raw;
    });

    if (_stepMode) {
      int i = 0;
      void showNext() {
        if (!mounted || widget.rt.isDone) return;
        if (i >= _len) {
          setState(() {
            _display = '•••';
            _busy = false;
          });
          return;
        }
        setState(() => _display = raw[i]);
        widget.rt.play(Sfx.seqTone);
        i++;
        widget.rt.later(const Duration(milliseconds: 500), () {
          setState(() => _display = '');
          widget.rt.later(const Duration(milliseconds: 120), showNext);
        });
      }

      widget.rt.later(const Duration(milliseconds: 400), showNext);
    } else {
      widget.rt.play(Sfx.seqTone);
      widget.rt.later(Duration(milliseconds: 800 + _len * 400), () {
        if (!mounted) return;
        setState(() {
          _display = '•••';
          _busy = false;
        });
      });
    }
  }

  void _pressKey(String k) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    if (k == '⌫') {
      if (_typed.isNotEmpty) {
        setState(() => _typed = _typed.substring(0, _typed.length - 1));
      }
      widget.rt.play(Sfx.tap);
      return;
    }
    if (k == 'OK') {
      if (_typed.length != _len) return;
      if (_typed == _expected) {
        _len++;
        widget.rt.play(Sfx.levelUp);
        widget.rt.hapticLight();
        _playRound();
      } else {
        widget.rt.play(Sfx.miss);
        widget.rt.hapticHeavy();
        setState(() {
          _busy = true;
          _display = _expected;
        });
        widget.rt.later(const Duration(milliseconds: 520), () {
          final bestDigits = math.max(0, _len - 1);
          widget.rt.finish(
            {'digits': bestDigits.toDouble()},
            message:
                'Correct   $_expected\nEntered   $_typed\nCheck position ${List.generate(_len, (i) => i).where((i) => _expected[i] != _typed[i]).map((i) => i + 1).join(', ')}.',
          );
        });
      }
      return;
    }
    if (_typed.length >= _len) return;
    widget.rt.play(Sfx.tap);
    widget.rt.hapticLight();
    setState(() => _typed += k);
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '⌫', '0', 'OK'];
    return LayoutBuilder(builder: (_, bounds) {
      final compact = bounds.maxHeight < 430;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${_busy ? 'WATCH' : _reverse ? 'REVERSE' : 'RECALL'}  ·  $_len ${_len == 1 ? 'DIGIT' : 'DIGITS'}',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
              color: AppColors.mut,
            ),
          ),
          SizedBox(height: compact ? 4 : 12),
          SizedBox(
              height: 50,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _display,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                      color: AppColors.cy2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ))),
          SizedBox(height: compact ? 7 : 16),
          Container(
            height: compact ? 42 : 52,
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 280),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line2),
              color: const Color(0xCC051823),
            ),
            alignment: Alignment.center,
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _typed.padRight(_len, '·'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 5,
                    color: AppColors.tx,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                )),
          ),
          SizedBox(height: compact ? 7 : 16),
          SizedBox(
            width: 248,
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: keys.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent: compact ? 44 : 54,
              ),
              itemBuilder: (_, idx) {
                final k = keys[idx];
                return Listener(
                  onPointerDown: (_) => _pressKey(k),
                  child: Opacity(
                      opacity: _busy || (k == 'OK' && _typed.length != _len)
                          ? .49
                          : 1,
                      child: Container(
                        key: Key('num-key-$k'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: k == 'OK' ? AppColors.cy : AppColors.line2,
                          ),
                          gradient: k == 'OK'
                              ? AppColors.cyanGrad
                              : AppColors.keyFace,
                        ),
                        alignment: Alignment.center,
                        child: k == '⌫'
                            ? const Icon(Icons.backspace_outlined,
                                color: AppColors.cy2,
                                size: 20,
                                semanticLabel: 'Backspace')
                            : Text(
                                k,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: k == 'OK'
                                      ? const Color(0xFF211502)
                                      : AppColors.tx,
                                ),
                              ),
                      )),
                );
              },
            ),
          ),
        ],
      );
    });
  }
}
