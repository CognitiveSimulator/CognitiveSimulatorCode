import 'dart:convert';

enum TestCategory { core, skill }

class DimensionSpec {
  final String id;
  final String name;
  final String shortName;

  const DimensionSpec({
    required this.id,
    required this.name,
    required this.shortName,
  });
}

class FieldSpec {
  final String key;
  final String label;
  final String unit;
  final int decimals;

  const FieldSpec({
    required this.key,
    required this.label,
    this.unit = '',
    this.decimals = 0,
  });
}

class ModeSpec {
  final String id;
  final String label;
  final String desc;
  final Map<String, dynamic> cfg;

  const ModeSpec({
    required this.id,
    required this.label,
    required this.desc,
    this.cfg = const {},
  });
}

class TestSpec {
  final String id;
  final String name;
  final TestCategory category;
  final String? dimId;
  final String iconKey;
  final String desc;
  final List<ModeSpec> modes;
  final List<FieldSpec> fields;
  final String primaryKey;
  final bool primaryHigher;
  final double cap;
  final bool capHigher;
  final String note;

  const TestSpec({
    required this.id,
    required this.name,
    required this.category,
    required this.dimId,
    required this.iconKey,
    required this.desc,
    required this.modes,
    required this.fields,
    required this.primaryKey,
    required this.primaryHigher,
    required this.cap,
    required this.capHigher,
    required this.note,
  });

  bool get isSkill => category == TestCategory.skill;

  ModeSpec modeById(String modeId) {
    return modes.firstWhere((m) => m.id == modeId, orElse: () => modes.first);
  }
}

class RunRecord {
  final int ts;
  final String mode;
  final Map<String, double> metrics;
  final String? message;

  const RunRecord({
    required this.ts,
    required this.mode,
    required this.metrics,
    this.message,
  });

  Map<String, dynamic> toJson() => {
        'ts': ts,
        'mode': mode,
        'metrics': metrics,
        'detail': message == null ? <String, dynamic>{} : {'message': message},
      };

  factory RunRecord.fromJson(Map<String, dynamic> json,
      {String? fallbackMode}) {
    final rawMetrics = (json['metrics'] as Map?) ?? const {};
    final metrics = <String, double>{};
    rawMetrics.forEach((k, v) {
      if (v is num && v.isFinite) {
        metrics[k.toString()] = v.toDouble();
      }
    });
    final detail = json['detail'] as Map?;
    return RunRecord(
      ts: (json['ts'] as num?)?.toInt() ?? 0,
      mode: (json['mode'] as String?) ?? fallbackMode ?? '',
      metrics: metrics,
      message: detail?['message'] as String?,
    );
  }
}

class AppSettings {
  final bool sound;
  final bool haptics;
  final bool reduceMotion;

  const AppSettings({
    this.sound = true,
    this.haptics = true,
    this.reduceMotion = false,
  });

  AppSettings copyWith({
    bool? sound,
    bool? haptics,
    bool? reduceMotion,
  }) {
    return AppSettings(
      sound: sound ?? this.sound,
      haptics: haptics ?? this.haptics,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }

  Map<String, dynamic> toJson() => {
        'sound': sound,
        'haptics': haptics,
        'reduceMotion': reduceMotion,
      };

  factory AppSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AppSettings();
    return AppSettings(
      sound: (json['sound'] as bool?) ?? true,
      haptics: (json['haptics'] as bool?) ?? true,
      reduceMotion: (json['reduceMotion'] as bool?) ?? false,
    );
  }
}

class IdleState {
  double points;
  double pps;
  Map<String, int> assistants;
  int manual;
  int lastTs;

  IdleState({
    this.points = 0,
    this.pps = 0,
    Map<String, int>? assistants,
    this.manual = 1,
    this.lastTs = 0,
  }) : assistants = assistants ?? {};

  Map<String, dynamic> toJson() => {
        'points': points,
        'pps': pps,
        'assistants': assistants,
        'manual': manual,
        'lastTs': lastTs,
      };

