import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/game_artwork.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import '../core/theme.dart';
import 'centered_sheet.dart';

class ProfileSheet extends StatelessWidget {
  final SaveData saveData;
  final VoidCallback onClose;

  const ProfileSheet({
    super.key,
    required this.saveData,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final profile = computeProfile(saveData);
    return CenteredSheet(
      sheetCardKey: const Key('sheet-profile'),
      eyebrow: 'Cognitive profile',
      title: 'Your Domains',
      leading: const Icon(Icons.radar_rounded, color: AppColors.cy, size: 35),
      onClose: onClose,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 205,
            child: CustomPaint(
              painter: _RadarPainter(dims: profile.dims),
            ),
          ),
          const SizedBox(height: 10),
          for (final d in profile.dims)
            _infoRow(
              title: d.spec.name[0] + d.spec.name.substring(1).toLowerCase(),
              subtitle: d.completedTests.isEmpty
                  ? 'No tests yet'
                  : d.completedTests.map((t) => t.name).join(' · '),
              trailing: Text(d.value == null ? '—' : '${d.value}',
                  style: AppTypography.monoLive),
            ),
          const SizedBox(height: 4),
          Text(
            'Composite: ${profile.composite ?? 'complete at least 3 domains'}. '
            'Scores are an internal 0–100 index from your records and each test’s scoring thresholds, not population norms.',
            style: AppTypography.note,
          ),
        ],
      ),
      footer: NeonButton(label: 'Done', block: true, onPressed: onClose),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<DimensionSummary> dims;

  _RadarPainter({required this.dims});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 4;
    final radius = math.min(size.width * .245, size.height * .34);

