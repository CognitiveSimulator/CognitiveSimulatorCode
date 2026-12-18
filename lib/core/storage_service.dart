import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'scoring.dart';

const String kStorageKey = 'cognitive_simulator_v1';

class StorageService {
  SharedPreferences? _prefs;

  Future<SaveData> load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final raw = _prefs!.getString(kStorageKey);
      if (raw == null || raw.isEmpty) return SaveData();
      return SaveData.fromJsonString(raw);
    } catch (_) {
      return SaveData();
    }
  }

  Future<void> save(SaveData data) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setString(kStorageKey, data.toJsonString());
    } catch (_) {
      // Fallback to in-memory only when storage is unavailable
    }
  }
}

class RecordOutcome {
  final RunRecord record;
  final bool isPersonalBest;

  const RecordOutcome({required this.record, required this.isPersonalBest});
}

class AppController extends ChangeNotifier {
  final StorageService storage;
  SaveData state;
  String? toastMessage;
  int _toastToken = 0;

  AppController({required this.storage, SaveData? initial})
      : state = initial ?? SaveData();

  Future<void> init() async {
    state = await storage.load();
    notifyListeners();
  }

  bool isUnlocked(TestSpec test) {
    if (!test.isSkill) return true;
    return state.unlocked[test.id] == true;
  }

  int get triedTestsCount {
    int count = 0;
    state.results.forEach((_, modeMap) {
      if (modeMap.values.any((list) => list.isNotEmpty)) {
        count++;
      }
    });
    return count;
  }

  Future<void> markProfileStarted() async {
    state.profileSet = true;
    await storage.save(state);
    notifyListeners();
  }

  Future<void> unlockSkill(String testId) async {
    state.unlocked[testId] = true;
    await storage.save(state);
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings settings) async {
    state.settings = settings;
    await storage.save(state);
    notifyListeners();
  }

  Future<void> saveIdle() async {
    await storage.save(state);
    notifyListeners();
  }

  Future<void> resetAll() async {
    state = SaveData();
    await storage.save(state);
    notifyListeners();
  }

  Future<RecordOutcome> recordRun(
    TestSpec test,
    String modeId,
    Map<String, double> metrics, {
    String? message,
  }) async {
    final rec = RunRecord(
      ts: DateTime.now().millisecondsSinceEpoch,
      mode: modeId,
      metrics: metrics,
      message: message,
    );
    final prev = modeBest(state, test, modeId, matching: rec);
    final byMode = state.results.putIfAbsent(test.id, () => {});
    final list = byMode.putIfAbsent(modeId, () => []);
    list.insert(0, rec);
    if (list.length > 20) {
      list.removeRange(20, list.length);
    }
    state.runs += 1;
    await storage.save(state);

    final isBest = qualifies(test, rec) &&
        (prev == null || compareRuns(test, rec, prev) < 0);
    notifyListeners();
    return RecordOutcome(record: rec, isPersonalBest: isBest);
  }

  void showToast(String text) {
    toastMessage = text;
    final token = ++_toastToken;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (_toastToken == token) {
        toastMessage = null;
        notifyListeners();
      }
    });
  }
}
