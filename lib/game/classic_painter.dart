import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'game_config.dart';
import 'game_engine.dart';
import 'game_models.dart';
import 'stage_generator.dart';

/// Klasični (arkadni) renderer igre: piksel grafika na crnoj pozadini.
///
/// Crta istu scenu kao neonski renderer, ali bez gradijenata i neonskog sjaja —
/// u duhu originalnih arkadnih pucačina, s krupnim pikselima i CRT linijama.
/// Uključuje se postavkom `classicLook`. Koordinate su iste logičke (960×540)
/// i canvas je već skaliran u [GamePainter].
class ClassicScenePainter {
  ClassicScenePainter(this.engine);

  final GameEngine engine;

  // Paleta klasičnog arkadnog ekrana.
  static const Color _black = Color(0xFF000000);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _green = Color(0xFF4CE35C);
  static const Color _yellow = Color(0xFFFFD23F);
  static const Color _red = Color(0xFFFF4B4B);
  static const Color _cyan = Color(0xFF3FE8FF);
  static const Color _orange = Color(0xFFFF9A2E);
  static const Color _magenta = Color(0xFFFF5FD2);

  // ---------------------------------------------------------------------------
  // Piksel sprajtovi
  // ---------------------------------------------------------------------------

  /// Brod (nos prema desno): W = bijelo, C = cijan, R = crveni vrh krila.
  static const List<String> _shipSprite = [
    '....R.......',
    '..WWWW......',
    '.WWCCCWWWWW.',
    'WWCCCCCCWCCW',
    '.WWCCCWWWWW.',
    '..WWWW......',
    '....R.......',
  ];
  static const Map<String, Color> _shipPalette = {
    'W': _white,
    'C': _cyan,
    'R': _red,
  };

  /// Spremnik goriva: W = bijeli okvir, G = zeleno tijelo, Y = žuta munja.
  static const List<String> _fuelSprite = [
    '.WWWWWWWW.',
    'WGGGGGGGGW',
    'WGGGYYGGGW',
    'WGGYYYYGGW',
    'WGGGYYGGGW',
    'WGGGGGGGGW',
    '.WWWWWWWW.',
  ];
  static const Map<String, Color> _fuelPalette = {
    'W': _white,
    'G': _green,
    'Y': _yellow,
  };

  /// Top: W = bijeli rub, R = crvena kupola.
  static const List<String> _turretSprite = [
    '...RRR...',
    '..RRRRR..',
    '.RRWRWRR.',
    'RRRRRRRRR',
    'WWWWWWWWW',
    '.WWWWWWW.',
  ];
  static const Map<String, Color> _turretPalette = {'W': _white, 'R': _red};

  /// Raketa na kraju 6. faze: W = bijelo, R = crveno.
  static const List<String> _rocketSprite = [
    '....WW....',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    'W..WRRW..W',
    'WW.WRRW.WW',
    'WWWWRRWWWW',
    '.WWWRRWWW.',
    '..WWRRWW..',
    '...WRRW...',
    '....WW....',
  ];
  static const Map<String, Color> _rocketPalette = {'W': _white, 'R': _red};

  /// NLO tanjur: W = kupola, Y = žuti tanjur, R = crvena svjetla.
  static const List<String> _saucerSprite = [
    '....WWW....',
    '...WWWWW...',
    '.YYYYYYYYY.',
    'YYYYYYYYYYY',
    '.Y.R.Y.R.Y.',
  ];
  static const Map<String, Color> _saucerPalette = {
    'W': _white,
    'Y': _yellow,
    'R': _red,
  };

  /// Samonavodeća raketa: W = vrh i krila, R = crveno tijelo.
  static const List<String> _missileSprite = [
    '..WWWRRRW',
    'RRRRRRRRW',
    '..WWWRRRW',
  ];
  static const Map<String, Color> _missilePalette = {'W': _white, 'R': _red};

