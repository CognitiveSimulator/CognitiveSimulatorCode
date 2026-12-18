import 'dart:math' as math;

import 'catalog.dart';
import 'models.dart';

class DimensionSummary {
  final DimensionSpec spec;
  final int? value;
  final List<TestSpec> completedTests;

  const DimensionSummary({
    required this.spec,
    required this.value,
    required this.completedTests,
  });
}

class ProfileSummary {
  final List<DimensionSummary> dims;
  final int? composite;

  const ProfileSummary({required this.dims, required this.composite});

  int get completedDomainCount => dims.where((d) => d.value != null).length;
}

class RankedEntry {
  final int rank;
  final RunRecord record;
  final bool isCurrent;

  const RankedEntry({
    required this.rank,
    required this.record,
    required this.isCurrent,
  });
}

String formatMetric(double? value, {int decimals = 0, String unit = ''}) {
  final v = (value == null || !value.isFinite) ? 0.0 : value;
  final s = v.toStringAsFixed(decimals);
  return unit.isEmpty ? s : '$s $unit';
}

String formatShortDate(int tsMs) {
  if (tsMs <= 0) return '—';
  final dt = DateTime.fromMillisecondsSinceEpoch(tsMs);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[dt.month - 1]} ${dt.day}';
}

List<RunRecord> allRecords(SaveData state, TestSpec test) {
  final modeMap = state.results[test.id];
  if (modeMap == null) return const [];
  final out = <RunRecord>[];
  modeMap.forEach((modeId, list) {
    for (final r in list) {
      out.add(r.mode.isEmpty
          ? RunRecord(
              ts: r.ts, mode: modeId, metrics: r.metrics, message: r.message)
          : r);
    }
  });
  return out;
}

// The profile uses accuracy across modes. Mode boards rank the actual objective.
FieldSpec resultField(TestSpec test, String mode) {
  if (test.id == 'aim') {
    return test.fields
        .firstWhere((f) => f.key == (mode == 'targets' ? 'avgMs' : 'hits'));
  }
  return test.fields.first;
}

bool qualifies(TestSpec t, RunRecord r) =>
    r.metrics['complete'] != 0 &&
    r.metrics[resultField(t, r.mode).key]?.isFinite == true;

// Older Schulte scores carry neither flag. Keep them together without
// comparing them with a different order or colour setting.
bool sameSettings(TestSpec t, RunRecord a, RunRecord b) =>
    a.mode == b.mode &&
    (t.id != 'schulte' ||
        (a.metrics['ascending'] == b.metrics['ascending'] &&
            a.metrics['multi'] == b.metrics['multi']));

int compareRuns(TestSpec t, RunRecord a, RunRecord b) {
  final key = resultField(t, a.mode).key;
  final lower = t.id == 'aim' ? a.mode == 'targets' : !t.primaryHigher;
  final delta = a.metrics[key]!.compareTo(b.metrics[key]!);
  if (delta != 0) return lower ? delta : -delta;
  if (t.id == 'aim') {
    return (b.metrics['accuracy'] ?? 0).compareTo(a.metrics['accuracy'] ?? 0);
  }
  if (t.id == 'schulte') {
    return (a.metrics['errors'] ?? 0).compareTo(b.metrics['errors'] ?? 0);
  }
  if (t.id == 'stroop' || t.id == 'rotation' || t.id == 'keyboard') {
    return (a.metrics['avgRt'] ?? double.infinity)
        .compareTo(b.metrics['avgRt'] ?? double.infinity);
  }
  return 0;
}

RunRecord? modeBest(SaveData state, TestSpec test, String mode,
    {RunRecord? matching}) {
  RunRecord? best;
  for (final r in state.results[test.id]?[mode] ?? const <RunRecord>[]) {
    if (matching != null && !sameSettings(test, matching, r)) continue;
    if (qualifies(test, r) &&
        (best == null || compareRuns(test, r, best) < 0)) {
      best = r;
    }
  }
  return best;
}

RunRecord? bestRecord(SaveData state, TestSpec test) {
  final list = allRecords(state, test);
  if (list.isEmpty) return null;
  RunRecord? best;
  for (final r in list) {
    if (r.metrics['complete'] == 0) continue;
    final val = r.metrics[test.primaryKey];
    if (val == null || !val.isFinite) continue;
    if (best == null) {
      best = r;
    } else {
      final bestVal = best.metrics[test.primaryKey]!;
      if (test.primaryHigher ? val > bestVal : val < bestVal) {
        best = r;
      }
    }
  }
  return best;
}

