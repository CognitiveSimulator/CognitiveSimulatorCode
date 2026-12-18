import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class ColourDiscsGame extends StatefulWidget {
  final GameRuntime rt;
  const ColourDiscsGame({super.key, required this.rt});

  @override
  State<ColourDiscsGame> createState() => _ColourDiscsGameState();
}

class _DiscDot {
  final double x;
  final double y;
  final double r;
  final Color color;
  const _DiscDot(this.x, this.y, this.r, this.color);
}

class _ColourDiscsGameState extends State<ColourDiscsGame> {
  static const _fams = [
    [0.0, 22.0],
    [95.0, 125.0],
    [205.0, 235.0],
  ];

  // 7-segment definitions for digits 0..9: [top, topR, botR, bot, botL, topL, mid]
  static const _digitSegs = <String, List<int>>{
    '0': [1, 1, 1, 1, 1, 1, 0],
    '1': [0, 1, 1, 0, 0, 0, 0],
    '2': [1, 1, 0, 1, 1, 0, 1],
    '3': [1, 1, 1, 1, 0, 0, 1],
    '4': [0, 1, 1, 0, 0, 1, 1],
    '5': [1, 0, 1, 1, 0, 1, 1],
    '6': [1, 0, 1, 1, 1, 1, 1],
    '7': [1, 1, 1, 0, 0, 0, 0],
    '8': [1, 1, 1, 1, 1, 1, 1],
    '9': [1, 1, 1, 1, 0, 1, 1],
  };

  final _rng = math.Random();
  late final String _kind;
  int _idx = 0;
  int _correct = 0;
  String _answer = '';
  List<_DiscDot> _dots = [];
  bool _busy = true;
  int _skips = 0;
  bool _reveal = false;

