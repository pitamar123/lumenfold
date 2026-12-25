import 'dart:convert';
import '../optics/optical_models.dart';
import '../platform/native_bridge.dart';

class LevelRecord {
  const LevelRecord({
    required this.bestMoves,
    required this.facets,
  });

  final int bestMoves;
  final int facets; // 1..3 mastery facets

  Map<String, dynamic> toJson() => {
        'bestMoves': bestMoves,
        'facets': facets,
      };

  static LevelRecord? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final m = raw['bestMoves'];
    final f = raw['facets'];
    if (m is! num || f is! num) return null;
    return LevelRecord(
      bestMoves: m.toInt().clamp(1, 999),
      facets: f.toInt().clamp(1, 3),
    );
  }
}

class AppPreferences {
  const AppPreferences({
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.spectralGlyphs = false,
    this.reducedMotion = false,
  });

  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool spectralGlyphs;
  final bool reducedMotion;

  AppPreferences copyWith({
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? spectralGlyphs,
    bool? reducedMotion,
  }) {
    return AppPreferences(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      spectralGlyphs: spectralGlyphs ?? this.spectralGlyphs,
      reducedMotion: reducedMotion ?? this.reducedMotion,
    );
  }

  Map<String, dynamic> toJson() => {
        'soundEnabled': soundEnabled,
        'hapticsEnabled': hapticsEnabled,
        'spectralGlyphs': spectralGlyphs,
        'reducedMotion': reducedMotion,
      };

  static AppPreferences fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return const AppPreferences();
    return AppPreferences(
      soundEnabled: raw['soundEnabled'] is bool ? raw['soundEnabled'] as bool : true,
      hapticsEnabled: raw['hapticsEnabled'] is bool ? raw['hapticsEnabled'] as bool : true,
      spectralGlyphs: raw['spectralGlyphs'] is bool ? raw['spectralGlyphs'] as bool : false,
      reducedMotion: raw['reducedMotion'] is bool ? raw['reducedMotion'] as bool : false,
    );
  }
}

class PersistedAppState {
  const PersistedAppState({
    this.records = const {},
    this.dailySolvedDates = const {},
    this.preferences = const AppPreferences(),
    this.savedLoomPieces,
  });

  static const int currentSchemaVersion = 1;

  final Map<String, LevelRecord> records;
  final Set<String> dailySolvedDates;
  final AppPreferences preferences;
  final List<OpticPiece>? savedLoomPieces;

  PersistedAppState copyWith({
    Map<String, LevelRecord>? records,
    Set<String>? dailySolvedDates,
    AppPreferences? preferences,
    List<OpticPiece>? savedLoomPieces,
    bool clearLoom = false,
  }) {
    return PersistedAppState(
      records: records ?? this.records,
      dailySolvedDates: dailySolvedDates ?? this.dailySolvedDates,
      preferences: preferences ?? this.preferences,
      savedLoomPieces: clearLoom ? null : (savedLoomPieces ?? this.savedLoomPieces),
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': currentSchemaVersion,
        'records': records.map((k, v) => MapEntry(k, v.toJson())),
        'dailySolvedDates': dailySolvedDates.toList()..sort(),
        'preferences': preferences.toJson(),
        if (savedLoomPieces != null)
          'savedLoomPieces': savedLoomPieces!.map((p) => p.toJson()).toList(),
      };

  static PersistedAppState fromJsonString(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return const PersistedAppState();
    }
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return const PersistedAppState();
      final version = decoded['schemaVersion'];
      if (version is! num ||
          version.toInt() < 1 ||
          version.toInt() > currentSchemaVersion) {
        return const PersistedAppState();
      }

      final parsedRecords = <String, LevelRecord>{};
      final rawRecords = decoded['records'];
      if (rawRecords is Map<String, dynamic>) {
        for (final entry in rawRecords.entries) {
          final rec = LevelRecord.fromJson(entry.value);
          if (rec != null) parsedRecords[entry.key] = rec;
        }
      }

      final parsedDaily = <String>{};
      final rawDaily = decoded['dailySolvedDates'];
      if (rawDaily is List) {
        for (final item in rawDaily) {
          if (item is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(item)) {
            parsedDaily.add(item);
          }
        }
      }

      List<OpticPiece>? parsedLoom;
      final rawLoom = decoded['savedLoomPieces'];
      if (rawLoom is List) {
        final list = <OpticPiece>[];
        for (final item in rawLoom) {
          if (item is Map<String, dynamic>) {
            final p = OpticPiece.fromJson(item);
            if (p != null) list.add(p);
          }
        }
        if (list.isNotEmpty) parsedLoom = list;
      }

      return PersistedAppState(
        records: parsedRecords,
        dailySolvedDates: parsedDaily,
        preferences: AppPreferences.fromJson(decoded['preferences']),
        savedLoomPieces: parsedLoom,
      );
    } catch (_) {
      // Corrupted JSON or unexpected structure degrades safely to clean defaults.
      return const PersistedAppState();
    }
  }
}

class AppRepository {
  AppRepository(this._store);

  static const String _stateKey = 'lumenfold_state_v1';
  final KeyValueStore _store;

  Future<PersistedAppState> load() async {
    final raw = await _store.getString(_stateKey);
    return PersistedAppState.fromJsonString(raw);
  }

  Future<bool> save(PersistedAppState state) async {
    final encoded = jsonEncode(state.toJson());
    return _store.putString(_stateKey, encoded);
  }

  Future<bool> clearAll() async {
    return _store.remove(_stateKey);
  }
}
