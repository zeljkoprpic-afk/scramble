import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scramble/app.dart';
import 'package:scramble/core/settings/app_settings.dart';
import 'package:scramble/core/settings/settings_controller.dart';
import 'package:scramble/core/storage/app_storage.dart';
import 'package:scramble/features/game/game_screen.dart';
import 'package:scramble/features/history/history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<SettingsController> pumpApp(WidgetTester tester) async {
    final storage = AppStorage();
    final controller = SettingsController(
      initial: const AppSettings(),
      storage: storage,
    );
    await tester.pumpWidget(
      ScrambleApp(storage: storage, settings: controller),
    );
    await tester.pump(const Duration(milliseconds: 80));
    return controller;
  }

  Future<void> pumpRoute(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('početni ekran prikazuje naslov i glavne akcije', (tester) async {
    await pumpApp(tester);

    expect(find.text('SCRAMBLE'), findsOneWidget);
    expect(find.text('IGRAJ'), findsOneWidget);
    expect(find.text('POVIJEST REZULTATA'), findsOneWidget);
    expect(find.text('POSTAVKE'), findsOneWidget);
    expect(find.text('KAKO IGRAŠ'), findsOneWidget);
    expect(find.text('NAJBOLJI REZULTAT'), findsOneWidget);
  });

  testWidgets('povijest prikazuje rezultate od najvećeg prema manjem', (
    tester,
  ) async {
    final storage = AppStorage();
    await storage.recordScore(
      runId: 1,
      score: 320,
      stage: 2,
      loop: 1,
      date: DateTime(2026, 12, 20, 18, 5),
    );
    await storage.recordScore(
      runId: 2,
      score: 1750,
      stage: 4,
      loop: 2,
      date: DateTime(2026, 12, 28, 21, 30),
    );
    await storage.recordScore(
      runId: 3,
      score: 640,
      stage: 3,
      loop: 1,
      date: DateTime(2026, 12, 25, 9, 15),
    );

    await pumpApp(tester);
    await tester.tap(find.text('POVIJEST REZULTATA'));
    await pumpRoute(tester);

    final history = find.byType(HistoryScreen);
    Finder inHistory(String text) =>
        find.descendant(of: history, matching: find.text(text));

    expect(inHistory('POVIJEST'), findsOneWidget);
    expect(inHistory('TOP 20 NAJBOLJIH REZULTATA'), findsOneWidget);
    expect(inHistory('001750'), findsOneWidget);
    expect(inHistory('000640'), findsOneWidget);
    expect(inHistory('000320'), findsOneWidget);
    expect(inHistory('FAZA 4/6  ·  KRUG 2'), findsOneWidget);
    expect(inHistory('FAZA 3/6  ·  KRUG 1'), findsOneWidget);
    expect(inHistory('FAZA 2/6  ·  KRUG 1'), findsOneWidget);
    expect(inHistory('28.12.2026.'), findsOneWidget);
    expect(inHistory('21:30'), findsOneWidget);

    final top = tester.getTopLeft(inHistory('001750')).dy;
    final middle = tester.getTopLeft(inHistory('000640')).dy;
    final low = tester.getTopLeft(inHistory('000320')).dy;
    expect(top, lessThan(middle));
    expect(middle, lessThan(low));
  });

  testWidgets('prazna povijest pokazuje poruku', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('POVIJEST REZULTATA'));
    await pumpRoute(tester);

    expect(find.text('JOŠ NEMA REZULTATA'), findsOneWidget);
  });

  testWidgets(
    'postavke mijenjaju vibraciju, smanjene efekte i klasični izgled',
    (tester) async {
      final controller = await pumpApp(tester);

      await tester.tap(find.text('POSTAVKE'));
      await pumpRoute(tester);

      expect(find.text('Zvuk'), findsOneWidget);
      expect(find.text('Vibracija'), findsOneWidget);
      expect(find.text('Smanjeni efekti'), findsOneWidget);
      expect(find.text('Klasični izgled'), findsOneWidget);
      expect(controller.haptics, isTrue);
      expect(controller.reducedEffects, isFalse);
      expect(controller.classicLook, isFalse);

      await tester.tap(find.byType(Switch).at(1));
      await tester.pump();
      expect(controller.haptics, isFalse);

      await tester.tap(find.byType(Switch).at(2));
      await tester.pump();
      expect(controller.reducedEffects, isTrue);
      expect(controller.sound, isTrue);

      await tester.tap(find.byType(Switch).at(3));
      await tester.pump();
      expect(controller.classicLook, isTrue);
    },
  );

  testWidgets('klasični izgled se primjenjuje u igri', (tester) async {
    final controller = await pumpApp(tester);
    await controller.setClassicLook(true);

    await tester.tap(find.text('IGRAJ'));
    await pumpRoute(tester);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(GameScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('upute za igru prikazuju sve sekcije', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('KAKO IGRAŠ'));
    await pumpRoute(tester);

    expect(find.text('CILJ'), findsOneWidget);
    expect(find.text('KONTROLE'), findsOneWidget);
    expect(find.text('GORIVO I ŽIVOTI'), findsOneWidget);
    expect(find.text('NEPRIJATELJI I BODOVI'), findsOneWidget);
    expect(find.text('SAVJETI'), findsOneWidget);
  });

  testWidgets('igra se otvara, pauza radi i početna vraća na izbornik', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('IGRAJ'));
    await pumpRoute(tester);

    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(find.text('LASER'), findsOneWidget);
    expect(find.text('BOMBA'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('PAUZA'), findsOneWidget);

    await tester.tap(find.text('NASTAVI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('PAUZA'), findsNothing);

    // Tipkovnica: P pauzira i nastavlja igru.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('PAUZA'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('PAUZA'), findsNothing);

    // Isprva ponovno pokreni pa izađi na početnu.
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('ISPOČETKA'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('PAUZA'), findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('POČETNA'));
    await pumpRoute(tester);

    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('SCRAMBLE'), findsOneWidget);
  });

  testWidgets('držanje gumba LASER i BOMBA ne ruši igru', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('IGRAJ'));
    await pumpRoute(tester);

    final laser = tester.getCenter(find.text('LASER'));
    final bomb = tester.getCenter(find.text('BOMBA'));
    final first = await tester.startGesture(laser);
    final second = await tester.startGesture(bomb);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));

    // Povlačenje trećim prstom pomiče brod dok su gumbi pritisnuti.
    final drag = await tester.startGesture(const Offset(200, 280));
    await drag.moveBy(const Offset(60, -30));
    await tester.pump(const Duration(milliseconds: 100));
    await drag.up();
    await first.up();
    await second.up();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
  });
}
