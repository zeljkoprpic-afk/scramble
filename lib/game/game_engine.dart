import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../core/settings/app_settings.dart';
import '../core/theme/app_theme.dart';
import 'game_config.dart';
import 'game_models.dart';
import 'stage_generator.dart';

/// Cijela logika igre, neovisna o widgetima.
///
/// [update] prima proteklo vrijeme u sekundama; testovi ga mogu zvati ručno.
/// Sve je u screen koordinatama (960×540), a svijet se pomiče skrolanjem
/// ([stageScroll]) kroz world koordinate faze.
class GameEngine extends ChangeNotifier {
  factory GameEngine({
    AppSettings settings = const AppSettings(),
    int highScore = 0,
    StageGenerator generator = const StageGenerator(),
    Random? random,
  }) => GameEngine._(settings, highScore, generator, random ?? Random(4242));

  GameEngine._(this._settings, this.highScore, this._generator, this._random) {
    _initStars();
    startNewGame();
  }

  final StageGenerator _generator;
  final Random _random;
  AppSettings _settings;
  int highScore;
  bool newRecord = false;

  GamePhase phase = GamePhase.playing;
  int score = 0;
  int lives = GameConfig.startLives;
  int stageIndex = 0;
  int loop = 1;
  late StageData stage;
  double stageScroll = 0;
  double travel = 0;
  double time = 0;
  double fuel = GameConfig.maxFuel;
  bool rocketDestroyed = false;

  /// Glavna raketa je uništena barem jednom u ovoj igri (zastavica na HUD-u).
  bool missionCompleted = false;

  // Brod
  double shipX = GameConfig.shipStartX;
  double shipY = GameConfig.shipStartY;
  double targetX = GameConfig.shipStartX;
  double targetY = GameConfig.shipStartY;
  bool playerAlive = true;
  double invulnerable = 0;
  double respawnTimer = 0;

  // Efekti
  double shake = 0;
  double flash = 0;
  double stageBanner = 0;

  // Entiteti
  final List<AirEnemy> airEnemies = [];
  final List<Laser> lasers = [];
  final List<Bomb> bombs = [];
  final List<GroundTarget> groundTargets = [];
  final List<Particle> particles = [];
  final List<FloatingText> floatingTexts = [];
  final List<Star> stars = [];

  /// Zvuk/vibraciju dodaje ekran preko ovih povratnih poziva.
  void Function()? onLaser;
  void Function()? onBomb;
  void Function()? onExplosion;
  void Function()? onPlayerHit;
  void Function()? onPickup;
  void Function()? onLowFuel;
  void Function()? onStageClear;
  void Function()? onRocket;
  void Function()? onExtraLife;
  void Function()? onGameOver;

  // Unos
  bool _firing = false;
  bool _bombing = false;
  double _keyX = 0;
  double _keyY = 0;
  double _fireCooldown = 0;
  double _bombCooldown = 0;
  int _spawnCursor = 0;
  double _lowFuelTimer = 0;
  int _nextExtraLife = GameConfig.extraLifeEvery;

  bool get reducedEffects => _settings.reducedEffects;

  /// Uključen klasični (arkadni) izgled — vidi `ClassicScenePainter`.
  bool get classicLook => _settings.classicLook;

  /// Brzina skrolanja svijeta u jedinicama po sekundi.
  double get scrollSpeed =>
      GameConfig.baseScrollSpeed + (loop - 1) * GameConfig.scrollSpeedPerLoop;

  double get stageProgress =>
      stage.length <= 0 ? 0 : (stageScroll / stage.length).clamp(0.0, 1.0);

  bool get lowFuel => fuel > 0 && fuel <= GameConfig.lowFuelThreshold;

  String get stageTitle => stage.title;

  /// Prozinost natpisa o početku faze (fade-in / fade-out).
  double get stageBannerAlpha {
    if (stageBanner <= 0) return 0;
    final shown = GameConfig.bannerDuration - stageBanner;
    final fadeIn = (shown / 0.35).clamp(0.0, 1.0);
    final fadeOut = (stageBanner / 0.5).clamp(0.0, 1.0);
    return min(fadeIn, fadeOut);
  }

