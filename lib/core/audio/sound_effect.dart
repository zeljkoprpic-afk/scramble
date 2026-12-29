/// Zvučni efekti igre i pripadajuće datoteke u `assets/`.
enum SoundEffect {
  laser('audio/laser.wav'),
  bomb('audio/bomb.wav'),
  explosion('audio/explosion.wav'),
  playerHit('audio/player_hit.wav'),
  pickup('audio/pickup.wav'),
  lowFuel('audio/low_fuel.wav'),
  stageClear('audio/stage_clear.wav'),
  rocket('audio/rocket.wav'),
  extraLife('audio/extra_life.wav'),
  gameOver('audio/game_over.wav'),
  record('audio/record.wav'),
  uiClick('audio/ui_click.wav');

  const SoundEffect(this.asset);

  /// Putanja relativna na `assets/` (audioplayers dodaje prefiks).
  final String asset;
}
