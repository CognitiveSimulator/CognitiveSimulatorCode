import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class KeyCheckGame extends StatefulWidget {
  final GameRuntime rt;
  const KeyCheckGame({super.key, required this.rt});

  @override
  State<KeyCheckGame> createState() => _KeyCheckGameState();
}

class _KeyCheckGameState extends State<KeyCheckGame> {
  static const _rows = [
    ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'],
    ['Z', 'X', 'C', 'V', 'B', 'N', 'M'],
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
  ];
  static final List<String> _allKeys = _rows.expand((r) => r).toList();

  final _rng = math.Random();
  late final _sw = widget.rt.stopwatch();
  late final int _total;
  late final bool _guided;

  String _target = 'Q';
  int _done = 0;
  int _correct = 0;
  final List<double> _rts = [];
  final Set<String> _litKeys = {};
  String? _errKey;
  String? _lastKey;
  bool _busy = true;
  final _held = <String>{};

  @override
  void initState() {
    super.initState();
    _total = (widget.rt.mode.cfg['n'] as int?) ?? 30;
    _guided = (widget.rt.mode.cfg['guided'] as bool?) ?? true;
    widget.rt.bindKeys((key, down) {
      final k = key.keyLabel.toUpperCase();
      if (!_allKeys.contains(k)) return false;
      if (down) {
        _down(k);
      } else {
        _up(k);
      }
      return true;
    });
    widget.rt.addPauseListener(() {
      if (widget.rt.isPaused) _held.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        _guided
            ? const [
                ('Tap the ', false),
                ('highlighted key', true),
                (' when it appears.', false),
              ]
            : const [
                ('Tap every key once, in ', false),
                ('any order', true),
                ('.', false),
              ],
        AppColors.mut,
        AppColors.cy,
      ));
      _nextPrompt();
    });
  }

  void _nextPrompt() {
    if (!mounted || widget.rt.isDone) return;
    if (_done >= _total) {
      final avgRt = _rts.isEmpty
          ? 0.0
          : (_rts.reduce((a, b) => a + b) / _rts.length).roundToDouble();
      widget.rt.finish(
        {
          'accuracy': (_correct / _total * 100.0).roundToDouble(),
          'avgRt': avgRt,
        },
        message: '$_correct / $_total correct keys.',
      );
      return;
    }
    widget.rt.setProgress(_done / _total);
    _sw
      ..reset()
      ..start();
    setState(() {
      _busy = false;
      _target =
          _guided ? _allKeys[_rng.nextInt(_allKeys.length)] : _allKeys[_done];
    });
  }

  void _down(String key) {
    if (_busy ||
        widget.rt.isPaused ||
        widget.rt.isDone ||
        _held.contains(key)) {
      return;
    }
    setState(() {
      _held.add(key);
      _lastKey = key;
    });
    if (_guided) _press(key);
  }

  void _up(String key) {
    if (!_held.remove(key)) return;
    setState(() {});
    if (!_guided && !_litKeys.contains(key)) _press(key);
  }

  void _press(String key) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    _busy = true;
    _sw.stop();
    final ok = _guided ? (key == _target) : !_litKeys.contains(key);
    if (ok) {
      _correct++;
      _rts.add(_sw.elapsedMilliseconds.toDouble());
      _litKeys.add(key);
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
    } else {
      _errKey = key;
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
      widget.rt.later(const Duration(milliseconds: 240), () {
        if (mounted && _errKey == key) setState(() => _errKey = null);
      });
    }
    setState(() => _done++);
    if (_guided) {
      widget.rt.later(Duration(milliseconds: ok ? 150 : 260), _nextPrompt);
    } else {
      _nextPrompt();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _guided ? 'TAP $_target' : 'KEYS  ${_litKeys.length} / $_total',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: AppColors.cy2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _guided
              ? '${math.min(_done + 1, _total)} / $_total'
              : 'LAST  ${_lastKey ?? "—"}   ·   HELD  ${_held.length}',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.8,
            color: AppColors.mut,
          ),
        ),
        const SizedBox(height: 22),
        Column(
          children: _rows.map((row) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: row.map((k) {
                  final isTarget = _guided && k == _target;
                  final isDone = _litKeys.contains(k);
                  final isErr = _errKey == k;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Listener(
                        onPointerDown: (_) => _down(k),
                        onPointerUp: (_) => _up(k),
                        onPointerCancel: (_) => setState(() => _held.remove(k)),
                        child: AnimatedContainer(
                          key: Key('qkey-$k'),
                          duration: const Duration(milliseconds: 90),
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _held.contains(k)
                                  ? AppColors.cy
                                  : isErr
                                      ? AppColors.bad
                                      : isTarget
                                          ? AppColors.cy
                                          : isDone
                                              ? AppColors.ok
                                              : AppColors.line2,
                            ),
                            gradient: !_held.contains(k) &&
                                    !isErr &&
                                    !isTarget &&
                                    !isDone
                                ? AppColors.keyFace
                                : null,
                            color: _held.contains(k)
                                ? AppColors.crimson
                                : isErr
                                    ? AppColors.bad.withValues(alpha: 0.22)
                                    : isTarget
                                        ? AppColors.cy.withValues(alpha: 0.22)
                                        : isDone
                                            ? AppColors.ok
                                                .withValues(alpha: 0.16)
                                            : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            k,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isTarget
                                  ? AppColors.cy2
                                  : isDone
                                      ? AppColors.ok
                                      : AppColors.tx,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