  void applySettings(AppSettings settings) {
    _settings = settings;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Tijek igre
  // ---------------------------------------------------------------------------

  void startNewGame() {
    score = 0;
    lives = GameConfig.startLives;
    loop = 1;
    stageIndex = 0;
    phase = GamePhase.playing;
    time = 0;
    travel = 0;
    shake = 0;
    flash = 0;
    newRecord = false;
    rocketDestroyed = false;
    missionCompleted = false;
    _nextExtraLife = GameConfig.extraLifeEvery;
    _fireCooldown = 0;
    _bombCooldown = 0;
    _lowFuelTimer = 0;
    _firing = false;
    _bombing = false;
    _keyX = 0;
    _keyY = 0;
    fuel = GameConfig.maxFuel;
    playerAlive = true;
    invulnerable = 0;
    respawnTimer = 0;
    shipX = targetX = GameConfig.shipStartX;
    shipY = targetY = GameConfig.shipStartY;
    airEnemies.clear();
    lasers.clear();
    bombs.clear();
    particles.clear();
    floatingTexts.clear();
    _beginStage();
    notifyListeners();
  }

  void _beginStage() {
    stage = _generator.build(stageIndex, loop: loop);
    stageScroll = 0;
    _spawnCursor = 0;
    stageBanner = GameConfig.bannerDuration;
    rocketDestroyed = false;
    airEnemies.clear();
    lasers.clear();
    bombs.clear();
    groundTargets
      ..clear()
      ..addAll(
        stage.targets.map(
          (spec) => GroundTarget(
            kind: spec.kind,
            worldX: spec.worldX,
            y: stage.bottomAt(spec.worldX),
          ),
        ),
      );
    for (final target in groundTargets) {
      target.cooldown = target.kind == GroundTargetKind.turret
          ? 0.9 + _random.nextDouble() * 1.6
          : 0;
    }
    // Brod mora sigurno preživjeti promjenu terena između faza.
    targetY = _safeShipY(stageScroll + targetX);
    if (playerAlive) shipY = targetY;
  }

  void pause() {
    if (phase != GamePhase.playing) return;
    phase = GamePhase.paused;
    _releaseInputs();
    notifyListeners();
  }

  void resume() {
    if (phase != GamePhase.paused) return;
    phase = GamePhase.playing;
    notifyListeners();
  }

  void togglePause() {
    if (phase == GamePhase.playing) {
      pause();
    } else if (phase == GamePhase.paused) {
      resume();
    }
  }

  void _releaseInputs() {
    _firing = false;
    _bombing = false;
    _keyX = 0;
    _keyY = 0;
  }

  // ---------------------------------------------------------------------------
  // Unos
  // ---------------------------------------------------------------------------

  /// Smjer tipkovnice (dx, dy u -1..1).
  void setMoveVector(double dx, double dy) {
    _keyX = dx.clamp(-1.0, 1.0);
    _keyY = dy.clamp(-1.0, 1.0);
  }

  /// Povlačenje prsta/miša: pomiče brod za ([dx], [dy]) u logičkim jedinicama.
  void dragShip(double dx, double dy) {
    if (phase != GamePhase.playing || !playerAlive) return;
    targetX = (targetX + dx).clamp(GameConfig.shipMinX, GameConfig.shipMaxX);
    targetY = (targetY + dy).clamp(GameConfig.shipMinY, GameConfig.shipMaxY);
  }

  void fire() => _tryFire();

  void setFiring(bool value) {
    _firing = value;
    if (value) _tryFire();
  }

  void dropBomb() => _tryDropBomb();

  void setBombing(bool value) {
    _bombing = value;
    if (value) _tryDropBomb();
  }

  void _tryFire() {
    if (phase != GamePhase.playing || !playerAlive) return;
    if (_fireCooldown > 0 || lasers.length >= GameConfig.maxLasers) return;
    lasers.add(Laser(x: shipX + 28, y: shipY));
    _fireCooldown = GameConfig.laserCooldown;
    onLaser?.call();
  }

  void _tryDropBomb() {
    if (phase != GamePhase.playing || !playerAlive) return;
    if (_bombCooldown > 0 || bombs.length >= GameConfig.maxBombs) return;
    bombs.add(
      Bomb(
        x: shipX - 2,
        y: shipY + 12,
        vx: GameConfig.bombForwardSpeed,
        vy: GameConfig.bombInitialFallSpeed,
      ),
    );
    _bombCooldown = GameConfig.bombCooldown;
    onBomb?.call();
  }

  // ---------------------------------------------------------------------------
  // Glavni update
  // ---------------------------------------------------------------------------

  void update(double dt) {
    if (phase != GamePhase.playing || dt <= 0) return;

    time += dt;
    travel += scrollSpeed * dt;
    stageScroll += scrollSpeed * dt;

    _fireCooldown = max(0, _fireCooldown - dt);
    _bombCooldown = max(0, _bombCooldown - dt);
    if (invulnerable > 0) invulnerable = max(0, invulnerable - dt);
    if (stageBanner > 0) stageBanner = max(0, stageBanner - dt);
    shake = shake > 0.002 ? max(0, shake - dt * 2.2) : 0;
    flash = flash > 0.002 ? max(0, flash - dt * 2.8) : 0;

    _updateStars(dt);

    if (!playerAlive) {
      respawnTimer -= dt;
      if (respawnTimer <= 0) _respawn();
    } else {
      _updateShip(dt);
    }

    _updateSpawning();
    _updateTargets(dt);
    _updateAirEnemies(dt);
    _updateWeapons(dt);
    _resolveCollisions();
    _updateParticles(dt);

    if (phase != GamePhase.playing) {
      notifyListeners();
      return;
    }

    if (playerAlive) {
      _updateFuel(dt);
      if (phase != GamePhase.playing) {
        notifyListeners();
        return;
      }
    }

    _checkStageProgress();
    notifyListeners();
  }

  void _updateStars(double dt) {
    for (final star in stars) {
      star.x -= (star.speed + scrollSpeed * (0.04 + star.layer * 0.09)) * dt;
      if (star.x < -4) star.x += GameConfig.width + 8;
    }
  }

  void _updateShip(double dt) {
    if (_keyX != 0 || _keyY != 0) {
      var vx = _keyX;
      var vy = _keyY;
      final mag = sqrt(vx * vx + vy * vy);
      if (mag > 1) {
        vx /= mag;
        vy /= mag;
      }
      targetX = (targetX + vx * GameConfig.shipSpeed * dt).clamp(
        GameConfig.shipMinX,
        GameConfig.shipMaxX,
      );
      targetY = (targetY + vy * GameConfig.shipSpeed * dt).clamp(
        GameConfig.shipMinY,
        GameConfig.shipMaxY,
      );
    }
    final k = 1 - exp(-22 * dt);
    shipX += (targetX - shipX) * k;
    shipY += (targetY - shipY) * k;

    if (_firing) _tryFire();
    if (_bombing) _tryDropBomb();
  }

  // ---------------------------------------------------------------------------
  // Spawnanje neprijatelja
  // ---------------------------------------------------------------------------

  void _updateSpawning() {
    while (_spawnCursor < stage.spawns.length) {
      final spec = stage.spawns[_spawnCursor];
      if (stageScroll < spec.worldX - GameConfig.width - 40) break;
      _spawnCursor++;
      _spawnGroup(spec);
    }
  }

  void _spawnGroup(SpawnSpec spec) {
    switch (spec.kind) {
      case SpawnKind.saucerWave:
        for (var i = 0; i < spec.count; i++) {
          final x = GameConfig.width + 40 + i * 72.0;
          final baseY = _pickSaucerY(x + 70);
          airEnemies.add(
            AirEnemy(
              kind: AirEnemyKind.saucer,
              x: x,
              y: baseY,
              baseY: baseY,
              speed: 42 + _random.nextDouble() * 34 + (loop - 1) * 5.0,
              phase: _random.nextDouble() * 2 * pi,
              amp: stage.kind.isCave
                  ? 12 + _random.nextDouble() * 6
                  : 18 + _random.nextDouble() * 16,
              freq: 2.0 + _random.nextDouble() * 1.3,
            ),
          );
        }
      case SpawnKind.homingMissile:
        for (var i = 0; i < spec.count; i++) {
          final x = GameConfig.width + 40 + i * 80.0;
          final y = 90 + _random.nextDouble() * 230;
          airEnemies.add(
            AirEnemy(
              kind: AirEnemyKind.missile,
              x: x,
              y: y,
              vx: -150,
              vy: 0,
              speed: 138 + loop * 8 + _random.nextDouble() * 18,
              steer: 1.15 + _random.nextDouble() * 0.3,
            ),
          );
        }
      case SpawnKind.fireball:
        for (var i = 0; i < spec.count; i++) {
          final x = GameConfig.width + 30 + i * 60.0;
          final floorY = stage.bottomAt(stageScroll + x);
          airEnemies.add(
            AirEnemy(
              kind: AirEnemyKind.fireball,
              x: x,
              y: floorY - 12,
              vx: -(scrollSpeed * 0.72),
              vy: -(170 + _random.nextDouble() * 45),
            ),
          );
        }
    }
  }

  double _pickSaucerY(double screenX) {
    final worldX = stageScroll + screenX + 40;
    final top = stage.topAt(worldX);
    final bottom = stage.bottomAt(worldX);
    final low = max(72.0, top + 56);
    final high = min(356.0, bottom - 92);
    if (high <= low) return ((top + bottom) / 2).clamp(72.0, 356.0);
    return low + _random.nextDouble() * (high - low);
  }

  // ---------------------------------------------------------------------------
  // Kopneni ciljevi
  // ---------------------------------------------------------------------------

  void _updateTargets(double dt) {
    for (final target in groundTargets) {
      if (!target.alive) continue;
      if (target.hitFlash > 0) target.hitFlash = max(0, target.hitFlash - dt);
      if (target.kind != GroundTargetKind.turret) continue;
      final screenX = target.worldX - stageScroll;
      if (screenX <= 20 || screenX >= GameConfig.width - 10) continue;
      target.cooldown -= dt;
      if (target.cooldown <= 0) {
        target.cooldown =
            max(1.15, 2.5 - (loop - 1) * 0.12 - stageIndex * 0.06) +
            _random.nextDouble() * 0.9;
        if (playerAlive) {
          airEnemies.add(
            AirEnemy(
              kind: AirEnemyKind.missile,
              x: screenX,
              y: target.y - target.height,
              vx: -70,
              vy: -160,
              speed: 145 + loop * 8,
              steer: 1.9,
            ),
          );
        }
      }
    }
    groundTargets.removeWhere(
      (target) => !target.alive || target.worldX - stageScroll < -120,
    );
  }

  // ---------------------------------------------------------------------------
  // Zračni neprijatelji
  // ---------------------------------------------------------------------------

  void _updateAirEnemies(double dt) {
    for (final enemy in airEnemies) {
      if (!enemy.alive) continue;
      enemy.age += dt;
      if (enemy.hitFlash > 0) {
        enemy.hitFlash = max(0, enemy.hitFlash - dt);
      }
      switch (enemy.kind) {
        case AirEnemyKind.saucer:
          enemy.x -= (scrollSpeed + enemy.speed) * dt;
          enemy.y =
              enemy.baseY +
              sin(enemy.age * enemy.freq + enemy.phase) * enemy.amp;
          if (enemy.x < -50) enemy.alive = false;
        case AirEnemyKind.missile:
          if (playerAlive) {
            final dx = shipX - enemy.x;
            final dy = shipY - enemy.y;
            final len = max(1.0, sqrt(dx * dx + dy * dy));
            final wantVx = dx / len * enemy.speed;
            final wantVy = dy / len * enemy.speed;
            final k = min(1.0, enemy.steer * dt);
            enemy.vx += (wantVx - enemy.vx) * k;
            enemy.vy += (wantVy - enemy.vy) * k;
          }
          enemy.x += enemy.vx * dt;
          enemy.y += enemy.vy * dt;
          if (enemy.age > 9 ||
              enemy.x < -50 ||
              enemy.x > GameConfig.width + 140 ||
              enemy.y < -60 ||
              enemy.y > GameConfig.height + 60) {
            enemy.alive = false;
          }
        case AirEnemyKind.fireball:
          enemy.vy += 250 * dt;
          enemy.x += enemy.vx * dt;
          enemy.y += enemy.vy * dt;
          final floor = stage.bottomAt(stageScroll + enemy.x) - 4;
          if (enemy.y >= floor || enemy.x < -40 || enemy.age > 5) {
            enemy.alive = false;
          }
      }
    }
    airEnemies.removeWhere((enemy) => !enemy.alive);
  }

  // ---------------------------------------------------------------------------
  // Projektili
  // ---------------------------------------------------------------------------

  void _updateWeapons(double dt) {
    for (final laser in lasers) {
      if (!laser.alive) continue;
      laser.x += GameConfig.laserSpeed * dt;
      if (laser.x > GameConfig.width + 24) {
        laser.alive = false;
        continue;
      }
      final wx = stageScroll + laser.x;
      final top = stage.topAt(wx);
      final bottom = stage.bottomAt(wx);
      if (laser.y >= bottom - 1 || (top > 0 && laser.y <= top + 1)) {
        laser.alive = false;
        _spawnSparks(laser.x, laser.y, AppColors.cyan, 4);
      }
    }
    lasers.removeWhere((laser) => !laser.alive);

    for (final bomb in bombs) {
      if (!bomb.alive) continue;
      // Naprijed u luku: stalna vodoravna brzina i gravitacijsko ubrzanje.
      bomb.vy += GameConfig.bombGravity * dt;
      bomb.x += bomb.vx * dt;
      bomb.y += bomb.vy * dt;
      if (bomb.x < -24 || bomb.x > GameConfig.width + 60) {
        bomb.alive = false;
        continue;
      }
      final wx = stageScroll + bomb.x;
      final top = stage.topAt(wx);
      final bottom = stage.bottomAt(wx);
      if (bomb.y >= bottom - 6) {
        bomb.alive = false;
        _explode(bomb.x, bottom - 6);
      } else if (top > 0 && bomb.y <= top + 4) {
        bomb.alive = false;
        _explode(bomb.x, top + 4);
      }
    }
    bombs.removeWhere((bomb) => !bomb.alive);
  }

  void _explode(double x, double y) {
    shake = min(1.0, shake + 0.45);
    _spawnExplosion(x, y, AppColors.amber, big: false);
    onExplosion?.call();

    for (final enemy in airEnemies) {
      if (!enemy.alive) continue;
      final dx = enemy.x - x;
      final dy = enemy.y - y;
      final reach = GameConfig.explosionRadius + enemy.radius;
      if (dx * dx + dy * dy <= reach * reach) {
        _damageAirEnemy(enemy);
      }
    }

    for (final target in groundTargets) {
      if (!target.alive) continue;
      final cx = target.worldX - stageScroll;
      final top = target.y - target.height;
      final horizontal = GameConfig.explosionRadius * 0.7 + target.width / 2;
      final vertical =
          y >= top - GameConfig.explosionRadius * 0.6 &&
          y <= target.y + GameConfig.explosionRadius;
      if ((cx - x).abs() <= horizontal && vertical) {
        _damageGroundTarget(target, 1);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Sudari
  // ---------------------------------------------------------------------------

  void _resolveCollisions() {
    if (playerAlive && invulnerable <= 0 && phase == GamePhase.playing) {
      _resolvePlayerCollisions();
    }
    _resolveLaserCollisions();
    _resolveBombCollisions();
  }

  void _resolvePlayerCollisions() {
    // Teren (tlo i strop špilje) — provjeri nos, sredinu i rep broda.
    for (final offset in const [-10.0, 0.0, 10.0]) {
      final wx = stageScroll + shipX + offset;
      final top = stage.topAt(wx);
      final bottom = stage.bottomAt(wx);
      if (shipY + 11 >= bottom || (top > 0 && shipY - 11 <= top + 1)) {
        _killPlayer();
        return;
      }
    }
    // Zračni neprijatelji
    for (final enemy in airEnemies) {
      if (!enemy.alive) continue;
      final dx = enemy.x - shipX;
      final dy = enemy.y - shipY;
      final reach = enemy.radius + GameConfig.shipRadius * 0.85;
      if (dx * dx + dy * dy <= reach * reach) {
        enemy.alive = false;
        _killPlayer();
        return;
      }
    }
    // Kopneni ciljevi
    for (final target in groundTargets) {
      if (!target.alive) continue;
      final cx = target.worldX - stageScroll;
      if ((cx - shipX).abs() <= target.width / 2 + 10 &&
          shipY + 10 >= target.y - target.height &&
          shipY - 10 <= target.y) {
        _killPlayer();
        return;
      }
    }
  }

  void _resolveLaserCollisions() {
    for (final laser in lasers) {
      if (!laser.alive) continue;
      for (final enemy in airEnemies) {
        if (!enemy.alive) continue;
        final dx = enemy.x - laser.x;
        final dy = enemy.y - laser.y;
        final reach = enemy.radius + 6;
        if (dx * dx + dy * dy <= reach * reach) {
          laser.alive = false;
          _damageAirEnemy(enemy);
          break;
        }
      }
      if (!laser.alive) continue;
      for (final target in groundTargets) {
        if (!target.alive) continue;
        final cx = target.worldX - stageScroll;
        if ((laser.x - cx).abs() <= target.width / 2 &&
            laser.y >= target.y - target.height &&
            laser.y <= target.y) {
          laser.alive = false;
          _damageGroundTarget(target, 1);
          break;
        }
      }
    }
  }

  void _resolveBombCollisions() {
    for (final bomb in bombs) {
      if (!bomb.alive) continue;
      for (final enemy in airEnemies) {
        if (!enemy.alive) continue;
        final dx = enemy.x - bomb.x;
        final dy = enemy.y - bomb.y;
        final reach = enemy.radius + 8;
        if (dx * dx + dy * dy <= reach * reach) {
          bomb.alive = false;
          _explode(bomb.x, bomb.y);
          break;
        }
      }
      if (!bomb.alive) continue;
      for (final target in groundTargets) {
        if (!target.alive) continue;
        final cx = target.worldX - stageScroll;
        if ((bomb.x - cx).abs() <= target.width / 2 + 6 &&
            bomb.y >= target.y - target.height - 6 &&
            bomb.y <= target.y + 6) {
          bomb.alive = false;
          _explode(bomb.x, bomb.y);
          break;
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Oštećenja, bodovi i smrt
  // ---------------------------------------------------------------------------

  void _damageAirEnemy(AirEnemy enemy) {
    if (!enemy.alive) return;
    enemy.hp -= 1;
    enemy.hitFlash = 0.12;
    if (enemy.hp > 0) return;
    enemy.alive = false;
    _addScore(enemy.kind.points);
    _addFloatingText(
      enemy.x,
      enemy.y - 18,
      '+${enemy.kind.points}',
      enemy.kind.color,
    );
    _spawnExplosion(
      enemy.x,
      enemy.y,
      enemy.kind.color,
      big: enemy.kind == AirEnemyKind.saucer,
    );
    shake = min(1.0, shake + 0.1);
    onExplosion?.call();
  }

  void _damageGroundTarget(GroundTarget target, int damage) {
    if (!target.alive) return;
    target.hp -= damage;
    target.hitFlash = 0.18;
    final cx = target.worldX - stageScroll;
    if (target.hp > 0) {
      _spawnSparks(cx, target.y - target.height / 2, AppColors.white, 6);
      onExplosion?.call();
      return;
    }
    target.alive = false;
    _addScore(target.kind.points);
    _addFloatingText(
      cx,
      target.y - target.height - 10,
      '+${target.kind.points}',
      target.kind.color,
    );
    switch (target.kind) {
      case GroundTargetKind.fuel:
        fuel = min(GameConfig.maxFuel, fuel + GameConfig.fuelPerTank);
        _addFloatingText(
          cx,
          target.y - target.height - 30,
          '+GORIVO',
          AppColors.green,
        );
        _spawnExplosion(cx, target.y - target.height / 2, AppColors.green);
        onPickup?.call();
        onExplosion?.call();
      case GroundTargetKind.turret:
        _spawnExplosion(cx, target.y - target.height / 2, AppColors.red);
        onExplosion?.call();
      case GroundTargetKind.rocket:
        rocketDestroyed = true;
        missionCompleted = true;
        flash = 1;
        shake = 1;
        _spawnExplosion(
          cx,
          target.y - target.height / 2,
          AppColors.violet,
          big: true,
          count: 46,
        );
        _spawnExplosion(
          cx,
          target.y - 14,
          AppColors.amber,
          big: true,
          count: 30,
        );
        onRocket?.call();
    }
  }

  void _addScore(int points) {
    if (points <= 0) return;
    score += points;
    if (score > highScore) {
      highScore = score;
      newRecord = true;
    }
    while (score >= _nextExtraLife) {
      _nextExtraLife += GameConfig.extraLifeEvery;
      lives++;
      _addFloatingText(shipX, shipY - 36, '+1 ŽIVOT', AppColors.green);
      onExtraLife?.call();
    }
  }

  void _killPlayer() {
    if (!playerAlive || invulnerable > 0 || phase != GamePhase.playing) return;
    playerAlive = false;
    lives--;
    shake = 1;
    flash = 0.85;
    _spawnExplosion(shipX, shipY, AppColors.cyan, big: true, count: 44);
    _spawnExplosion(shipX, shipY, AppColors.amber, big: true, count: 26);
    onPlayerHit?.call();
    if (lives <= 0) {
      lives = 0;
      phase = GamePhase.gameOver;
      onGameOver?.call();
    } else {
      respawnTimer = GameConfig.respawnDelay;
    }
  }

  void _respawn() {
    if (phase != GamePhase.playing) return;
    playerAlive = true;
    invulnerable = GameConfig.invulnerableTime;
    fuel = max(fuel, GameConfig.respawnFuel);
    targetX = GameConfig.shipStartX;
    shipX = targetX;
    targetY = _safeShipY(stageScroll + targetX);
    shipY = targetY;
    // Ukloni neprijatelje koji bi odmah udarili u brod nakon oživljavanja.
    for (final enemy in airEnemies) {
      if (enemy.alive &&
          (enemy.x - shipX).abs() < 190 &&
          (enemy.y - shipY).abs() < 190) {
        enemy.alive = false;
      }
    }
    airEnemies.removeWhere((enemy) => !enemy.alive);
    lasers.clear();
    bombs.clear();
  }

  double _safeShipY(double worldX) {
    final top = stage.topAt(worldX);
    final bottom = stage.bottomAt(worldX);
    final low = max(GameConfig.shipMinY, top + 38);
    final high = min(GameConfig.shipMaxY, bottom - 44);
    if (high <= low) {
      return ((top + bottom) / 2).clamp(
        GameConfig.shipMinY,
        GameConfig.shipMaxY,
      );
    }
    return ((top + bottom) / 2).clamp(low, high);
  }

  void _updateFuel(double dt) {
    final drain =
        GameConfig.fuelDrain + (loop - 1) * GameConfig.fuelDrainPerLoop;
    fuel = max(0.0, fuel - drain * dt);
    if (fuel > 0 && fuel <= GameConfig.lowFuelThreshold) {
      _lowFuelTimer -= dt;
      if (_lowFuelTimer <= 0) {
        _lowFuelTimer = GameConfig.lowFuelInterval;
        onLowFuel?.call();
      }
    } else {
      _lowFuelTimer = 0;
    }
    if (fuel <= 0) _killPlayer();
  }

  // ---------------------------------------------------------------------------
  // Prijelaz faza
  // ---------------------------------------------------------------------------

  void _checkStageProgress() {
    if (stageScroll < stage.length) return;
    _addScore(150 * loop);
    final wasFinal = stageIndex >= StageGenerator.stageCount - 1;
    onStageClear?.call();
    if (wasFinal) {
      _addScore(400 * loop);
      loop++;
      stageIndex = 0;
    } else {
      stageIndex++;
    }
    _beginStage();
  }

  // ---------------------------------------------------------------------------
  // Efekti
  // ---------------------------------------------------------------------------

  void _initStars() {
    stars.clear();
    for (var i = 0; i < 110; i++) {
      final layer = i % 3;
      stars.add(
        Star(
          x: _random.nextDouble() * GameConfig.width,
          y: _random.nextDouble() * GameConfig.height,
          speed: 6 + _random.nextDouble() * 10,
          size: 0.8 + layer * 0.75,
          alpha: 0.22 + layer * 0.22,
          layer: layer,
        ),
      );
    }
  }

  void _spawnExplosion(
    double x,
    double y,
    Color color, {
    bool big = false,
    int? count,
  }) {
    final base = count ?? (big ? 30 : 12);
    final n = reducedEffects ? max(3, base ~/ 3) : base;
    for (var i = 0; i < n; i++) {
      final angle = _random.nextDouble() * 2 * pi;
      final speed = (big ? 60 : 40) + _random.nextDouble() * (big ? 210 : 120);
      final life = 0.3 + _random.nextDouble() * (big ? 0.5 : 0.3);
      particles.add(
        Particle(
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed,
          life: life,
          size: 1.6 + _random.nextDouble() * (big ? 3.4 : 2.2),
          color: color,
        ),
      );
    }
    _trimParticles();
  }

  void _spawnSparks(double x, double y, Color color, int count) {
    final n = reducedEffects ? max(2, count ~/ 2) : count;
    for (var i = 0; i < n; i++) {
      final angle = pi + (_random.nextDouble() - 0.5) * 2.4;
      final speed = 50 + _random.nextDouble() * 130;
      particles.add(
        Particle(
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed,
          life: 0.16 + _random.nextDouble() * 0.18,
          size: 1.2 + _random.nextDouble() * 1.6,
          color: color,
        ),
      );
    }
    _trimParticles();
  }

  void _trimParticles() {
    if (particles.length > GameConfig.maxParticles) {
      particles.removeRange(0, particles.length - GameConfig.maxParticles);
    }
  }

  void _updateParticles(double dt) {
    for (final p in particles) {
      p.life -= dt;
      p.x += p.vx * dt - scrollSpeed * 0.5 * dt;
      p.y += p.vy * dt;
      p.vy += 140 * dt;
      final drag = 1 - min(1.0, 1.6 * dt);
      p.vx *= drag;
    }
    particles.removeWhere((p) => p.life <= 0);

    for (final text in floatingTexts) {
      text.life -= dt;
      text.y -= 30 * dt;
    }
    floatingTexts.removeWhere((text) => text.life <= 0);
  }

  void _addFloatingText(double x, double y, String text, Color color) {
    floatingTexts.add(FloatingText(x: x, y: y, text: text, color: color));
    if (floatingTexts.length > 24) floatingTexts.removeAt(0);
  }
}
