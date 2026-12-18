import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class SchulteTableGame extends StatefulWidget {
  final GameRuntime rt;
  const SchulteTableGame({super.key, required this.rt});

  @override
  State<SchulteTableGame> createState() => _SchulteTableGameState();
}

class _SchulteTableGameState extends State<SchulteTableGame> {
  static const _palette = [
    AppColors.tx,
    AppColors.cy,
    AppColors.bl,
    AppColors.gold,
    AppColors.pur,
  ];

  final _rng = math.Random();
  late final _sw = widget.rt.stopwatch();
  late final int _n;
  bool _asc = true;
  bool _multi = false;
  bool _started = false;
  late final List<int> _cells;
  late int _next;
  int _errors = 0;
  final Set<int> _hitValues = {};
  int? _errValue;

  @override
  void initState() {
    super.initState();
    _n = (widget.rt.mode.cfg['n'] as int?) ?? 4;
    _cells = List.generate(_n * _n, (i) => i + 1)..shuffle(_rng);
  }

  void _start() {
    setState(() {
      _started = true;
      _next = _asc ? 1 : _n * _n;
    });
    _sw.start();
    widget.rt.every(const Duration(milliseconds: 100), () => setState(() {}));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        [
          ('Tap numbers in ', false),
          (_asc ? 'ascending' : 'descending', true),
          (' order. Mis-taps are counted, not penalised with time.', false),
        ],
        AppColors.mut,
        AppColors.cy,
      ));
      widget.rt.setProgress(0);
    });
  }

  void _tapCell(int v) {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    final total = _n * _n;
    if (v == _next) {
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
      setState(() {
        _hitValues.add(v);
        _next += _asc ? 1 : -1;
      });
      final doneCount = _hitValues.length;
      widget.rt.setProgress(doneCount / total);
      if (doneCount >= total) {
        _sw.stop();
        final sec = _sw.elapsedMilliseconds / 1000.0;
        final secRounded = (sec * 10).round() / 10.0;
        final perCell = ((sec / total) * 1000).round() / 1000.0;
        widget.rt.finish(
          {
            'sec': secRounded,
            'errors': _errors.toDouble(),
            'perCell': perCell,
            'ascending': _asc ? 1 : 0,
            'multi': _multi ? 1 : 0,
          },
          message:
              '$total cells · ${_asc ? "Ascending" : "Descending"} · ${_multi ? "Multi-colour" : "Single colour"}.',
        );
      }
    } else {
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
      setState(() {
        _errors++;
        _errValue = v;
      });
      widget.rt.later(const Duration(milliseconds: 220), () {
        if (mounted && _errValue == v) {
          setState(() => _errValue = null);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      final history =
          widget.rt.controller.state.results['schulte']?[widget.rt.mode.id];
      final times = history
              ?.where((r) =>
                  r.metrics['ascending'] == (_asc ? 1 : 0) &&
                  r.metrics['multi'] == (_multi ? 1 : 0))
              .map((r) => r.metrics['sec'])
              .whereType<double>()
              .toList() ??
          [];
      final best = times.isEmpty
          ? 'No time yet'
          : 'Best  ${times.reduce(math.min).toStringAsFixed(1)} s';
      Widget select(String label, bool selected, VoidCallback onTap) =>
          Expanded(
              child: NeonButton(
                  label: label,
                  small: true,
                  variant: selected
                      ? NeonButtonVariant.primary
                      : NeonButtonVariant.ghost,
                  onPressed: onTap));
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$_n × $_n', style: AppTypography.monoHero),
        const SizedBox(height: 20),
        Row(children: [
          select('Ascending', _asc, () => setState(() => _asc = true)),
          const SizedBox(width: 8),
          select('Descending', !_asc, () => setState(() => _asc = false))
        ]),
        const SizedBox(height: 12),
        Row(children: [
          select('Single', !_multi, () => setState(() => _multi = false)),
          const SizedBox(width: 8),
          select('Multi-colour', _multi, () => setState(() => _multi = true))
        ]),
        const SizedBox(height: 18),
        Text(best, style: AppTypography.note),
        const SizedBox(height: 10),
        NeonButton(
            key: const Key('schulte-begin'),
            label: 'Start grid',
            onPressed: _start),
      ]));
    }
    final fontSize = (88 / _n).clamp(11.0, 22.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'NEXT  $_next    ·    ${(_sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s    ·    ERRORS  $_errors',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            color: AppColors.cy2,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 14),
        Flexible(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 356, maxHeight: 356),
          child: AspectRatio(
            aspectRatio: 1,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _cells.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _n,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemBuilder: (_, idx) {
                final v = _cells[idx];
                final hit = _hitValues.contains(v);
                final err = _errValue == v;
                return Listener(
                  onPointerDown: (_) => _tapCell(v),
                  child: AnimatedContainer(
                    key: Key('schulte-$v'),
                    duration: const Duration(milliseconds: 90),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: hit
                            ? AppColors.cy
                            : err
                                ? AppColors.bad
                                : const Color(0x38EAC786),
                      ),
                      gradient: hit
                          ? AppColors.cyanGrad
                          : err
                              ? AppColors.dangerGrad
                              : AppColors.panel,
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Opacity(
                          opacity: hit ? 0.65 : 1.0,
                          child: Text(
                            '$v',
                            style: TextStyle(
                              fontSize: fontSize,
                              fontWeight: FontWeight.w800,
                              color: hit
                                  ? const Color(0xFF211502)
                                  : err
                                      ? AppColors.tx
                                      : (_multi
                                          ? _palette[v % _palette.length]
                                          : AppColors.tx),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        )),
                  ),
                );
              },
            ),
          ),
        )),
      ],
    );
  }
}
