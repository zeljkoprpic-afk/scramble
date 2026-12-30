import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'game_config.dart';
import 'game_engine.dart';
import 'game_models.dart';
import 'stage_generator.dart';

enum _TerrainPattern { solid, base }

/// Klasični (arkadni) renderer igre u duhu originalnog Scramblea (Konami,
/// 1981.): zasićeni obojani teren sa svijetlim nazubljenim rubom, tamno plavo
/// nebo u otvorenim fazama, crna pozadina u špiljama i bazama, piksel font i
/// originalni HUD (1UP / HIGH SCORE / 1ST–BASE / FUEL / OIL).
///
/// Uključuje se postavkom `classicLook` (zadano uključeno). Koordinate su iste
/// logičke (960×540) i canvas je već skaliran u [GamePainter].
class ClassicScenePainter {
  ClassicScenePainter(this.engine);

  final GameEngine engine;

  // Paleta originalnog arkadnog ekrana (uzorkovana s izvornih snimki).
  static const Color _black = Color(0xFF000000);
  static const Color _navy = Color(0xFF000056);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _silver = Color(0xFFC3C3D9);
  static const Color _yellow = Color(0xFFE0E000);
  static const Color _orange = Color(0xFFFF9215);
  static const Color _redOrange = Color(0xFFE03E00);
  static const Color _red = Color(0xFFFF200F);
  static const Color _darkRed = Color(0xFFE00000);
  static const Color _magenta = Color(0xFFE000D9);
  static const Color _violet = Color(0xFF8500D9);
  static const Color _blue = Color(0xFF1831FF);
  static const Color _cyan = Color(0xFF00C3D9);
  static const Color _brightCyan = Color(0xFF2BE8FF);
  static const Color _green = Color(0xFF14C900);
  static const Color _brickRed = Color(0xFFE03E00);
  static const Color _stone = Color(0xFF9E9A9E);
  static const Color _stoneDark = Color(0xFF615D66);

  // ---------------------------------------------------------------------------
  // Piksel sprajtovi
  // ---------------------------------------------------------------------------

  /// Brod (nos prema desno): W = bijelo, R = crveno, M = ružičasti rep,
  /// C = cijan kokpit.
  static const List<String> _shipSprite = [
    '.........WWWWW.....',
    '.......WWWWRRWWW...',
    '.....WWWWRRWWCCWW..',
    '...WWWWRRRRWWCCWWW.',
    '.MMWWWRRRRWWWWWWWWW',
    '...WWWWRRRRWWWWWWW.',
    '.....WWWWRRRRWWWW..',
    '.......WWWWRRWWW...',
    '.........WWWWW.....',
  ];
  static const Map<String, Color> _shipPalette = {
    'W': _white,
    'R': _red,
    'M': _magenta,
    'C': _brightCyan,
  };

  /// Spremnik goriva: zelena kupola s crveno-žutim prugama na ljubičastom
  /// postolju (kao na originalnom arkadnom ekranu).
  static const List<String> _fuelSprite = [
    '....GGGGGG....',
    '..GGYYRRYYGG..',
    '.GYYRRYYRRYYG.',
    'GGYYRRYYRRYYGG',
    'GGYYRRYYRRYYGG',
    'GGYYRRYYRRYYGG',
    '.GGYYRRRRYYGG.',
    '..GGGGGGGGGG..',
    '..MMPPPPPPMM..',
    '.MMM.PPPP.MMM.',
    '.MM..PPPP..MM.',
    '..M..PPPP..M..',
  ];
  static const Map<String, Color> _fuelPalette = {
    'G': _green,
    'Y': _yellow,
    'R': _brickRed,
    'P': _violet,
    'M': _magenta,
  };

  /// Top na bazi: visoki ružičasto-crveni stup s narančastim nogama.
  static const List<String> _turretSprite = [
    '....MM....',
    '...MMMM...',
    '...MRRM...',
    '..MMRRMM..',
    '..MMRRMM..',
    '..MMRRMM..',
    '..MMRRMM..',
    '...MRRM...',
    '...MRRM...',
    '..MMRRMM..',
    '..RRMMRR..',
    '..RR..RR..',
    '..R....R..',
    '..R....R..',
  ];
  static const Map<String, Color> _turretPalette = {
    'M': _magenta,
    'R': _brickRed,
  };

