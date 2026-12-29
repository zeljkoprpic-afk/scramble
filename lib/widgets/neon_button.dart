import 'package:flutter/material.dart';

import '../core/audio/audio_service.dart';
import '../core/audio/sound_effect.dart';
import '../core/theme/app_theme.dart';

/// Neon gumb s gradijentom ili prozirnom varijantom.
class NeonButton extends StatelessWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = true,
    this.expand = false,
    this.accent = AppColors.cyan,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool filled;
  final bool expand;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: filled ? AppColors.background : accent),
            const SizedBox(width: 10),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: filled ? AppColors.background : accent,
            ),
          ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: filled
            ? LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [accent, AppColors.violet],
              )
            : null,
        color: filled ? null : AppColors.surface.withValues(alpha: 0.55),
        borderRadius: radius,
        border: Border.all(
          color: accent.withValues(alpha: filled ? 0.0 : 0.55),
          width: 1.2,
        ),
        boxShadow: filled
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 22,
                  spreadRadius: 1,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: () {
            AudioService.instance.play(SoundEffect.uiClick);
            onPressed();
          },
          borderRadius: radius,
          splashColor: accent.withValues(alpha: 0.2),
          highlightColor: accent.withValues(alpha: 0.08),
          child: content,
        ),
      ),
    );
  }
}
