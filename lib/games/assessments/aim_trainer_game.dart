import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class AimTrainerGame extends StatefulWidget {
  final GameRuntime rt;
  const AimTrainerGame({super.key, required this.rt});
  @override
  State<AimTrainerGame> createState() => _AimTrainerGameState();
}

class _AimTrainerGameState extends State<AimTrainerGame>
    with SingleTickerProviderStateMixin {
  final _rng = math.Random();
  late final _clock = widget.rt.stopwatch();
  late final Ticker _ticker;
  bool get _moving => widget.rt.mode.id == 'moving';
  bool get _timed => widget.rt.mode.id != 'targets';
  int get _limit => (widget.rt.mode.cfg['sec'] as int? ?? 30) * 1000;
  int get _goal => widget.rt.mode.cfg['count'] as int? ?? 30;
  static const _radius = 30.0;
  Size _size = Size.zero;
  Offset _position = Offset.zero;
  Offset _velocity = const Offset(141, 119);
  int _hits = 0, _misses = 0, _lastFrame = 0, _spawn = 0;
  int _window = 2100;
  Offset? _feedback;
  int _feedbackAt = 0;
  bool _hit = false;
  int get _now => _clock.elapsedMilliseconds;
  double get _accuracy => _hits == 0 ? 0 : 100 * _hits / (_hits + _misses);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans([
        (
          _moving
              ? 'Keep tapping the moving target. '
              : _timed
                  ? 'Hit each target before its ring runs out. '
                  : 'Clear $_goal targets. ',
          false
        ),
        (
          _timed
              ? 'Three misses end the run.'
              : 'Aim for a lower average time.',
          true
        ),
      ], AppColors.mut, AppColors.cy));
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _place() {
    final prev = _position;
    for (int i = 0; i < 12; i++) {
      _position = Offset(38 + _rng.nextDouble() * math.max(0, _size.width - 76),
          38 + _rng.nextDouble() * math.max(0, _size.height - 76));
      if ((_position - prev).distance > 95) break;
    }
    _spawn = _now;
    _window = 2100 - (_spawn / _limit * 1350).round();
  }

  void _start() {
    if (_clock.isRunning || widget.rt.isPaused || widget.rt.isDone) return;
    _place();
    _clock.start();
    _ticker.start();
    setState(() {});
  }

  bool _checkDeadline() {
    if (!_timed) return false;
    if (_now >= _limit) {
      _finish(complete: true);
      return true;
    }
    if (!_moving && _now - _spawn >= _window) {
      _register(false, _position);
      if (!widget.rt.isDone) _place();
      return true;
    }
    return false;
  }

  void _tick(Duration _) {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    final now = _now;
    final dt = ((now - _lastFrame) / 1000).clamp(0.0, 0.05);
    _lastFrame = now;
    if (_checkDeadline() && widget.rt.isDone) return;
    if (_moving) {
      final p = _position + _velocity * dt;
      final c = _bounds(p);
      _velocity = Offset(c.dx != p.dx ? -_velocity.dx : _velocity.dx,
          c.dy != p.dy ? -_velocity.dy : _velocity.dy);
      _position = c;
    }
    if (_timed) widget.rt.setProgress(now / _limit);
    if (now - _feedbackAt > 270) _feedback = null;
    setState(() {});
  }

  Offset _bounds(Offset p) => Offset(
      p.dx.clamp(34.0, math.max(34.0, _size.width - 34)),
      p.dy.clamp(34.0, math.max(34.0, _size.height - 34)));

  void _tap(Offset point) {
    if (widget.rt.isDone ||
        widget.rt.isPaused ||
        !_clock.isRunning ||
        _checkDeadline()) {
      return;
    }
    final hit = (point - _position).distance <= _radius;
    _register(hit, point);
    if (hit && !_moving && !widget.rt.isDone) _place();
  }

  void _register(bool hit, Offset point) {
    _feedbackAt = _now;
    _feedback = point;
    _hit = hit;
    if (hit) {
      _hits++;
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
      if (!_timed) {
        widget.rt.setProgress(_hits / _goal);
        if (_hits >= _goal) _finish(complete: true);
      }
    } else {
      _misses++;
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
      if (_timed && _misses >= 3) _finish(complete: false);
    }
    setState(() {});
  }

  void _finish({required bool complete}) {
    _clock.stop();
    _ticker.stop();
    final elapsed = _timed ? math.min(_now, _limit) : _now;
    widget.rt.finish({
      'hits': _hits.toDouble(),
      'misses': _misses.toDouble(),
      'accuracy': _accuracy,
      if (_hits > 0) 'avgMs': elapsed / _hits,
      'complete': complete ? 1 : 0,
    },
        message:
            '${(elapsed / 1000).toStringAsFixed(1)} s  ·  $_misses missed.${complete ? "" : " Complete 30 seconds to qualify for the board."}');
  }

  @override
  Widget build(BuildContext context) {
    final running = _ticker.isActive || widget.rt.isDone;
    final sec = (_timed ? math.max(0, _limit - _now) : _now) / 1000;
    return Column(children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_timed ? '$_hits HITS' : '$_hits / $_goal',
                        style: AppTypography.navTitle))),
            Text('${sec.toStringAsFixed(1)} s', style: AppTypography.monoLive),
            if (_timed)
              Row(children: [
                for (int i = 0; i < 3; i++)
                  Icon(i < 3 - _misses ? Icons.favorite : Icons.favorite_border,
                      size: 19,
                      color: i < 3 - _misses ? AppColors.bad : AppColors.mut2)
              ])
            else
              Flexible(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                          '$_misses ${_misses == 1 ? "MISS" : "MISSES"}',
                          style: AppTypography.navTitle)))
          ])),
      Expanded(child: LayoutBuilder(builder: (_, c) {
        _size = c.biggest;
        _position = _bounds(_position);
        if (!running) {
          return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox.square(
                dimension: 86, child: CustomPaint(painter: _TargetPainter(1))),
            const SizedBox(height: 22),
            Text(widget.rt.mode.label.toUpperCase(),
                style: AppTypography.navTitle),
            const SizedBox(height: 22),
            NeonButton(
                key: const Key('aim-start'), label: 'Begin', onPressed: _start),
          ]));
        }
        return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _tap(e.localPosition),
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                  left: _position.dx - _radius,
                  top: _position.dy - _radius,
                  child: SizedBox.square(
                      key: const Key('aim-target'),
                      dimension: _radius * 2,
                      child: CustomPaint(
                          painter: _TargetPainter(_timed && !_moving
                              ? (1 - (_now - _spawn) / _window).clamp(0, 1)
                              : 1)))),
              if (_feedback != null)
                Positioned(
                    left: _feedback!.dx - 18,
                    top: _feedback!.dy - 18,
                    child: Icon(_hit ? Icons.check_circle : Icons.cancel,
                        size: 36, color: _hit ? AppColors.cy2 : AppColors.bad)),
            ]));
      })),
      Text('ACCURACY  ${_accuracy.toStringAsFixed(0)}%',
          style: AppTypography.eyebrow),
      const SizedBox(height: 14),
    ]);
  }
}

class _TargetPainter extends CustomPainter {
  const _TargetPainter(this.remaining);
  final double remaining;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = AppColors.dangerGrad.createShader(Offset.zero & size));
    paintHighlightRing(canvas, c, r * .96, AppColors.cy2);
    canvas.drawCircle(c, r * .5, Paint()..color = AppColors.cy2);
    canvas.drawCircle(c, r * .28, Paint()..color = AppColors.wine);
    if (remaining < 1) {
      canvas.drawArc(
          Rect.fromCircle(center: c, radius: r + 3),
          -math.pi / 2,
          math.pi * 2 * remaining,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = AppColors.gold);
    }
  }

  @override
  bool shouldRepaint(_TargetPainter old) => remaining != old.remaining;
}