  /// Raketa na kraju 6. faze: bijelo tijelo, crveni vrh i krila, cijan prozor.
  static const List<String> _rocketSprite = [
    '....RR....',
    '...RRRR...',
    '...WWWW...',
    '...WCCW...',
    '...WWWW...',
    '...WWWW...',
    '...WWWW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    '...WRRW...',
    'W..WRRW..W',
    'WW.WRRW.WW',
    'WRWWWWWWRW',
    'WRRWWWWRRW',
    '.RRWWWWRR.',
    '..RWWWWR..',
  ];
  static const Map<String, Color> _rocketPalette = {
    'W': _white,
    'R': _red,
    'C': _brightCyan,
  };

  /// NLO tanjur: zelena kupola, crveno-žuta svjetla i ljubičasti nosač.
  static const List<String> _saucerSprite = [
    '....GGGGG....',
    '..GGRRYYRGG..',
    '.GGGRRYYRGGG.',
    'GGGGGRRGGGGGG',
    '.PPPPPPPPPPP.',
    '..PP.PPP.PP..',
    '..PP.....PP..',
    '.PP.......PP.',
  ];
  static const Map<String, Color> _saucerPalette = {
    'G': _green,
    'R': _red,
    'Y': _yellow,
    'P': _violet,
  };

  /// Samonavodeća raketa: crveno tijelo, bijeli vrh i cijan prozor.
  static const List<String> _missileSprite = [
    '..RRRRRWWW',
    'WWRRRRRRRW',
    'WWRRRRRRRW',
    '..RRRRRWWW',
  ];
  static const Map<String, Color> _missilePalette = {'R': _red, 'W': _white};

  /// Vatrena kugla / mina: velika bijelo-cijan zvijezda s crveno-žutom
  /// jezgrom (kao na originalnom arkadnom ekranu).
  static const List<String> _meteorSprite = [
    '.......W.......',
    '..W....W....W..',
    '...W..WCW..W...',
    '....WWCCCWW....',
    '...WCCRRRCCW...',
    '..WCRRRRRRRCW..',
    '.WCRRYYRYYRRCW.',
    'WWCRRYYYYYRRCWW',
    '.WCRRYYRYYRRCW.',
    '..WCRRRRRRRCW..',
    '...WCCRRRCCW...',
    '....WWCCCWW....',
    '...W..WCW..W...',
    '..W....W....W..',
    '.......W.......',
  ];
  static const Map<String, Color> _meteorPalette = {
    'W': _white,
    'C': _brightCyan,
    'R': _brickRed,
    'Y': _yellow,
  };

  // ---------------------------------------------------------------------------
  // Piksel font (5×7) u duhu originalnog arkadnog fonta
  // ---------------------------------------------------------------------------

