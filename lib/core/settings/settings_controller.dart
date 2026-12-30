import 'package:flutter/foundation.dart';

import '../audio/audio_service.dart';
import '../storage/app_storage.dart';
import 'app_settings.dart';

/// Drži i sprema korisničke postavke.
class SettingsController extends ChangeNotifier {
  SettingsController({required AppSettings initial, AppStorage? storage})
    // ignore: prefer_initializing_formals
    : _settings = initial,
      // ignore: prefer_initializing_formals
      _storage = storage;

  AppSettings _settings;
  final AppStorage? _storage;

  AppSettings get settings => _settings;
  bool get sound => _settings.sound;
  bool get haptics => _settings.haptics;
  bool get reducedEffects => _settings.reducedEffects;
  bool get classicLook => _settings.classicLook;

  Future<void> _apply(AppSettings value) async {
    _settings = value;
    notifyListeners();
    await _storage?.saveSettings(value);
  }

  Future<void> setSound(bool value) {
    AudioService.instance.setEnabled(value);
    return _apply(_settings.copyWith(sound: value));
  }

  Future<void> setHaptics(bool value) =>
      _apply(_settings.copyWith(haptics: value));

  Future<void> setReducedEffects(bool value) =>
      _apply(_settings.copyWith(reducedEffects: value));

  Future<void> setClassicLook(bool value) =>
      _apply(_settings.copyWith(classicLook: value));
}
