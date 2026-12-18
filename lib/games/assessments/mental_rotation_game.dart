import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;

import '../../core/feedback_service.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

typedef _Pt3 = List<int>;

class MentalRotationGame extends StatefulWidget {
  final GameRuntime rt;
  const MentalRotationGame({super.key, required this.rt});

  @override
  State<MentalRotationGame> createState() => _MentalRotationGameState();
}

class _OptionItem {
  final bool ok;
  final List<_Pt3> shape;
  final int rotIdx;
  const _OptionItem(
      {required this.ok, required this.shape, required this.rotIdx});
}

class _MentalRotationGameState extends State<MentalRotationGame> {
  static final List<List<List<int>>> _rotMatrices = _buildRotationMatrices();
  static const List<List<_Pt3>> _shapes = [
    [
      [0, 0, 0],
      [1, 0, 0],
      [2, 0, 0],
      [1, 1, 0],
      [1, 1, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [1, 1, 0],
      [0, 1, 0],
      [0, 1, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [2, 0, 0],
      [2, 1, 0],
      [2, 1, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [2, 0, 0],
      [1, 1, 0],
      [1, 0, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [1, 1, 0],
      [1, 1, 1],
      [1, 2, 1]
    ],
    [
      [0, 0, 0],
      [0, 1, 0],
      [1, 1, 0],
      [1, 1, 1],
      [2, 1, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [2, 0, 0],
      [0, 1, 0],
      [0, 0, 1]
    ],
    [
      [0, 0, 0],
      [1, 0, 0],
      [1, 1, 0],
      [2, 1, 0],
      [2, 2, 0]
    ],
  ];

  static List<List<List<int>>> _buildRotationMatrices() {
    const perms = [
      [0, 1, 2],
      [0, 2, 1],
      [1, 0, 2],
      [1, 2, 0],
      [2, 0, 1],
      [2, 1, 0],
    ];
    final out = <List<List<int>>>[];
    for (final p in perms) {
      for (int s = 0; s < 8; s++) {
        final sg = [
          s & 1 != 0 ? 1 : -1,
          s & 2 != 0 ? 1 : -1,
          s & 4 != 0 ? 1 : -1
        ];
        final m = [
          [0, 0, 0],
          [0, 0, 0],
          [0, 0, 0],
        ];
        for (int r = 0; r < 3; r++) {
          m[r][p[r]] = sg[r];
        }
        final det = m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) -
            m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0]) +
            m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]);
        if (det == 1) out.add(m);
      }
    }
    return out;
  }

  static List<_Pt3> _mirror(List<_Pt3> s) =>
      s.map((p) => [-p[0], p[1], p[2]]).toList();

  // A reflection of an achiral shape is also a valid rotation. Keep exactly
  // one representative per translation/rotation class, including reflections.
  static String _canonical(List<_Pt3> shape) {
    final forms = <String>[];
    for (final m in _rotMatrices) {
      final points = shape
          .map((p) => [
                for (final row in m)
                  row[0] * p[0] + row[1] * p[1] + row[2] * p[2]
              ])
          .toList();
      final mins = [
        for (int i = 0; i < 3; i++) points.map((p) => p[i]).reduce(math.min)
      ];
      forms.add((points
              .map(
                  (p) => [for (int i = 0; i < 3; i++) p[i] - mins[i]].join(','))
              .toList()
            ..sort())
          .join('|'));
    }
    return (forms..sort()).first;
  }

  static final _pool = <String, List<_Pt3>>{
    for (final shape in _shapes) _canonical(shape): shape,
    for (final shape in _shapes) _canonical(_mirror(shape)): _mirror(shape),
  }.values.toList();

