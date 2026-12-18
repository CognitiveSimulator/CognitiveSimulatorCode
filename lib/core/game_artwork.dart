import 'package:flutter/material.dart';

// Trim the transparent gutters of the shared 1254 px atlas without decoding
// a separate image for every tile.
class GameArtwork extends StatelessWidget {
  final String id;
  const GameArtwork(this.id, {super.key});
  static const ids = [
    'reaction',
    'aim',
    'sequence',
    'number',
    'tracking',
    'stroop',
    'time',
    'rotation',
    'color',
    'schulte',
    'cps',
    'clicker',
    'counter',
    'keyboard',
    'coreball',
    'dino'
  ];
  @override
  Widget build(BuildContext context) {
    final i = ids.indexOf(id);
    if (i < 0) return const Icon(Icons.extension_rounded);
    final row = i ~/ 4;
    final col = i % 4;
    const x = [0.0, 318.0, 627.0, 938.0, 1254.0];
    const y = [0.0, 318.0, 620.0, 918.0, 1254.0];
    return FittedBox(
        child: ClipRect(
            child: SizedBox(
                width: x[col + 1] - x[col],
                height: y[row + 1] - y[row],
                child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: 1254,
                    maxWidth: 1254,
                    minHeight: 1254,
                    maxHeight: 1254,
                    child: Transform.translate(
                        offset: Offset(-x[col], -y[row]),
                        child: Image.asset('assets/ui/icons.png',
                            excludeFromSemantics: true))))));
  }
}
