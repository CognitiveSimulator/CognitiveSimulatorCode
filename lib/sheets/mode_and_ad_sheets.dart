import 'package:flutter/material.dart';

import '../core/ad_service.dart';
import '../core/models.dart';
import '../core/game_artwork.dart';
import '../core/scoring.dart';
import '../core/theme.dart';
import 'centered_sheet.dart';

class ModeSheet extends StatefulWidget {
  final TestSpec test;
  final SaveData saveData;
  final VoidCallback onCancel;
  final ValueChanged<String> onStart;
  final VoidCallback? onSelectTap;

  const ModeSheet({
    super.key,
    required this.test,
    required this.saveData,
    required this.onCancel,
    required this.onStart,
    this.onSelectTap,
  });

  @override
  State<ModeSheet> createState() => _ModeSheetState();
}

class _ModeSheetState extends State<ModeSheet> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.test.modes.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.test;
    return CenteredSheet(
      sheetCardKey: const Key('sheet-mode'),
      eyebrow: t.isSkill ? 'Skill game' : 'Assessment',
      title: t.name,
      leading: GameArtwork(t.id),
      onClose: widget.onCancel,
      closeOnMask: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.desc,
              style: AppTypography.note
                  .copyWith(color: AppColors.tx, fontSize: 13)),
          const SizedBox(height: 11),
          ...t.modes.map((m) {
            final on = m.id == _selected;
            final best = modeBest(widget.saveData, t, m.id);
            final field = resultField(t, m.id);
            final record = best == null
                ? ''
                : 'BEST  ${formatMetric(best.metrics[field.key], decimals: field.decimals, unit: field.unit)}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                  selected: on,
                  button: true,
                  child: GestureDetector(
                    key: Key('mode-${m.id}'),
                    onTap: () {
                      setState(() => _selected = m.id);
                      widget.onSelectTap?.call();
                    },
                    child: AnimatedContainer(
                      duration: uiDuration(context, 120),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      decoration: AppColors.inset(selected: on),
                      child: Row(children: [
                        Icon(
                            on
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: on ? AppColors.cy : AppColors.mut2,
                            size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.label,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.tx)),
                            const SizedBox(height: 3),
                            Text(m.desc,
                                style: AppTypography.note.copyWith(
                                    color: on ? AppColors.tx : AppColors.mut)),
                            if (record.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(record,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.cy)),
                            ],
                          ],
                        )),
                      ]),
                    ),
                  )),
            );
          }),
          const SizedBox(height: 4),
          Text(t.note, style: AppTypography.note),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: NeonButton(
              label: 'Cancel',
              variant: NeonButtonVariant.ghost,
              onPressed: widget.onCancel,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: NeonButton(
              label: 'Start Test',
              onPressed: () => widget.onStart(_selected),
            ),
          ),
        ],
      ),
    );
  }
}

class RewardAdSheet extends StatefulWidget {
  final TestSpec test;
  final RewardedAdService adService;
  final VoidCallback onCancel;
  final VoidCallback onUnlocked;

  const RewardAdSheet({
    super.key,
    required this.test,
    required this.adService,
    required this.onCancel,
    required this.onUnlocked,
  });

  @override
  State<RewardAdSheet> createState() => _RewardAdSheetState();
}

class _RewardAdSheetState extends State<RewardAdSheet> {
  bool _busy = false;
  bool _cancelled = false;
  String? _message;

  void _cancel() {
    _cancelled = true;
    widget.onCancel();
  }

  Future<void> _startAd() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result =
        await widget.adService.show(cancelled: () => _cancelled || !mounted);
    if (!mounted || _cancelled) return;
    if (result == RewardResult.earned) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _busy = false;
      _message = switch (result) {
        RewardResult.dismissed =>
          'Ad closed before the reward was earned. You can try again.',
        RewardResult.unsupported =>
          'Rewarded ads are available on iPhone and iPad.',
        _ => 'No ad available. Check your connection and try again later.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return CenteredSheet(
      sheetCardKey: const Key('sheet-reward-ad'),
      eyebrow: 'Rewarded ad',
      title: 'Unlock ${widget.test.name}',
      closeOnMask: false,
      onClose: _cancel,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: AppColors.inset(radius: 15),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Column(
              children: [
                SizedBox.square(
                    dimension: 80, child: GameArtwork(widget.test.id)),
                Text(widget.test.desc,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tx)),
                const SizedBox(height: 8),
                const Text(
                    'Watch one ad to unlock this game permanently on this device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.cy)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(_message ?? 'Ads require an internet connection.',
              textAlign: TextAlign.center,
              style: AppTypography.note.copyWith(
                  color: _message == null ? AppColors.mut : AppColors.gold)),
        ],
      ),
      footer: Row(
        children: [
          Expanded(
            child: NeonButton(
              label: 'Cancel',
              variant: NeonButtonVariant.ghost,
              onPressed: _cancel,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: NeonButton(
              label: _busy
                  ? 'Loading…'
                  : _message == null
                      ? 'Watch ad'
                      : 'Try again',
              onPressed: _busy ? null : _startAd,
            ),
          ),
        ],
      ),
    );
  }
}

class PauseSheet extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onQuit;

  const PauseSheet({
    super.key,
    required this.onResume,
    required this.onQuit,
  });

  @override
  Widget build(BuildContext context) {
    return CenteredSheet(
      sheetCardKey: const Key('sheet-pause'),
      eyebrow: 'Current session',
      title: 'Paused',
      leading: const Icon(Icons.pause_circle_outline_rounded,
          color: AppColors.cy, size: 36),
      closeOnMask: false,
      onClose: onResume,
      body: const Text(
        'Timer-driven tests stop while this sheet is open. Your current round is not saved if you quit.',
        style: AppTypography.note,
      ),
      footer: Row(
        children: [
          Expanded(
            child: NeonButton(
              label: 'Quit',
              variant: NeonButtonVariant.ghost,
              onPressed: onQuit,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: NeonButton(
              label: 'Resume',
              onPressed: onResume,
            ),
          ),
        ],
      ),
    );
  }
}
