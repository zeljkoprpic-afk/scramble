import 'dart:ui' show Color;

import '../core/theme/app_theme.dart';

enum GamePhase { playing, paused, gameOver }

enum StageKind { openA, openB, caveA, caveB, baseA, baseB }

extension StageKindInfo on StageKind {
  String get title => switch (this) {
    StageKind.openA => 'OTVORENI TEREN',
    StageKind.openB => 'PLANINSKI KLANAC',
    StageKind.caveA => 'ŠPILJA',
    StageKind.caveB => 'DUBOKA ŠPILJA',
    StageKind.baseA => 'NEPRIJATELJSKA BAZA',
    StageKind.baseB => 'RAKETNA BAZA',
  };

  bool get isCave => this == StageKind.caveA || this == StageKind.caveB;
  bool get isBase => this == StageKind.baseA || this == StageKind.baseB;
}

/// Točka profila terena u world koordinatama faze.
///
/// [top] je visina stropa (0 za otvorene faze), [bottom] je linija tla.
class TerrainSample {
  const TerrainSample({
    required this.x,
    required this.top,
    required this.bottom,
  });

  final double x;
  final double top;
  final double bottom;
}

/// Vrsta kopnenog cilja.
enum GroundTargetKind { fuel, turret, rocket }

extension GroundTargetKindInfo on GroundTargetKind {
  double get width => switch (this) {
    GroundTargetKind.fuel => 46,
    GroundTargetKind.turret => 40,
    GroundTargetKind.rocket => 54,
  };

  double get height => switch (this) {
    GroundTargetKind.fuel => 32,
    GroundTargetKind.turret => 34,
    GroundTargetKind.rocket => 92,
  };

  int get maxHp => switch (this) {
    GroundTargetKind.fuel => 1,
    GroundTargetKind.turret => 1,
    GroundTargetKind.rocket => 4,
  };

  int get points => switch (this) {
    GroundTargetKind.fuel => 100,
    GroundTargetKind.turret => 80,
    GroundTargetKind.rocket => 1000,
  };

  Color get color => switch (this) {
    GroundTargetKind.fuel => AppColors.green,
    GroundTargetKind.turret => AppColors.red,
    GroundTargetKind.rocket => AppColors.violet,
  };
}

/// Opis cilja u podacima faze (bez ovisnosti o trenutnom skrolanju).
class GroundTargetSpec {
  const GroundTargetSpec({required this.kind, required this.worldX});

  final GroundTargetKind kind;
  final double worldX;
}

/// Živi kopneni cilj u igri. [worldX] je fiksan u world koordinatama faze,
/// a [y] je linija tla na koju je cilj postavljen.
class GroundTarget {
  GroundTarget({required this.kind, required this.worldX, required this.y})
    : hp = kind.maxHp;

  final GroundTargetKind kind;
  final double worldX;
  final double y;
  int hp;
  double cooldown = 0;
  double hitFlash = 0;
  bool alive = true;

  double get width => kind.width;
  double get height => kind.height;
  int get maxHp => kind.maxHp;
}

/// Vrsta zračnog događaja u fazi.
enum SpawnKind { saucerWave, homingMissile, fireball }

class SpawnSpec {
  const SpawnSpec({required this.worldX, required this.kind, this.count = 1});

  final double worldX;
  final SpawnKind kind;
  final int count;
}

/// Vrsta zračnog neprijatelja.
enum AirEnemyKind { saucer, missile, fireball }

extension AirEnemyKindInfo on AirEnemyKind {
  double get radius => switch (this) {
    AirEnemyKind.saucer => 15,
    AirEnemyKind.missile => 9,
    AirEnemyKind.fireball => 11,
  };

  int get points => switch (this) {
    AirEnemyKind.saucer => 40,
    AirEnemyKind.missile => 50,
    AirEnemyKind.fireball => 30,
  };

  Color get color => switch (this) {
    AirEnemyKind.saucer => AppColors.pink,
    AirEnemyKind.missile => AppColors.red,
    AirEnemyKind.fireball => AppColors.amber,
  };
}

/// Zračni neprijatelj u screen koordinatama.
///
/// - `saucer`: leti ulijevo brzinom [speed] (plus skrol) i njiše se oko
///   [baseY] amplitudom [amp] i frekvencijom [freq].
/// - `missile`: sam usmjerava brzinu prema igraču; [steer] je brzina
///   skretanja, [speed] ciljna brzina.
/// - `fireball`: balistička putanja s gravitacijom preko [vx] i [vy].
class AirEnemy {
  AirEnemy({
    required this.kind,
    required this.x,
    required this.y,
    this.baseY = 0,
    this.vx = 0,
    this.vy = 0,
    this.speed = 0,
    this.steer = 0,
    this.phase = 0,
    this.amp = 20,
    this.freq = 2.4,
  });

  final AirEnemyKind kind;
  double x;
  double y;
  double baseY;
  double vx;
  double vy;
  double speed;
  double steer;
  double phase;
  double amp;
  double freq;
  double age = 0;
  int hp = 1;
  bool alive = true;
  double hitFlash = 0;

  double get radius => kind.radius;
}

/// Izravni laserski projektil (kreće se udesno u screen koordinatama).
class Laser {
  Laser({required this.x, required this.y});

  double x;
  double y;
  bool alive = true;
}

/// Bomba koja leti naprijed u luku (zadržava brzinu broda, a gravitacija je
/// ubrzava prema tlu).
class Bomb {
  Bomb({required this.x, required this.y, required this.vx, required this.vy});

  double x;
  double y;
  double vx;
  double vy;
  bool alive = true;
}

class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
  }) : maxLife = life;

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  double size;
  final Color color;

  bool get alive => life > 0;
}

class FloatingText {
  FloatingText({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
  });

  double x;
  double y;
  final String text;
  final Color color;
  double life = 0.9;
  final double maxLife = 0.9;
}

class Star {
  Star({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.alpha,
    required this.layer,
  });

  double x;
  double y;
  final double speed;
  final double size;
  final double alpha;
  final int layer;
}