    for (int ring = 5; ring >= 1; ring--) {
      final path = Path();
      final r = radius * ring / 5;
      for (int j = 0; j < 6; j++) {
        final a = -math.pi / 2 + j * math.pi / 3;
        final pt = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
        if (j == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color =
              ring == 5 ? const Color(0x9981dfda) : const Color(0x4472d6cf),
      );
    }

    for (int j = 0; j < 6; j++) {
      final a = -math.pi / 2 + j * math.pi / 3;
      canvas.drawLine(
        Offset(cx, cy),
        Offset(cx + math.cos(a) * radius, cy + math.sin(a) * radius),
        Paint()
          ..strokeWidth = 1
          ..color = const Color(0x33EAC786),
      );
    }

    final poly = Path();
    for (int j = 0; j < dims.length; j++) {
      final a = -math.pi / 2 + j * math.pi / 3;
      final r = radius * ((dims[j].value ?? 0) / 100.0);
      final pt = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
      if (j == 0) {
        poly.moveTo(pt.dx, pt.dy);
      } else {
        poly.lineTo(pt.dx, pt.dy);
      }
    }
    poly.close();
    canvas.drawPath(
      poly,
      Paint()..color = AppColors.teal.withValues(alpha: 0.26),
    );
    canvas.drawPath(
      poly,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = AppColors.cy,
    );

    for (int j = 0; j < dims.length; j++) {
      final d = dims[j];
      final a = -math.pi / 2 + j * math.pi / 3;
      if (d.value != null) {
        final r = radius * d.value! / 100;
        final point = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
        canvas.drawCircle(point, 4, Paint()..color = AppColors.bg);
        canvas.drawCircle(point, 3, Paint()..color = AppColors.cy2);
      }
      final labelOffset = Offset(
        cx + math.cos(a) * (radius + 24),
        cy + math.sin(a) * (radius + 20),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: d.spec.name,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: d.value != null ? AppColors.cy2 : AppColors.mut2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas,
          Offset(
              (labelOffset.dx - tp.width / 2)
                  .clamp(0.0, math.max(0.0, size.width - tp.width)),
              labelOffset.dy - tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => true;
}

class RecordsSheet extends StatefulWidget {
  final SaveData saveData;
  final VoidCallback onClose;

  const RecordsSheet({
    super.key,
    required this.saveData,
    required this.onClose,
  });

  @override
  State<RecordsSheet> createState() => _RecordsSheetState();
}

class _RecordsSheetState extends State<RecordsSheet> {
  String _tab = 'core';
  TestSpec? _detailTest;

  @override
  Widget build(BuildContext context) {
    if (_detailTest != null) {
      final t = _detailTest!;
      final modeMap = widget.saveData.results[t.id] ?? const {};
      final groups = modeMap.keys.toList();
      return CenteredSheet(
        sheetCardKey: const Key('sheet-records-detail'),
        eyebrow: 'By mode',
        title: t.name,
        leading: GameArtwork(t.id),
        onClose: () => setState(() => _detailTest = null),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (groups.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No saved runs for this test.',
                  textAlign: TextAlign.center,
                  style: AppTypography.note,
                ),
              )
            else
              ...groups.map((modeId) {
                final recs = modeMap[modeId] ?? const [];
                final f = resultField(t, modeId);
                final preview = recs
                    .take(3)
                    .map((r) =>
                        '${formatShortDate(r.ts)} · ${formatMetric(r.metrics[f.key], decimals: f.decimals, unit: f.unit)}')
                    .join(' · ');
                return _infoRow(
                  title: t.modeById(modeId).label,
                  subtitle: preview,
                  trailing: Text(
                    '${recs.length}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.cy2,
                    ),
                  ),
                );
              }),
          ],
        ),
        footer: NeonButton(
          label: 'Back',
          block: true,
          onPressed: () => setState(() => _detailTest = null),
        ),
      );
    }

    final list = _tab == 'core' ? kCoreTests : kSkillTests;
    return CenteredSheet(
      sheetCardKey: const Key('sheet-records'),
      eyebrow: 'History',
      title: 'Records',
      leading: const Icon(Icons.history_rounded, color: AppColors.cy, size: 35),
      onClose: widget.onClose,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetSegmentedControl(
            tabs: const [('core', 'Assessments'), ('skill', 'Skill Games')],
            activeKey: _tab,
            onSelect: (k) => setState(() => _tab = k),
          ),
          ...list.map((t) {
            final rs = allRecords(widget.saveData, t);
            final b = bestRecord(widget.saveData, t);
            return InkWell(
              onTap: () => setState(() => _detailTest = t),
              borderRadius: BorderRadius.circular(11),
              child: _infoRow(
                title: t.name,
                leading:
                    SizedBox.square(dimension: 40, child: GameArtwork(t.id)),
                subtitle: rs.isEmpty
                    ? 'No record yet'
                    : '${rs.length} run${rs.length > 1 ? 's' : ''} · best mode ${b != null ? t.modeById(b.mode).label : ''}',
                trailing: Text(
                  b != null ? bestText(t, b) : '—',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.cy2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 6),
          const Text(
            'Each mode keeps its last 20 runs. Tap a test to review its mode breakdown.',
            style: AppTypography.note,
          ),
        ],
      ),
      footer: NeonButton(label: 'Done', block: true, onPressed: widget.onClose),
    );
  }
}

class SettingsSheet extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onChanged;
  final VoidCallback onReset;
  final VoidCallback? onAdPrivacy;
  final VoidCallback? onPrivacyPolicy;
  final VoidCallback onClose;

  const SettingsSheet({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.onReset,
    this.onAdPrivacy,
    this.onPrivacyPolicy,
    required this.onClose,
  });

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  bool _armed = false;
  Timer? _armTimer;

  @override
  void dispose() {
    _armTimer?.cancel();
    super.dispose();
  }

  void _handleResetTap() {
    if (!_armed) {
      setState(() => _armed = true);
      _armTimer?.cancel();
      _armTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _armed = false);
      });
    } else {
      _armTimer?.cancel();
      widget.onReset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return CenteredSheet(
      sheetCardKey: const Key('sheet-settings'),
      eyebrow: 'System',
      title: 'Settings',
      leading: const Icon(Icons.tune_rounded, color: AppColors.cy, size: 35),
      onClose: widget.onClose,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _switchRow(
            'Sound effects',
            'Short tones for feedback',
            s.sound,
            (v) => widget.onChanged(s.copyWith(sound: v)),
          ),
          _switchRow(
            'Haptics',
            'Native Taptic Engine feedback where supported',
            s.haptics,
            (v) => widget.onChanged(s.copyWith(haptics: v)),
          ),
          _switchRow(
            'Reduce motion',
            'Keep animations minimal',
            s.reduceMotion,
            (v) => widget.onChanged(s.copyWith(reduceMotion: v)),
          ),
          if (widget.onAdPrivacy != null)
            _infoRow(
              title: 'Ad privacy options',
              subtitle: 'Review your advertising choices',
              trailing: NeonButton(
                label: 'Manage',
                small: true,
                onPressed: widget.onAdPrivacy,
              ),
            ),
          if (widget.onPrivacyPolicy != null)
            _infoRow(
              title: 'Privacy policy',
              subtitle: 'Read how data is handled',
              trailing: NeonButton(
                key: const Key('btn-privacy-policy'),
                label: 'View',
                small: true,
                onPressed: widget.onPrivacyPolicy,
              ),
            ),
          _infoRow(
            title: _armed ? 'Tap again to confirm' : 'Reset progress',
            subtitle: 'Deletes all local records and saved game state',
            trailing: NeonButton(
              label: _armed ? 'Confirm' : 'Reset',
              variant: NeonButtonVariant.danger,
              small: true,
              onPressed: _handleResetTap,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Cognitive Simulator · Build 1.0.0 · Single player · Progress saved on this device.',
            style: AppTypography.note,
          ),
        ],
      ),
      footer: NeonButton(label: 'Done', block: true, onPressed: widget.onClose),
    );
  }

  Widget _switchRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onToggle,
  ) {
    return _infoRow(
      title: title,
      subtitle: sub,
      trailing: Semantics(
          label: title,
          child: Switch(
            value: value,
            onChanged: onToggle,
            activeThumbColor: AppColors.cy2,
            activeTrackColor: const Color(0xff00838b),
            inactiveTrackColor: AppColors.bg,
            inactiveThumbColor: AppColors.mut2,
          )),
    );
  }
}

