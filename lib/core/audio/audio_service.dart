import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_effect.dart';

/// Servis za zvučne efekte s malim bazenom playera.
///
/// Inicijalizira se iz `main()`; ako se ne inicijalizira (npr. u testovima),
/// svi pozivi su sigurni i ne rade ništa.
///
/// Android zna otpustiti native playere kad aplikacija izgubi audio focus
/// (pozadina, dolazni poziv, druga aplikacija). Zato servis podržava
/// [revive] (obnova nakon povratka u prvi plan) i sam se oporavlja ako
/// puštanje zvuka ne uspije.
class AudioService {
  AudioService._();

  static final AudioService instance = AudioService._();

  final Map<SoundEffect, _VoicePool> _pools = {};
  bool _ready = false;
  bool _enabled = true;
  bool _initializing = false;
  bool _contextConfigured = false;
  bool _lowLatency = true;
  bool _reviveScheduled = false;
  bool _fellBack = false;
  bool _unlocked = false;

  static const Map<SoundEffect, Duration> _minInterval = {
    SoundEffect.laser: Duration(milliseconds: 38),
    SoundEffect.explosion: Duration(milliseconds: 55),
    SoundEffect.lowFuel: Duration(milliseconds: 180),
  };
  final Map<SoundEffect, DateTime> _lastPlayedAt = {};

  bool get enabled => _enabled;
  bool get ready => _ready;

  Future<void> init({required bool enabled}) async {
    _enabled = enabled;
    if (_ready || _initializing) return;
    _initializing = true;
    try {
      // Izvori se učitavaju jednom pri init-u, a puštanje koristi
      // stop/resume (bez ponovnog setSource koji je uzrokovao zapinjanje).
      _lowLatency = true;
      await _configureAudioContext();
      await _createPools();
      _ready = true;
    } on Object catch (error) {
      _ready = false;
      debugPrint('AudioService init failed: $error');
    } finally {
      _initializing = false;
    }
  }

  /// Android: ne otimaj audio focus drugim aplikacijama — inače nam ga
  /// sustav trajno oduzme i zvuk ostane utišan.
  Future<void> _configureAudioContext() async {
    if (_contextConfigured) return;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
          respectSilence: false,
          stayAwake: false,
        ).build(),
      );
      _contextConfigured = true;
    } on Object catch (error) {
      debugPrint('Audio context setup failed: $error');
    }
  }

  Future<void> _createPools() async {
    for (final pool in _pools.values) {
      await pool.dispose();
    }
    _pools.clear();

    for (final effect in SoundEffect.values) {
      final voices = switch (effect) {
        SoundEffect.laser || SoundEffect.explosion || SoundEffect.pickup => 2,
        _ => 1,
      };
      final players = <AudioPlayer>[];
      for (var i = 0; i < voices; i++) {
        final player = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setPlayerMode(
          _lowLatency ? PlayerMode.lowLatency : PlayerMode.mediaPlayer,
        );
        await player.setVolume(0.85);
        await player.setSource(AssetSource(effect.asset));
        players.add(player);
      }
      _pools[effect] = _VoicePool(effect, players);
    }
  }

  /// Obnovi playere nakon povratka aplikacije u prvi plan.
  Future<void> revive() async {
    if (!_enabled) return;
    if (!_ready) {
      await init(enabled: _enabled);
      return;
    }
    try {
      for (final pool in _pools.values) {
        await pool.reload();
      }
    } on Object catch (error) {
      debugPrint('AudioService revive failed, rebuilding: $error');
      _ready = false;
      await init(enabled: _enabled);
    }
  }

  void setEnabled(bool value) {
    _enabled = value;
    if (!value) {
      stopAll();
    } else if (!_ready) {
      unawaited(init(enabled: true));
    }
  }

  /// Preglednici (Chrome, Safari) puštaju zvuk tek nakon što se prvi zvuk
  /// pokrene unutar korisničkog dodira. Igra sve zvukove pušta iz tickera,
  /// pa prvi dodir iskoristimo za "otključavanje" audija.
  void unlock() {
    if (_unlocked || !_enabled || !_ready) return;
    _unlocked = true;
    play(SoundEffect.uiClick);
  }

  void play(SoundEffect effect) {
    if (!_enabled || !_ready) return;

    // Isti efekt se ne pušta češće od intervala — sprječava klipovanje
    // i preopterećenje playera kod brze paljbe.
    final minInterval = _minInterval[effect];
    if (minInterval != null) {
      final now = DateTime.now();
      final last = _lastPlayedAt[effect];
      if (last != null && now.difference(last) < minInterval) return;
      _lastPlayedAt[effect] = now;
    }

    final pool = _pools[effect];
    if (pool == null) return;
    unawaited(
      _playFromPool(pool).catchError((Object error) {
        debugPrint('Audio playback failed: $error');
        _scheduleRevive();
      }),
    );
  }

  /// Pušta već učitani izvor bez ponovnog `setSource` (to je uzrokovalo
  /// zapinjanje i trošenje SoundPool resursa na Androidu).
  Future<void> _playFromPool(_VoicePool pool) async {
    final player = pool.next();
    await player.stop();
    await player.resume();
  }

  /// Ako puštanje ne uspije, pokušaj obnovu; u krajnjem slučaju prijeđi
  /// na mediaPlayer (lowLatency/SoundPool ne radi na svim uređajima).
  void _scheduleRevive() {
    if (_reviveScheduled) return;
    _reviveScheduled = true;
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 400), () async {
        _reviveScheduled = false;
        if (!_enabled || _initializing) return;
        await revive();
        if (_fellBack || _ready == false) return;
        _fellBack = true;
        _lowLatency = false;
        _ready = false;
        await init(enabled: _enabled);
      }),
    );
  }

  void stopAll() {
    for (final pool in _pools.values) {
      for (final player in pool.players) {
        unawaited(player.stop().catchError((Object _) {}));
      }
    }
  }
}

class _VoicePool {
  _VoicePool(this.effect, this.players);

  final SoundEffect effect;
  final List<AudioPlayer> players;
  int _index = 0;

  AudioPlayer next() {
    final player = players[_index % players.length];
    _index = (_index + 1) % players.length;
    return player;
  }

  Future<void> reload() async {
    for (final player in players) {
      await player.stop();
      await player.setVolume(0.85);
      await player.setSource(AssetSource(effect.asset));
    }
  }

  Future<void> dispose() async {
    for (final player in players) {
      try {
        await player.dispose();
      } on Object catch (error) {
        debugPrint('Audio player dispose failed: $error');
      }
    }
  }
}