String bestText(TestSpec test, RunRecord record) {
  final f = test.fields.first;
  return formatMetric(record.metrics[f.key],
      decimals: f.decimals, unit: f.unit);
}

int? scoreFor(TestSpec test, RunRecord? record) {
  final v = record?.metrics[test.primaryKey];
  if (v == null || !v.isFinite) return null;

  if (test.id == 'reaction') {
    const pts = [
      [200.0, 100.0],
      [250.0, 90.0],
      [270.0, 80.0],
      [300.0, 65.0],
      [330.0, 45.0],
      [400.0, 20.0],
      [600.0, 0.0],
    ];
    if (v <= pts.first[0]) return 100;
    for (int i = 0; i < pts.length - 1; i++) {
      if (v <= pts[i + 1][0]) {
        final x1 = pts[i][0], y1 = pts[i][1];
        final x2 = pts[i + 1][0], y2 = pts[i + 1][1];
        return (y1 + (y2 - y1) * (v - x1) / (x2 - x1)).round().clamp(0, 100);
      }
    }
    return 0;
  }

  if (test.id == 'cps' || test.id == 'counter') {
    const pts = [
      [0.0, 0.0],
      [2.0, 20.0],
      [4.0, 45.0],
      [6.0, 65.0],
      [8.0, 80.0],
      [10.0, 95.0],
      [12.0, 100.0],
    ];
    if (v <= 0) return 0;
    for (int i = 0; i < pts.length - 1; i++) {
      if (v <= pts[i + 1][0]) {
        final x1 = pts[i][0], y1 = pts[i][1];
        final x2 = pts[i + 1][0], y2 = pts[i + 1][1];
        return (y1 + (y2 - y1) * (v - x1) / (x2 - x1)).round().clamp(0, 100);
      }
    }
    return 100;
  }

  if (!test.capHigher) {
    return (100.0 * (1.0 - v / test.cap)).clamp(0.0, 100.0).round();
  }
  return (v / test.cap * 100.0).clamp(0.0, 100.0).round();
}

String? tierFor(String testId, double? value) {
  if (value == null || !value.isFinite) return null;
  if (testId == 'reaction') {
    if (value < 250) return 'ELITE';
    if (value < 270) return 'ABOVE AVERAGE';
    if (value < 300) return 'AVERAGE';
    if (value < 330) return 'BELOW AVERAGE';
    return 'SLOW';
  }
  if (testId == 'cps' || testId == 'counter') {
    if (value < 2) return 'WARM-UP';
    if (value < 4) return '1 STAR';
    if (value < 6) return '2 STARS';
    if (value < 8) return '3 STARS';
    if (value < 10) return '4 STARS';
    return '5 STARS';
  }
  return null;
}

ProfileSummary computeProfile(SaveData state) {
  final dims = kDimensions.map((d) {
    final completed = <TestSpec>[];
    final scores = <int>[];
    for (final t in kCoreTests.where((e) => e.dimId == d.id)) {
      final b = bestRecord(state, t);
      if (b != null) {
        completed.add(t);
        final s = scoreFor(t, b);
        if (s != null) scores.add(s);
      }
    }
    final maxScore = scores.isEmpty ? null : scores.reduce(math.max);
    return DimensionSummary(
      spec: d,
      value: maxScore,
      completedTests: completed,
    );
  }).toList();

  final vals = dims.map((d) => d.value).whereType<int>().toList();
  final composite = vals.length >= 3
      ? (vals.reduce((a, b) => a + b) / vals.length).round()
      : null;

  return ProfileSummary(dims: dims, composite: composite);
}

List<RankedEntry> rankedLocalBoard(
  SaveData state,
  TestSpec test,
  RunRecord current,
) {
  final list =
      List<RunRecord>.from(state.results[test.id]?[current.mode] ?? const []);
  list.removeWhere(
      (r) => !qualifies(test, r) || !sameSettings(test, r, current));
  list.sort((a, b) => compareRuns(test, a, b));

  final allRanked = <RankedEntry>[];
  for (int i = 0; i < list.length; i++) {
    allRanked.add(RankedEntry(
      rank: i + 1,
      record: list[i],
      isCurrent: list[i].ts == current.ts,
    ));
  }

  final shown = allRanked.take(5).toList();
  final meIdx = allRanked.indexWhere((e) => e.isCurrent);
  if (meIdx >= 0 && !shown.any((e) => e.isCurrent) && shown.length == 5) {
    shown[4] = allRanked[meIdx];
  }
  return shown;
}
