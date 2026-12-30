import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:scramble/core/settings/app_settings.dart';
import 'package:scramble/core/storage/app_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('povijest čuva najviše 20 rezultata od najvećeg prema manjem', () async {
    final storage = AppStorage();
    final shuffled = [for (var i = 1; i <= 25; i++) i];
    shuffled.shuffle(Random(7));

    for (var i = 0; i < shuffled.length; i++) {
      final score = shuffled[i];
      await storage.recordScore(
        runId: i + 1,
        score: score,
        stage: 1 + (score % 6),
        loop: 1 + (score % 3),
        date: DateTime(2026, 1, 1, 0, i),
      );
    }

    final entries = await storage.loadScores();
    expect(entries, hasLength(AppStorage.maxScores));
    expect(entries.map((entry) => entry.score).toList(), [
      for (var score = 25; score > 5; score--) score,
    ]);
    expect(entries.first.stage, 1 + (25 % 6));
    expect(entries.first.loop, 1 + (25 % 3));
    expect(await storage.loadHighScore(), 25);
  });

  test('ponovni upis iste partije ažurira zapis bez duplikata', () async {
    final storage = AppStorage();

    await storage.recordScore(
      runId: 101,
      score: 300,
      stage: 1,
      loop: 1,
      date: DateTime(2026, 1, 1, 10),
    );
    await storage.recordScore(
      runId: 202,
      score: 500,
      stage: 2,
      loop: 1,
      date: DateTime(2026, 1, 2, 10),
    );
    await storage.recordScore(
      runId: 101,
      score: 800,
      stage: 4,
      loop: 2,
      date: DateTime(2026, 1, 3, 10),
    );
    // Isti rezultat, faza i krug ne stvaraju novi zapis.
    await storage.recordScore(runId: 101, score: 800, stage: 4, loop: 2);

    final entries = await storage.loadScores();
    expect(entries.map((entry) => entry.score).toList(), [800, 500]);
    expect(entries.first.stage, 4);
    expect(entries.first.loop, 2);
    expect(entries.first.runId, 101);
    expect(entries.first.date, DateTime(2026, 1, 1, 10));
    expect(await storage.loadHighScore(), 800);

    // Ista partija kasnije s većim rezultatom mijenja i fazu i krug.
    await storage.recordScore(runId: 101, score: 900, stage: 5, loop: 2);
    final updated = await storage.loadScores();
    expect(updated.map((entry) => entry.score).toList(), [900, 500]);
    expect(updated.first.stage, 5);
    expect(updated.first.loop, 2);
  });

  test('rezultat se trajno sprema i vidi iz nove instance', () async {
    final storage = AppStorage();

    await storage.recordScore(runId: 1, score: 0, stage: 1, loop: 1);
    await storage.recordScore(runId: 2, score: -50, stage: 1, loop: 1);
    expect(await storage.loadScores(), isEmpty);

    await storage.recordScore(runId: 3, score: 420, stage: 2, loop: 1);

    final reloaded = AppStorage();
    final entries = await reloaded.loadScores();
    expect(entries, hasLength(1));
    expect(entries.single.score, 420);
    expect(entries.single.stage, 2);
    expect(entries.single.loop, 1);
    expect(entries.single.runId, 3);
    expect(await reloaded.loadHighScore(), 420);
  });

  test(
    'kod istog rezultata veći krug, pa faza, pa noviji datum idu naprijed',
    () async {
      final storage = AppStorage();

      await storage.recordScore(
        runId: 1,
        score: 500,
        stage: 3,
        loop: 1,
        date: DateTime(2026, 1, 5),
      );
      await storage.recordScore(
        runId: 2,
        score: 500,
        stage: 2,
        loop: 2,
        date: DateTime(2026, 1, 1),
      );
      await storage.recordScore(
        runId: 3,
        score: 500,
        stage: 5,
        loop: 1,
        date: DateTime(2026, 1, 2),
      );
      await storage.recordScore(
        runId: 4,
        score: 500,
        stage: 5,
        loop: 1,
        date: DateTime(2026, 1, 3),
      );

      final entries = await storage.loadScores();
      expect(entries.map((entry) => entry.runId).toList(), [2, 4, 3, 1]);
    },
  );

  test('stariji pojedinačni rekord migrira u povijest', () async {
    SharedPreferences.setMockInitialValues({AppStorage.highScoreKey: 1500});
    final storage = AppStorage();

    final entries = await storage.loadScores();
    expect(entries, hasLength(1));
    expect(entries.single.score, 1500);
    expect(entries.single.stage, 0);
    expect(entries.single.loop, 0);
    expect(entries.single.hasStage, isFalse);
    expect(entries.single.hasDate, isFalse);
    expect(await storage.loadHighScore(), 1500);

    final after = await storage.recordScore(
      runId: 5,
      score: 900,
      stage: 2,
      loop: 1,
      date: DateTime(2026, 2, 3),
    );
    expect(after.map((entry) => entry.score).toList(), [1500, 900]);
  });

  test('neispravan zapis u pohrani ne ruši povijest', () async {
    SharedPreferences.setMockInitialValues({
      AppStorage.scoresKey: 'nije-json',
      AppStorage.highScoreKey: 700,
    });
    final storage = AppStorage();

    expect((await storage.loadScores()).single.score, 700);

    final after = await storage.recordScore(
      runId: 9,
      score: 950,
      stage: 3,
      loop: 1,
      date: DateTime(2026, 2, 3),
    );
    expect(after.map((entry) => entry.score).toList(), [950, 700]);
  });

  test('zapis s neispravnim stavkama zadržava samo valjane', () async {
    SharedPreferences.setMockInitialValues({
      AppStorage.scoresKey: jsonEncode([
        {'score': 100, 'stage': 2, 'loop': 1, 'runId': 7},
        {'score': 'krivo'},
        {'score': 0, 'stage': 3, 'loop': 1},
        {'score': 300},
        null,
      ]),
    });
    final storage = AppStorage();

    final entries = await storage.loadScores();
    expect(entries.map((entry) => entry.score).toList(), [300, 100]);
    expect(entries.first.stage, 0);
    expect(entries.first.loop, 0);
    expect(entries.first.runId, 0);
    expect(entries.last.stage, 2);
    expect(entries.last.loop, 1);
    expect(entries.last.runId, 7);
  });

  test('postavke se spremaju i učitavaju', () async {
    final storage = AppStorage();
    final defaults = await storage.loadSettings();
    expect(defaults.sound, isTrue);
    expect(defaults.haptics, isTrue);
    expect(defaults.reducedEffects, isFalse);
    expect(defaults.classicLook, isTrue);

    await storage.saveSettings(
      const AppSettings(
        sound: false,
        haptics: false,
        reducedEffects: true,
        classicLook: false,
      ),
    );

    final reloaded = await AppStorage().loadSettings();
    expect(reloaded.sound, isFalse);
    expect(reloaded.haptics, isFalse);
    expect(reloaded.reducedEffects, isTrue);
    expect(reloaded.classicLook, isFalse);
  });

  test('neispravne postavke vraćaju zadane vrijednosti', () async {
    SharedPreferences.setMockInitialValues({
      AppStorage.settingsKey: 'nije-json',
    });
    final settings = await AppStorage().loadSettings();
    expect(settings.sound, isTrue);
    expect(settings.haptics, isTrue);
    expect(settings.reducedEffects, isFalse);
    expect(settings.classicLook, isTrue);
  });
}
