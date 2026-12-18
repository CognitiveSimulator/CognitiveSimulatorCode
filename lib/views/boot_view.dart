import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';

class BootView extends StatefulWidget {
  final bool reduceMotion;
  final VoidCallback onComplete;

  const BootView({
    super.key,
    required this.reduceMotion,
    required this.onComplete,
  });

  @override
  State<BootView> createState() => _BootViewState();
}

class _BootViewState extends State<BootView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe;
  Timer? _timer;
  double _progress = 0;
  final _rng = math.Random();
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (!widget.reduceMotion) _breathe.repeat(reverse: true);

    _timer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _progress = (_progress + 5 + _rng.nextInt(12)).clamp(0, 100);
      });
      if (_progress >= 100 && !_completed) {
        _completed = true;
        t.cancel();
        Future.delayed(const Duration(milliseconds: 320), () {
          if (mounted) widget.onComplete();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _breathe,
                builder: (_, child) {
                  final scale =
                      widget.reduceMotion ? 1.0 : 0.96 + 0.07 * _breathe.value;
                  final opacity =
                      widget.reduceMotion ? 1.0 : 0.8 + 0.2 * _breathe.value;
                  return Transform.scale(
                    scale: scale,
                    child: Opacity(opacity: opacity, child: child),
                  );
                },
                child:
                    Image.asset('assets/ui/brain.png', width: 160, height: 128),
              ),
              const SizedBox(height: 16),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFF8E1), AppColors.cy],
                ).createShader(bounds),
                child: const Text(
                  'COGNITIVE SIMULATOR',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3.4,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'MIND · MEASURE · IMPROVE',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3.6,
                  color: AppColors.mut2,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 64,
          right: 64,
          bottom: 96,
          child: Container(
            height: 3.5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(9),
            ),
            clipBehavior: Clip.antiAlias,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 140),
                widthFactor: (_progress / 100.0).clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppColors.cyanGrad,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.cy.withValues(alpha: 0.7),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