  /// Vatrena kugla: Y = žuta, O = narančasta, W = bijela jezgra.
  static const List<String> _fireballSprite = [
    '..Y..',
    '.YOY.',
    'YOWOY',
    '.YOY.',
    '..Y..',
  ];
  static const Map<String, Color> _fireballPalette = {
    'W': _white,
    'Y': _yellow,
    'O': _orange,
  };

  // ---------------------------------------------------------------------------
  // Stilovi teksta
  // ---------------------------------------------------------------------------

  static const _labelStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.0,
    color: _green,
  );
  static const _smallStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
    color: _white,
  );
  static const _scoreStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: 2.0,
    color: _white,
  );
  static const _stageStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: _yellow,
  );
  static const _stageTitleStyle = TextStyle(
    fontFamily: 'Orbitron',
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.4,
    color: _white,
  );

  // ---------------------------------------------------------------------------
  // Scena
  // ---------------------------------------------------------------------------

  void paint(Canvas canvas) {
    _drawBackground(canvas);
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

    if (engine.flash > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height),
        Paint()
          ..color = _white.withValues(
            alpha: (engine.flash * 0.38).clamp(0.0, 0.5),
          ),
      );
    }

    if (!engine.reducedEffects) _drawScanlines(canvas);
  }

  Color _mapColor(Color color) {
    if (color == AppColors.cyan) return _cyan;
    if (color == AppColors.green) return _green;
    if (color == AppColors.amber) return _yellow;
    if (color == AppColors.red) return _red;
    if (color == AppColors.violet) return _magenta;
    if (color == AppColors.pink) return _orange;
    return _white;
  }

  double _snap(double value) => (value / 4).roundToDouble() * 4;

  /// Crta piksel sprajt iz mape znakova; [flash] boja sve piksele u bijelo.
  void _drawSprite(
    Canvas canvas,
    List<String> rows,
    Map<String, Color> palette,
    double x,
    double y,
    double pixel, {
    bool flash = false,
  }) {
    final paint = Paint();
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        final ch = row[c];
        if (ch == '.') continue;
        final color = flash ? _white : palette[ch];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(
            x + c * pixel,
            y + r * pixel,
            pixel + 0.08,
            pixel + 0.08,
          ),
          paint,
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Pozadina
  // ---------------------------------------------------------------------------

  void _drawBackground(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height),
      Paint()..color = _black,
    );
  }

  void _drawStars(Canvas canvas) {
    final paint = Paint();
    for (final star in engine.stars) {
      final size = switch (star.layer) {
        0 => 1.4,
        1 => 2.0,
        _ => 2.8,
      };
      final alpha = switch (star.layer) {
        0 => 0.35,
        1 => 0.65,
        _ => 0.95,
      };
      paint.color = _white.withValues(alpha: alpha);
      canvas.drawRect(
        Rect.fromLTWH(star.x - size / 2, star.y - size / 2, size, size),
        paint,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Teren
  // ---------------------------------------------------------------------------

  Color _terrainColor(StageKind kind) => switch (kind) {
    StageKind.openA => _green,
    StageKind.openB => _yellow,
    StageKind.caveA => _orange,
    StageKind.caveB => _red,
    StageKind.baseA => _cyan,
    StageKind.baseB => _magenta,
  };

  void _drawTerrain(Canvas canvas) {
    final stage = engine.stage;
    final scroll = engine.stageScroll;
    final color = _terrainColor(stage.kind);
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter
      ..color = color;
    final texture = Paint()..color = color.withValues(alpha: 0.4);

    // Tlo: crna ispuna preko zvijezda + stepenasti rub na 4 px mreži.
    final ground = Path()..moveTo(0, GameConfig.height);
    for (var x = 0.0; x <= GameConfig.width + 4; x += 4) {
      ground.lineTo(x, _snap(stage.bottomAt(scroll + x)));
    }
    ground
      ..lineTo(GameConfig.width + 4, GameConfig.height)
      ..close();
    canvas.drawPath(ground, Paint()..color = _black);

    final groundEdge = Path()..moveTo(0, _snap(stage.bottomAt(scroll)));
    for (var x = 4.0; x <= GameConfig.width + 4; x += 4) {
      groundEdge.lineTo(x, _snap(stage.bottomAt(scroll + x)));
    }
    canvas.drawPath(groundEdge, edgePaint);

    final startWorld = (scroll / 32).floor() * 32.0;
    for (var wx = startWorld; wx <= scroll + GameConfig.width + 32; wx += 32) {
      if (wx < 0 || wx > stage.length + GameConfig.width) continue;
      final x = wx - scroll;
      final bottom = _snap(stage.bottomAt(wx));
      canvas.drawRect(Rect.fromLTWH(x, bottom + 8, 4, 4), texture);
      canvas.drawRect(Rect.fromLTWH(x - 10, bottom + 16, 4, 4), texture);
      canvas.drawRect(Rect.fromLTWH(x + 8, bottom + 20, 4, 4), texture);
    }

    // Ploče baze: kockasti šavovi na svakih 64 jedinice.
    if (stage.kind.isBase) {
      final brick = Paint()..color = color.withValues(alpha: 0.5);
      final seamStart = (scroll / 64).floor() * 64.0;
      for (var wx = seamStart; wx <= scroll + GameConfig.width + 64; wx += 64) {
        if (wx < 0 || wx > stage.length + GameConfig.width) continue;
        final x = wx - scroll;
        final y = _snap(stage.bottomAt(wx));
        canvas.drawRect(Rect.fromLTWH(x, y + 6, 4, 12), brick);
        canvas.drawRect(Rect.fromLTWH(x - 12, y + 12, 4, 12), brick);
      }
    }

    // Strop špilje: crna ispuna + stepenasti rub tamo gdje strop postoji.
    var hasCeiling = false;
    for (var x = 0.0; x <= GameConfig.width; x += 16) {
      if (stage.topAt(scroll + x) > 0.5) {
        hasCeiling = true;
        break;
      }
    }
    if (!hasCeiling) return;

    final ceiling = Path()..moveTo(0, 0);
    for (var x = 0.0; x <= GameConfig.width + 4; x += 4) {
      ceiling.lineTo(x, _snap(stage.topAt(scroll + x)));
    }
    ceiling
      ..lineTo(GameConfig.width + 4, 0)
      ..close();
    canvas.drawPath(ceiling, Paint()..color = _black);

    for (var x = 0.0; x < GameConfig.width; x += 4) {
      final y0 = _snap(stage.topAt(scroll + x));
      final y1 = _snap(stage.topAt(scroll + x + 4));
      if (y0 <= 0.5 && y1 <= 0.5) continue;
      canvas.drawLine(Offset(x, y0), Offset(x + 4, y1), edgePaint);
    }

    for (var wx = startWorld; wx <= scroll + GameConfig.width + 32; wx += 32) {
      if (wx < 0 || wx > stage.length + GameConfig.width) continue;
      final x = wx - scroll;
      final top = _snap(stage.topAt(wx));
      if (top < 8) continue;
      canvas.drawRect(Rect.fromLTWH(x, top - 8, 4, 4), texture);
      canvas.drawRect(Rect.fromLTWH(x - 10, top - 16, 4, 4), texture);
      canvas.drawRect(Rect.fromLTWH(x + 8, top - 20, 4, 4), texture);
    }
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
      final flash = target.hitFlash > 0;
      switch (target.kind) {
        case GroundTargetKind.fuel:
          _drawFuelTank(canvas, cx, target.y, flash);
        case GroundTargetKind.turret:
          _drawTurret(canvas, cx, target.y, flash);
        case GroundTargetKind.rocket:
          _drawRocket(canvas, cx, target.y, target);
      }
    }
  }

  void _drawFuelTank(Canvas canvas, double cx, double groundY, bool flash) {
    const pixel = 4.2;
    final width = _fuelSprite.first.length * pixel;
    final height = _fuelSprite.length * pixel;
    _drawSprite(
      canvas,
      _fuelSprite,
      _fuelPalette,
      cx - width / 2,
      groundY - height + 1,
      pixel,
      flash: flash,
    );
  }

  void _drawTurret(Canvas canvas, double cx, double groundY, bool flash) {
    const pixel = 4.0;
    final width = _turretSprite.first.length * pixel;
    final height = _turretSprite.length * pixel;
    final top = groundY - height + 1;

    // Cijev cilja brod (crta se prije kupole da je kupola prekrije).
    final pivot = Offset(cx, top + 2.5 * pixel);
    final angle = math.atan2(engine.shipY - pivot.dy, engine.shipX - pivot.dx);
    final tip = pivot + Offset(math.cos(angle), math.sin(angle)) * 27;
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = flash ? _white : _red
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.butt,
    );
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = _white
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.butt,
    );

    _drawSprite(
      canvas,
      _turretSprite,
      _turretPalette,
      cx - width / 2,
      top,
      pixel,
      flash: flash,
    );
  }

  void _drawRocket(
    Canvas canvas,
    double cx,
    double groundY,
    GroundTarget target,
  ) {
    final flash = target.hitFlash > 0;
    const pixel = 4.0;
    final width = _rocketSprite.first.length * pixel;
    final height = _rocketSprite.length * pixel;
    final bottom = groundY - 14;
    final top = bottom - height;

    // Plamen motora ispod rakete (alternira svaki drugi frame).
    final flameTick = ((engine.time * 22).floor() % 2) == 0;
    final flameHeight = flameTick ? 8.0 : 4.0;
    canvas.drawRect(
      Rect.fromLTWH(cx - 8, bottom, 6, flameHeight),
      Paint()..color = _yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx + 2, bottom, 6, flameHeight),
      Paint()..color = _orange,
    );

    _drawSprite(
      canvas,
      _rocketSprite,
      _rocketPalette,
      cx - width / 2,
      top,
      pixel,
      flash: flash,
    );

    // Platforma (stepenasta baza).
    canvas.drawRect(
      Rect.fromLTWH(cx - 24, groundY - 12, 48, 6),
      Paint()..color = _red,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 34, groundY - 6, 68, 6),
      Paint()..color = _white,
    );

    // Traka zdravlja: 4 segmenta za 4 pogotka.
    const segments = 4;
    const segWidth = 11.0;
    const segGap = 2.0;
    const segHeight = 6.0;
    final total = segments * segWidth + (segments - 1) * segGap;
    final left = cx - total / 2;
    final barY = top - 14;
    for (var i = 0; i < segments; i++) {
      final rect = Rect.fromLTWH(
        left + i * (segWidth + segGap),
        barY,
        segWidth,
        segHeight,
      );
      final on = i < target.hp;
      canvas.drawRect(rect, Paint()..color = on ? _yellow : _black);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _white.withValues(alpha: on ? 1.0 : 0.35),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Zračni neprijatelji
  // ---------------------------------------------------------------------------

  void _drawAirEnemies(Canvas canvas) {
    for (final enemy in engine.airEnemies) {
      final flash = enemy.hitFlash > 0;
      switch (enemy.kind) {
        case AirEnemyKind.saucer:
          _drawSaucer(canvas, enemy, flash);
        case AirEnemyKind.missile:
          _drawMissile(canvas, enemy, flash);
        case AirEnemyKind.fireball:
          _drawFireball(canvas, enemy, flash);
      }
    }
  }

  void _drawSaucer(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 3.4;
    final width = _saucerSprite.first.length * pixel;
    final height = _saucerSprite.length * pixel;
    final left = enemy.x - width / 2;
    final top = enemy.y - height / 2;
    _drawSprite(
      canvas,
      _saucerSprite,
      _saucerPalette,
      left,
      top,
      pixel,
      flash: flash,
    );
    if (flash) return;
    // Treperava svjetla na rubu tanjura.
    for (var i = -1; i <= 1; i++) {
      final on = ((engine.time * 6 + i).floor()).isEven;
      final col = 1 + (i + 1) * 4;
      canvas.drawRect(
        Rect.fromLTWH(
          left + col * pixel,
          top + 4 * pixel,
          pixel + 0.08,
          pixel + 0.08,
        ),
        Paint()..color = on ? _yellow : _red,
      );
    }
  }

  void _drawMissile(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 2.4;
    final width = _missileSprite.first.length * pixel;
    final height = _missileSprite.length * pixel;
    final angle = enemy.vx == 0 && enemy.vy == 0
        ? math.pi
        : math.atan2(enemy.vy, enemy.vx);

    canvas.save();
    canvas.translate(enemy.x, enemy.y);
    canvas.rotate(angle);

    final flicker = ((engine.time * 28 + enemy.age * 9).floor() % 2) == 0;
    final flameLength = flicker ? 8.0 : 12.0;
    canvas.drawRect(
      Rect.fromLTWH(-width / 2 - flameLength, -pixel, flameLength, pixel * 2),
      Paint()..color = _orange,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        -width / 2 - flameLength * 0.5,
        -pixel * 0.5,
        flameLength * 0.5,
        pixel,
      ),
      Paint()..color = _yellow,
    );

    _drawSprite(
      canvas,
      _missileSprite,
      _missilePalette,
      -width / 2,
      -height / 2,
      pixel,
      flash: flash,
    );
    canvas.restore();
  }

  void _drawFireball(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 4.4;
    final flicker = 0.85 + 0.15 * math.sin(engine.time * 22 + enemy.age * 7);
    final cell = pixel * flicker;
    final width = _fireballSprite.first.length * cell;
    final height = _fireballSprite.length * cell;
    _drawSprite(
      canvas,
      _fireballSprite,
      _fireballPalette,
      enemy.x - width / 2,
      enemy.y - height / 2,
      cell,
      flash: flash,
    );
  }

  // ---------------------------------------------------------------------------
  // Projektili i brod
  // ---------------------------------------------------------------------------

  void _drawLasers(Canvas canvas) {
    for (final laser in engine.lasers) {
      canvas.drawRect(
        Rect.fromLTWH(laser.x - 26, laser.y - 2.5, 26, 5),
        Paint()..color = _yellow,
      );
      canvas.drawRect(
        Rect.fromLTWH(laser.x - 22, laser.y - 1, 22, 2),
        Paint()..color = _white,
      );
    }
  }

  void _drawBombs(Canvas canvas) {
    for (final bomb in engine.bombs) {
      final x = bomb.x;
      final y = bomb.y;
      // Kockasti trag iza bombe.
      canvas.drawRect(
        Rect.fromLTWH(x + 6, y - 18, 3, 3),
        Paint()..color = _orange,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + 8, y - 26, 2.4, 2.4),
        Paint()..color = _orange.withValues(alpha: 0.7),
      );
      // Tijelo bombe.
      canvas.drawRect(
        Rect.fromLTWH(x - 6, y - 6, 12, 12),
        Paint()..color = _yellow,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 6, y - 6, 4, 4),
        Paint()..color = _white,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + 2, y + 2, 4, 4),
        Paint()..color = _orange,
      );
    }
  }

  void _drawShip(Canvas canvas) {
    if (!engine.playerAlive) return;
    final x = engine.shipX;
    final y = engine.shipY;
    final blinking =
        engine.invulnerable > 0 && (engine.time * 12).floor().isEven;

    const pixel = 4.0;
    final width = _shipSprite.first.length * pixel;
    final height = _shipSprite.length * pixel;
    final left = x - width / 2;
    final top = y - height / 2;

    if (!blinking) {
      // Kockasti plamen motora iza krme.
      final tick = ((engine.time * 26).floor() % 3);
      final length = 2 + tick;
      for (var i = 0; i < length; i++) {
        final color = i == length - 1 ? _orange : _yellow;
        final h = i == 0 ? 12.0 : (i == length - 1 ? 4.0 : 8.0);
        canvas.drawRect(
          Rect.fromLTWH(left - (i + 1) * pixel, y - h / 2, pixel, h),
          Paint()..color = color,
        );
      }
      _drawSprite(canvas, _shipSprite, _shipPalette, left, top, pixel);
    }

    // Štit nakon oživljavanja: uglati okvir oko broda.
    if (engine.invulnerable > 0) {
      final pulse = 0.55 + 0.45 * math.sin(engine.time * 9);
      final alpha = (blinking ? 0.45 : 0.9) * (0.45 + 0.55 * pulse);
      final paint = Paint()
        ..color = _cyan.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.square;
      const r = 32.0;
      const s = 10.0;
      final l = x - r;
      final t = y - r;
      final rt = x + r;
      final b = y + r;
      canvas.drawLine(Offset(l, t + s), Offset(l, t), paint);
      canvas.drawLine(Offset(l, t), Offset(l + s, t), paint);
      canvas.drawLine(Offset(rt - s, t), Offset(rt, t), paint);
      canvas.drawLine(Offset(rt, t), Offset(rt, t + s), paint);
      canvas.drawLine(Offset(l, b - s), Offset(l, b), paint);
      canvas.drawLine(Offset(l, b), Offset(l + s, b), paint);
      canvas.drawLine(Offset(rt - s, b), Offset(rt, b), paint);
      canvas.drawLine(Offset(rt, b), Offset(rt, b - s), paint);
    }
  }

  void _drawParticles(Canvas canvas) {
    final paint = Paint();
    for (final particle in engine.particles) {
      final alpha = (particle.life / particle.maxLife).clamp(0.0, 1.0);
      final size = math.max(2.0, particle.size * 2.0 * (0.4 + alpha * 0.6));
      paint.color = _mapColor(particle.color).withValues(alpha: alpha);
      canvas.drawRect(
        Rect.fromLTWH(particle.x - size / 2, particle.y - size / 2, size, size),
        paint,
      );
    }
  }

  void _drawFloatingTexts(Canvas canvas) {
    for (final text in engine.floatingTexts) {
      final alpha = (text.life / text.maxLife).clamp(0.0, 1.0);
      final style = TextStyle(
        fontFamily: 'Orbitron',
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
        color: _mapColor(text.color).withValues(alpha: alpha),
      );
      _paintCenteredAt(canvas, text.text, text.x, text.y, style);
    }
  }

  // ---------------------------------------------------------------------------
  // HUD
  // ---------------------------------------------------------------------------

  void _drawHud(Canvas canvas) {
    const hudRect = Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.hudHeight);
    canvas.drawRect(hudRect, Paint()..color = _black);
    canvas.drawRect(
      const Rect.fromLTWH(0, GameConfig.hudHeight, GameConfig.width, 1.5),
      Paint()..color = _green.withValues(alpha: 0.55),
    );

    // Lijevo: rezultat i rekord.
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
      _smallStyle.copyWith(color: _yellow),
    );

    // Sredina: faza i krug.
    _paintCentered(
      canvas,
      'FAZA ${engine.stageIndex + 1}/${StageGenerator.stageCount}  ·  '
      'KRUG ${engine.loop}',
      3,
      _stageStyle,
    );
    _paintCentered(
      canvas,
      engine.stageTitle,
      23,
      _stageTitleStyle.copyWith(color: _white.withValues(alpha: 0.78)),
    );

    // Desno: gorivo (desni rub je odmaknut od tipke za pauzu).
    const fuelLeft = 612.0;
    const fuelWidth = 116.0;
    const rightEdge = GameConfig.width - 68;

    final fuelRatio = (engine.fuel / GameConfig.maxFuel).clamp(0.0, 1.0);
    final low = fuelRatio <= 0.22;
    final blinkOn = (engine.time * 7).floor().isEven;
    final fuelColor = fuelRatio <= 0.22
        ? (blinkOn ? _red : _red.withValues(alpha: 0.4))
        : (fuelRatio <= 0.5 ? _yellow : _green);

    _paintText(
      canvas,
      'GORIVO',
      const Offset(fuelLeft, 3),
      low ? _labelStyle.copyWith(color: _red) : _labelStyle,
    );
    _paintRight(
      canvas,
      '${(fuelRatio * 100).round()}%',
      fuelLeft + fuelWidth,
      3,
      _smallStyle,
    );
    const barRect = Rect.fromLTWH(fuelLeft, 23, fuelWidth, 11);
    canvas.drawRect(barRect, Paint()..color = _black);
    if (fuelRatio > 0) {
      final fillWidth = math.max(3.0, (fuelWidth - 5) * fuelRatio);
      canvas.drawRect(
        Rect.fromLTWH(fuelLeft + 2.5, 25.5, fillWidth, 6),
        Paint()..color = fuelColor,
      );
    }
    canvas.drawRect(
      barRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = fuelColor,
    );

    // Životi: mali brodovi.
    _paintRight(canvas, 'ŽIVOTI', rightEdge, 3, _labelStyle);
    final shown = math.min(5, engine.lives);
    const miniPixel = 1.4;
    final miniWidth = _shipSprite.first.length * miniPixel;
    final miniHeight = _shipSprite.length * miniPixel;
    for (var i = 0; i < shown; i++) {
      final cx = rightEdge - 8 - i * 24.0;
      _drawSprite(
        canvas,
        _shipSprite,
        _shipPalette,
        cx - miniWidth / 2,
        28 - miniHeight / 2 + 1,
        miniPixel,
      );
    }
    if (engine.lives > 5) {
      _paintRight(
        canvas,
        '+${engine.lives - 5}',
        rightEdge - 5 * 24.0 - 2,
        21,
        _smallStyle.copyWith(color: _yellow),
      );
    }
  }

  void _drawStageProgress(Canvas canvas) {
    final progress = engine.stageProgress;
    const baseY = GameConfig.height - 4.0;
    canvas.drawRect(
      const Rect.fromLTWH(0, baseY, GameConfig.width, 4),
      Paint()..color = _black.withValues(alpha: 0.6),
    );
    if (progress <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, baseY, GameConfig.width * progress, 4),
      Paint()..color = _yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(GameConfig.width * progress - 2, baseY, 4, 4),
      Paint()..color = _white,
    );
  }

  void _drawStageBanner(Canvas canvas) {
    final alpha = engine.stageBannerAlpha.clamp(0.0, 1.0);
    if (alpha <= 0) return;

    _paintCentered(
      canvas,
      'FAZA ${engine.stageIndex + 1}/${StageGenerator.stageCount}',
      GameConfig.height * 0.32,
      TextStyle(
        fontFamily: 'Orbitron',
        fontSize: 46,
        fontWeight: FontWeight.w800,
        letterSpacing: 7,
        color: _yellow.withValues(alpha: alpha),
      ),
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
        color: _white.withValues(alpha: alpha * 0.92),
      ),
    );
    if (engine.loop > 1) {
      _paintCentered(
        canvas,
        'KRUG ${engine.loop}',
        GameConfig.height * 0.32 + 94,
        TextStyle(
          fontFamily: 'Orbitron',
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 5,
          color: _green.withValues(alpha: alpha),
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
        color: _red.withValues(alpha: alpha),
      ),
    );
  }

  void _drawScanlines(Canvas canvas) {
    final paint = Paint()..color = _black.withValues(alpha: 0.2);
    for (var y = 0.0; y < GameConfig.height; y += 3) {
      canvas.drawRect(Rect.fromLTWH(0, y, GameConfig.width, 1), paint);
    }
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
}
