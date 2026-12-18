import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/feedback_service.dart';
import '../../core/models.dart';
import '../../core/runtime_guard.dart';
import '../../core/theme.dart';

class _AssistantItem {
  final String id;
  final String name;
  final double basePrice;
  final double mul;
  final double addPps;
  final IconData icon;
  final Color color;

  const _AssistantItem(
    this.id,
    this.name,
    this.basePrice,
    this.mul,
    this.addPps,
    this.icon,
    this.color,
  );
}

class TapClickerGame extends StatefulWidget {
  final GameRuntime rt;
  const TapClickerGame({super.key, required this.rt});

  @override
  State<TapClickerGame> createState() => _TapClickerGameState();
}

class _TapClickerGameState extends State<TapClickerGame> {
  static const _items = [
    _AssistantItem(
        'monkey', 'Monkey', 30, 1.1, 0.2, Icons.pets_rounded, AppColors.gold),
    _AssistantItem('teen', 'Gen Z Teen', 120, 1.3, 3, Icons.headphones_rounded,
        AppColors.cy),
    _AssistantItem(
        'bot', 'Key Bot', 500, 1.4, 20, Icons.smart_toy_rounded, AppColors.bl),
    _AssistantItem('influencer', 'Influencer', 10000, 1.5, 150,
        Icons.auto_awesome_rounded, AppColors.pink),
    _AssistantItem('mobA', 'MOBA Player', 200000, 1.4, 600,
        Icons.sports_esports_rounded, AppColors.pur),
  ];

  bool _pressed = false;
  int _batch = 1;
  late final _production = widget.rt.stopwatch();
  IdleState get _idle => widget.rt.controller.state.idle;

