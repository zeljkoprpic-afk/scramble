import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:scramble/game/game_config.dart';
import 'package:scramble/game/game_models.dart';
import 'package:scramble/game/stage_generator.dart';

void main() {
  const generator = StageGenerator();

  test('ima točno 6 faza u očekivanom redoslijedu', () {
    expect(StageGenerator.stageCount, 6);
    expect(StageGenerator.stageCount, StageKind.values.length);
    final kinds = [for (var i = 0; i < 6; i++) generator.build(i).kind];
    expect(kinds, [
      StageKind.openA,
      StageKind.openB,
      StageKind.caveA,
      StageKind.caveB,
      StageKind.baseA,
      StageKind.baseB,
    ]);
    expect(generator.build(6).kind, StageKind.openA);
  });

  test('generator je deterministički', () {
    for (var i = 0; i < 6; i++) {
      final a = generator.build(i, loop: 2);
      final b = const StageGenerator().build(i, loop: 2);
      expect(a.length, b.length);
      expect(a.samples.length, b.samples.length);
      for (var j = 0; j < a.samples.length; j += 17) {
        expect(a.samples[j].top, b.samples[j].top);
        expect(a.samples[j].bottom, b.samples[j].bottom);
      }
      expect(
        a.targets.map((t) => '${t.kind}:${t.worldX}').toList(),
        b.targets.map((t) => '${t.kind}:${t.worldX}').toList(),
      );
      expect(
        a.spawns.map((s) => '${s.kind}:${s.worldX}:${s.count}').toList(),
        b.spawns.map((s) => '${s.kind}:${s.worldX}:${s.count}').toList(),
      );
    }
  });

  test('duljine faza i uzorci terena pokrivaju cijelu fazu', () {
    for (var i = 0; i < 6; i++) {
      final stage = generator.build(i);
      expect(stage.length, inInclusiveRange(3000, 3300));
      expect(stage.samples.first.x, 0);
      expect(stage.samples[1].x - stage.samples.first.x, StageGenerator.step);
      final lastX = stage.samples.last.x;
      expect(
        lastX,
        greaterThanOrEqualTo(stage.length + GameConfig.width + 150),
      );
      // Izvan granica se vrijednosti zadržavaju na rubu.
      expect(stage.bottomAt(-50), stage.bottomAt(0));
      expect(stage.bottomAt(stage.length + 5000), stage.bottomAt(lastX));
    }
  });

  test('otvorene faze nemaju strop, a špilje imaju prohodan tunel', () {
    for (final kind in StageKind.values) {
      final stage = generator.build(StageKind.values.indexOf(kind));
      var maxTop = 0.0;
      var minGap = double.infinity;
      for (var x = 0.0; x <= stage.length; x += 24) {
        final top = stage.topAt(x);
        final bottom = stage.bottomAt(x);
        maxTop = max(maxTop, top);
        minGap = min(minGap, bottom - top);
        expect(top, greaterThanOrEqualTo(0));
        expect(bottom, lessThanOrEqualTo(GameConfig.height));
      }
      if (kind.isCave) {
        // Strop se na ulazu i izlazu glatko stapa s otvorenim nebom.
        expect(stage.topAt(0), closeTo(0, 0.05));
        expect(stage.topAt(stage.length), closeTo(0, 0.05));
        expect(maxTop, greaterThan(30));
        expect(minGap, greaterThanOrEqualTo(200));
      } else if (kind.isBase) {
        // Baze imaju visoke ciglene kolone (skyline).
        expect(maxTop, 0);
        expect(minGap, greaterThanOrEqualTo(200));
      } else {
        expect(maxTop, 0);
        expect(minGap, greaterThanOrEqualTo(360));
      }
    }
  });

  test('gorivo je zajamčeno u svakoj fazi', () {
    for (var i = 0; i < 6; i++) {
      for (final loop in [1, 2, 4]) {
        final stage = generator.build(i, loop: loop);
        final fuelX = [
          for (final target in stage.targets)
            if (target.kind == GroundTargetKind.fuel) target.worldX,
        ];
        expect(fuelX, isNotEmpty, reason: 'faza $i, krug $loop');
        for (var j = 1; j < fuelX.length; j++) {
          // Najviše dva slota bez spremnika goriva između dva spremnika.
          expect(
            fuelX[j] - fuelX[j - 1],
            lessThanOrEqualTo(3 * 540 + 1),
            reason: 'faza $i, krug $loop',
          );
        }
        // Prvi spremnik ne kasni više od tri slota od početka.
        expect(fuelX.first, lessThanOrEqualTo(1200 + 3 * 540));
      }
    }
  });

  test('ciljevi su unutar faze, raketa je samo u posljednjoj fazi', () {
    for (final kind in StageKind.values) {
      final stage = generator.build(StageKind.values.indexOf(kind));
      expect(stage.targets, isNotEmpty);
      for (final target in stage.targets) {
        expect(target.worldX, greaterThanOrEqualTo(1000));
        expect(target.worldX, lessThanOrEqualTo(stage.length));
      }
      final rockets = stage.targets
          .where((t) => t.kind == GroundTargetKind.rocket)
          .toList();
      if (kind == StageKind.baseB) {
        expect(rockets, hasLength(1));
        expect(rockets.single.worldX, stage.length - 110);
      } else {
        expect(rockets, isEmpty);
      }
    }
  });

  test('spawnovi su sortirani, unutar faze i gušći u višim krugovima', () {
    for (var i = 0; i < 6; i++) {
      final stage = generator.build(i);
      expect(stage.spawns, isNotEmpty);
      for (var j = 0; j < stage.spawns.length; j++) {
        final spawn = stage.spawns[j];
        expect(spawn.worldX, greaterThanOrEqualTo(800));
        expect(spawn.worldX, lessThan(stage.length - 219));
        expect(spawn.count, inInclusiveRange(1, 5));
        if (j > 0) {
          expect(
            spawn.worldX,
            greaterThanOrEqualTo(stage.spawns[j - 1].worldX),
          );
        }
      }
      final easy = generator.build(i, loop: 1);
      final hard = generator.build(i, loop: 3);
      expect(hard.spawns.length, greaterThanOrEqualTo(easy.spawns.length));
    }
  });

  test('šesta faza sadrži sve vrste zračnih napada', () {
    final stage = generator.build(5);
    final kinds = stage.spawns.map((s) => s.kind).toSet();
    expect(
      kinds,
      containsAll([
        SpawnKind.saucerWave,
        SpawnKind.homingMissile,
        SpawnKind.fireball,
      ]),
    );
    final open = generator.build(0);
    expect(open.spawns.map((s) => s.kind).toSet(), {SpawnKind.saucerWave});
  });
}
