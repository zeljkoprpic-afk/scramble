import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'classic_painter.dart';
import 'game_config.dart';
import 'game_engine.dart';
import 'game_models.dart';
import 'stage_generator.dart';

/// Crta cijelu scenu u fiksnim logičkim koordinatama (960×540).
///
/// Ovisno o postavci [GameEngine.classicLook] bira neonski ili klasični
/// (arkadni) renderer.
class GamePainter extends CustomPainter {
  GamePainter(this.engine)
    : _classic = ClassicScenePainter(engine),
      super(repaint: engine);

  final GameEngine engine;
  final ClassicScenePainter _classic;

  static const _labelStyle = TextStyle(
    fontFamily: 'Rajdhani',
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.2,
    color: AppColors.muted,
  );
  static const _smallStyle = TextStyle(
    fontFamily: 'Rajdhani',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    color: AppColors.muted,
    fontFeatures: [ui.FontFeature.tabularFigures()],
  );
  static const _scoreStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 23,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.8,
    color: Colors.white,
    fontFeatures: [ui.FontFeature.tabularFigures()],
    shadows: [Shadow(color: AppColors.cyan, blurRadius: 14)],
  );
  static const _stageStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.8,
    color: AppColors.cyan,
    shadows: [Shadow(color: AppColors.cyan, blurRadius: 12)],
  );
  static const _stageTitleStyle = TextStyle(
    fontFamily: 'Rajdhani',
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.8,
    color: AppColors.muted,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / GameConfig.width;
    final sy = size.height / GameConfig.height;
    canvas.save();
    canvas.scale(sx, sy);

    if (engine.classicLook) {
      _classic.paint(canvas);
      canvas.restore();
      return;
    }

    _drawBackground(canvas);
    _drawNebula(canvas);
    _drawStars(canvas);

    canvas.save();
    if (engine.shake > 0) {
      final amplitude = engine.reducedEffects ? 0.4 : 1.0;
      final t = engine.time * 60;
      canvas.translate(
        math.sin(t * 1.7) * 6 * engine.shake * amplitude,
        math.cos(t * 2.3) * 5 * engine.shake * amplitude,
      );
    }
    _drawTerrain(canvas);
    _drawGroundTargets(canvas);
    _drawAirEnemies(canvas);
    _drawBombs(canvas);
    _drawLasers(canvas);
    _drawShip(canvas);
    _drawParticles(canvas);
    _drawFloatingTexts(canvas);
    canvas.restore();

    _drawHud(canvas);
    _drawStageProgress(canvas);
    _drawStageBanner(canvas);
    _drawLowFuelWarning(canvas);
    _drawVignette(canvas);

    if (engine.flash > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height),
        Paint()
          ..color = Colors.white.withValues(
            alpha: (engine.flash * 0.38).clamp(0.0, 0.5),
          ),
      );
    }

    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // Pozadina
  // ---------------------------------------------------------------------------

  void _drawBackground(Canvas canvas) {
    const rect = Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height);
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF060916), Color(0xFF0A1024), Color(0xFF04060D)],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);

    final kind = engine.stage.kind;
    final tint = kind.isCave
        ? AppColors.violet
        : (kind.isBase ? AppColors.amber : AppColors.cyan);
    final horizon = RadialGradient(
      center: const Alignment(0, 0.55),
      radius: 0.85,
      colors: [tint.withValues(alpha: 0.09), Colors.transparent],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = horizon);
  }

  void _drawNebula(Canvas canvas) {
    if (engine.reducedEffects) return;
    final blobs = [
      (0.18, 0.24, 0.34, AppColors.pink, 0.055),
      (0.84, 0.56, 0.38, AppColors.cyan, 0.050),
      (0.48, 0.40, 0.48, AppColors.violet, 0.045),
    ];
    for (var i = 0; i < blobs.length; i++) {
      final blob = blobs[i];
      final dx = math.sin(engine.time * 0.04 + i * 2.1) * 18;
      final dy = math.cos(engine.time * 0.03 + i * 1.4) * 14;
      final center = Offset(
        blob.$1 * GameConfig.width + dx,
        blob.$2 * GameConfig.height + dy,
      );
      final radius = GameConfig.width * blob.$3;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final shader = RadialGradient(
        colors: [
          blob.$4.withValues(alpha: blob.$5),
          blob.$4.withValues(alpha: 0),
        ],
      ).createShader(rect);
      canvas.drawCircle(center, radius, Paint()..shader = shader);
    }
  }

  void _drawStars(Canvas canvas) {
    for (final star in engine.stars) {
      final x = star.x;
      canvas.drawCircle(
        Offset(x, star.y),
        star.size,
        Paint()..color = Colors.white.withValues(alpha: star.alpha),
      );
      if (star.layer == 2 && !engine.reducedEffects) {
        final sparkle = Paint()
          ..color = AppColors.cyan.withValues(alpha: star.alpha * 0.7)
          ..strokeWidth = 0.8;
        canvas.drawLine(Offset(x - 2, star.y), Offset(x + 2, star.y), sparkle);
        canvas.drawLine(Offset(x, star.y - 2), Offset(x, star.y + 2), sparkle);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Teren
  // ---------------------------------------------------------------------------

  Color _terrainColor(StageKind kind) => switch (kind) {
    StageKind.openA => AppColors.cyan,
    StageKind.openB => AppColors.green,
    StageKind.caveA => AppColors.violet,
    StageKind.caveB => AppColors.pink,
    StageKind.baseA => AppColors.amber,
    StageKind.baseB => AppColors.red,
  };

  void _drawTerrain(Canvas canvas) {
    final stage = engine.stage;
    final samples = stage.samples;
    if (samples.length < 2) return;

    final scroll = engine.stageScroll;
    final step = stage.step;
    final from = ((scroll - step) / step).floor().clamp(0, samples.length - 2);
    final to = ((scroll + GameConfig.width + step) / step).ceil().clamp(
      from + 1,
      samples.length - 1,
    );
    final color = _terrainColor(stage.kind);
    const screen = Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height);

    // Pod / tlo
    final ground = Path()..moveTo(samples[from].x - scroll, GameConfig.height);
    for (var i = from; i <= to; i++) {
      ground.lineTo(samples[i].x - scroll, samples[i].bottom);
    }
    ground
      ..lineTo(samples[to].x - scroll, GameConfig.height)
      ..close();
    final groundShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        color.withValues(alpha: 0.20),
        const Color(0xFF081024),
        const Color(0xFF03050C),
      ],
      stops: const [0.58, 0.84, 1.0],
    ).createShader(screen);
    canvas.drawPath(ground, Paint()..shader = groundShader);

    final groundEdge = Path()
      ..moveTo(samples[from].x - scroll, samples[from].bottom);
    for (var i = from + 1; i <= to; i++) {
      groundEdge.lineTo(samples[i].x - scroll, samples[i].bottom);
    }
    _neonStroke(canvas, groundEdge, color, 2.2);

    // Kose crtice u tlu (tekstura stijene).
    final tickPaint = Paint()
      ..color = color.withValues(alpha: 0.26)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = from; i <= to; i += 2) {
      final x = samples[i].x - scroll;
      final y = samples[i].bottom;
      canvas.drawLine(Offset(x, y + 3), Offset(x - 7, y + 11), tickPaint);
    }

    // Ploče baze: okomiti šavovi na svakih 96 jedinica.
    if (stage.kind.isBase) {
      final seamPaint = Paint()
        ..color = color.withValues(alpha: 0.22)
        ..strokeWidth = 1.4;
      final startWorld = (scroll / 96).floor() * 96.0;
      for (
        var wx = startWorld;
        wx <= scroll + GameConfig.width + 96;
        wx += 96
      ) {
        if (wx < 0 || wx > stage.length + GameConfig.width) continue;
        final x = wx - scroll;
        final y = stage.bottomAt(wx);
        canvas.drawLine(Offset(x, y + 3), Offset(x, y + 24), seamPaint);
        canvas.drawLine(
          Offset(x - 5, y + 12),
          Offset(x + 5, y + 12),
          seamPaint,
        );
      }
    }

    // Strop špilje
    var hasCeiling = false;
    for (var i = from; i <= to; i++) {
      if (samples[i].top > 0.5) {
        hasCeiling = true;
        break;
      }
    }
    if (!hasCeiling) return;

    final ceiling = Path()
      ..moveTo(samples[from].x - scroll, 0)
      ..lineTo(samples[from].x - scroll, samples[from].top);
    for (var i = from + 1; i <= to; i++) {
      ceiling.lineTo(samples[i].x - scroll, samples[i].top);
    }
    ceiling
      ..lineTo(samples[to].x - scroll, 0)
      ..close();
    final ceilingShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [const Color(0xFF060812), color.withValues(alpha: 0.26)],
      stops: const [0.0, 0.25],
    ).createShader(screen);
    canvas.drawPath(ceiling, Paint()..shader = ceilingShader);

    final ceilingEdge = Path()
      ..moveTo(samples[from].x - scroll, samples[from].top);
    for (var i = from + 1; i <= to; i++) {
      ceilingEdge.lineTo(samples[i].x - scroll, samples[i].top);
    }
    _neonStroke(canvas, ceilingEdge, color, 2.2);

    for (var i = from; i <= to; i += 2) {
      final top = samples[i].top;
      if (top < 3) continue;
      final x = samples[i].x - scroll;
      canvas.drawLine(Offset(x, top - 3), Offset(x - 7, top - 11), tickPaint);
    }
  }

  void _neonStroke(Canvas canvas, Path path, Color color, double width) {
    if (!engine.reducedEffects) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 3.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: 0.16),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.42
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  // ---------------------------------------------------------------------------
  // Kopneni ciljevi
  // ---------------------------------------------------------------------------

  void _drawGroundTargets(Canvas canvas) {
    final scroll = engine.stageScroll;
    for (final target in engine.groundTargets) {
      if (!target.alive) continue;
      final cx = target.worldX - scroll;
      if (cx < -80 || cx > GameConfig.width + 80) continue;
      final color = target.hitFlash > 0 ? Colors.white : target.kind.color;
      switch (target.kind) {
        case GroundTargetKind.fuel:
          _drawFuelTank(canvas, cx, target.y, color);
        case GroundTargetKind.turret:
          _drawTurret(canvas, cx, target.y, color);
        case GroundTargetKind.rocket:
          _drawRocket(canvas, target, cx, color);
      }
    }
  }

  void _drawFuelTank(Canvas canvas, double cx, double groundY, Color color) {
    const w = 46.0;
    const h = 32.0;
    final top = groundY - h;
    final rect = Rect.fromLTWH(cx - w / 2, top, w, h);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(7));

    final halo = Paint()..color = color.withValues(alpha: 0.14);
    canvas.drawCircle(Offset(cx, groundY - 14), 30, halo);

    canvas.drawRRect(rrect, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = color,
    );

    // Rebra spremnika
    final rib = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(cx - 17, top + 6),
      Offset(cx - 17, groundY - 6),
      rib,
    );
    canvas.drawLine(
      Offset(cx + 17, top + 6),
      Offset(cx + 17, groundY - 6),
      rib,
    );

    // Munja
    final bolt = Path()
      ..moveTo(cx + 4, top + 5)
      ..lineTo(cx - 8, top + 16)
      ..lineTo(cx - 1, top + 16)
      ..lineTo(cx - 4, groundY - 5)
      ..lineTo(cx + 9, top + 14)
      ..lineTo(cx + 2, top + 14)
      ..close();
    canvas.drawPath(bolt, Paint()..color = color);
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.75),
    );
  }

  void _drawTurret(Canvas canvas, double cx, double groundY, Color color) {
    final pivot = Offset(cx, groundY - 16);

    // Cijev cilja brod.
    final angle = math.atan2(engine.shipY - pivot.dy, engine.shipX - pivot.dx);
    final tip = pivot + Offset(math.cos(angle), math.sin(angle)) * 27;
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = color
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Kupola
    final domeRect = Rect.fromCircle(
      center: Offset(cx, groundY - 12),
      radius: 15,
    );
    final dome = Path()
      ..arcTo(domeRect, math.pi, math.pi, false)
      ..close();
    canvas.drawPath(dome, Paint()..color = color.withValues(alpha: 0.24));
    canvas.drawPath(
      dome,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = color,
    );

    // Postolje
    final base = Path()
      ..moveTo(cx - 23, groundY + 1)
      ..lineTo(cx - 17, groundY - 12)
      ..lineTo(cx + 17, groundY - 12)
      ..lineTo(cx + 23, groundY + 1)
      ..close();
    canvas.drawPath(base, Paint()..color = color.withValues(alpha: 0.16));
    canvas.drawPath(
      base,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = color,
    );

    canvas.drawCircle(
      pivot,
      4.2,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  void _drawRocket(Canvas canvas, GroundTarget target, double cx, Color color) {
    final groundY = target.y;

    // Platforma
    final pad = Path()
      ..moveTo(cx - 30, groundY + 1)
      ..lineTo(cx - 22, groundY - 10)
      ..lineTo(cx + 22, groundY - 10)
      ..lineTo(cx + 30, groundY + 1)
      ..close();
    canvas.drawPath(pad, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawPath(
      pad,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );

    if (!engine.reducedEffects) {
      final pulse = 0.5 + 0.5 * math.sin(engine.time * 5);
      canvas.drawCircle(
        Offset(cx, groundY - 48),
        64,
        Paint()..color = color.withValues(alpha: 0.07 + 0.05 * pulse),
      );
    }

    // Tijelo rakete
    final body = Path()
      ..moveTo(cx - 11, groundY - 10)
      ..lineTo(cx - 11, groundY - 62)
      ..lineTo(cx, groundY - 92)
      ..lineTo(cx + 11, groundY - 62)
      ..lineTo(cx + 11, groundY - 10)
      ..close();
    final bodyShader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Colors.white.withValues(alpha: 0.9),
        color,
        const Color(0xFF4C1D95),
      ],
    ).createShader(Rect.fromLTWH(cx - 11, groundY - 92, 22, 82));
    canvas.drawPath(body, Paint()..color = color.withValues(alpha: 0.28));
    canvas.drawPath(body, Paint()..shader = bodyShader);
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.8),
    );

    // Krila
    final fins = Path()
      ..moveTo(cx - 11, groundY - 38)
      ..lineTo(cx - 25, groundY - 10)
      ..lineTo(cx - 11, groundY - 10)
      ..close()
      ..moveTo(cx + 11, groundY - 38)
      ..lineTo(cx + 25, groundY - 10)
      ..lineTo(cx + 11, groundY - 10)
      ..close();
    canvas.drawPath(fins, Paint()..color = color.withValues(alpha: 0.75));
    canvas.drawPath(
      fins,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.6),
    );

    // Prozor
    canvas.drawCircle(
      Offset(cx, groundY - 56),
      5.5,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      Offset(cx, groundY - 56),
      5.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = color,
    );

    // Plamen motora
    final flicker = 0.6 + 0.4 * math.sin(engine.time * 24);
    final flame = Path()
      ..moveTo(cx - 7, groundY - 10)
      ..lineTo(cx, groundY - 10 + 14 * flicker)
      ..lineTo(cx + 7, groundY - 10)
      ..close();
    canvas.drawPath(
      flame,
      Paint()..color = AppColors.amber.withValues(alpha: 0.85),
    );

    // Traka zdravlja iznad rakete
    final ratio = target.hp / target.maxHp;
    final barW = 46.0;
    final barRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - barW / 2, groundY - 112, barW, 6),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      barRect,
      Paint()..color = AppColors.surfaceHigh.withValues(alpha: 0.9),
    );
    if (ratio > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx - barW / 2 + 1,
            groundY - 111,
            (barW - 2) * ratio,
            4,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = color,
      );
    }
    canvas.drawRRect(
      barRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color.withValues(alpha: 0.7),
    );
  }

  // ---------------------------------------------------------------------------
  // Zračni neprijatelji
  // ---------------------------------------------------------------------------

  void _drawAirEnemies(Canvas canvas) {
    for (final enemy in engine.airEnemies) {
      final color = enemy.hitFlash > 0 ? Colors.white : enemy.kind.color;
      switch (enemy.kind) {
        case AirEnemyKind.saucer:
          _drawSaucer(canvas, enemy, color);
        case AirEnemyKind.missile:
          _drawMissile(canvas, enemy, color);
        case AirEnemyKind.fireball:
          _drawFireball(canvas, enemy, color);
      }
    }
  }

  void _drawSaucer(Canvas canvas, AirEnemy enemy, Color color) {
    canvas.save();
    canvas.translate(enemy.x, enemy.y);

    canvas.drawCircle(
      Offset.zero,
      30,
      Paint()..color = color.withValues(alpha: 0.10),
    );
    canvas.drawCircle(
      Offset.zero,
      20,
      Paint()..color = color.withValues(alpha: 0.14),
    );

    // Kupola
    final dome = Path()
      ..arcTo(const Rect.fromLTRB(-10, -15, 10, 5), math.pi, math.pi, false)
      ..close();
    canvas.drawPath(dome, Paint()..color = color.withValues(alpha: 0.55));
    canvas.drawPath(
      dome,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = Colors.white.withValues(alpha: 0.8),
    );

    // Tanjur
    final body = Rect.fromCenter(center: Offset.zero, width: 38, height: 11);
    final bodyRRect = RRect.fromRectAndRadius(body, const Radius.circular(5.5));
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.white, color, const Color(0xFFBE185D)],
    ).createShader(body);
    canvas.drawRRect(bodyRRect, Paint()..shader = shader);
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.75),
    );

    // Svjetla na rubu
    for (var i = -1; i <= 1; i++) {
      final on = ((engine.time * 6 + i).floor()).isEven;
      canvas.drawCircle(
        Offset(i * 11.0, 2.2),
        2.0,
        Paint()
          ..color = (on ? AppColors.amber : Colors.white).withValues(
            alpha: on ? 0.95 : 0.45,
          ),
      );
    }

    canvas.restore();
  }

  void _drawMissile(Canvas canvas, AirEnemy enemy, Color color) {
    canvas.save();
    canvas.translate(enemy.x, enemy.y);
    final angle = enemy.vx == 0 && enemy.vy == 0
        ? math.pi
        : math.atan2(enemy.vy, enemy.vx);
    canvas.rotate(angle);

    canvas.drawCircle(
      Offset.zero,
      19,
      Paint()..color = color.withValues(alpha: 0.12),
    );

    // Plamen repa
    final flicker = 0.7 + 0.3 * math.sin(engine.time * 28 + enemy.age * 9);
    final flame = Path()
      ..moveTo(-9, -3.5)
      ..lineTo(-9 - 16 * flicker, 0)
      ..lineTo(-9, 3.5)
      ..close();
    canvas.drawPath(
      flame,
      Paint()..color = AppColors.amber.withValues(alpha: 0.85),
    );

    // Tijelo projektila
    final body = Path()
      ..moveTo(15, 0)
      ..lineTo(2, -6)
      ..lineTo(-10, -5)
      ..lineTo(-7, 0)
      ..lineTo(-10, 5)
      ..lineTo(2, 6)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.8),
    );
    canvas.drawCircle(
      const Offset(4, 0),
      2.1,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );

    canvas.restore();
  }

  void _drawFireball(Canvas canvas, AirEnemy enemy, Color color) {
    final x = enemy.x;
    final y = enemy.y;
    final flicker = 0.85 + 0.15 * math.sin(engine.time * 22 + enemy.age * 7);

    if (!engine.reducedEffects) {
      canvas.drawCircle(
        Offset(x, y),
        22 * flicker,
        Paint()..color = AppColors.red.withValues(alpha: 0.14),
      );
      // Opojni rep
      for (var i = 1; i <= 3; i++) {
        canvas.drawCircle(
          Offset(x - enemy.vx * 0.018 * i, y - enemy.vy * 0.018 * i),
          (9 - i * 2.0) * flicker,
          Paint()..color = color.withValues(alpha: 0.32 - i * 0.08),
        );
      }
    }
    canvas.drawCircle(
      Offset(x, y),
      12 * flicker,
      Paint()..color = color.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      Offset(x, y),
      7,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  // ---------------------------------------------------------------------------
  // Projektili i brod
  // ---------------------------------------------------------------------------

  void _drawLasers(Canvas canvas) {
    for (final laser in engine.lasers) {
      final tail = Offset(laser.x - 30, laser.y);
      final head = Offset(laser.x, laser.y);
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..color = AppColors.cyan.withValues(alpha: 0.12)
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..color = AppColors.cyan.withValues(alpha: 0.38)
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(laser.x - 20, laser.y),
        head,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawBombs(Canvas canvas) {
    for (final bomb in engine.bombs) {
      final x = bomb.x;
      final y = bomb.y;
      canvas.drawLine(
        Offset(x - 5, y - 20),
        Offset(x, y - 3),
        Paint()
          ..color = AppColors.amber.withValues(alpha: 0.35)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(x, y),
        10,
        Paint()..color = AppColors.amber.withValues(alpha: 0.18),
      );
      canvas.drawCircle(Offset(x, y), 5.5, Paint()..color = AppColors.amber);
      canvas.drawCircle(
        Offset(x - 1.4, y - 1.4),
        2,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }
  }

  void _drawShip(Canvas canvas) {
    if (!engine.playerAlive) return;
    final x = engine.shipX;
    final y = engine.shipY;
    final blinking =
        engine.invulnerable > 0 && (engine.time * 12).floor().isEven;
    final alpha = blinking ? 0.32 : 1.0;

    if (!engine.reducedEffects) {
      canvas.drawCircle(
        Offset(x, y),
        40,
        Paint()..color = AppColors.cyan.withValues(alpha: 0.07 * alpha),
      );
      canvas.drawCircle(
        Offset(x, y),
        27,
        Paint()..color = AppColors.cyan.withValues(alpha: 0.12 * alpha),
      );
    }

    // Plamen motora iza krme
    final flameLength = 15 + math.sin(engine.time * 34) * 5;
    final outerFlame = Path()
      ..moveTo(x - 27, y - 5)
      ..lineTo(x - 27 - flameLength, y + math.sin(engine.time * 40) * 1.6)
      ..lineTo(x - 27, y + 5)
      ..close();
    canvas.drawPath(
      outerFlame,
      Paint()..color = AppColors.amber.withValues(alpha: 0.85 * alpha),
    );
    final innerFlame = Path()
      ..moveTo(x - 27, y - 2.6)
      ..lineTo(x - 27 - flameLength * 0.55, y)
      ..lineTo(x - 27, y + 2.6)
      ..close();
    canvas.drawPath(
      innerFlame,
      Paint()..color = Colors.white.withValues(alpha: 0.9 * alpha),
    );

    // Tijelo broda (nos prema desno)
    final ship = Path()
      ..moveTo(x + 30, y)
      ..lineTo(x + 14, y - 6)
      ..lineTo(x - 2, y - 7)
      ..lineTo(x - 13, y - 16)
      ..lineTo(x - 20, y - 8)
      ..lineTo(x - 28, y - 7)
      ..lineTo(x - 23, y)
      ..lineTo(x - 28, y + 7)
      ..lineTo(x - 18, y + 6)
      ..lineTo(x - 8, y + 11)
      ..lineTo(x + 8, y + 8)
      ..lineTo(x + 16, y + 4)
      ..close();
    final shader =
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, AppColors.cyan, const Color(0xFF0E7490)],
        ).createShader(
          Rect.fromCenter(center: Offset(x, y), width: 60, height: 32),
        );
    canvas.drawPath(
      ship,
      Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: alpha),
    );
    canvas.drawPath(
      ship,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.88 * alpha),
    );

    // Kokpit
    final cockpit = Path()
      ..moveTo(x + 15, y - 3)
      ..quadraticBezierTo(x + 8, y - 8.5, x + 1, y - 4)
      ..quadraticBezierTo(x + 8, y - 0.5, x + 15, y - 3)
      ..close();
    canvas.drawPath(
      cockpit,
      Paint()..color = Colors.white.withValues(alpha: 0.92 * alpha),
    );

    // Oznaka na repu
    canvas.drawLine(
      Offset(x - 13, y - 13),
      Offset(x - 19, y - 8),
      Paint()
        ..color = AppColors.pink.withValues(alpha: 0.9 * alpha)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    // Štit nakon oživljavanja
    if (engine.invulnerable > 0) {
      final pulse = 0.55 + 0.45 * math.sin(engine.time * 9);
      canvas.drawCircle(
        Offset(x, y),
        27,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.cyan.withValues(
            alpha: (0.25 + 0.3 * pulse) * (blinking ? 1.0 : 0.8),
          ),
      );
      canvas.drawCircle(
        Offset(x, y),
        31,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.14),
      );
    }
  }

  void _drawParticles(Canvas canvas) {
    for (final particle in engine.particles) {
      final alpha = (particle.life / particle.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(particle.x, particle.y),
        particle.size * (0.4 + alpha * 0.6),
        Paint()..color = particle.color.withValues(alpha: alpha),
      );
    }
  }

  void _drawFloatingTexts(Canvas canvas) {
    for (final text in engine.floatingTexts) {
      final alpha = (text.life / text.maxLife).clamp(0.0, 1.0);
      final style = TextStyle(
        fontFamily: 'Orbitron',
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
        color: text.color.withValues(alpha: alpha),
        shadows: engine.reducedEffects
            ? null
            : [
                Shadow(
                  color: text.color.withValues(alpha: alpha * 0.7),
                  blurRadius: 12,
                ),
              ],
      );
      _paintCenteredAt(canvas, text.text, text.x, text.y, style);
    }
  }

  // ---------------------------------------------------------------------------
  // HUD
  // ---------------------------------------------------------------------------

  void _drawHud(Canvas canvas) {
    const hudRect = Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.hudHeight);
    const shade = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xCC000000), Color(0x88000000), Color(0x00000000)],
    );
    canvas.drawRect(hudRect, Paint()..shader = shade.createShader(hudRect));

    // Lijevo: rezultat i rekord
    _paintText(canvas, 'REZULTAT', const Offset(22, 3), _labelStyle);
    _paintText(
      canvas,
      engine.score.toString().padLeft(6, '0'),
      const Offset(20, 15),
      _scoreStyle,
    );
    _paintText(
      canvas,
      'REKORD ${engine.highScore.toString().padLeft(6, '0')}',
      const Offset(176, 27),
      _smallStyle,
    );

    // Sredina: faza i krug
    _paintCentered(
      canvas,
      'FAZA ${engine.stageIndex + 1}/${StageGenerator.stageCount}  ·  '
      'KRUG ${engine.loop}',
      3,
      _stageStyle,
    );
    _paintCentered(canvas, engine.stageTitle, 23, _stageTitleStyle);

    // Desno: gorivo (desni rub je odmaknut od tipke za pauzu)
    const fuelLeft = 612.0;
    const fuelWidth = 116.0;
    const rightEdge = GameConfig.width - 68;

    final fuelRatio = (engine.fuel / GameConfig.maxFuel).clamp(0.0, 1.0);
    final low = fuelRatio <= 0.22;
    final blinkOn = (engine.time * 7).floor().isEven;
    final fuelColor = fuelRatio <= 0.22
        ? (blinkOn ? AppColors.red : AppColors.red.withValues(alpha: 0.4))
        : (fuelRatio <= 0.5 ? AppColors.amber : AppColors.green);

    _paintText(
      canvas,
      'GORIVO',
      const Offset(fuelLeft, 3),
      low ? _labelStyle.copyWith(color: AppColors.red) : _labelStyle,
    );
    _paintRight(
      canvas,
      '${(fuelRatio * 100).round()}%',
      fuelLeft + fuelWidth,
      3,
      _smallStyle,
    );
    final barRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(fuelLeft, 23, fuelWidth, 11),
      const Radius.circular(5.5),
    );
    canvas.drawRRect(
      barRect,
      Paint()..color = AppColors.surfaceHigh.withValues(alpha: 0.9),
    );
    if (fuelRatio > 0) {
      final fillWidth = math.max(3.0, (fuelWidth - 3) * fuelRatio);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(fuelLeft + 1.5, 24.5, fillWidth, 8),
          const Radius.circular(4),
        ),
        Paint()..color = fuelColor,
      );
    }
    canvas.drawRRect(
      barRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = fuelColor.withValues(alpha: 0.55),
    );

    // Životi
    _paintRight(canvas, 'ŽIVOTI', rightEdge, 3, _labelStyle);
    final shown = math.min(5, engine.lives);
    for (var i = 0; i < shown; i++) {
      _drawMiniShip(canvas, Offset(rightEdge - 10 - i * 24.0, 28));
    }
    if (engine.lives > 5) {
      _paintRight(
        canvas,
        '+${engine.lives - 5}',
        rightEdge - 5 * 24.0 - 2,
        21,
        _smallStyle.copyWith(color: AppColors.cyan),
      );
    }
  }

  void _drawMiniShip(Canvas canvas, Offset center) {
    final x = center.dx;
    final y = center.dy;
    final path = Path()
      ..moveTo(x + 11, y)
      ..lineTo(x - 9, y - 7)
      ..lineTo(x - 5, y)
      ..lineTo(x - 9, y + 7)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.cyan);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  void _drawStageProgress(Canvas canvas) {
    final progress = engine.stageProgress;
    const baseY = GameConfig.height - 4.0;
    canvas.drawRect(
      const Rect.fromLTWH(0, baseY, GameConfig.width, 4),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );
    if (progress <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, baseY, GameConfig.width * progress, 4),
      Paint()..color = AppColors.cyan.withValues(alpha: 0.3),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, baseY + 1.5, GameConfig.width * progress, 1.6),
      Paint()..color = AppColors.cyan,
    );
    canvas.drawCircle(
      Offset(GameConfig.width * progress, baseY + 2),
      2.6,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  void _drawStageBanner(Canvas canvas) {
    final alpha = engine.stageBannerAlpha.clamp(0.0, 1.0);
    if (alpha <= 0) return;

    final titleStyle = TextStyle(
      fontFamily: 'Orbitron',
      fontSize: 46,
      fontWeight: FontWeight.w800,
      letterSpacing: 7,
      color: AppColors.cyan.withValues(alpha: alpha),
      shadows: engine.reducedEffects
          ? null
          : [
              Shadow(
                color: AppColors.cyan.withValues(alpha: alpha * 0.8),
                blurRadius: 28,
              ),
            ],
    );
    _paintCentered(
      canvas,
      'FAZA ${engine.stageIndex + 1}/${StageGenerator.stageCount}',
      GameConfig.height * 0.32,
      titleStyle,
    );
    _paintCentered(
      canvas,
      engine.stageTitle,
      GameConfig.height * 0.32 + 62,
      TextStyle(
        fontFamily: 'Orbitron',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: 6,
        color: Colors.white.withValues(alpha: alpha * 0.92),
        shadows: engine.reducedEffects
            ? null
            : [
                Shadow(
                  color: AppColors.violet.withValues(alpha: alpha * 0.7),
                  blurRadius: 18,
                ),
              ],
      ),
    );
    if (engine.loop > 1) {
      _paintCentered(
        canvas,
        'KRUG ${engine.loop}',
        GameConfig.height * 0.32 + 94,
        TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 5,
          color: AppColors.muted.withValues(alpha: alpha),
        ),
      );
    }
  }

  void _drawLowFuelWarning(Canvas canvas) {
    if (!engine.lowFuel || !engine.playerAlive) return;
    if (engine.phase != GamePhase.playing) return;
    final pulse = 0.5 + 0.5 * math.sin(engine.time * 10);
    final alpha = 0.45 + 0.55 * pulse;
    _paintCentered(
      canvas,
      'NISKO GORIVO',
      GameConfig.height - 74,
      TextStyle(
        fontFamily: 'Orbitron',
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: 5,
        color: AppColors.red.withValues(alpha: alpha),
        shadows: engine.reducedEffects
            ? null
            : [
                Shadow(
                  color: AppColors.red.withValues(alpha: alpha * 0.7),
                  blurRadius: 14,
                ),
              ],
      ),
    );
  }

  void _drawVignette(Canvas canvas) {
    const rect = Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height);
    final shader = const RadialGradient(
      center: Alignment.center,
      radius: 1.05,
      colors: [Colors.transparent, Color(0x8C000000)],
      stops: [0.58, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  // ---------------------------------------------------------------------------
  // Pomoćne metode za tekst
  // ---------------------------------------------------------------------------

  void _paintText(
    Canvas canvas,
    String text,
    Offset position,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, position);
  }

  void _paintRight(
    Canvas canvas,
    String text,
    double right,
    double top,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(right - painter.width, top));
  }

  void _paintCentered(Canvas canvas, String text, double top, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(minWidth: GameConfig.width, maxWidth: GameConfig.width);
    painter.paint(canvas, Offset(0, top));
  }

  void _paintCenteredAt(
    Canvas canvas,
    String text,
    double centerX,
    double top,
    TextStyle style,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(centerX - painter.width / 2, top));
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) =>
      oldDelegate.engine != engine;
}