  Offset _drag = Offset.zero;
  void _rotate(int direction, {bool vertical = false}) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    final m = _rotMatrices[_viewRot];
    final next = vertical
        ? [
            m[0],
            m[2].map((v) => v * direction).toList(),
            m[1].map((v) => -v * direction).toList()
          ]
        : [
            m[2].map((v) => v * direction).toList(),
            m[1],
            m[0].map((v) => -v * direction).toList()
          ];
    setState(() => _viewRot = _rotMatrices.indexWhere((candidate) =>
        listEquals(candidate[0], next[0]) &&
        listEquals(candidate[1], next[1]) &&
        listEquals(candidate[2], next[2])));
  }

  final _rng = math.Random();
  late final _sw = widget.rt.stopwatch();
  late final String _kind;

  int _idx = 0;
  int _correct = 0;
  final List<double> _rts = [];
  bool _busy = false;
  late List<_Pt3> _base;
  late List<_Pt3> _different;
  int _viewRot = 0;
  int _judgeSecondRot = 0;
  bool _judgeSame = true;
  List<_OptionItem> _options = [];
  int? _pickedIdx;
  bool? _pickedOk;

  @override
  void initState() {
    super.initState();
    _kind = (widget.rt.mode.cfg['kind'] as String?) ?? 'match';
    widget.rt.bindKeys((key, down) {
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight ||
          key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        if (down) {
          _rotate(
              key == LogicalKeyboardKey.arrowLeft ||
                      key == LogicalKeyboardKey.arrowUp
                  ? -1
                  : 1,
              vertical: key == LogicalKeyboardKey.arrowUp ||
                  key == LogicalKeyboardKey.arrowDown);
        }
        return true;
      }
      final digit = int.tryParse(key.keyLabel);
      if (digit == null ||
          digit < 1 ||
          digit > (_kind == 'match' ? _options.length : 2)) {
        return false;
      }
      if (down) {
        _answer(
            digit - 1,
            _kind == 'match'
                ? _options[digit - 1].ok
                : _judgeSame == (digit == 1));
      }
      return true;
    });
    _base = _pool.first;
    _different = _pool.last;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        _kind == 'match'
            ? const [
                ('Drag the top shape to rotate it. Pick its ', false),
                ('match', true),
                ('.', false),
              ]
            : const [
                ('Decide if both shapes are the ', false),
                ('same object', true),
                ('.', false),
              ],
        AppColors.mut,
        AppColors.cy,
      ));
      _showNext();
    });
  }

  void _showNext() {
    if (!mounted || widget.rt.isDone) return;
    widget.rt.setProgress(_idx / 12.0);
    final shapes = [..._pool]..shuffle(_rng);
    _base = shapes.first;
    _different = shapes[1];
    _viewRot = _rng.nextInt(24);
    _judgeSecondRot = _rng.nextInt(24);
    _pickedIdx = null;
    _pickedOk = null;

    if (_kind == 'match') {
      final list = [
        _OptionItem(
            ok: true,
            shape: _base,
            rotIdx: (_viewRot + 1 + _rng.nextInt(20)) % 24),
        for (final s in shapes.skip(1).take(3))
          _OptionItem(ok: false, shape: s, rotIdx: _rng.nextInt(24)),
      ]..shuffle(_rng);
      _options = list;
    } else {
      _judgeSame = _rng.nextBool();
    }

    _sw
      ..reset()
      ..start();
    setState(() => _busy = false);
  }

  void _answer(int idx, bool ok) {
    if (_busy || widget.rt.isPaused || widget.rt.isDone) return;
    _sw.stop();
    _rts.add(_sw.elapsedMilliseconds.toDouble());
    if (ok) {
      _correct++;
      widget.rt.play(Sfx.hit);
      widget.rt.hapticLight();
    } else {
      widget.rt.play(Sfx.miss);
      widget.rt.hapticMedium();
    }
    setState(() {
      _busy = true;
      _pickedIdx = idx;
      _pickedOk = ok;
    });
    _idx++;
    widget.rt.later(Duration(milliseconds: ok ? 380 : 850), () {
      if (!mounted || widget.rt.isDone) return;
      if (_idx >= 12) {
        final avgRt = _rts.isEmpty
            ? 0.0
            : (_rts.reduce((a, b) => a + b) / _rts.length).roundToDouble();
        widget.rt.finish(
          {
            'accuracy': (_correct / 12.0 * 100.0).roundToDouble(),
            'avgRt': avgRt,
          },
          message:
              '$_correct / 12 correct. Fastest answer ${_rts.reduce(math.min).round()} ms.',
        );
        return;
      }
      _showNext();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, bounds) {
      final compact = bounds.maxHeight < 435;
      final reference = GestureDetector(
          key: const Key('rotation-reference'),
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _drag = Offset.zero,
          onPanUpdate: (e) {
            _drag += e.delta;
            if (_drag.distance < 26) return;
            final vertical = _drag.dy.abs() > _drag.dx.abs();
            _rotate((vertical ? _drag.dy : _drag.dx) > 0 ? 1 : -1,
                vertical: vertical);
            _drag = Offset.zero;
          },
          child: SizedBox.square(
              dimension: _kind == 'match' ? (compact ? 86 : 112) : 90,
              child: CustomPaint(
                  painter: _PolycubePainter(
                      shape: _base, matrix: _rotMatrices[_viewRot]))));
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'ITEM ${math.min(_idx + (_busy ? 0 : 1), 12)} / 12',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
              color: AppColors.mut,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line2),
                  color: const Color(0xCC0C3040),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  reference,
                  if (_kind == 'judge') ...[
                    const SizedBox(width: 10),
                    SizedBox.square(
                        dimension: 90,
                        child: CustomPaint(
                            painter: _PolycubePainter(
                                shape: _judgeSame ? _base : _different,
                                matrix: _rotMatrices[_judgeSecondRot])))
                  ],
                ]),
              ),
              const SizedBox(width: 10),
              GlassIconButton(
                  tooltip: 'Rotate',
                  onPressed: () => _rotate(1),
                  icon: const Icon(Icons.rotate_right, color: AppColors.cy)),
            ],
          ),
          const SizedBox(height: 14),
          if (_kind == 'match')
            SizedBox(
              width: 320,
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _options.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: compact ? 83 : 108,
                ),
                itemBuilder: (_, i) {
                  final opt = _options[i];
                  final picked = _pickedIdx == i;
                  return Listener(
                    onPointerDown: (_) => _answer(i, opt.ok),
                    child: Container(
                      key: Key('rot-opt-$i'),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _busy && opt.ok
                              ? AppColors.cy2
                              : picked
                                  ? (_pickedOk == true
                                      ? AppColors.ok
                                      : AppColors.bad)
                                  : AppColors.line2,
                        ),
                        color: _busy && opt.ok
                            ? AppColors.cy.withValues(alpha: .35)
                            : picked
                                ? (_pickedOk == true
                                        ? AppColors.ok
                                        : AppColors.bad)
                                    .withValues(alpha: 0.15)
                                : const Color(0xE6092735),
                      ),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: 78,
                        height: 78,
                        child: CustomPaint(
                          painter: _PolycubePainter(
                            shape: opt.shape,
                            matrix: _rotMatrices[opt.rotIdx],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            )
          else
            SizedBox(
              width: 300,
              child: Row(
                children: [
                  Expanded(
                    child: NeonButton(
                      key: const Key('rot-same'),
                      label: 'Same',
                      variant: _busy && _judgeSame
                          ? NeonButtonVariant.primary
                          : _pickedIdx == 0
                              ? (_pickedOk == true
                                  ? NeonButtonVariant.primary
                                  : NeonButtonVariant.danger)
                              : NeonButtonVariant.ghost,
                      onPressed: () => _answer(0, _judgeSame),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NeonButton(
                      key: const Key('rot-diff'),
                      label: 'Different',
                      variant: _busy && !_judgeSame
                          ? NeonButtonVariant.primary
                          : _pickedIdx == 1
                              ? (_pickedOk == true
                                  ? NeonButtonVariant.primary
                                  : NeonButtonVariant.danger)
                              : NeonButtonVariant.ghost,
                      onPressed: () => _answer(1, !_judgeSame),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    });
  }
}

class _PolycubePainter extends CustomPainter {
  final List<_Pt3> shape;
  final List<List<int>> matrix;

  _PolycubePainter({required this.shape, required this.matrix});

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final scale = s / 6.7;

    final rotated = shape.map((p) {
      return [
        matrix[0][0] * p[0] + matrix[0][1] * p[1] + matrix[0][2] * p[2],
        matrix[1][0] * p[0] + matrix[1][1] * p[1] + matrix[1][2] * p[2],
        matrix[2][0] * p[0] + matrix[2][1] * p[1] + matrix[2][2] * p[2],
      ];
    }).toList();

    // Center polycube in 3D space
    double mx = 0, my = 0, mz = 0;
    for (final c in rotated) {
      mx += c[0] + 0.5;
      my += c[1] + 0.5;
      mz += c[2] + 0.5;
    }
    mx /= rotated.length;
    my /= rotated.length;
    mz /= rotated.length;

    Offset proj(double x, double y, double z) {
      final dx = x - mx;
      final dy = y - my;
      final dz = z - mz;
      return Offset(
        size.width / 2 + (dx - dz) * scale * 1.15,
        size.height / 2 + (dx + dz) * scale * 0.58 - dy * scale * 1.12,
      );
    }

    final faces = <(List<Offset>, Color, double)>[];
    for (final c in rotated) {
      final x = c[0].toDouble();
      final y = c[1].toDouble();
      final z = c[2].toDouble();
      final defs = [
        (
          [
            proj(x, y + 1, z),
            proj(x + 1, y + 1, z),
            proj(x + 1, y + 1, z + 1),
            proj(x, y + 1, z + 1),
          ],
          const Color(0xFFFFF0B8),
        ),
        (
          [
            proj(x + 1, y, z),
            proj(x + 1, y + 1, z),
            proj(x + 1, y + 1, z + 1),
            proj(x + 1, y, z + 1),
          ],
          const Color(0xFFD4A024),
        ),
        (
          [
            proj(x, y, z + 1),
            proj(x, y + 1, z + 1),
            proj(x + 1, y + 1, z + 1),
            proj(x + 1, y, z + 1),
          ],
          const Color(0xFFEAC786),
        ),
      ];
      for (final d in defs) {
        final depth = x + y + z;
        faces.add((d.$1, d.$2, depth));
      }
    }
    faces.sort((a, b) => a.$3.compareTo(b.$3));

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF051A23);

    for (final f in faces) {
      final path = Path()..addPolygon(f.$1, true);
      canvas.drawPath(path, Paint()..color = f.$2);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _PolycubePainter old) =>
      old.shape != shape || old.matrix != matrix;
}
