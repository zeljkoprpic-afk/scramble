import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/audio/audio_service.dart';
import '../../core/audio/sound_effect.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/starfield_background.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) => Column(
                  children: [
                    _Header(onBack: () => Navigator.of(context).pop()),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                        children: [
                          const _SectionLabel('IGRA'),
                          GlassCard(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: [
                                _ToggleRow(
                                  icon: Icons.volume_up_rounded,
                                  title: 'Zvuk',
                                  subtitle: 'Retro efekti za laser, bombe, eksplozije i skupljanje goriva.',
                                  value: controller.sound,
                                  onChanged: (value) {
                                    controller.setSound(value);
                                    if (value) {
                                      AudioService.instance.play(
                                        SoundEffect.uiClick,
                                      );
                                    }
                                  },
                                ),
                                const _Divider(),
                                _ToggleRow(
                                  icon: Icons.vibration_rounded,
                                  title: 'Vibracija',
                                  subtitle: 'Kratki odziv na pogodak i uništeni brod.',
                                  value: controller.haptics,
                                  onChanged: controller.setHaptics,
                                ),
                                const _Divider(),
                                _ToggleRow(
                                  icon: Icons.speed_rounded,
                                  title: 'Smanjeni efekti',
                                  subtitle: 'Manje čestica i sjaja — lakše za starije uređaje.',
                                  value: controller.reducedEffects,
                                  onChanged: controller.setReducedEffects,
                                ),
                                const _Divider(),
                                _ToggleRow(
                                  icon: Icons.videogame_asset_rounded,
                                  title: 'Klasični izgled',
                                  subtitle: 'Zadano: grafika u duhu originalnog Scramblea (1981.) uz CRT linije.',
                                  value: controller.classicLook,
                                  onChanged: controller.setClassicLook,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const _SectionLabel('UPRAVLJANJE'),
                          const GlassCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ControlLine(
                                  icon: Icons.touch_app_rounded,
                                  text: 'Dodir: povuci prstom po ekranu za kretanje gore-dolje i lijevo-desno.',
                                ),
                                SizedBox(height: 12),
                                _ControlLine(
                                  icon: Icons.track_changes_rounded,
                                  text: 'Gumbi LASER i BOMBA: drži za neprekidnu paljbu, odnosno bombardiranje.',
                                ),
                                SizedBox(height: 12),
                                _ControlLine(
                                  icon: Icons.keyboard_rounded,
                                  text: 'Tipkovnica: strelice ili W A S D za kretanje, Space za laser, X za bombu, P ili Esc za pauzu.',
                                ),
                                SizedBox(height: 12),
                                _ControlLine(
                                  icon: Icons.mouse_rounded,
                                  text: 'Miš: povuci za kretanje, a gumbe LASER i BOMBA pritišći klikom.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const _SectionLabel('O IGRI'),
                          const GlassCard(
                            accent: AppColors.violet,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${AppInfo.name}  •  v${AppInfo.version}',
                                  style: TextStyle(
                                    fontFamily: 'Orbitron',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                    color: AppColors.text,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '${AppInfo.tagline}. Preleti šest faza, čuvaj gorivo, uništi '
                                  'raketnu bazu i obori vlastiti rekord. Sve se sprema lokalno na uređaju.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Natrag',
          ),
          const Expanded(
            child: Text(
              'POSTAVKE',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.4,
                color: AppColors.text,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Rajdhani',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 3,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          Icon(icon, color: AppColors.cyan, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ControlLine extends StatelessWidget {
  const _ControlLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: AppColors.violet),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.35,
              color: AppColors.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 52,
      endIndent: 12,
      color: AppColors.surfaceHigh.withValues(alpha: 0.8),
    );
  }
}