  static const Map<String, List<String>> _glyphs = {
    '0': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    '1': ['..#..', '.##..', '..#..', '..#..', '..#..', '..#..', '.###.'],
    '2': ['.###.', '#...#', '....#', '...#.', '..#..', '.#...', '#####'],
    '3': ['.###.', '#...#', '....#', '..##.', '....#', '#...#', '.###.'],
    '4': ['...#.', '..##.', '.#.#.', '#..#.', '#####', '...#.', '...#.'],
    '5': ['#####', '#....', '####.', '....#', '....#', '#...#', '.###.'],
    '6': ['.###.', '#...#', '#....', '####.', '#...#', '#...#', '.###.'],
    '7': ['#####', '....#', '...#.', '..#..', '.#...', '.#...', '.#...'],
    '8': ['.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.'],
    '9': ['.###.', '#...#', '#...#', '.####', '....#', '#...#', '.###.'],
    'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    'B': ['####.', '#...#', '#...#', '####.', '#...#', '#...#', '####.'],
    'C': ['.###.', '#...#', '#....', '#....', '#....', '#...#', '.###.'],
    'D': ['####.', '#...#', '#...#', '#...#', '#...#', '#...#', '####.'],
    'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
    'F': ['#####', '#....', '#....', '####.', '#....', '#....', '#....'],
    'G': ['.###.', '#...#', '#....', '#.###', '#...#', '#...#', '.###.'],
    'H': ['#...#', '#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    'I': ['.###.', '..#..', '..#..', '..#..', '..#..', '..#..', '.###.'],
    'J': ['..###', '...#.', '...#.', '...#.', '...#.', '#..#.', '.##..'],
    'K': ['#...#', '#..#.', '#.#..', '##...', '#.#..', '#..#.', '#...#'],
    'L': ['#....', '#....', '#....', '#....', '#....', '#....', '#####'],
    'M': ['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#', '#...#'],
    'N': ['#...#', '##..#', '#.#.#', '#..##', '#...#', '#...#', '#...#'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'P': ['####.', '#...#', '#...#', '####.', '#....', '#....', '#....'],
    'Q': ['.###.', '#...#', '#...#', '#...#', '#.#.#', '#..#.', '.##.#'],
    'R': ['####.', '#...#', '#...#', '####.', '#.#..', '#..#.', '#...#'],
    'S': ['.###.', '#...#', '#....', '.###.', '....#', '#...#', '.###.'],
    'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..', '..#..'],
    'U': ['#...#', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'V': ['#...#', '#...#', '#...#', '#...#', '#...#', '.#.#.', '..#..'],
    'W': ['#...#', '#...#', '#...#', '#.#.#', '#.#.#', '##.##', '#...#'],
    'X': ['#...#', '#...#', '.#.#.', '..#..', '.#.#.', '#...#', '#...#'],
    'Y': ['#...#', '#...#', '.#.#.', '..#..', '..#..', '..#..', '..#..'],
    'Z': ['#####', '....#', '...#.', '..#..', '.#...', '#....', '#####'],
    '+': ['.....', '..#..', '..#..', '#####', '..#..', '..#..', '.....'],
    '-': ['.....', '.....', '.....', '#####', '.....', '.....', '.....'],
    ' ': ['.....', '.....', '.....', '.....', '.....', '.....', '.....'],
  };

  double _pixelTextWidth(String text, double cell, [double xScale = 1.0]) =>
      text.length * 6 * cell * xScale - cell * xScale;

  void _drawPixelText(
    Canvas canvas,
    String text,
    double x,
    double top,
    double cell,
    Color color, {
    bool center = false,
    double xScale = 1.0,
  }) {
    final upper = text
        .toUpperCase()
        .replaceAll('Ž', 'Z')
        .replaceAll('Š', 'S')
        .replaceAll('Ć', 'C')
        .replaceAll('Č', 'C')
        .replaceAll('Đ', 'D');
    final width = _pixelTextWidth(upper, cell, xScale);
    var left = center ? x - width / 2 : x;
    final paint = Paint()..color = color;
    final cellW = cell * xScale;
    for (var i = 0; i < upper.length; i++) {
      final rows = _glyphs[upper[i]];
      if (rows != null) {
        for (var r = 0; r < rows.length; r++) {
          final row = rows[r];
          for (var c = 0; c < row.length; c++) {
            if (row[c] != '#') continue;
            canvas.drawRect(
              Rect.fromLTWH(
                left + c * cellW,
                top + r * cell,
                cellW + 0.08,
                cell + 0.08,
              ),
              paint,
            );
          }
        }
      }
      left += 6 * cellW;
    }
  }

  static const List<String> _stageCells = [
    '1ST',
    '2ND',
    '3RD',
    '4TH',
    '5TH',
    'BASE',
  ];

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

    // Gornji i donji HUD stoje na boji neba (tamno plavoj ili crnoj).
    final style = _terrainStyle(engine.stage.kind);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, GameConfig.width, _hudBottom),
      Paint()..color = style.sky,
    );
    canvas.drawRect(
      const Rect.fromLTWH(
        0,
        _bottomHudTop,
        GameConfig.width,
        GameConfig.height - _bottomHudTop,
      ),
      Paint()..color = style.sky,
    );

    _drawHud(canvas);
    _drawFuelGauge(canvas);
    _drawLives(canvas);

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
    if (color == AppColors.cyan) return _brightCyan;
    if (color == AppColors.green) return _green;
    if (color == AppColors.amber) return _yellow;
    if (color == AppColors.red) return _red;
    if (color == AppColors.violet) return _violet;
    if (color == AppColors.pink) return _magenta;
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
  // Pozadina i zvijezde
  // ---------------------------------------------------------------------------

