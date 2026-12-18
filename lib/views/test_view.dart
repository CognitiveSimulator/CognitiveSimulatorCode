import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/game_artwork.dart';
import '../core/theme.dart';

class TestView extends StatefulWidget {
  final TestSpec test;
  final ModeSpec mode;
  final ValueNotifier<double> progress;
  final List<TextSpan> hintSpans;
  final Widget gameWidget;
  final VoidCallback onBack;
  final VoidCallback onPause;
  final VoidCallback onRestart;

  const TestView({
    super.key,
    required this.test,
    required this.mode,
    required this.progress,
    required this.hintSpans,
    required this.gameWidget,
    required this.onBack,
    required this.onPause,
    required this.onRestart,
  });

  @override
  State<TestView> createState() => _TestViewState();
}

class _TestViewState extends State<TestView> {
  double? _edgeDragStartX;
  double _edgeDragDx = 0;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 620;
    final accent = AppColors.forDomain(
      widget.test.dimId,
      isSkill: widget.test.isSkill,
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (d) {
        if (d.localPosition.dx < 26) {
          _edgeDragStartX = d.localPosition.dx;
          _edgeDragDx = 0;
        } else {
          _edgeDragStartX = null;
        }
      },
      onHorizontalDragUpdate: (d) {
        if (_edgeDragStartX != null) {
          _edgeDragDx += d.delta.dx;
        }
      },
      onHorizontalDragEnd: (_) {
        if (_edgeDragStartX != null && _edgeDragDx > 70) {
          widget.onBack();
        }
        _edgeDragStartX = null;
        _edgeDragDx = 0;
      },
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Navigation
            Container(
              height: compact ? 55 : 68,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFA051A23), Color(0x8C051A23)],
                ),
                border: Border(
                  bottom:
                      BorderSide(color: AppColors.cy.withValues(alpha: 0.28)),
                ),
              ),
              child: Row(
                children: [
                  GlassIconButton(
                    key: const Key('btn-test-back'),
                    tooltip: 'Back',
                    onPressed: widget.onBack,
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      size: 24,
                      color: AppColors.tx,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox.square(
                                dimension: compact ? 34 : 44,
                                child: GameArtwork(widget.test.id)),
                            const SizedBox(width: 7),
                            Flexible(
                                child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(widget.test.name,
                                        style: TextStyle(
                                            fontSize: compact ? 16 : 18,
                                            fontWeight: FontWeight.w900,
                                            color: AppColors.tx))),
                                const SizedBox(height: 2),
                                FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(widget.mode.label,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.cy))),
                              ],
                            )),
                          ]),
                    ),
                  ),
                  GlassIconButton(
                    key: const Key('btn-test-pause'),
                    tooltip: 'Pause',
                    onPressed: widget.onPause,
                    icon: const Icon(
                      Icons.pause_rounded,
                      size: 20,
                      color: AppColors.tx,
                    ),
                  ),
                ],
              ),
            ),

            // Stage + top progress line
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: const Padding(
                      padding: EdgeInsets.all(9),
                      child: GoldFrame(radius: 21, child: SizedBox.expand()),
                    ),
                  ),
                  Positioned(
                    left: 32,
                    right: 32,
                    top: 17,
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ValueListenableBuilder<double>(
                          valueListenable: widget.progress,
                          builder: (_, value, bar) =>
                              AnimatedFractionallySizedBox(
                                  duration: uiDuration(context, 180),
                                  widthFactor: value.clamp(0.0, 1.0),
                                  child: bar),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.gold, AppColors.cy2],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.65),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 14),
                      child: RepaintBoundary(child: widget.gameWidget),
                    ),
                  ),
                ],
              ),
            ),

            // Persistent instructions and restart
            SafeArea(
              top: false,
              child: Container(
                constraints: BoxConstraints(minHeight: compact ? 60 : 74),
                padding: EdgeInsets.fromLTRB(
                    14, compact ? 5 : 10, 14, compact ? 6 : 14),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0x33EAC786))),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xCC082A36), Color(0xFA041720)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 12,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: AppColors.mut,
                          ),
                          children: widget.hintSpans.isEmpty
                              ? [TextSpan(text: widget.test.desc)]
                              : widget.hintSpans,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    NeonButton(
                      key: const Key('btn-test-restart'),
                      label: 'Restart',
                      variant: NeonButtonVariant.ghost,
                      small: true,
                      onPressed: widget.onRestart,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
