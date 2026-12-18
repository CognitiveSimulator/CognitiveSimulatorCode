import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/theme.dart';

class StartView extends StatefulWidget {
  final bool reduceMotion;
  final VoidCallback onStartSession;

  const StartView({
    super.key,
    required this.reduceMotion,
    required this.onStartSession,
  });

  @override
  State<StartView> createState() => _StartViewState();
}

class _StartViewState extends State<StartView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    if (!widget.reduceMotion) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant StartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion && _ctrl.isAnimating) {
      _ctrl.stop();
    } else if (!widget.reduceMotion && !_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(child: LayoutBuilder(builder: (context, c) {
      final h = c.maxHeight;
      return Padding(
          padding: EdgeInsets.symmetric(vertical: h * .055),
          child: Column(children: [
            SizedBox(
                height: h * .15,
                child: FittedBox(
                    child: Column(children: [
                  for (final gold in [false, true])
                    ShaderMask(
                        shaderCallback: (r) => LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: gold
                                    ? const [
                                        Color(0xfffff8d4),
                                        Color(0xffffda6b),
                                        Color(0xffe98402),
                                        Color(0xffffdb66)
                                      ]
                                    : const [Colors.white, AppColors.tx])
                            .createShader(r),
                        child: Text(gold ? 'SIMULATOR' : 'COGNITIVE',
                            style: TextStyle(
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.w900,
                                fontSize: gold ? 46 : 49,
                                height: 1.02,
                                letterSpacing: 1,
                                color: Colors.white,
                                shadows: const [
                                  Shadow(
                                      color: Colors.black54,
                                      offset: Offset(0, 3),
                                      blurRadius: 5)
                                ])))
                ]))),
            Expanded(
                child: Stack(alignment: Alignment.center, children: [
              Positioned(
                  bottom: 8,
                  left: 20,
                  right: 20,
                  height: 28,
                  child: FittedBox(
                      fit: BoxFit.fill,
                      child: Container(
                          width: 240,
                          height: 240,
                          decoration: const BoxDecoration(
                              gradient: RadialGradient(colors: [
                            Color(0xff8dffff),
                            Color(0x6600eded),
                            Color(0x0000eeee)
                          ]))))),
              AnimatedBuilder(
                  animation: _ctrl,
                  child: RepaintBoundary(
                      child: Image.asset('assets/ui/brain.png',
                          width: c.maxWidth, excludeFromSemantics: true)),
                  builder: (_, child) => Transform.translate(
                      offset:
                          Offset(0, 5 * math.sin(_ctrl.value * math.pi * 10)),
                      child: AspectRatio(
                          aspectRatio: 1402 / 1122,
                          child: CustomPaint(
                              foregroundPainter: _Synapses(_ctrl.value),
                              child: child)))),
            ])),
            SizedBox(
                height: h * .12,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(children: [
                      _stat('11', 'Assessments'),
                      _divider(),
                      _stat('5', 'Skill Games'),
                      _divider(),
                      _stat('6', 'Domains')
                    ]))),
            SizedBox(height: h * .034),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: PressFeedback(
                    disabled: widget.reduceMotion,
                    child: GoldFrame(
                        red: true,
                        radius: 32,
                        child: SizedBox(
                            width: double.infinity,
                            height: (h * .082).clamp(48, 72),
                            child: TextButton(
                                key: const Key('btn-start-session'),
                                onPressed: widget.onStartSession,
                                style: TextButton.styleFrom(
                                    foregroundColor: AppColors.tx),
                                child: const FittedBox(
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                      Text('Start Session',
                                          style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w900)),
                                      SizedBox(width: 12),
                                      Icon(Icons.arrow_forward_rounded,
                                          size: 27)
                                    ]))))))),
          ]));
    }));
  }

  Widget _divider() => const SizedBox(
      height: 42, child: VerticalDivider(color: AppColors.cy, width: 12));
  Widget _stat(String n, String label) => Expanded(
      child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(children: [
            Text(n,
                style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: AppColors.tx)),
            Text(label,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.tx))
          ])));
}

class _Synapses extends CustomPainter {
  final double t;
  _Synapses(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 1402);
    void glow(Offset p, double r) {
      canvas.drawCircle(
          p,
          r,
          Paint()
            ..shader = const RadialGradient(colors: [
              Colors.white,
              Color(0xafffd956),
              Color(0x00ffac27)
            ]).createShader(Rect.fromCircle(center: p, radius: r)));
    }

    const points = [
      Offset(512, 266),
      Offset(842, 222),
      Offset(997, 464),
      Offset(669, 662),
      Offset(333, 479)
    ];
    for (var i = 0; i < points.length; i++) {
      glow(points[i], 38 + 26 * math.sin(t * math.pi * 12 + i * 2));
    }
    final phase = (t * 4) % 1;
    if (phase == 0) return;
    glow(_path.getTangentForOffset(phase * _path.length)!.position,
        42 * math.sin(math.pi * phase) + 1);
  }

  static final _path = (Path()
        ..moveTo(125, 794)
        ..cubicTo(76, 1050, 1338, 535, 1300, 289))
      .computeMetrics()
      .first;

  @override
  bool shouldRepaint(_Synapses old) => t != old.t;
}
