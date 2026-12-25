import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/optics/campaign_levels.dart';
import '../../core/optics/daily_generator.dart';
import '../../core/optics/loom_presets.dart';
import '../../core/optics/optical_models.dart';
import '../../core/persistence/app_repository.dart';
import '../../core/platform/native_bridge.dart';

/// Root application state: progress, mastery facets, DST-safe daily streaks,
/// preferences, saved Light Loom studio, serialized offline persistence, and
/// lifecycle-safe audio/haptic orchestration.
class AppController extends ChangeNotifier {
  AppController({
    required AppRepository repository,
    required SoundEngine soundEngine,
    required HapticService hapticService,
    DateTime Function()? clock,
  })  : _repository = repository,
        _sound = soundEngine,
        _haptics = hapticService,
        _clock = clock ?? DateTime.now;

  final AppRepository _repository;
  final SoundEngine _sound;
  final HapticService _haptics;
  final DateTime Function() _clock;

  PersistedAppState _state = const PersistedAppState();
  bool _loaded = false;
  Future<void> _saveQueue = Future<void>.value();
  final List<Timer> _chordTimers = [];

  PersistedAppState get state => _state;
  AppPreferences get preferences => _state.preferences;
  bool get isLoaded => _loaded;
  SoundEngine get sound => _sound;
  HapticService get haptics => _haptics;

  DateTime get today => _clock();
  String get todayKey => DailyGenerator.dateKey(today);

  Future<void> init() async {
    _state = await _repository.load();
    _loaded = true;
    await _sound.setMuted(!_state.preferences.soundEnabled);
    notifyListeners();
  }

  LevelRecord? recordFor(String levelId) => _state.records[levelId];

  int get completedCampaignCount {
    var count = 0;
    for (final lvl in CampaignLevels.verified) {
      if (_state.records.containsKey(lvl.id)) count++;
    }
    return count;
  }

  int completedInChapter(int chapter) {
    var count = 0;
    for (final lvl in CampaignLevels.verified) {
      if (lvl.chapter == chapter && _state.records.containsKey(lvl.id)) {
        count++;
      }
    }
    return count;
  }

  int get totalFacetsEarned {
    var sum = 0;
    for (final lvl in CampaignLevels.verified) {
      sum += _state.records[lvl.id]?.facets ?? 0;
    }
    return sum;
  }

  int get maxCampaignFacets => CampaignLevels.verified.length * 3;

  PuzzleLevel get nextCampaignLevel {
    for (final lvl in CampaignLevels.verified) {
      if (!_state.records.containsKey(lvl.id)) return lvl;
    }
    return CampaignLevels.verified.first;
  }

  bool get isTodayDailySolved => _state.dailySolvedDates.contains(todayKey);