  void _drawBackground(Canvas canvas) {
    final style = _terrainStyle(engine.stage.kind);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height),
      Paint()..color = style.sky,
    );
  }

  /// Originalne zvijezde su sitni pojedinačni pikseli, uglavnom bijeli.
  static const List<Color> _starColors = [
    _white,
    _white,
    _white,
    _cyan,
    _white,
    _magenta,
    _yellow,
    _white,
  ];

  void _drawStars(Canvas canvas) {
    final paint = Paint();
    final stars = engine.stars;
    for (var i = 0; i < stars.length; i++) {
      final star = stars[i];
      // Zvijezde ispod HUD-a i trake goriva ne crtamo.
      if (star.y < _hudBottom || star.y > _bottomHudTop) continue;
      if (i % 4 == 3) continue;
      final color = _starColors[(i * 5 + i ~/ 7) % _starColors.length];
      final alpha = switch (star.layer) {
        0 => 0.45,
        1 => 0.65,
        _ => 0.9,
      };
      final size = switch (star.layer) {
        0 => 1.8,
        1 => 2.2,
        _ => 2.6,
      };
      paint.color = color.withValues(alpha: alpha);
      canvas.drawRect(
        Rect.fromLTWH(star.x - size / 2, star.y - size / 2, size, size),
        paint,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Teren
  // ---------------------------------------------------------------------------

  ({Color sky, Color fill, Color edge, _TerrainPattern pattern}) _terrainStyle(
    StageKind kind,
  ) => switch (kind) {
    StageKind.openA => (
      sky: _navy,
      fill: _green,
      edge: _redOrange,
      pattern: _TerrainPattern.solid,
    ),
    StageKind.openB => (
      sky: _black,
      fill: _red,
      edge: _cyan,
      pattern: _TerrainPattern.solid,
    ),
    StageKind.caveA => (
      sky: _black,
      fill: _blue,
      edge: _yellow,
      pattern: _TerrainPattern.solid,
    ),
    StageKind.caveB => (
      sky: _black,
      fill: _red,
      edge: _cyan,
      pattern: _TerrainPattern.solid,
    ),
    StageKind.baseA => (
      sky: _navy,
      fill: _black,
      edge: _stone,
      pattern: _TerrainPattern.base,
    ),
    StageKind.baseB => (
      sky: _navy,
      fill: _black,
      edge: _stone,
      pattern: _TerrainPattern.base,
    ),
  };

  void _drawTerrain(Canvas canvas) {
    final stage = engine.stage;
    final scroll = engine.stageScroll;
    final style = _terrainStyle(stage.kind);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter
      ..color = style.edge;

    // Baze: ravni vrhovi kolona sa okomitim stranama (kao na originalnom videu).
    if (stage.kind.isBase) {
      _drawSteppedBaseTerrain(canvas, stage, scroll, style);
      return;
    }

    // Tlo: puna ispuna sa stepenastim rubom na 4 px mreži.
    final ground = Path()..moveTo(-4, GameConfig.height + 4);
    for (var x = -4.0; x <= GameConfig.width + 8; x += 4) {
      ground.lineTo(x, _snap(stage.bottomAt(scroll + x)));
    }
    ground
      ..lineTo(GameConfig.width + 8, GameConfig.height + 4)
      ..close();
    _fillTerrain(canvas, ground, style, scroll);

    final groundEdge = Path()..moveTo(-4, _snap(stage.bottomAt(scroll - 4)));
    for (var x = 0.0; x <= GameConfig.width + 4; x += 4) {
      groundEdge.lineTo(x, _snap(stage.bottomAt(scroll + x)));
    }
    canvas.drawPath(groundEdge, edge);

    // Strop špilje: puna ispuna iznad stropa + svijetli rub.
    var hasCeiling = false;
    for (var x = 0.0; x <= GameConfig.width; x += 16) {
      if (stage.topAt(scroll + x) > 0.5) {
        hasCeiling = true;
        break;
      }
    }
    if (!hasCeiling) return;

    final ceiling = Path()..moveTo(-4, -4);
    for (var x = -4.0; x <= GameConfig.width + 8; x += 4) {
      ceiling.lineTo(x, _snap(stage.topAt(scroll + x)));
    }
    ceiling
      ..lineTo(GameConfig.width + 8, -4)
      ..close();
    _fillTerrain(canvas, ceiling, style, scroll);

    final ceilingEdge = Path();
    var penDown = false;
    for (var x = 0.0; x <= GameConfig.width + 4; x += 4) {
      final y = _snap(stage.topAt(scroll + x));
      if (y <= 0.5) {
        penDown = false;
        continue;
      }
      if (!penDown) {
        ceilingEdge.moveTo(x, y);
        penDown = true;
      } else {
        ceilingEdge.lineTo(x, y);
      }
    }
    canvas.drawPath(ceilingEdge, edge);
  }

  /// Stepenasti teren baza: platforme širine 16 world jedinica, a kolone se
  /// izdižu okomito bez kosina.
  void _drawSteppedBaseTerrain(
    Canvas canvas,
    StageData stage,
    double scroll,
    ({Color sky, Color fill, Color edge, _TerrainPattern pattern}) style,
  ) {
    const step = 16.0;
    final start = ((scroll - step) / step).floor() * step;
    final ground = Path();
    var first = true;
    for (
      var wx = start;
      wx <= scroll + GameConfig.width + step * 2;
      wx += step
    ) {
      final h = _snap(stage.bottomAt(wx + step / 2));
      final x0 = wx - scroll;
      final x1 = x0 + step;
      if (first) {
        ground
          ..moveTo(x0, GameConfig.height + 4)
          ..lineTo(x0, h);
        first = false;
      } else {
        ground.lineTo(x0, h);
      }
      ground.lineTo(x1, h);
    }
    final xEnd = scroll + GameConfig.width + step * 2 - scroll;
    ground
      ..lineTo(xEnd, GameConfig.height + 4)
      ..close();
    _fillTerrain(canvas, ground, style, scroll);
    _drawBaseParapet(canvas, stage, scroll);
  }

  void _fillTerrain(
    Canvas canvas,
    Path path,
    ({Color sky, Color fill, Color edge, _TerrainPattern pattern}) style,
    double scroll,
  ) {
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(path, Paint()..color = style.fill);
    switch (style.pattern) {
      case _TerrainPattern.solid:
        break;
      case _TerrainPattern.base:
        _drawBasePattern(canvas, scroll);
    }
    canvas.restore();
  }

  /// Zid baze kao u originalnom videu: gusto izmjenjujuće zelene i
  /// crveno-narančaste cigle s tankim magenta mortom i tamnoplavim
  /// procjepima. Jedan par kolona širok je 72 world jedinice (13 parova po
  /// širini ekrana, kao 224-pikselni arkadni ekran).
  void _drawBasePattern(Canvas canvas, double scroll) {
    const period = 72.0;
    const row = 15.0;
    final magenta = Paint()..color = _magenta;
    final navy = Paint()..color = _navy;
    final red = Paint()..color = _brickRed;
    final green = Paint()..color = _green;
    // Podloga je magenta (mort).
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, GameConfig.width, GameConfig.height),
      magenta,
    );
    final first = (scroll / period).floor() - 1;
    final last = ((scroll + GameConfig.width) / period).ceil() + 1;
    for (var col = first; col <= last; col++) {
      final x = col * period - scroll;
      // Zelena kolona: tamnoplava podloga ostaje vidljiva samo kao tanki
      // rub i razmaci između cigli.
      canvas.drawRect(Rect.fromLTWH(x, 0, 34, GameConfig.height), navy);
      for (var r = -2; r * row < GameConfig.height + row * 2; r++) {
        final y = r * row;
        canvas.drawRect(Rect.fromLTWH(x + 2, y, 30, 11), green);
      }
      // Crveno-narančasta kolona: cigle su pomaknute za pola reda, a
      // magenta mort između njih je jedva širok nekoliko piksela.
      for (var r = -2; r * row < GameConfig.height + row * 2; r++) {
        final y = r * row + 7;
        canvas.drawRect(Rect.fromLTWH(x + 38, y, 30, 11), red);
      }
    }
  }

  /// Krunište zida baze: magenta kapica s izmjenom zelenih i cijan blokova
  /// na vrhu te sivi kameni pojas s magenta zupcima, kao u originalu.
  void _drawBaseParapet(Canvas canvas, StageData stage, double scroll) {
    const step = 16.0;
    final start = ((scroll - step) / step).floor() * step;
    final stone = Paint()..color = _stone;
    final stoneDark = Paint()..color = _stoneDark;
    final green = Paint()..color = _green;
    final cyan = Paint()..color = _brightCyan;
    final magenta = Paint()..color = _magenta;
    for (var wx = start; wx <= scroll + GameConfig.width + step; wx += step) {
      final x0 = wx - scroll;
      final h = _snap(stage.bottomAt(wx + step / 2));
      if (h >= GameConfig.height - 4) continue;
      final top = h - 13;
      final even = (wx / step).floor().isEven;
      canvas.drawRect(Rect.fromLTWH(x0, top, step + 0.4, 13), magenta);
      // Gornji red: naizmjenični zeleni i cijan blokovi u magenta okviru.
      canvas.drawRect(
        Rect.fromLTWH(x0 + 1, top + 1, 6, 6),
        even ? green : cyan,
      );
      canvas.drawRect(
        Rect.fromLTWH(x0 + 9, top + 1, 6, 6),
        even ? cyan : green,
      );
      // Donji red: kameni pojas s magenta zupcima.
      canvas.drawRect(Rect.fromLTWH(x0, top + 7.5, step + 0.4, 5.5), stone);
      canvas.drawRect(Rect.fromLTWH(x0 + 5, top + 8.5, 5, 3), magenta);
      canvas.drawRect(Rect.fromLTWH(x0, h - 0.8, step + 0.4, 1.8), stoneDark);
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
      if (cx < -90 || cx > GameConfig.width + 90) continue;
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
    const pixel = 3.0;
    final width = _fuelSprite.first.length * pixel;
    final height = _fuelSprite.length * pixel;
    _drawSprite(
      canvas,
      _fuelSprite,
      _fuelPalette,
      cx - width / 2,
      groundY - height + 3,
      pixel,
      flash: flash,
    );
  }

  void _drawTurret(Canvas canvas, double cx, double groundY, bool flash) {
    const pixel = 3.2;
    final width = _turretSprite.first.length * pixel;
    final height = _turretSprite.length * pixel;
    final top = groundY - height + 3;

    // Kratki isprekidani mlaz prema brodu (dojava gdje je top).
    final pivot = Offset(cx, top + 2.0 * pixel);
    final angle = math.atan2(engine.shipY - pivot.dy, engine.shipX - pivot.dx);
    final dir = Offset(math.cos(angle), math.sin(angle));
    for (var d = 2.0; d < 20; d += 4.0) {
      final p = pivot + dir * d;
      canvas.drawRect(
        Rect.fromLTWH(p.dx - 2, p.dy - 2, 4, 4),
        Paint()..color = flash ? _white : (d < 10 ? _magenta : _brickRed),
      );
    }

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
    final flameHeight = flameTick ? 10.0 : 5.0;
    canvas.drawRect(
      Rect.fromLTWH(cx - 9, bottom, 7, flameHeight),
      Paint()..color = _yellow,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx + 2, bottom, 7, flameHeight),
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

    // Platforma (crveno-bijela baza na tlu).
    canvas.drawRect(
      Rect.fromLTWH(cx - 26, groundY - 12, 52, 6),
      Paint()..color = _red,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 36, groundY - 6, 72, 6),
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
          ..strokeWidth = 1.4
          ..color = _white.withValues(alpha: on ? 1.0 : 0.4),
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
          _drawMeteor(canvas, enemy, flash);
      }
    }
  }

  void _drawSaucer(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 3.8;
    final width = _saucerSprite.first.length * pixel;
    final height = _saucerSprite.length * pixel;
    _drawSprite(
      canvas,
      _saucerSprite,
      _saucerPalette,
      enemy.x - width / 2,
      enemy.y - height / 2,
      pixel,
      flash: flash,
    );
  }

  void _drawMissile(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 3.2;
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

  void _drawMeteor(Canvas canvas, AirEnemy enemy, bool flash) {
    const pixel = 4.4;
    final size = _meteorSprite.length * pixel;
    canvas.save();
    canvas.translate(enemy.x, enemy.y);
    canvas.rotate(enemy.age * 2.4);
    _drawSprite(
      canvas,
      _meteorSprite,
      _meteorPalette,
      -size / 2,
      -size / 2,
      pixel,
      flash: flash,
    );
    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // Projektili i brod
  // ---------------------------------------------------------------------------

  void _drawLasers(Canvas canvas) {
    final cyan = Paint()..color = _brightCyan;
    final yellow = Paint()..color = _yellow;
    final white = Paint()..color = _white;
    for (final laser in engine.lasers) {
      // Kratki kockasti mlaz: žuti rep, cijan sredina, bijeli vrh.
      canvas.drawRect(Rect.fromLTWH(laser.x - 22, laser.y - 2, 22, 4), yellow);
      canvas.drawRect(Rect.fromLTWH(laser.x - 14, laser.y - 3, 14, 6), cyan);
      canvas.drawRect(Rect.fromLTWH(laser.x - 5, laser.y - 3, 5, 6), white);
    }
  }

  void _drawBombs(Canvas canvas) {
    for (final bomb in engine.bombs) {
      final x = bomb.x;
      final y = bomb.y;
      // Kockasti trag iza bombe.
      canvas.drawRect(
        Rect.fromLTWH(x + 6, y - 18, 4, 4),
        Paint()..color = _orange,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + 8, y - 26, 3, 3),
        Paint()..color = _yellow,
      );
      // Tijelo bombe.
      canvas.drawRect(
        Rect.fromLTWH(x - 8, y - 4, 16, 8),
        Paint()..color = _red,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 4, y - 8, 8, 16),
        Paint()..color = _red,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 4, y - 4, 8, 8),
        Paint()..color = _yellow,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 2, y - 4, 4, 4),
        Paint()..color = _white,
      );
    }
  }

  void _drawShip(Canvas canvas) {
    if (!engine.playerAlive) return;
    final x = engine.shipX;
    final y = engine.shipY;
    final blinking =
        engine.invulnerable > 0 && (engine.time * 12).floor().isEven;
    if (blinking) return;

    const pixel = 3.5;
    final width = _shipSprite.first.length * pixel;
    final height = _shipSprite.length * pixel;
    final left = x - width / 2;
    final top = y - height / 2;

    // Kockasti plamen motora iza krme (crveno-žuto-narančasti jezičci).
    final tick = (engine.time * 26).floor() % 3;
    final length = 4 + tick;
    for (var i = 0; i < length; i++) {
      final color = i == length - 1 ? _red : (i == 0 ? _yellow : _orange);
      final h = i == 0 ? 8.0 : (i == length - 1 ? 4.0 : 6.0);
      canvas.drawRect(
        Rect.fromLTWH(left - (i + 1) * pixel, y - h / 2, pixel, h),
        Paint()..color = color,
      );
    }
    _drawSprite(canvas, _shipSprite, _shipPalette, left, top, pixel);
  }

  void _drawParticles(Canvas canvas) {
    final paint = Paint();
    for (final particle in engine.particles) {
      final alpha = (particle.life / particle.maxLife).clamp(0.0, 1.0);
      final s = math.max(4.0, particle.size * 2.6 * (0.5 + alpha * 0.5));
      paint.color = _mapColor(particle.color).withValues(alpha: alpha);
      // Kockasti cvjetni oblik eksplozije: srednji blok i četiri latice.
      canvas.drawRect(
        Rect.fromLTWH(particle.x - s / 2, particle.y - s / 2, s, s),
        paint,
      );
      final a = s * 0.58;
      canvas.drawRect(
        Rect.fromLTWH(particle.x - a / 2, particle.y - s * 1.15, a, s * 0.85),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(particle.x - a / 2, particle.y + s * 0.30, a, s * 0.85),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(particle.x - s * 1.15, particle.y - a / 2, s * 0.85, a),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(particle.x + s * 0.30, particle.y - a / 2, s * 0.85, a),
        paint,
      );
    }
  }

  void _drawFloatingTexts(Canvas canvas) {
    for (final text in engine.floatingTexts) {
      final alpha = (text.life / text.maxLife).clamp(0.0, 1.0);
      _drawPixelText(
        canvas,
        text.text,
        text.x,
        text.y,
        2.2,
        _mapColor(text.color).withValues(alpha: alpha),
        center: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // HUD (originalni raspored)
  // ---------------------------------------------------------------------------

  static const double _hudBottom = 100;
  static const double _bottomHudTop = 496;
  static const double _cellLeft = 60;
  static const double _cellWidth = 140;
  static const double _tableTop = 64;
  static const double _tableHeader = 20;
  static const double _tableBlock = 14;

  void _drawHud(Canvas canvas) {
    // 1UP + rezultat (lijevo).
    _drawPixelText(canvas, '1UP', 64, 5, 2.7, _white, xScale: 1.55);
    _drawPixelText(canvas, engine.score.toString(), 64, 28, 4.2, _yellow);

    // HIGH SCORE + rekord (sredina).
    _drawPixelText(
      canvas,
      'HIGH SCORE',
      GameConfig.width / 2,
      5,
      2.7,
      _white,
      center: true,
      xScale: 1.55,
    );
    _drawPixelText(
      canvas,
      math.max(engine.highScore, engine.score).toString(),
      GameConfig.width / 2,
      28,
      4.2,
      _yellow,
      center: true,
    );

    // Tablica faza: 1ST 2ND 3RD 4TH 5TH BASE.
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = _yellow;
    for (var i = 0; i < _stageCells.length; i++) {
      final left = _cellLeft + i * _cellWidth;
      final headerRect = Rect.fromLTWH(
        left,
        _tableTop,
        _cellWidth,
        _tableHeader,
      );
      final blockRect = Rect.fromLTWH(
        left,
        _tableTop + _tableHeader,
        _cellWidth,
        _tableBlock,
      );
      // Odrađene faze su crvene, tekuća i preostale ljubičaste (kao u videu).
      final reached = i < engine.stageIndex;
      canvas.drawRect(
        blockRect.deflate(2.5),
        Paint()..color = reached ? _red : _violet,
      );
      canvas.drawRect(headerRect, border);
      canvas.drawRect(blockRect, border);
      const cell = 2.7;
      _drawPixelText(
        canvas,
        _stageCells[i],
        headerRect.center.dx,
        headerRect.center.dy - (7 * cell) / 2,
        cell,
        _red,
        center: true,
        xScale: 1.35,
      );
    }
  }

  void _drawFuelGauge(Canvas canvas) {
    const left = 270.0;
    const top = 510.0;
    const width = 610.0;
    const height = 14.0;
    final ratio = (engine.fuel / GameConfig.maxFuel).clamp(0.0, 1.0);
    final low = ratio <= 0.22;
    final blink = (engine.time * 6).floor().isEven;

    // Prazan dio trake je plav, puni dio su žuto-narančaste pruge.
    canvas.drawRect(
      const Rect.fromLTWH(left, top, width, height),
      Paint()..color = low && blink ? _red : _blue,
    );
    final fillWidth = width * ratio;
    final yellowPaint = Paint()..color = _yellow;
    final orangePaint = Paint()..color = _orange;
    var x = 0.0;
    var stripe = 0;
    while (x < fillWidth) {
      final w = math.min(3.0, fillWidth - x);
      canvas.drawRect(
        Rect.fromLTWH(left + x, top, w, height),
        stripe.isEven ? yellowPaint : orangePaint,
      );
      x += 3;
      stripe++;
    }

    // Kao u originalu, nisko gorivo mijenja natpis FUEL u OIL.
    _drawPixelText(
      canvas,
      low ? 'OIL' : 'FUEL',
      64,
      505,
      2.7,
      low && blink ? _red : _yellow,
      xScale: 1.25,
    );

    // Zastavica nakon uništene glavne rakete (ostaje i u sljedećim krugovima).
    if (engine.rocketDestroyed || engine.missionCompleted) {
      const poleX = 902.0;
      const poleTop = 502.0;
      const poleBottom = 532.0;
      canvas.drawRect(
        const Rect.fromLTWH(poleX, poleTop, 3, poleBottom - poleTop),
        Paint()..color = _white,
      );
      canvas.drawRect(
        const Rect.fromLTWH(poleX + 3, poleTop + 2, 18, 10),
        Paint()..color = _red,
      );
      canvas.drawRect(
        const Rect.fromLTWH(poleX + 3, poleTop + 2, 9, 5),
        Paint()..color = _cyan,
      );
      canvas.drawRect(
        const Rect.fromLTWH(poleX + 12, poleTop + 7, 9, 5),
        Paint()..color = _white,
      );
      canvas.drawRect(
        const Rect.fromLTWH(poleX + 9, poleTop + 5, 3, 3),
        Paint()..color = _yellow,
      );
    }
  }

  void _drawLives(Canvas canvas) {
    const pixel = 1.8;
    final height = _shipSprite.length * pixel;
    final shown = math.min(6, engine.lives);
    for (var i = 0; i < shown; i++) {
      _drawSprite(
        canvas,
        _shipSprite,
        _shipPalette,
        64 + i * 27.0,
        GameConfig.height - height - 2,
        pixel,
      );
    }
    if (engine.lives > 6) {
      _drawPixelText(
        canvas,
        '+${engine.lives - 6}',
        64 + 6 * 27.0,
        525,
        1.8,
        _yellow,
      );
    }
  }

  void _drawScanlines(Canvas canvas) {
    final paint = Paint()..color = _black.withValues(alpha: 0.10);
    for (var y = 0.0; y < GameConfig.height; y += 4) {
      canvas.drawRect(Rect.fromLTWH(0, y, GameConfig.width, 1), paint);
    }
  }
}
