/// Fiksne dimenzije logičkog svijeta igre.
///
/// Canvas se skalira na ekran, pa su sve pozicije i brzine izražene u ovim
/// jedinicama. Omjer 960:540 odgovara vodoravnom (landscape) telefonu.
class GameConfig {
  const GameConfig._();

  static const double width = 960;
  static const double height = 540;

  /// Visina pojasa HUD-a na vrhu ekrana (crta ga painter).
  static const double hudHeight = 46;

  /// Brod
  static const double shipMinX = 64;
  static const double shipMaxX = 430;
  static const double shipMinY = 64;
  static const double shipMaxY = 470;
  static const double shipStartX = 220;
  static const double shipStartY = 280;
  static const double shipRadius = 13;
  static const double shipSpeed = 320;

  /// Skrolanje svijeta
  static const double baseScrollSpeed = 120;
  static const double scrollSpeedPerLoop = 13;

  /// Oružje
  static const double laserSpeed = 780;
  static const double laserCooldown = 0.16;
  static const int maxLasers = 3;
  static const double bombCooldown = 0.34;
  static const int maxBombs = 3;

  /// Bomba zadržava dio brzine broda i pada naprijed u luku (parabola).
  static const double bombForwardSpeed = 115;
  static const double bombInitialFallSpeed = 40;
  static const double bombGravity = 460;
  static const double bombRadius = 8;
  static const double explosionRadius = 44;

  /// Gorivo
  static const double maxFuel = 100;
  static const double fuelDrain = 4.2;
  static const double fuelDrainPerLoop = 0.3;
  static const double fuelPerTank = 36;
  static const double lowFuelThreshold = 22;
  static const double lowFuelInterval = 0.55;
  static const double respawnFuel = 55;

  /// Životi
  static const int startLives = 3;
  static const double respawnDelay = 1.2;
  static const double invulnerableTime = 2.2;
  static const int extraLifeEvery = 10000;

  /// Sitni efekti
  static const double bannerDuration = 2.4;
  static const int maxParticles = 280;
}
