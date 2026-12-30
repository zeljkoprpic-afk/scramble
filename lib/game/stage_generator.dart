import 'dart:math';

import 'game_config.dart';
import 'game_models.dart';

/// Podaci jedne faze: profil terena, kopneni ciljevi i raspored zračnih
/// neprijatelja. Sve je deterministički generirano iz sjemena pa je ista
/// faza uvijek ista (pouzdani testovi i predvidivo igranje).
class StageData {
  StageData({
    required this.index,
    required this.loop,
    required this.kind,
    required this.length,
    required this.step,
    required this.samples,
    required this.targets,
    required this.spawns,
  });

  /// Indeks faze u krugu (0–5).
  final int index;

  /// Krug (petlja) igre; svaki novi krug je brži i gušći.
  final int loop;

  final StageKind kind;

  /// Duljina faze u world jedinicama.
  final double length;

  /// Razmak između uzoraka terena.
  final double step;

  final List<TerrainSample> samples;
  final List<GroundTargetSpec> targets;
  final List<SpawnSpec> spawns;

  String get title => kind.title;

  /// Visina stropa (0 kad stropa nema) na world poziciji [worldX].
  double topAt(double worldX) => _sample(worldX, (s) => s.top);

  /// Linija tla na world poziciji [worldX].
  double bottomAt(double worldX) => _sample(worldX, (s) => s.bottom);

  double _sample(double worldX, double Function(TerrainSample) pick) {
    if (samples.isEmpty) return GameConfig.height;
    final clamped = worldX.clamp(0.0, samples.last.x);
    final pos = clamped / step;
    final i = pos.floor().clamp(0, samples.length - 2);
    final a = pick(samples[i]);
    final b = pick(samples[i + 1]);
    final t = clamped - samples[i].x;
    return a + (b - a) * (t / step);
  }
}

/// Deterministički generator faza igre.
class StageGenerator {
  const StageGenerator({this.seed = 1981});

  final int seed;

  static const double step = 16;

  static int get stageCount => StageKind.values.length;

  StageData build(int stageIndex, {int loop = 1}) {
    final index = ((stageIndex % stageCount) + stageCount) % stageCount;
    final kind = StageKind.values[index];
    final safeLoop = max(1, loop);
    final rng = Random(seed + index * 7919 + safeLoop * 104729);
    final length = _lengthFor(kind);

    final p1 = rng.nextDouble() * 2 * pi;
    final p2 = rng.nextDouble() * 2 * pi;
    final p3 = rng.nextDouble() * 2 * pi;
    final p4 = rng.nextDouble() * 2 * pi;

    final total = length + GameConfig.width + 200;
    final count = (total / step).ceil() + 2;
    final samples = <TerrainSample>[];
    for (var i = 0; i < count; i++) {
      final x = i * step;
      final profile = _terrain(kind, x, length, p1, p2, p3, p4);
      samples.add(
        TerrainSample(x: x, top: profile.top, bottom: profile.bottom),
      );
    }

    final targets = _buildTargets(kind, length, safeLoop, rng);
    final spawns = _buildSpawns(kind, length, safeLoop, rng);

    return StageData(
      index: index,
      loop: safeLoop,
      kind: kind,
      length: length,
      step: step,
      samples: samples,
      targets: targets,
      spawns: spawns,
    );
  }

  double _lengthFor(StageKind kind) => switch (kind) {
    StageKind.openA => 3000,
    StageKind.openB => 3300,
    StageKind.caveA => 3200,
    StageKind.caveB => 3300,
    StageKind.baseA => 3000,
    StageKind.baseB => 3200,
  };