  @override
  void initState() {
    super.initState();
    _kind = (widget.rt.mode.cfg['kind'] as String?) ?? 'direction';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        const [
          ('No timer. Look closely and choose ', false),
          ('Not sure', true),
          (' if you cannot see it.', false),
        ],
        AppColors.mut,
        AppColors.cy,
      ));
      _buildPlate();
    });
  }

  bool _insideFigure(double x, double y, String ans) {
    final dx = x - 160.0;
    final dy = y - 160.0;

    if (_kind == 'direction') {
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist < 76 || dist > 100) return false;
      final angle = math.atan2(dy, dx);
      double gapAngle;
      switch (ans) {
        case 'UP':
          gapAngle = -math.pi / 2;
          break;
        case 'RIGHT':
          gapAngle = 0;
          break;
        case 'DOWN':
          gapAngle = math.pi / 2;
          break;
        default:
          gapAngle = math.pi;
      }
      var diff = (angle - gapAngle + math.pi * 3) % (math.pi * 2) - math.pi;
      return diff.abs() > 0.44;
    }

    if (_kind == 'number') {
      final segs = _digitSegs[ans] ?? _digitSegs['0']!;
      bool inBox(double l, double t, double r, double b) =>
          x >= l && x <= r && y >= t && y <= b;
      const l = 112.0, r = 208.0, t = 82.0, m = 160.0, b = 238.0, th = 22.0;
      if (segs[0] == 1 && inBox(l, t, r, t + th)) return true; // top
      if (segs[1] == 1 && inBox(r - th, t, r, m + th / 2)) return true; // topR
      if (segs[2] == 1 && inBox(r - th, m - th / 2, r, b)) return true; // botR
      if (segs[3] == 1 && inBox(l, b - th, r, b)) return true; // bot
      if (segs[4] == 1 && inBox(l, m - th / 2, l + th, b)) return true; // botL
      if (segs[5] == 1 && inBox(l, t, l + th, m + th / 2)) return true; // topL
      if (segs[6] == 1 && inBox(l, m - th / 2, r, m + th / 2)) {
        return true; // mid
      }
      return false;
    }

    // Animal silhouettes: FISH, BIRD, CAT
    if (ans == 'FISH') {
      final body = ((x - 148) * (x - 148)) / (68 * 68) +
              ((y - 160) * (y - 160)) / (42 * 42) <=
          1.0;
      final tail = x >= 205 && x <= 268 && (y - 160).abs() <= (x - 205) * 0.65;
      return body || tail;
    }
    if (ans == 'BIRD') {
      // Stylized wing + beak silhouette
      final wing = x >= 76 &&
          x <= 232 &&
          y >= 106 &&
          y <= 198 &&
          ((x - 154) * (x - 154)) / (78 * 78) +
                  ((y - 178) * (y - 178)) / (64 * 64) <=
              1.0 &&
          ((x - 154) * (x - 154)) / (82 * 82) +
                  ((y - 216) * (y - 216)) / (46 * 46) >=
              1.0;
      final beak = x >= 220 &&
          x <= 272 &&
          y >= 146 &&
          y <= 176 &&
          (y - 161).abs() <= (272 - x) * 0.3;
      return wing || beak;
    }
    // CAT
    final head = (x - 160) * (x - 160) + (y - 175) * (y - 175) <= 60 * 60;
    final leftEar = x >= 104 &&
        x <= 146 &&
        y >= 82 &&
        y <= 142 &&
        y >= 82 + (x - 104) * 1.1 &&
        x >= 104 + (y - 82) * 0.1;
    final rightEar = x >= 174 &&
        x <= 216 &&
        y >= 82 &&
        y <= 142 &&
        y >= 82 + (216 - x) * 1.1 &&
        x <= 216 - (y - 82) * 0.1;
    return head || leftEar || rightEar;
  }

  void _buildPlate() {
    if (!mounted || widget.rt.isDone) return;
    if (_kind == 'direction') {
      const dirs = ['UP', 'RIGHT', 'DOWN', 'LEFT'];
      _answer = dirs[_rng.nextInt(4)];
    } else if (_kind == 'number') {
      _answer = _rng.nextInt(10).toString();
    } else {
      const animals = ['FISH', 'BIRD', 'CAT'];
      _answer = animals[_rng.nextInt(3)];
    }

    final fam = _fams[_idx < 2 ? _rng.nextInt(3) : ((_idx - 2) ~/ 6) % 3];
    final baseHue = fam[0] + _rng.nextDouble() * (fam[1] - fam[0]);
    final dots = <_DiscDot>[];

    for (double y = 8; y < 320; y += 9) {
      for (double x = 8; x < 320; x += 9) {
        final distSq = (x - 160) * (x - 160) + (y - 160) * (y - 160);
        if (distSq > 150 * 150) continue;
        if (_rng.nextDouble() < 0.11) continue;
        final inside = _insideFigure(x, y, _answer);
        final h = inside
            ? (baseHue + (_idx < 2 ? 82 : 28) + _rng.nextInt(12)) % 360
            : (baseHue + _rng.nextInt(13) - 6 + 360) % 360;
        final s =
            (inside ? 46 + _rng.nextInt(16) : 30 + _rng.nextInt(15)) / 100.0;
        final l =
            (inside ? 52 + _rng.nextInt(8) : 48 + _rng.nextInt(8)) / 100.0;
        final color = HSLColor.fromAHSL(1.0, h, s, l).toColor();
        dots.add(_DiscDot(
          x + (_rng.nextDouble() * 4 - 2),
          y + (_rng.nextDouble() * 4 - 2),
          3.1 + _rng.nextDouble() * 1.5,
          color,
        ));
      }
    }

    widget.rt.setProgress(_idx / 20.0);
    setState(() {
      _dots = dots;
      _reveal = false;
      _busy = false;
    });
  }

  void _pick(String? choice) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    setState(() => _busy = true);
    if (choice != null && choice == _answer) {
      _correct++;
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
    } else if (choice != null) {
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
    } else {
      widget.rt.play(Sfx.tap);
    }
    if (choice == null) _skips++;
    _reveal = choice != _answer;
    widget.rt.later(Duration(milliseconds: _reveal ? 1350 : 320), () {
      _idx++;
      widget.rt.setProgress(_idx / 20.0);
      if (_idx >= 20) {
        widget.rt.finish(
          {
            'accuracy': (_correct / 20.0 * 100.0).roundToDouble(),
            'correct': _correct.toDouble(),
          },
          message: '$_correct / 20 figures identified. Skipped $_skips.',
        );
        return;
      }
      _buildPlate();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _busy && _dots.isNotEmpty
              ? (_reveal ? 'ANSWER  ·  $_answer' : 'CORRECT')
              : 'PLATE ${_idx + 1} / 20',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.0,
            color: AppColors.mut,
          ),
        ),
        const SizedBox(height: 10),
        Flexible(
          child: AspectRatio(
            aspectRatio: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 256, maxHeight: 256),
              child: ClipOval(
                child: CustomPaint(
                  painter: _ColourDiscPainter(
                      dots: _dots,
                      reveal: _reveal
                          ? (x, y) => _insideFigure(x, y, _answer)
                          : null),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Opacity(
          opacity: _busy ? 0.4 : 1.0,
          child: _buildOptions(),
        ),
        const SizedBox(height: 10),
        NeonButton(
          key: const Key('color-unsure'),
          label: 'Not sure',
          variant: NeonButtonVariant.ghost,
          small: true,
          onPressed: _busy ? null : () => _pick(null),
        ),
      ],
    );
  }

  Widget _buildOptions() {
    if (_kind == 'number') {
      return SizedBox(
        width: 280,
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 10,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (_, i) => _optBtn('$i'),
        ),
      );
    }
    final labels = _kind == 'direction'
        ? const ['UP', 'RIGHT', 'DOWN', 'LEFT']
        : const ['FISH', 'BIRD', 'CAT'];
    return SizedBox(
      width: 310,
      child: GridView.count(
        crossAxisCount: _kind == 'animal' ? 3 : 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: _kind == 'animal' ? 2.1 : 3.0,
        children: labels.map(_optBtn).toList(),
      ),
    );
  }

  Widget _optBtn(String label) {
    return Listener(
      onPointerDown: (_) => _pick(label),
      child: Container(
        key: Key('color-opt-$label'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: AppColors.line2),
          gradient: AppColors.keyFace,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            color: AppColors.tx,
          ),
        ),
      ),
    );
  }
}

class _ColourDiscPainter extends CustomPainter {
  final List<_DiscDot> dots;
  final bool Function(double, double)? reveal;
  _ColourDiscPainter({required this.dots, required this.reveal});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 320.0;
    canvas.save();
    canvas.scale(s, s);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 320, 320),
      Paint()..color = const Color(0xFFF7F4ED),
    );
    for (final d in dots) {
      canvas.drawCircle(
          Offset(d.x, d.y),
          d.r,
          Paint()
            ..color = reveal == null
                ? d.color
                : reveal!(d.x, d.y)
                    ? AppColors.wine
                    : const Color(0xFFC5D2D7));
    }
    canvas.drawCircle(
      const Offset(160, 160),
      152,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ColourDiscPainter old) =>
      old.dots != dots || old.reveal != reveal;
}
