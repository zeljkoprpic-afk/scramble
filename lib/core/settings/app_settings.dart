/// Korisničke postavke igre.
class AppSettings {
  const AppSettings({
    this.sound = true,
    this.haptics = true,
    this.reducedEffects = false,
  });

  final bool sound;
  final bool haptics;
  final bool reducedEffects;

  AppSettings copyWith({bool? sound, bool? haptics, bool? reducedEffects}) {
    return AppSettings(
      sound: sound ?? this.sound,
      haptics: haptics ?? this.haptics,
      reducedEffects: reducedEffects ?? this.reducedEffects,
    );
  }

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'haptics': haptics,
    'reducedEffects': reducedEffects,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    sound: json['sound'] as bool? ?? true,
    haptics: json['haptics'] as bool? ?? true,
    reducedEffects: json['reducedEffects'] as bool? ?? false,
  );
}