  ({double top, double bottom}) _terrain(
    StageKind kind,
    double x,
    double length,
    double p1,
    double p2,
    double p3,
    double p4,
  ) {
    switch (kind) {
      case StageKind.openA:
        return (
          top: 0,
          bottom: 466 + 26 * sin(x * 0.0042 + p1) + 13 * sin(x * 0.011 + p2),
        );
      case StageKind.openB:
        final hill =
            450 +
            38 * sin(x * 0.0036 + p1) +
            20 * sin(x * 0.0093 + p2) +
            9 * sin(x * 0.021 + p3);
        return (top: 0, bottom: hill.clamp(372.0, 508.0));
      case StageKind.caveA:
      case StageKind.caveB:
        final deep = kind == StageKind.caveB;
        final center =
            (deep ? 286.0 : 282.0) +
            (deep ? 20 : 22) * sin(x * (deep ? 0.0038 : 0.0031) + p1) +
            (deep ? 10 : 12) * sin(x * (deep ? 0.0091 : 0.0083) + p2);
        final half =
            (deep ? 126.0 : 134.0) +
            (deep ? 15 : 16) * sin(x * (deep ? 0.0053 : 0.0047) + p3) +
            (deep ? 7 : 8) * sin(x * (deep ? 0.013 : 0.012) + p4);
        var ceil = (center - half).clamp(
          deep ? 26.0 : 34.0,
          deep ? 136.0 : 120.0,
        );
        var floor = max(
          center + half,
          ceil + 220.0,
        ).clamp(408.0, deep ? 512.0 : 506.0);
        // Ulaz i izlaz iz špilje: strop se spušta iz otvorenog neba, a pod
        // prelazi u ravno tlo.
        final open = _edgeOpen(x, length, 520, 480);
        ceil *= open;
        floor = 478 + (floor - 478) * open;
        return (top: ceil, bottom: floor);
      case StageKind.baseA:
        return (
          top: 0,
          bottom: _baseColumnBottom(x, length, 48, 236, p1, p2, 1),
        );
      case StageKind.baseB:
        return (
          top: 0,
          bottom: _baseColumnBottom(x, length, 48, 250, p1, p2, 2),
        );
    }
  }

  /// Stepenaste kolone baze (skyline): visina je konstantna unutar svake
  /// kolone širine [module], pa teren izgleda kao originalne ciglene kule.
  double _baseColumnBottom(
    double x,
    double length,
    double module,
    double minBottom,
    double p1,
    double p2,
    int variant,
  ) {
    // Završna raketa u posljednjoj bazi stoji na niskom postolju.
    if (variant == 2 && x > length - 260) return 462 + 4 * sin(x * 0.006 + p1);
    final col = (x / module).floor();
    final raw =
        sin((col + variant) * 12.9898 + p1 * 31.7 + p2 * 7.3) * 43758.5453;
    final frac = raw - raw.floor();
    final level = (frac * 5).floor().clamp(0, 4).toDouble();
    final column = (minBottom + level * 36 + 4 * sin(col * 0.9 + p1)).clamp(
      minBottom,
      478.0,
    );
    // Ulaz u bazu: kolone postupno rastu iz niskog tla da brod ne naleti odmah.
    final t = (x / 700.0).clamp(0.0, 1.0);
    final ramp = t * t * (3 - 2 * t);
    return 470 + (column - 470) * ramp;
  }

  /// 0 na rubu faze, 1 u unutrašnjosti (glatki prijelaz ulaza/izlaza špilje).
  double _edgeOpen(double x, double length, double inLen, double outLen) {
    final enter = (x / inLen).clamp(0.0, 1.0);
    final exit = ((length - x) / outLen).clamp(0.0, 1.0);
    final t = min(enter, exit);
    return t * t * (3 - 2 * t);
  }

