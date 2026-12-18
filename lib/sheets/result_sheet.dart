import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/game_artwork.dart';
import '../core/scoring.dart';
import '../core/theme.dart';
import 'centered_sheet.dart';

class ResultSheet extends StatefulWidget {
  final TestSpec test;
  final RunRecord record;
  final bool isPersonalBest;
  final SaveData saveData;
  final bool reduceMotion;
  final VoidCallback onLobby;
  final VoidCallback onAgain;

  const ResultSheet({
    super.key,
    required this.test,
    required this.record,
    required this.isPersonalBest,
    required this.saveData,
    required this.reduceMotion,
    required this.onLobby,
    required this.onAgain,
  });

  @override
  State<ResultSheet> createState() => _ResultSheetState();
}

class _ResultSheetState extends State<ResultSheet>
    with SingleTickerProviderStateMixin {
  String _tab = 'result';
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.reduceMotion ? 1 : 750),
    )..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.test;
    final rec = widget.record;
    final primaryField = resultField(t, rec.mode);
    final primaryVal = rec.metrics[primaryField.key] ?? 0.0;
    final tier = tierFor(t.id, primaryVal);
    final modeLabel = t.modeById(rec.mode).label;
    final history = widget.saveData.results[t.id]?[rec.mode] ?? <RunRecord>[];
    final previous = history
        .where(
            (r) => r.ts != rec.ts && qualifies(t, r) && sameSettings(t, rec, r))
        .firstOrNull;
    final prior = previous?.metrics[primaryField.key];

    return CenteredSheet(
      sheetCardKey: const Key('sheet-result'),
      eyebrow: rec.metrics['complete'] == 0 ? 'Round ended' : 'Test complete',
      title: t.name,
      closeOnMask: false,
      leading: GameArtwork(t.id),
      onClose: widget.onLobby,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetSegmentedControl(
            tabs: const [('result', 'Result'), ('board', 'Local Board')],
            activeKey: _tab,
            onSelect: (k) => setState(() => _tab = k),
          ),
          if (_tab == 'result') ...[
            _buildResultHero(modeLabel, primaryField, primaryVal, tier),
            const SizedBox(height: 10),
            _buildFieldsGrid(t, rec),
            if (prior != null && qualifies(t, rec)) ...[
              const SizedBox(height: 10),
              Center(
                  child: Text(
                      'Previous  ${formatMetric(prior, decimals: primaryField.decimals, unit: primaryField.unit)}    ·    Change  ${primaryVal > prior ? "+" : ""}${formatMetric(primaryVal - prior, decimals: primaryField.decimals, unit: primaryField.unit)}',
                      style:
                          AppTypography.note.copyWith(color: AppColors.cy2))),
            ],
            if (rec.message != null && rec.message!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(rec.message!,
                  style: AppTypography.note
                      .copyWith(fontSize: 12, color: AppColors.tx)),
            ],
            const SizedBox(height: 8),
            Text(t.note, style: AppTypography.note),
          ] else ...[
            _buildLocalBoard(t, rec, modeLabel),
          ],
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: NeonButton(
              label: 'Lobby',
              variant: NeonButtonVariant.ghost,
              onPressed: widget.onLobby,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: NeonButton(
              label: 'Again',
              onPressed: widget.onAgain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultHero(
    String modeLabel,
    FieldSpec primaryField,
    double targetVal,
    String? tier,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0x8855dbd1)),
        gradient: const RadialGradient(
          center: Alignment(0, -.1),
          radius: 1.15,
          colors: [Color(0xff086771), Color(0xff00323d)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.isPersonalBest && !widget.reduceMotion)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _anim,
                builder: (_, __) => CustomPaint(
                  painter: _ParticleBurstPainter(progress: _anim.value),
                ),
              ),
            ),
          Column(
            children: [
              Text(
                modeLabel.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.6,
                  color: AppColors.cy,
                ),
              ),
              const SizedBox(height: 8),
              AnimatedBuilder(
                animation: _anim,
                builder: (_, __) {
                  final eased = 1 - math.pow(1 - _anim.value, 3);
                  final shownVal =
                      widget.reduceMotion ? targetVal : targetVal * eased;
                  return Text(
                    formatMetric(
                      shownVal,
                      decimals: primaryField.decimals,
                      unit: primaryField.unit,
                    ),
                    style: const TextStyle(
                      fontSize: 37,
                      fontWeight: FontWeight.w900,
                      color: AppColors.cy2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                primaryField.label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: AppColors.mut,
                ),
              ),
              if (widget.isPersonalBest || tier != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    if (widget.isPersonalBest)
                      _badge('MODE BEST', AppColors.gold),
                    if (tier != null) _badge(tier, AppColors.cy),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.45)),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: color,
        ),
      ),
    );
  }

  Widget _buildFieldsGrid(TestSpec t, RunRecord rec) {
    return Row(
      children: t.fields.map((f) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: AppColors.inset(radius: 11),
            child: Column(
              children: [
                Text(
                  f.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .3,
                    color: AppColors.mut,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  rec.metrics[f.key] == null
                      ? '—'
                      : formatMetric(
                          rec.metrics[f.key],
                          decimals: f.decimals,
                          unit: f.unit,
                        ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.tx,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLocalBoard(TestSpec t, RunRecord rec, String modeLabel) {
    final rows = rankedLocalBoard(widget.saveData, t, rec);
    final f = resultField(t, rec.mode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (t.id == 'schulte')
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '${rec.metrics["ascending"] == 1 ? "Ascending" : "Descending"}  ·  ${rec.metrics["multi"] == 1 ? "Multi-colour" : "Single colour"}',
                  style: AppTypography.note)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Flexible(
                child: Text(
              'LOCAL BOARD · THIS DEVICE',
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.cy,
              ),
            )),
            Text(
              modeLabel.toUpperCase(),
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: AppColors.mut,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Finish a full round to earn a place here.',
              textAlign: TextAlign.center,
              style: AppTypography.note,
            ),
          )
        else
          ...rows.map((entry) {
            final val = entry.record.metrics[f.key];
            final tier = tierFor(t.id, val);
            Color rankColor;
            if (entry.rank == 1) {
              rankColor = AppColors.gold;
            } else if (entry.rank == 2) {
              rankColor = const Color(0xFFD0DCE6);
            } else if (entry.rank == 3) {
              rankColor = const Color(0xFFE09F6B);
            } else {
              rankColor = AppColors.mut;
            }
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: entry.isCurrent
                      ? AppColors.cy.withValues(alpha: 0.65)
                      : AppColors.line,
                ),
                color: entry.isCurrent
                    ? AppColors.cy.withValues(alpha: 0.13)
                    : const Color(0x88092735),
              ),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: rankColor.withValues(alpha: 0.16),
                      border:
                          Border.all(color: rankColor.withValues(alpha: 0.55)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${entry.rank}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: rankColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatMetric(val, decimals: f.decimals, unit: f.unit),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.tx,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '${formatShortDate(entry.record.ts)}${tier != null ? ' · $tier' : ''}',
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: AppColors.mut,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (entry.isCurrent)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: AppColors.cy.withValues(alpha: 0.2),
                        border: Border.all(color: AppColors.cy),
                      ),
                      child: const Text(
                        'YOU',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                          color: AppColors.cy2,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        const SizedBox(height: 4),
        Text(
          'Top 5 for this mode on this device. Sorted by ${t.primaryKey} (${t.primaryHigher ? 'higher' : 'lower'} is better). Not a global ranking.',
          style: AppTypography.note,
        ),
      ],
    );
  }
}

class _ParticleBurstPainter extends CustomPainter {
  final double progress;

  _ParticleBurstPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final eased = 1 - math.pow(1 - progress, 2.2);
    final alpha = (1 - progress).clamp(0.0, 1.0);
    for (int i = 0; i < 12; i++) {
      final angle = i * (math.pi * 2 / 12);
      final dist = 82.0 * eased;
      final r = (3.2 * (1 - progress * 0.7)).clamp(0.5, 4.0);
      final pos =
          center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
      final paint = Paint()
        ..color =
            (i.isEven ? AppColors.gold : AppColors.cy).withValues(alpha: alpha);
      canvas.drawCircle(pos, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticleBurstPainter old) =>
      old.progress != progress;
}
