import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/catalog.dart';
import '../core/game_artwork.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import '../core/storage_service.dart';
import '../core/theme.dart';

enum DockAction { profile, records, settings, howTo }

class LobbyView extends StatelessWidget {
  final AppController controller;
  final ValueChanged<TestSpec> onOpenTest;
  final ValueChanged<DockAction> onDockAction;

  const LobbyView({
    super.key,
    required this.controller,
    required this.onOpenTest,
    required this.onDockAction,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    final state = ctrl.state;
    final profile = computeProfile(state);
    final columns = MediaQuery.sizeOf(context).width >= 540 ? 3 : 2;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // 60px top nav
          Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFA051A23), Color(0x8C051A23)],
              ),
              border: Border(
                bottom: BorderSide(color: Color(0x33EAC786)),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: GlassIconButton(
                    key: const Key('btn-lobby-info'),
                    round: true,
                    borderless: true,
                    tooltip: 'How to play',
                    onPressed: () => onDockAction(DockAction.howTo),
                    icon: const Icon(
                      Icons.info_outline_rounded,
                      size: 21,
                      color: AppColors.mut,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 46),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('COGNITIVE SIMULATOR',
                        style: AppTypography.navTitle),
                  ),
                ),
              ],
            ),
          ),

          // Scrollable body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroCard(
                    profile,
                    ctrl.triedTestsCount,
                    state.runs,
                    state.settings.reduceMotion,
                  ),
                  const SizedBox(height: 16),
                  _sectionHeader('Assessments',
                      'These scores build your cognitive profile.'),
                  const SizedBox(height: 9),
                  _buildTestGrid(kCoreTests, state, columns),
                  const SizedBox(height: 18),
                  _sectionHeader('Skill Games',
                      'These games have separate scores and don’t affect your profile.'),
                  const SizedBox(height: 9),
                  _buildTestGrid(kSkillTests, state, columns),
                  const SizedBox(height: 18),
                  Container(
                    height: 1,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Color(0x40EAC786),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Local scores only. No account, no upload. Results describe this session, not a medical diagnosis.',
                    style: AppTypography.note,
                  ),
                ],
              ),
            ),
          ),

          // 70px bottom Dock
          SafeArea(
            top: false,
            child: Container(
              height: 70,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0x33EAC786))),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC082A36), Color(0xFC041720)],
                ),
              ),
              child: Row(
                children: [
                  _dockItem(
                    key: const Key('dock-profile'),
                    icon: Icons.radar_rounded,
                    label: 'Profile',
                    active: true,
                    onTap: () => onDockAction(DockAction.profile),
                  ),
                  _dockItem(
                    key: const Key('dock-records'),
                    icon: Icons.receipt_long_rounded,
                    label: 'Records',
                    onTap: () => onDockAction(DockAction.records),
                  ),
                  _dockItem(
                    key: const Key('dock-settings'),
                    icon: Icons.tune_rounded,
                    label: 'Settings',
                    onTap: () => onDockAction(DockAction.settings),
                  ),
                  _dockItem(
                    key: const Key('dock-how'),
                    icon: Icons.help_outline_rounded,
                    label: 'How to',
                    onTap: () => onDockAction(DockAction.howTo),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    ProfileSummary profile,
    int testsTried,
    int runs,
    bool reduceMotion,
  ) {
    final composite = profile.composite;
    return GoldFrame(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const FittedBox(
                          child: Text('My Progress',
                              style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.tx))),
                      const SizedBox(height: 8),
                      SizedBox(
                          height: 48,
                          child: Row(children: [
                            for (final dim in profile.dims)
                              Expanded(
                                  child: Column(children: [
                                Expanded(
                                    child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: FractionallySizedBox(
                                            heightFactor: ((dim.value ?? 0) / 100)
                                                .clamp(.065, 1),
                                            widthFactor: .56,
                                            child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                    gradient: LinearGradient(
                                                        begin:
                                                            Alignment.topCenter,
                                                        end: Alignment
                                                            .bottomCenter,
                                                        colors: dim.value == null
                                                            ? const [
                                                                AppColors.mut2,
                                                                AppColors.mut2
                                                              ]
                                                            : const [
                                                                Color(
                                                                    0xff89fff9),
                                                                Color(
                                                                    0xff049aa6)
                                                              ])))))),
                                const SizedBox(height: 4),
                                FittedBox(
                                    child: Text(dim.spec.shortName,
                                        style: const TextStyle(
                                            color: AppColors.mut,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600)))
                              ]))
                          ]))
                    ])),
                const SizedBox(width: 15),
                SizedBox.square(
                    dimension: 84,
                    child: TweenAnimationBuilder<double>(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 700),
                        curve: Curves.easeOut,
                        tween: Tween(begin: 0, end: (composite ?? 0) / 100),
                        builder: (_, value, child) => CustomPaint(
                            painter: _IndexRingPainter(fraction: value),
                            child: child),
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(composite?.toString() ?? '—',
                                      style: AppTypography.monoHero),
                                  const Text('INDEX',
                                      style: AppTypography.eyebrow)
                                ]))))
              ]),
              const Divider(height: 24, color: Color(0x7780dada)),
              Row(children: [
                _stat('${profile.completedDomainCount}/6', 'Domains'),
                _stat('$testsTried', 'Tests tried'),
                _stat('$runs', 'Runs')
              ])
            ])));
  }

  Widget _stat(String number, String label) => Expanded(
      child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(children: [
            Text(number,
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: AppColors.tx)),
            Text(label,
                style: const TextStyle(fontSize: 13, color: AppColors.tx))
          ])));
  Widget _sectionHeader(String title, String description) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: AppColors.tx)),
          const SizedBox(height: 2),
          Text(description, style: AppTypography.note.copyWith(fontSize: 12)),
        ],
      );

  // Let each row grow with its longest description.
  Widget _buildTestGrid(List<TestSpec> tests, SaveData state, int columns) =>
      Column(
        children: [
          for (var i = 0; i < tests.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: 10),
                    Expanded(
                        child: i + col < tests.length
                            ? _testCard(tests[i + col], state, i + col)
                            : const SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          ],
        ],
      );

  Widget _testCard(TestSpec t, SaveData state, int idx) {
    final locked = !controller.isUnlocked(t);
    final best = bestRecord(state, t);
    final card = Semantics(
        button: true,
        child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xffaffffe),
                      Color(0xff0096a3),
                      Color(0xff58e3dc)
                    ]),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black45,
                      blurRadius: 7,
                      offset: Offset(0, 4))
                ]),
            child: Padding(
                padding: const EdgeInsets.all(1),
                child: Material(
                    color: Colors.transparent,
                    child: Ink(
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xff087b83),
                                  Color(0xff00434d),
                                  Color(0xff00212b)
                                ],
                                stops: [
                                  0,
                                  .34,
                                  1
                                ])),
                        child: InkWell(
                            key: Key('card-${t.id}'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onOpenTest(t),
                            child: Padding(
                                padding: const EdgeInsets.fromLTRB(9, 5, 9, 10),
                                child: Column(children: [
                                  SizedBox(
                                      height: 67, child: GameArtwork(t.id)),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(t.name,
                                          style: const TextStyle(
                                              color: AppColors.tx,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold))),
                                  const SizedBox(height: 4),
                                  Text(t.desc,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        height: 1.3,
                                        color: AppColors.mut,
                                      )),
                                  const Spacer(),
                                  const SizedBox(height: 7),
                                  Text(
                                      locked
                                          ? 'Watch ad to unlock'
                                          : best == null
                                              ? 'Start ›'
                                              : 'Best · ${bestText(t, best)}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.cy,
                                          fontWeight: FontWeight.w700))
                                ]))))))));
    if (state.settings.reduceMotion) return card;
    final delay = math.min(idx, 6) * 38;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 240 + delay),
      curve: Interval(delay / (240 + delay), 1, curve: Curves.easeOut),
      builder: (_, v, child) =>
          Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
      child: PressFeedback(child: card),
    );
  }

  Widget _dockItem({
    required Key key,
    required IconData icon,
    required String label,
    bool active = false,
    required VoidCallback onTap,
  }) {
    final color = active ? AppColors.cy : AppColors.tx;
    return Expanded(
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 25, color: color),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: color,
              ),
            ),
            if (active) ...[
              const SizedBox(height: 4),
              Container(
                width: 18,
                height: 2,
                decoration: BoxDecoration(
                  color: AppColors.cy,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IndexRingPainter extends CustomPainter {
  final double fraction;
  _IndexRingPainter({required this.fraction});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 5;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    if (fraction > 0) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..shader = const SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: math.pi * 1.5,
            colors: [AppColors.cy, AppColors.gold, AppColors.cy2, AppColors.cy],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IndexRingPainter old) =>
      old.fraction != fraction;
}
