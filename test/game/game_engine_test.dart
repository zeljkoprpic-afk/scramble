import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:scramble/core/settings/app_settings.dart';
import 'package:scramble/game/game_config.dart';
import 'package:scramble/game/game_engine.dart';
import 'package:scramble/game/game_models.dart';

void main() {
  GameEngine makeEngine({
    AppSettings settings = const AppSettings(),
    int highScore = 0,
  }) => GameEngine(settings: settings, highScore: highScore, random: Random(1));

  void step(GameEngine engine, double seconds, [double dt = 0.02]) {
    final steps = (seconds / dt).round();
    for (var i = 0; i < steps; i++) {
      engine.update(dt);
    }
  }

  void clearStage(GameEngine engine) {
    engine.stageScroll = engine.stage.length - 0.01;
    engine.update(0.1);
  }

  test('početno stanje nove igre', () {
    final engine = makeEngine();
    expect(engine.phase, GamePhase.playing);
    expect(engine.score, 0);
    expect(engine.lives, GameConfig.startLives);
    expect(engine.stageIndex, 0);
    expect(engine.loop, 1);
    expect(engine.fuel, GameConfig.maxFuel);
    expect(engine.playerAlive, isTrue);
    expect(engine.stage.kind, StageKind.openA);
    expect(engine.stageTitle, 'OTVORENI TEREN');
    expect(engine.scrollSpeed, GameConfig.baseScrollSpeed);
    expect(engine.stageBanner, greaterThan(0));
    expect(engine.stars, isNotEmpty);
    expect(engine.groundTargets, isNotEmpty);
    expect(engine.airEnemies, isEmpty);
    expect(engine.newRecord, isFalse);
  });

  test('klasični izgled se prenosi iz postavki', () {
    final engine = makeEngine(settings: const AppSettings(classicLook: true));
    expect(engine.classicLook, isTrue);

    engine.applySettings(const AppSettings());
    expect(engine.classicLook, isTrue);

    engine.applySettings(const AppSettings(classicLook: false));
    expect(engine.classicLook, isFalse);

    engine.applySettings(const AppSettings(classicLook: true));
    expect(engine.classicLook, isTrue);
  });

  test('svijet se skrola i gorivo se troši', () {
    final engine = makeEngine();
    engine.update(1);
    expect(engine.stageScroll, closeTo(120, 0.001));
    expect(engine.travel, closeTo(120, 0.001));
    expect(engine.fuel, closeTo(100 - 4.2, 0.001));
    expect(engine.stageProgress, closeTo(120 / engine.stage.length, 1e-9));
  });

  test('brod se pomiče povlačenjem i klampan je na granice', () {
    final engine = makeEngine();
    final startX = engine.targetX;
    final startY = engine.targetY;
    engine.dragShip(40, -30);
    expect(engine.targetX, startX + 40);
    expect(engine.targetY, startY - 30);
    step(engine, 0.5);
    expect(engine.shipX, closeTo(startX + 40, 0.5));
    expect(engine.shipY, closeTo(startY - 30, 0.5));

    engine.dragShip(5000, 5000);
    expect(engine.targetX, GameConfig.shipMaxX);
    expect(engine.targetY, GameConfig.shipMaxY);

    engine.dragShip(-9000, -9000);
    expect(engine.targetX, GameConfig.shipMinX);
    expect(engine.targetY, GameConfig.shipMinY);
  });

  test('tipkovnica pomiče brod jednoliko u svim smjerovima', () {
    final engine = makeEngine();
    final startX = engine.targetX;
    engine.setMoveVector(1, 0);
    step(engine, 0.5);
    expect(engine.targetX, closeTo(startX + GameConfig.shipSpeed * 0.5, 0.01));
    engine.setMoveVector(0, 0);

    // Dijagonala se normalizira na istu ukupnu brzinu.
    final beforeX = engine.targetX;
    final beforeY = engine.targetY;
    engine.setMoveVector(1, 1);
    step(engine, 0.2);
    final expected = GameConfig.shipSpeed * 0.2 / sqrt2;
    expect(engine.targetX - beforeX, closeTo(expected, 0.01));
    expect(engine.targetY - beforeY, closeTo(expected, 0.01));
  });

  test('laser puca naprijed uz cooldown i ograničen broj projektila', () {
    final engine = makeEngine();
    var shots = 0;
    engine.onLaser = () => shots++;
    engine.fire();
    engine.fire();
    expect(engine.lasers, hasLength(1));
    expect(shots, 1);
    final startX = engine.lasers.single.x;
    engine.update(0.1);
    expect(engine.lasers.single.x, closeTo(startX + 78, 0.01));

    // Cooldown još traje (0.16 s), pa drugi hitac ne prolazi.
    engine.fire();
    expect(engine.lasers, hasLength(1));
    engine.update(0.1);
    engine.fire();
    expect(engine.lasers, hasLength(2));
    engine.update(0.2);
    engine.fire();
    expect(engine.lasers, hasLength(3));
    engine.update(0.2);
    engine.fire();
    // Najviše 3 lasera istovremeno.
    expect(engine.lasers, hasLength(3));
    expect(shots, 3);
  });

  test('bomba leti naprijed u luku, ubrzava i eksplodira na tlu', () {
    final engine = makeEngine();
    var bombs = 0;
    var explosions = 0;
    engine.onBomb = () => bombs++;
    engine.onExplosion = () => explosions++;
    engine.dropBomb();
    engine.dropBomb();
    expect(engine.bombs, hasLength(1));
    expect(bombs, 1);

    final bomb = engine.bombs.single;
    final startX = bomb.x;
    final startY = bomb.y;
    const dt = 0.1;
    engine.update(dt);
    expect(bomb.x - startX, closeTo(GameConfig.bombForwardSpeed * dt, 0.01));
    expect(
      bomb.y - startY,
      closeTo(
        (GameConfig.bombInitialFallSpeed + GameConfig.bombGravity * dt) * dt,
        0.01,
      ),
    );
    final vyAfterStep = bomb.vy;
    expect(
      vyAfterStep,
      closeTo(
        GameConfig.bombInitialFallSpeed + GameConfig.bombGravity * dt,
        0.01,
      ),
    );

    step(engine, 2.0);
    expect(engine.bombs, isEmpty);
    expect(explosions, greaterThanOrEqualTo(1));
  });

  test('uništeni spremnik goriva nadopunjuje gorivo i daje bodove', () {
    final engine = makeEngine();
    engine.fuel = 50;
    engine.shipX = engine.targetX = 220;
    engine.shipY = engine.targetY = 200;
    var pickups = 0;
    engine.onPickup = () => pickups++;
    engine.groundTargets.add(
      GroundTarget(
        kind: GroundTargetKind.fuel,
        worldX: engine.stageScroll + 300,
        y: 216,
      ),
    );
    engine.fire();
    step(engine, 0.12);
    expect(pickups, 1);
    expect(engine.score, 100);
    expect(engine.fuel, closeTo(50 + 36 - 4.2 * 0.12, 0.1));
  });

  test('sudar s terenom košta život, respawn daje privremenu neranjivost', () {
    final engine = makeEngine();
    engine.shipY = 525;
    engine.targetY = 525;
    engine.update(0.02);
    expect(engine.lives, 2);
    expect(engine.playerAlive, isFalse);
    expect(engine.phase, GamePhase.playing);

    step(engine, 1.3);
    expect(engine.playerAlive, isTrue);
    expect(engine.invulnerable, greaterThan(0));
    final invulnerable = engine.invulnerable;

    // Dok štit traje, sudar ne odnosi život.
    engine.shipY = 525;
    engine.targetY = 525;
    engine.update(0.02);
    expect(engine.lives, 2);
    expect(engine.invulnerable, lessThan(invulnerable));

    engine.invulnerable = 0;
    engine.shipY = 525;
    engine.targetY = 525;
    engine.update(0.02);
    expect(engine.lives, 1);
    expect(engine.playerAlive, isFalse);
  });

  test('bez goriva gubiš život, a nisko gorivo upozorava', () {
    final engine = makeEngine();
    var lowFuelCalls = 0;
    engine.onLowFuel = () => lowFuelCalls++;
    engine.fuel = GameConfig.lowFuelThreshold + 0.1;
    engine.update(0.02);
    expect(lowFuelCalls, 0);
    engine.update(0.02);
    expect(lowFuelCalls, 1);
    expect(engine.lowFuel, isTrue);
    engine.update(0.2);
    expect(lowFuelCalls, 1);
    engine.update(0.4);
    expect(lowFuelCalls, 2);

    engine.fuel = 0.05;
    engine.update(0.02);
    expect(engine.fuel, 0);
    expect(engine.lives, GameConfig.startLives - 1);
    expect(engine.playerAlive, isFalse);
  });

  test('rekord i dodatni život svakih 10 000 bodova', () {
    final engine = makeEngine(highScore: 500);
    var extraLives = 0;
    engine.onExtraLife = () => extraLives++;
    engine.score = 9990;
    engine.airEnemies.add(
      AirEnemy(
        kind: AirEnemyKind.saucer,
        x: engine.shipX + 80,
        y: engine.shipY,
        baseY: engine.shipY,
        speed: 0,
        amp: 0,
      ),
    );
    engine.fire();
    step(engine, 0.12);
    expect(engine.score, 10030);
    expect(engine.lives, GameConfig.startLives + 1);
    expect(extraLives, 1);
    expect(engine.highScore, 10030);
    expect(engine.newRecord, isTrue);
    expect(engine.floatingTexts.any((t) => t.text == '+1 ŽIVOT'), isTrue);
  });

  test('svih 6 faza pa novi krug s većom brzinom', () {
    final engine = makeEngine();
    var clears = 0;
    engine.onStageClear = () => clears++;
    var expectedScore = 0;
    for (var stage = 0; stage < 6; stage++) {
      expect(engine.stageIndex, stage);
      expect(engine.loop, 1);
      clearStage(engine);
      expectedScore += 150;
      // Šesta faza je završila krug: bonus 150 + 400 i nova faza.
      if (stage == 5) expectedScore += 400;
      expect(engine.score, expectedScore);
      expect(clears, stage + 1);
    }
    expect(engine.loop, 2);
    expect(engine.stageIndex, 0);
    expect(engine.stage.kind, StageKind.openA);
    expect(engine.stageScroll, 0);
    expect(
      engine.scrollSpeed,
      GameConfig.baseScrollSpeed + GameConfig.scrollSpeedPerLoop,
    );
    expect(clears, 6);
    expect(engine.stageBanner, greaterThan(0));
  });

  test('raketa u posljednjoj fazi ima 4 pogotka i daje 1000 bodova', () {
    final engine = makeEngine();
    for (var i = 0; i < 5; i++) {
      clearStage(engine);
    }
    expect(engine.stageIndex, 5);
    expect(engine.stage.kind, StageKind.baseB);
    final rocket = engine.groundTargets.firstWhere(
      (t) => t.kind == GroundTargetKind.rocket,
    );
    expect(rocket.hp, 4);

    var rockets = 0;
    engine.onRocket = () => rockets++;
    engine.invulnerable = 100;
    engine.stageScroll = engine.stage.length - 520;
    engine.shipX = engine.targetX = 100;
    engine.shipY = engine.targetY = rocket.y - 46;
    final scoreBefore = engine.score;
    for (var i = 0; i < 120 && rocket.alive; i++) {
      engine.fire();
      engine.update(0.02);
    }
    expect(rocket.alive, isFalse);
    expect(engine.rocketDestroyed, isTrue);
    expect(rockets, 1);
    expect(engine.score, greaterThanOrEqualTo(scoreBefore + 1000));
    expect(engine.floatingTexts.any((t) => t.text == '+1000'), isTrue);
  });

  test('kad nestanu svi životi igra je završena i staje', () {
    final engine = makeEngine();
    var gameOvers = 0;
    engine.onGameOver = () => gameOvers++;
    engine.lives = 1;
    engine.fuel = 0.01;
    engine.update(0.02);
    expect(engine.phase, GamePhase.gameOver);
    expect(engine.lives, 0);
    expect(gameOvers, 1);

    final scroll = engine.stageScroll;
    engine.update(1.0);
    expect(engine.stageScroll, scroll);
    expect(engine.phase, GamePhase.gameOver);
  });

  test('pauza zaustavlja vrijeme, a nastavak ga vraća', () {
    final engine = makeEngine();
    engine.togglePause();
    expect(engine.phase, GamePhase.paused);
    final scroll = engine.stageScroll;
    final fuel = engine.fuel;
    engine.update(1.0);
    expect(engine.stageScroll, scroll);
    expect(engine.fuel, fuel);

    // Unos se ignorira dok je pauza.
    engine.fire();
    engine.dropBomb();
    engine.setFiring(true);
    engine.update(0.1);
    expect(engine.lasers, isEmpty);
    expect(engine.bombs, isEmpty);

    engine.togglePause();
    expect(engine.phase, GamePhase.playing);
    engine.update(0.5);
    expect(engine.stageScroll, greaterThan(scroll));
    expect(engine.fuel, lessThan(fuel));
  });

  test('smanjeni efekti stvaraju manje čestica', () {
    final normal = makeEngine();
    final reduced = makeEngine(
      settings: const AppSettings(reducedEffects: true),
    );
    normal.shipY = 525;
    normal.targetY = 525;
    reduced.shipY = 525;
    reduced.targetY = 525;
    normal.update(0.02);
    reduced.update(0.02);
    expect(normal.lives, 2);
    expect(reduced.lives, 2);
    expect(reduced.particles, isNotEmpty);
    expect(reduced.particles.length, lessThan(normal.particles.length));

    reduced.applySettings(const AppSettings());
    expect(reduced.reducedEffects, isFalse);
  });

  test('duga simulacija s paljbom i kretanjem radi bez grešaka', () {
    final engine = makeEngine();
    engine.setFiring(true);
    engine.setBombing(true);
    for (var i = 0; i < 3600 && engine.phase == GamePhase.playing; i++) {
      final t = i * 0.02;
      engine.dragShip(sin(t * 1.3) * 5, cos(t * 0.9) * 4);
      engine.update(0.02);
      expect(
        engine.shipX,
        inInclusiveRange(GameConfig.shipMinX, GameConfig.shipMaxX),
      );
      expect(
        engine.shipY,
        inInclusiveRange(GameConfig.shipMinY, GameConfig.shipMaxY),
      );
      expect(engine.score, greaterThanOrEqualTo(0));
      expect(engine.fuel, inInclusiveRange(0, GameConfig.maxFuel));
    }
    expect(engine.time, greaterThan(0));
  });
}
