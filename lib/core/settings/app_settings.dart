/// Korisničke postavke igre.
class AppSettings {
  const AppSettings({
    this.sound = true,
    this.haptics = true,
    this.reducedEffects = false,
    this.classicLook = true,
  });

  final bool sound;
  final bool haptics;
  final bool reducedEffects;

  /// Klasični arkadni izgled igre u duhu originalnog Scramblea (1981.).
  final bool classicLook;

  AppSettings copyWith({
    bool? sound,
    bool? haptics,
    bool? reducedEffects,
    bool? classicLook,
  }) {
    return AppSettings(
      sound: sound ?? this.sound,
      haptics: haptics ?? this.haptics,
      reducedEffects: reducedEffects ?? this.reducedEffects,
      classicLook: classicLook ?? this.classicLook,
    );
  }

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'haptics': haptics,
    'reducedEffects': reducedEffects,
    'classicLook': classicLook,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    sound: json['sound'] as bool? ?? true,
    haptics: json['haptics'] as bool? ?? true,
    reducedEffects: json['reducedEffects'] as bool? ?? false,
    classicLook: json['classicLook'] as bool? ?? true,
  );
}
