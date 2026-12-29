import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/storage/app_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/neon_button.dart';
import '../../widgets/starfield_background.dart';
import '../game/game_screen.dart';
import '../history/history_screen.dart';
import '../how_to_play/how_to_play_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.storage, required this.settings});

  final AppStorage storage;
  final SettingsController settings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _highScore = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadHighScore();
  }

  Future<void> _loadHighScore() async {
    final value = await widget.storage.loadHighScore();
    if (!mounted) return;
    setState(() {
      _highScore = value;
      _loading = false;
    });
  }

  Future<void> _openGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          storage: widget.storage,
          settings: widget.settings,
          highScore: _highScore,
        ),
      ),
    );
    if (!mounted) return;
    final value = await widget.storage.loadHighScore();
    if (!mounted) return;
    setState(() => _highScore = value);
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(controller: widget.settings),
      ),
    );
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(storage: widget.storage),
      ),
    );
  }

  void _openHowTo() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const HowToPlayScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // U landscape orijentaciji (telefon, tableta, desktop) sadržaj
              // stane u dva stupca i cijeli izbornik je vidljiv bez skrolanja.
              final wide =
                  constraints.maxWidth >= 720 &&
                  constraints.maxWidth > constraints.maxHeight;
              if (wide) {
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 14, 28, 14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Row(
                        children: [
                          Expanded(flex: 4, child: _brand()),
                          const SizedBox(width: 28),
                          Expanded(flex: 5, child: _menu(compact: true)),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _brand(),
                        const SizedBox(height: 24),
                        _menu(compact: false),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _brand() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Logo(),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                AppColors.cyan,
                AppColors.violet,
                AppColors.pink,
              ],
            ).createShader(bounds),
            child: const Text(
              'SCRAMBLE',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 54,
                fontWeight: FontWeight.w900,
                letterSpacing: 5,
                color: Colors.white,
                shadows: [
                  Shadow(color: AppColors.cyan, blurRadius: 28),
                  Shadow(color: AppColors.pink, blurRadius: 52),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'NEON ARKADNA PUCAČINA',
          style: TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 4.5,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: AppColors.amber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'NAJBOLJI REZULTAT',
                  style: TextStyle(
                    fontFamily: 'Rajdhani',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                    color: AppColors.muted,
                  ),
                ),
              ),
              Text(
                _loading ? '------' : _highScore.toString().padLeft(6, '0'),
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: AppColors.amber,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menu({required bool compact}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NeonButton(
          label: 'IGRAJ',
          icon: Icons.play_arrow_rounded,
          onPressed: _openGame,
          expand: true,
        ),
        const SizedBox(height: 10),
        NeonButton(
          label: 'POVIJEST REZULTATA',
          icon: Icons.leaderboard_rounded,
          onPressed: _openHistory,
          filled: false,
          accent: AppColors.amber,
          expand: true,
        ),
        const SizedBox(height: 10),
        NeonButton(
          label: 'POSTAVKE',
          icon: Icons.tune_rounded,
          onPressed: _openSettings,
          filled: false,
          expand: true,
        ),
        const SizedBox(height: 10),
        NeonButton(
          label: 'KAKO IGRAŠ',
          icon: Icons.help_outline_rounded,
          onPressed: _openHowTo,
          filled: false,
          accent: AppColors.violet,
          expand: true,
        ),
        SizedBox(height: compact ? 16 : 24),
        Text(
          'POVUCI  •  LASER  •  BOMBA',
          style: TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 3,
            color: AppColors.muted.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'v${AppInfo.version}',
          style: TextStyle(
            fontFamily: 'Rajdhani',
            fontSize: 12,
            letterSpacing: 1.5,
            color: AppColors.muted.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF102A3A), Color(0xFF1B1233)],
        ),
        border: Border.all(
          color: AppColors.cyan.withValues(alpha: 0.45),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.cyan.withValues(alpha: 0.18),
            blurRadius: 34,
            spreadRadius: 4,
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Image.asset(
        'assets/icon/icon_foreground.png',
        errorBuilder: (_, _, _) => const Icon(
          Icons.flight_takeoff_rounded,
          color: AppColors.cyan,
          size: 44,
        ),
      ),
    );
  }
}
