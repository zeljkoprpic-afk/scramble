import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../settings/app_settings.dart';
import 'score_entry.dart';

/// Pohrana postavki, najboljeg rezultata i top 20 povijesti na uređaju.
class AppStorage {
  AppStorage({SharedPreferences? preferences})
    // ignore: prefer_initializing_formals
    : _preferences = preferences;

  static const String settingsKey = 'scramble.settings.v1';
  static const String highScoreKey = 'scramble.highScore.v1';
  static const String scoresKey = 'scramble.scores.v1';

  /// Koliko najboljih rezultata čuvamo u povijesti.
  static const int maxScores = 20;

  SharedPreferences? _preferences;

  /// Serijalizira dodavanje rezultata da se zapisi ne bi pregazili.
  Future<void> _scoreQueue = Future<void>.value();

  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  Future<AppSettings> loadSettings() async {
    try {
      final raw = (await _prefs).getString(settingsKey);
      if (raw == null) return const AppSettings();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
    } on Object {
      return const AppSettings();
    }
    return const AppSettings();
  }

  Future<void> saveSettings(AppSettings settings) async {
    try {
      await (await _prefs).setString(
        settingsKey,
        jsonEncode(settings.toJson()),
      );
    } on Object {
      // Pohrana nije kritična — postavke ostaju u memoriji do kraja sesije.
    }
  }

  /// Najbolji rezultat: veći od spremljenog rekorda i prvog u povijesti.
  Future<int> loadHighScore() async {
    try {
      final stored = (await _prefs).getInt(highScoreKey) ?? 0;
      final scores = await loadScores();
      final fromHistory = scores.isEmpty ? 0 : scores.first.score;
      return math.max(stored, fromHistory);
    } on Object {
      return 0;
    }
  }

  /// Vraća najboljih [maxScores] rezultata, sortirano od najvećeg.
  Future<List<ScoreEntry>> loadScores() async {
    await _scoreQueue.catchError((Object _) {});
    try {
      return await _readScores();
    } on Object {
      return const [];
    }
  }

  /// Upisuje rezultat partije [runId] u povijest, zadržava samo top
  /// [maxScores] i vraća novu listu. Ponovni upis iste partije ažurira
  /// postojeći zapis umjesto da stvori duplikat.
  Future<List<ScoreEntry>> recordScore({
    required int runId,
    required int score,
    required int stage,
    required int loop,
    DateTime? date,
  }) {
    final result = _scoreQueue.then(
      (_) => _recordScoreNow(
        runId: runId,
        score: score,
        stage: stage,
        loop: loop,
        date: date ?? DateTime.now(),
      ),
    );
    _scoreQueue = result.then<void>((_) {}, onError: (Object _) {});
    return result.catchError((Object _) => const <ScoreEntry>[]);
  }

  Future<List<ScoreEntry>> _recordScoreNow({
    required int runId,
    required int score,
    required int stage,
    required int loop,
    required DateTime date,
  }) async {
    if (score <= 0) return _readScores();
    final entries = [...await _readScores()];
    final existingIndex = runId == 0
        ? -1
        : entries.indexWhere((entry) => entry.runId == runId);
    if (existingIndex >= 0) {
      final existing = entries[existingIndex];
      if (existing.score == score &&
          existing.stage == stage &&
          existing.loop == loop) {
        return entries;
      }
      entries[existingIndex] = ScoreEntry(
        score: score,
        stage: stage,
        loop: loop,
        date: existing.date,
        runId: runId,
      );
    } else {
      entries.add(
        ScoreEntry(
          score: score,
          stage: stage,
          loop: loop,
          date: date,
          runId: runId,
        ),
      );
    }
    entries.sort(_compareScores);
    final top = entries.take(maxScores).toList(growable: false);
    final prefs = await _prefs;
    await prefs.setString(
      scoresKey,
      jsonEncode([for (final entry in top) entry.toJson()]),
    );
    final storedHigh = prefs.getInt(highScoreKey) ?? 0;
    final newHigh = top.isEmpty ? 0 : top.first.score;
    if (newHigh > storedHigh) {
      await prefs.setInt(highScoreKey, newHigh);
    }
    return top;
  }

  Future<List<ScoreEntry>> _readScores() async {
    final prefs = await _prefs;
    final raw = prefs.getString(scoresKey);
    if (raw != null) {
      Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        decoded = null;
      }
      if (decoded is List) {
        final entries = <ScoreEntry>[];
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final entry = ScoreEntry.tryParse(item);
            if (entry != null) entries.add(entry);
          }
        }
        entries.sort(_compareScores);
        return entries.take(maxScores).toList(growable: false);
      }
    }
    // Migracija: starije verzije čuvale su samo jedan najbolji rezultat.
    final legacy = prefs.getInt(highScoreKey) ?? 0;
    if (legacy > 0) {
      return [
        ScoreEntry(score: legacy, date: DateTime.fromMillisecondsSinceEpoch(0)),
      ];
    }
    return const [];
  }

  /// Veći rezultat ide naprijed; kod istog rezultata veći krug, pa veća faza,
  /// pa noviji datum.
  static int _compareScores(ScoreEntry a, ScoreEntry b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byLoop = b.loop.compareTo(a.loop);
    if (byLoop != 0) return byLoop;
    final byStage = b.stage.compareTo(a.stage);
    if (byStage != 0) return byStage;
    return b.date.compareTo(a.date);
  }
}