  factory IdleState.fromJson(Map<String, dynamic>? json) {
    if (json == null) return IdleState();
    final rawAsst = (json['assistants'] as Map?) ?? const {};
    final asst = <String, int>{};
    rawAsst.forEach((k, v) {
      if (v is num) asst[k.toString()] = v.toInt();
    });
    return IdleState(
      points: (json['points'] as num?)?.toDouble() ?? 0,
      pps: (json['pps'] as num?)?.toDouble() ?? 0,
      assistants: asst,
      manual: (json['manual'] as num?)?.toInt() ?? 1,
      lastTs: (json['lastTs'] as num?)?.toInt() ?? 0,
    );
  }
}

class SaveData {
  int v;
  bool profileSet;
  int runs;
  Map<String, Map<String, List<RunRecord>>> results;
  Map<String, bool> unlocked;
  AppSettings settings;
  IdleState idle;
  int coreballUnlocked;
  double coreballSpeed;

  SaveData({
    this.v = 1,
    this.profileSet = false,
    this.runs = 0,
    Map<String, Map<String, List<RunRecord>>>? results,
    Map<String, bool>? unlocked,
    this.settings = const AppSettings(),
    IdleState? idle,
    this.coreballUnlocked = 1,
    this.coreballSpeed = 1,
  })  : results = results ?? {},
        unlocked = unlocked ?? {},
        idle = idle ?? IdleState();

  String toJsonString() => jsonEncode(toJson());

  Map<String, dynamic> toJson() => {
        'v': v,
        'profileSet': profileSet,
        'runs': runs,
        'results': results.map(
          (testId, modeMap) => MapEntry(
            testId,
            modeMap.map(
              (modeId, recs) =>
                  MapEntry(modeId, recs.map((r) => r.toJson()).toList()),
            ),
          ),
        ),
        'unlocked': unlocked,
        'settings': settings.toJson(),
        'idle': idle.toJson(),
        'coreballUnlocked': coreballUnlocked,
        'coreballSpeed': coreballSpeed,
      };

  factory SaveData.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return SaveData();
    return SaveData.fromJson(decoded);
  }

  factory SaveData.fromJson(Map<String, dynamic> json) {
    final rawResults = (json['results'] as Map?) ?? const {};
    final parsedResults = <String, Map<String, List<RunRecord>>>{};
    rawResults.forEach((testId, modeMap) {
      if (modeMap is Map) {
        final m = <String, List<RunRecord>>{};
        modeMap.forEach((modeId, list) {
          if (list is List) {
            m[modeId.toString()] = list
                .whereType<Map>()
                .map((e) => RunRecord.fromJson(
                      Map<String, dynamic>.from(e),
                      fallbackMode: modeId.toString(),
                    ))
                .toList();
          }
        });
        parsedResults[testId.toString()] = m;
      }
    });

    final rawUnlocked = (json['unlocked'] as Map?) ?? const {};
    final parsedUnlocked = <String, bool>{};
    rawUnlocked.forEach((k, v) {
      if (v == true) parsedUnlocked[k.toString()] = true;
    });

    return SaveData(
      v: (json['v'] as num?)?.toInt() ?? 1,
      profileSet: (json['profileSet'] as bool?) ?? false,
      coreballUnlocked:
          ((json['coreballUnlocked'] as num?)?.toInt() ?? 1).clamp(1, 80),
      coreballSpeed:
          ((json['coreballSpeed'] as num?)?.toDouble() ?? 1.0).clamp(.5, 2.35),
      runs: (json['runs'] as num?)?.toInt() ?? 0,
      results: parsedResults,
      unlocked: parsedUnlocked,
      settings: AppSettings.fromJson(
        json['settings'] is Map
            ? Map<String, dynamic>.from(json['settings'] as Map)
            : null,
      ),
      idle: IdleState.fromJson(
        json['idle'] is Map
            ? Map<String, dynamic>.from(json['idle'] as Map)
            : null,
      ),
    );
  }
}
