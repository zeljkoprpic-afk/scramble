/// Završeni rezultat u povijesti (top 20).
class ScoreEntry {
  const ScoreEntry({
    required this.score,
    required this.date,
    this.stage = 0,
    this.loop = 0,
    this.runId = 0,
  });

  final int score;

  /// Faza (1–6) u kojoj je igra završila; `0` označava stariji zapis.
  final int stage;

  /// Krug (petlja) u kojem je igra završila; `0` označava stariji zapis.
  final int loop;

  /// Vrijeme postizanja; epoch (1970) označava nepoznat datum.
  final DateTime date;

  /// Identifikator partije; `0` označava stariji zapis ili migrirani rekord.
  /// Služi da višestruko spremanje iste partije (pauza, izlazak) ne stvori
  /// duplikate u povijesti.
  final int runId;

  bool get hasDate => date.millisecondsSinceEpoch > 0;
  bool get hasStage => stage > 0;

  Map<String, dynamic> toJson() => {
    'score': score,
    'stage': stage,
    'loop': loop,
    'date': date.toIso8601String(),
    'runId': runId,
  };

  /// Vraća `null` za neispravan zapis koji treba preskočiti.
  static ScoreEntry? tryParse(Map<String, dynamic> json) {
    final rawScore = json['score'];
    if (rawScore is! num || rawScore <= 0) return null;
    final rawStage = json['stage'];
    final rawLoop = json['loop'];
    final rawDate = json['date'];
    final rawRunId = json['runId'];
    final parsedDate = rawDate is String ? DateTime.tryParse(rawDate) : null;
    return ScoreEntry(
      score: rawScore.toInt(),
      stage: rawStage is num ? rawStage.toInt() : 0,
      loop: rawLoop is num ? rawLoop.toInt() : 0,
      date: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0),
      runId: rawRunId is num ? rawRunId.toInt() : 0,
    );
  }
}