  /// Consecutive daily solves using DST-safe calendar date arithmetic.
  int get dailyStreak {
    final dates = _state.dailySolvedDates;
    if (dates.isEmpty) return 0;
    var cursor = DateTime(today.year, today.month, today.day);
    if (!dates.contains(DailyGenerator.dateKey(cursor))) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    var streak = 0;
    while (dates.contains(DailyGenerator.dateKey(cursor))) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// Returns 7-day history ending today using DST-safe calendar arithmetic.
  List<({DateTime date, String key, int dayOfMonth, bool solved, bool isToday})>
      get lastSevenDays {
    final anchor = DateTime(today.year, today.month, today.day);
    return List.generate(7, (idx) {
      final d = DateTime(anchor.year, anchor.month, anchor.day - (6 - idx));
      final k = DailyGenerator.dateKey(d);
      return (
        date: d,
        key: k,
        dayOfMonth: d.day,
        solved: _state.dailySolvedDates.contains(k),
        isToday: idx == 6,
      );
    });
  }

  int calculateFacets(int moves, int par) {
    if (moves <= par) return 3;
    if (moves <= par + 2) return 2;
    return 1;
  }

  Future<void> recordLevelCompletion(PuzzleLevel level, int moves) {
    final safeMoves = moves < 1 ? 1 : moves;
    final earnedFacets = calculateFacets(safeMoves, level.par);

    final updatedRecords = Map<String, LevelRecord>.from(_state.records);
    final existing = updatedRecords[level.id];
    if (existing == null) {
      updatedRecords[level.id] = LevelRecord(
        bestMoves: safeMoves,
        facets: earnedFacets,
      );
    } else {
      updatedRecords[level.id] = LevelRecord(
        bestMoves: safeMoves < existing.bestMoves ? safeMoves : existing.bestMoves,
        facets: earnedFacets > existing.facets ? earnedFacets : existing.facets,
      );
    }

    final updatedDaily = Set<String>.from(_state.dailySolvedDates);
    if (level.isDaily) {
      final datePart = level.id.replaceFirst('daily_', '');
      updatedDaily.add(datePart);
    }

    _state = _state.copyWith(
      records: updatedRecords,
      dailySolvedDates: updatedDaily,
    );
    notifyListeners();
    return _enqueueSave();
  }

  List<OpticPiece> get loomPieces =>
      _state.savedLoomPieces ?? LoomPresets.all.first.pieces;

  Future<void> saveLoomPieces(List<OpticPiece> pieces) {
    _state = _state.copyWith(savedLoomPieces: List<OpticPiece>.from(pieces));
    notifyListeners();
    return _enqueueSave();
  }

  Future<void> updatePreferences(AppPreferences prefs) async {
    _state = _state.copyWith(preferences: prefs);
    await _sound.setMuted(!prefs.soundEnabled);
    if (!prefs.soundEnabled) cancelPendingAudio();
    notifyListeners();
    await _enqueueSave();
  }

  Future<void> resetProgress() {
    cancelPendingAudio();
    _state = PersistedAppState(preferences: _state.preferences);
    notifyListeners();
    return _enqueueSave();
  }

  /// Serializes persistence writes so rapid interactions never race out of order.
  Future<void> _enqueueSave() {
    final snapshot = _state;
    _saveQueue = _saveQueue
        .then((_) => _repository.save(snapshot))
        .catchError((_) => false);
    return _saveQueue;
  }

  void playDetent({double pan = 0.0}) {
    if (_state.preferences.soundEnabled) {
      unawaited(_sound.playNote(freqHz: 1180, velocity: 0.42, timbre: 0, pan: pan));
    }
    if (_state.preferences.hapticsEnabled) {
      unawaited(_haptics.trigger(HapticKind.detent));
    }
  }

  void playSnap({double pan = 0.0}) {
    if (_state.preferences.soundEnabled) {
      unawaited(_sound.playNote(freqHz: 860, velocity: 0.55, timbre: 0, pan: pan));
    }
    if (_state.preferences.hapticsEnabled) {
      unawaited(_haptics.trigger(HapticKind.snap));
    }
  }

  void playCrystalAwaken(double freqHz, {double pan = 0.0}) {
    if (_state.preferences.soundEnabled) {
      unawaited(_sound.playNote(freqHz: freqHz, velocity: 0.78, timbre: 1, pan: pan));
    }
    if (_state.preferences.hapticsEnabled) {
      unawaited(_haptics.trigger(HapticKind.crystal));
    }
  }

  void playVictoryChord() {
    cancelPendingAudio();
    if (_state.preferences.soundEnabled) {
      const chord = [523.25, 659.25, 783.99, 1174.66];
      const pans = [-0.45, -0.15, 0.15, 0.45];
      for (var i = 0; i < chord.length; i++) {
        final freq = chord[i];
        final pan = pans[i];
        if (i == 0) {
          unawaited(_sound.playNote(freqHz: freq, velocity: 0.72, timbre: 2, pan: pan));
        } else {
          final timer = Timer(Duration(milliseconds: i * 65), () {
            if (_state.preferences.soundEnabled) {
              unawaited(_sound.playNote(freqHz: freq, velocity: 0.72, timbre: 2, pan: pan));
            }
          });
          _chordTimers.add(timer);
        }
      }
    }
    if (_state.preferences.hapticsEnabled) {
      unawaited(_haptics.trigger(HapticKind.victory));
    }
  }

  void cancelPendingAudio() {
    for (final timer in _chordTimers) {
      timer.cancel();
    }
    _chordTimers.clear();
  }

  void onAppPaused() {
    cancelPendingAudio();
    unawaited(_sound.pause());
  }

  void onAppResumed() {
    if (_state.preferences.soundEnabled) {
      unawaited(_sound.resume());
    }
  }

  @override
  void dispose() {
    cancelPendingAudio();
    super.dispose();
  }
}
