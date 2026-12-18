import 'package:cognitive_simulator/core/catalog.dart';
import 'package:cognitive_simulator/core/models.dart';
import 'package:cognitive_simulator/core/scoring.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Catalog integrity', () {
    test('contains exactly 16 tests: 11 core assessments + 5 skill games', () {
      expect(kAllTests.length, 16);
      expect(kCoreTests.length, 11);
      expect(kSkillTests.length, 5);
      expect(kDimensions.length, 6);
    });
  });

  group('Piecewise scoring & tier thresholds', () {
    test('Reaction Time piecewise anchor points and tiers', () {
      final t = kTestMap['reaction']!;
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 200})), 100);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 250})), 90);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 270})), 80);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 300})), 65);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 330})), 45);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 400})), 20);
      expect(scoreFor(t, const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 600})), 0);

      expect(tierFor('reaction', 249), 'ELITE');
      expect(tierFor('reaction', 255), 'ABOVE AVERAGE');
      expect(tierFor('reaction', 285), 'AVERAGE');
      expect(tierFor('reaction', 315), 'BELOW AVERAGE');
      expect(tierFor('reaction', 340), 'SLOW');
    });

    test('CPS and Tap Counter piecewise anchor points and star tiers', () {
      final cps = kTestMap['cps']!;
      expect(scoreFor(cps, const RunRecord(ts: 1, mode: 's5', metrics: {'cps': 0})), 0);
      expect(scoreFor(cps, const RunRecord(ts: 1, mode: 's5', metrics: {'cps': 2})), 20);
      expect(scoreFor(cps, const RunRecord(ts: 1, mode: 's5', metrics: {'cps': 6})), 65);
      expect(scoreFor(cps, const RunRecord(ts: 1, mode: 's5', metrics: {'cps': 10})), 95);
      expect(scoreFor(cps, const RunRecord(ts: 1, mode: 's5', metrics: {'cps': 12})), 100);

      expect(tierFor('cps', 1.5), 'WARM-UP');
      expect(tierFor('cps', 3.5), '1 STAR');
      expect(tierFor('counter', 5.5), '2 STARS');
      expect(tierFor('counter', 7.5), '3 STARS');
      expect(tierFor('cps', 9.5), '4 STARS');
      expect(tierFor('cps', 10.5), '5 STARS');
      expect(tierFor('aim', 95), isNull);
    });

    test('Schulte Table lower-is-better perCell formula', () {
      final schulte = kTestMap['schulte']!;
      expect(
        scoreFor(schulte, const RunRecord(ts: 1, mode: 'g4', metrics: {'perCell': 0.6})),
        50,
      );
      expect(
        scoreFor(schulte, const RunRecord(ts: 1, mode: 'g4', metrics: {'perCell': 1.2})),
        0,
      );
    });
  });

  group('6-Domain Profile & Composite Index', () {
    test('requires >= 3 completed domains for composite and excludes skill games', () {
      final data = SaveData();
      data.results['reaction'] = {
        'single': [const RunRecord(ts: 1, mode: 'single', metrics: {'avg': 250})], // 90
      };
      data.results['aim'] = {
        'targets': [const RunRecord(ts: 2, mode: 'targets', metrics: {'accuracy': 80})], // 80
      };
      // Skill game should NOT count toward 3rd domain
      data.results['dino'] = {
        'classic': [const RunRecord(ts: 3, mode: 'classic', metrics: {'score': 2500})],
      };

      final p2 = computeProfile(data);
      expect(p2.completedDomainCount, 2);
      expect(p2.composite, isNull);

      data.results['sequence'] = {
        'classic': [const RunRecord(ts: 4, mode: 'classic', metrics: {'level': 12})], // 100
      };
      final p3 = computeProfile(data);
      expect(p3.completedDomainCount, 3);
      expect(p3.composite, 90); // (90 + 80 + 100) / 3 = 90
    });
  });

  group('Local Board & JSON Persistence', () {
    test('replaces 5th row with current run when outside top 5', () {
      final t = kTestMap['cps']!;
      final data = SaveData();
      final runs = List.generate(
        7,
        (i) => RunRecord(
          ts: 100 + i,
          mode: 's5',
          metrics: {'cps': (10 - i).toDouble(), 'clicks': 30},
        ),
      );
      data.results['cps'] = {'s5': runs};

      final current = runs.last; // rank 7 (cps = 4)
      final board = rankedLocalBoard(data, t, current);
      expect(board.length, 5);
      expect(board[4].rank, 7);
      expect(board[4].isCurrent, isTrue);
    });

    test('SaveData round-trips cleanly through JSON', () {
      final orig = SaveData(
        profileSet: true,
        runs: 4,
        unlocked: {'dino': true},
        settings: const AppSettings(sound: false, haptics: true, reduceMotion: true),
      );
      orig.results['reaction'] = {
        'five': [
          const RunRecord(
            ts: 1765100000000,
            mode: 'five',
            metrics: {'avg': 260, 'best': 240},
            message: '5 valid reactions.',
          ),
        ],
      };
      final decoded = SaveData.fromJsonString(orig.toJsonString());
      expect(decoded.v, 1);
      expect(decoded.profileSet, isTrue);
      expect(decoded.runs, 4);
      expect(decoded.unlocked['dino'], isTrue);
      expect(decoded.settings.sound, isFalse);
      expect(decoded.settings.reduceMotion, isTrue);
      expect(decoded.results['reaction']?['five']?.first.metrics['avg'], 260);
    });
  });
}