  List<GroundTargetSpec> _buildTargets(
    StageKind kind,
    double length,
    int loop,
    Random rng,
  ) {
    final targets = <GroundTargetSpec>[];
    final end = kind == StageKind.baseB ? length - 560 : length - 220;
    final turretBonus = min(0.12, (loop - 1) * 0.03);
    var x = 1040.0 + rng.nextDouble() * 140;
    var slotsSinceFuel = 0;

    while (x < end) {
      final roll = rng.nextDouble();
      GroundTargetKind? pick;
      switch (kind) {
        case StageKind.openA:
          pick = roll < 0.55
              ? GroundTargetKind.fuel
              : (roll < 0.78 ? GroundTargetKind.turret : null);
        case StageKind.openB:
          pick = roll < 0.45
              ? GroundTargetKind.fuel
              : (roll < 0.85 + turretBonus ? GroundTargetKind.turret : null);
        case StageKind.caveA:
          pick = roll < 0.55
              ? GroundTargetKind.fuel
              : (roll < 0.90 + turretBonus ? GroundTargetKind.turret : null);
        case StageKind.caveB:
          pick = roll < 0.42
              ? GroundTargetKind.fuel
              : (roll < 0.88 + turretBonus ? GroundTargetKind.turret : null);
        case StageKind.baseA:
          pick = roll < 0.38
              ? GroundTargetKind.fuel
              : (roll < 0.94 ? GroundTargetKind.turret : null);
        case StageKind.baseB:
          pick = roll < 0.38
              ? GroundTargetKind.fuel
              : (roll < 0.95 ? GroundTargetKind.turret : null);
      }
      // Nikad više od dva slota bez spremnika goriva — igra mora ostati
      // preživljiva bez obzira na sreću u generatoru.
      if (slotsSinceFuel >= 2) pick = GroundTargetKind.fuel;

      if (pick == null) {
        slotsSinceFuel++;
      } else {
        targets.add(GroundTargetSpec(kind: pick, worldX: x));
        slotsSinceFuel = pick == GroundTargetKind.fuel ? 0 : slotsSinceFuel + 1;
      }
      x += 380 + rng.nextDouble() * 120;
    }

    if (kind == StageKind.baseB) {
      // Završna raketa pred kraj šeste faze.
      targets.add(
        GroundTargetSpec(kind: GroundTargetKind.rocket, worldX: length - 110),
      );
    }
    return targets;
  }

  List<SpawnSpec> _buildSpawns(
    StageKind kind,
    double length,
    int loop,
    Random rng,
  ) {
    final spawns = <SpawnSpec>[];
    final pace = max(0.55, 1.0 - (loop - 1) * 0.09);
    final extra = min(3, (loop - 1) ~/ 2);

    void addWave(
      SpawnKind spawnKind,
      double first,
      double interval,
      int minCount,
      int maxCount,
    ) {
      var x = first;
      while (x < length - 220) {
        final count = minCount + rng.nextInt(maxCount - minCount + 1) + extra;
        spawns.add(
          SpawnSpec(worldX: x, kind: spawnKind, count: min(5, max(1, count))),
        );
        x += interval * pace * (0.85 + rng.nextDouble() * 0.3);
      }
    }

    switch (kind) {
      case StageKind.openA:
        addWave(SpawnKind.saucerWave, 900, 820, 1, 2);
      case StageKind.openB:
        addWave(SpawnKind.saucerWave, 900, 950, 1, 3);
        addWave(SpawnKind.homingMissile, 1350, 1500, 1, 1);
      case StageKind.caveA:
        addWave(SpawnKind.saucerWave, 1000, 1000, 1, 2);
      case StageKind.caveB:
        addWave(SpawnKind.saucerWave, 1100, 1200, 1, 2);
        addWave(SpawnKind.fireball, 980, 760, 1, 2);
      case StageKind.baseA:
        addWave(SpawnKind.saucerWave, 900, 950, 1, 3);
        addWave(SpawnKind.homingMissile, 1250, 1250, 1, 1);
      case StageKind.baseB:
        addWave(SpawnKind.saucerWave, 900, 900, 1, 2);
        addWave(SpawnKind.homingMissile, 1150, 1050, 1, 2);
        addWave(SpawnKind.fireball, 1400, 1300, 1, 1);
    }

    spawns.sort((a, b) => a.worldX.compareTo(b.worldX));
    return spawns;
  }
}