class HowToSheet extends StatelessWidget {
  final VoidCallback onClose;

  const HowToSheet({super.key, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return CenteredSheet(
      sheetCardKey: const Key('sheet-how'),
      eyebrow: 'Briefing',
      title: 'How to play',
      leading:
          const Icon(Icons.help_outline_rounded, color: AppColors.cy, size: 35),
      onClose: onClose,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _infoRow(
            title: 'One test at a time',
            subtitle:
                'Choose a mode, follow the on-screen cue, then review your result.',
          ),
          _infoRow(
            title: 'Keep conditions steady',
            subtitle:
                'Same device, same lighting, same mode. Scores move with conditions.',
          ),
          _infoRow(
            title: 'Two separate boards',
            subtitle:
                '11 assessments build the cognitive profile. 5 skill games stay on their own board.',
          ),
          _infoRow(
            title: 'Unlock skill games',
            subtitle:
                'Watch a rewarded ad to unlock a skill game on this device. Ads require an internet connection.',
          ),
          _infoRow(
            title: 'Saved progress',
            subtitle:
                'Scores stay on this device. Uninstalling or resetting removes local records and unlocks.',
          ),
          const SizedBox(height: 8),
          const Text(
            'This app is a set of cognitive exercises for training and entertainment. It does not diagnose medical conditions and is not a validated psychometric instrument.',
            style: AppTypography.note,
          ),
        ],
      ),
      footer: NeonButton(label: 'Got it', block: true, onPressed: onClose),
    );
  }
}

Widget _infoRow({
  required String title,
  required String subtitle,
  Widget? leading,
  Widget? trailing,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
    decoration: AppColors.inset(),
    child: Row(
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 10)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.tx,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: AppColors.mut,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 10),
          trailing,
        ],
      ],
    ),
  );
}