  @override
  void initState() {
    super.initState();
    widget.rt
        .bindAction(_tapBig, release: () => setState(() => _pressed = false));
    widget.rt.addPauseListener(() {
      if (widget.rt.isPaused) _save();
    });
    widget.rt.every(const Duration(seconds: 10), _save);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_idle.lastTs > 0 && _idle.pps > 0) {
      final dtMs = math.min(8 * 3600 * 1000, math.max(0, now - _idle.lastTs));
      final gain = _idle.pps * (dtMs / 1000.0) * 0.25;
      _idle.points += gain;
      if (gain >= 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.rt.controller.showToast('Offline gain +${gain.floor()}');
        });
      }
    }
    _recalcPps(notifyProgress: false);
    _production.start();
    _save();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.rt.setHint(buildHintSpans(
        const [
          ('Automatic output is ', false),
          ('25% effective offline', true),
          (', capped at eight hours.', false),
        ],
        AppColors.mut,
        AppColors.gold,
      ));
      widget.rt.setProgress((_idle.pps / 100.0).clamp(0.0, 1.0));
    });

    widget.rt.every(const Duration(milliseconds: 100), () {
      if (!mounted || widget.rt.isDone) return;
      if (_idle.pps > 0) setState(_produce);
    });
  }

  void _produce() {
    _idle.points += _idle.pps *
        _production.elapsedMicroseconds /
        Duration.microsecondsPerSecond;
    _production.reset();
  }

  void _save() {
    _produce();
    _idle.lastTs = DateTime.now().millisecondsSinceEpoch;
    widget.rt.controller.storage.save(widget.rt.controller.state);
  }

  @override
  void dispose() {
    _save();
    super.dispose();
  }

  double _price(_AssistantItem it) {
    final owned = _idle.assistants[it.id] ?? 0;
    return it.basePrice * math.pow(it.mul, owned);
  }

  // Quote every unit at its own rising price, including the last affordable one.
  (int, double) _quote(_AssistantItem item) {
    double price = _price(item), total = 0;
    int count = 0;
    while ((_batch == 0 || count < _batch) &&
        total + price <= _idle.points &&
        price.isFinite) {
      total += price;
      price *= item.mul;
      count++;
    }
    if (_batch != 0 && count < _batch) {
      return (
        _batch,
        _price(item) * (math.pow(item.mul, _batch) - 1) / (item.mul - 1)
      );
    }
    return (count, count == 0 ? price : total);
  }

  double get _manualUpgradePrice =>
      6000.0 * math.pow(3.5, math.max(0, _idle.manual.bitLength - 1));

  void _recalcPps({bool notifyProgress = true}) {
    double sum = 0;
    for (final it in _items) {
      sum += (_idle.assistants[it.id] ?? 0) * it.addPps;
    }
    _idle.pps = sum;
    if (notifyProgress) {
      widget.rt.setProgress((_idle.pps / 100.0).clamp(0.0, 1.0));
    }
  }

  void _tapBig() {
    if (widget.rt.isPaused || widget.rt.isDone) return;
    setState(() {
      _pressed = true;
      _idle.points += _idle.manual;
    });
    widget.rt.play(Sfx.tap);
    widget.rt.hapticLight();
  }

  void _buyAssistant(_AssistantItem it) {
    final (count, pr) = _quote(it);
    if (widget.rt.isDone ||
        widget.rt.isPaused ||
        count == 0 ||
        _idle.points < pr) {
      return;
    }
    setState(() {
      _idle.points -= pr;
      _produce();
      _idle.assistants[it.id] = (_idle.assistants[it.id] ?? 0) + count;
      _recalcPps();
    });
    widget.rt.play(Sfx.hit);
    widget.rt.hapticMedium();
    _save();
  }

  void _buyManualUpgrade() {
    final pr = _manualUpgradePrice;
    if (widget.rt.isPaused || widget.rt.isDone || _idle.points < pr) return;
    setState(() {
      _idle.points -= pr;
      _idle.manual *= 2;
    });
    widget.rt.play(Sfx.levelUp);
    widget.rt.hapticMedium();
    _save();
  }

  void _bankScore() {
    _save();
    final pps = (_idle.pps * 10).round() / 10.0;
    widget.rt.finish(
      {'pps': pps, 'points': _idle.points.floorToDouble()},
      message: 'Best automated rate ${_idle.pps.toStringAsFixed(1)} PPS.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final manualPrice = _manualUpgradePrice;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _stat('${_idle.points.floor()}', 'POINTS', AppColors.gold),
            _stat(_idle.pps.toStringAsFixed(1), 'PPS', AppColors.cy2),
            _stat('+${_idle.manual}', 'PER TAP', AppColors.pur),
          ],
        ),
        const SizedBox(height: 12),
        Listener(
          onPointerDown: (_) => _tapBig(),
          onPointerUp: (_) => setState(() => _pressed = false),
          onPointerCancel: (_) => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: _pressed ? 0.95 : 1.0,
            duration: uiDuration(context, 60),
            child: Container(
              key: const Key('clicker-tap-btn'),
              width: 112,
              height: 112,
              decoration: AppColors.tapPad,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.bolt_rounded, color: AppColors.tx, size: 28),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '+${_idle.manual}',
                        style: const TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.tx,
                        ),
                      )),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final n in [1, 10, 0])
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: NeonButton(
                        key: Key('buy-$n'),
                        small: true,
                        label: n == 0 ? 'Max' : '×$n',
                        variant: n == _batch
                            ? NeonButtonVariant.primary
                            : NeonButtonVariant.ghost,
                        onPressed: () => setState(() => _batch = n))))
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              ..._items.map((it) {
                final (count, pr) = _quote(it);
                final owned = _idle.assistants[it.id] ?? 0;
                final canBuy = count > 0 && _idle.points >= pr;
                return _shopRow(
                  icon: it.icon,
                  accent: it.color,
                  title: '${it.name} ×$owned',
                  sub:
                      '×${math.max(1, count)}  ·  +${(it.addPps * math.max(1, count)).toStringAsFixed(1)} PPS  ·  ${pr.ceil()} pts',
                  enabled: canBuy,
                  onBuy: () => _buyAssistant(it),
                );
              }),
              _shopRow(
                icon: Icons.keyboard_rounded,
                accent: AppColors.cy2,
                title: 'Keyboard Upgrade',
                sub: 'Double manual gain · ${manualPrice.floor()} pts',
                enabled: _idle.points >= manualPrice,
                onBuy: _buyManualUpgrade,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        NeonButton(
          key: const Key('clicker-bank-btn'),
          label: 'Bank Score',
          variant: NeonButtonVariant.ghost,
          block: true,
          onPressed: _bankScore,
        ),
      ],
    );
  }

  Widget _stat(String val, String label, Color col) {
    return Expanded(
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  val,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: col,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: AppColors.mut,
                  ),
                ),
              ],
            )));
  }

  Widget _shopRow({
    required IconData icon,
    required Color accent,
    required String title,
    required String sub,
    required bool enabled,
    required VoidCallback onBuy,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: accent.withValues(alpha: 0.26)),
        color: const Color(0xCC0C3040),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: accent.withValues(alpha: 0.14),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.tx,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  style: const TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 9.5,
                    color: AppColors.mut,
                  ),
                ),
              ],
            ),
          ),
          Opacity(
            opacity: enabled ? 1.0 : 0.35,
            child: GestureDetector(
              onTap: enabled ? onBuy : null,
              child: Container(
                constraints: const BoxConstraints(minHeight: 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: accent.withValues(alpha: 0.16),
                  border: Border.all(color: accent),
                ),
                alignment: Alignment.center,
                child: Text(
                  'BUY',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
