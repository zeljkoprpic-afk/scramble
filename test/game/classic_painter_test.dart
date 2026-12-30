import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scramble/core/settings/app_settings.dart';
import 'package:scramble/game/classic_painter.dart';
import 'package:scramble/game/game_config.dart';
import 'package:scramble/game/game_engine.dart';
import 'package:scramble/game/game_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void paintClassic(GameEngine engine) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(1.5, 1.5);
    ClassicScenePainter(engine).paint(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1440, 810);
    expect(image.width, 1440);
    image.dispose();
    picture.dispose();
  }

  test('klasični renderer crta sve faze i vrste entiteta bez greške', () {
    final engine = GameEngine(
      settings: const AppSettings(classicLook: true),
      random: Random(3),
    );
    expect(engine.classicLook, isTrue);

    for (var stage = 0; stage < 6; stage++) {
      expect(engine.stageIndex, stage);
      // Kratka simulacija da se spawnaju protivnici i stvore projektili.
      engine.playerAlive = true;
      engine.invulnerable = 100;
      engine.lives = 3;
      engine.setFiring(true);
      engine.setBombing(true);
      for (var i = 0; i < 160; i++) {
        engine.fuel = GameConfig.maxFuel;
        engine.update(0.03);
      }

      // Uključi sve HUD/efektne elemente: nisko gorivo, štit, tresenje,
      // bljesak, banner i više od 5 života.
      engine.fuel = 10;
      engine.invulnerable = 1.5;
      engine.shake = 0.8;
      engine.flash = 0.4;
      engine.lives = 7;
      paintClassic(engine);

      // Smanjeni efekti isključuju CRT linije i smanjuju tresenje.
      engine.applySettings(
        const AppSettings(classicLook: true, reducedEffects: true),
      );
      paintClassic(engine);
      engine.applySettings(const AppSettings(classicLook: true));

      if (stage < 5) {
        engine.stageScroll = engine.stage.length - 0.01;
        engine.update(0.1);
      }
    }
  });

  test('klasični renderer radi u stanju pauze i game overa', () {
    final engine = GameEngine(
      settings: const AppSettings(classicLook: true),
      random: Random(9),
    );
    engine.update(0.5);
    paintClassic(engine);

    engine.pause();
    paintClassic(engine);
    engine.resume();

    engine.lives = 1;
    engine.playerAlive = true;
    engine.invulnerable = 0;
    engine.fuel = 0;
    engine.update(0.05);
    expect(engine.phase, GamePhase.gameOver);
    paintClassic(engine);
  });
}
