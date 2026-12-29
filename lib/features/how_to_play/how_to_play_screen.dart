import 'package:flutter/material.dart';

import '../../core/audio/audio_service.dart';
import '../../core/audio/sound_effect.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/starfield_background.dart';

/// Upute za igru — cilj, kontrole, gorivo, životi, neprijatelji i savjeti.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  void _close(BuildContext context) {
    AudioService.instance.play(SoundEffect.uiClick);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      const _InfoCard(
        icon: Icons.flag_rounded,
        accent: AppColors.cyan,
        title: 'CILJ',
        children: [
          _Paragraph(
            'Preleti svih 6 faza: otvoreni teren, planinski klanac, špilju, '
            'duboku špilju, neprijateljsku bazu i raketnu bazu. U posljednjoj '
            'fazi uništi raketu za veliki bonus.',
          ),
          _Paragraph(
            'Nakon šeste faze krug počinje iznova — svijet klizi brže, '
            'neprijatelja je više, a gorivo se troši brže.',
          ),
        ],
      ),
      const _InfoCard(
        icon: Icons.gamepad_rounded,
        accent: AppColors.violet,
        title: 'KONTROLE',
        children: [
          _Bullet(
            'Dodir: povuci prstom po ekranu za kretanje gore-dolje i lijevo-desno.',
          ),
          _Bullet(
            'Gumbi LASER i BOMBA: drži za neprekidnu paljbu, odnosno bombardiranje.',
          ),
          _Bullet(
            'Tipkovnica: strelice ili W A S D za kretanje, Space za laser, X za bombu, P ili Esc za pauzu.',
          ),
          _Bullet(
            'Miš: povuci za kretanje, a gumbe LASER i BOMBA pritišći klikom.',
          ),
        ],
      ),
      const _InfoCard(
        icon: Icons.local_gas_station_rounded,
        accent: AppColors.green,
        title: 'GORIVO I ŽIVOTI',
        children: [
          _Bullet('Gorivo se stalno troši. Kad padne na nulu, gubiš život.'),
          _Bullet('Uništi zelene spremnike goriva (+36) — laserom ili bombom.'),
          _Bullet(
            'Imaš 3 broda. Sudar s terenom, neprijateljem ili projektilom košta život.',
          ),
          _Bullet(
            'Nakon gubitka broda slijedi kratka neranjivost. Svakih 10 000 bodova dobivaš dodatni život.',
          ),
        ],
      ),
      const _InfoCard(
        icon: Icons.stars_rounded,
        accent: AppColors.amber,
        title: 'NEPRIJATELJI I BODOVI',
        children: [
          _ScoreLine(label: 'NLO tanjur', points: '40', color: AppColors.pink),
          _ScoreLine(
            label: 'Samonavodeća raketa',
            points: '50',
            color: AppColors.red,
          ),
          _ScoreLine(
            label: 'Vatrena kugla',
            points: '30',
            color: AppColors.amber,
          ),
          _ScoreLine(label: 'Top na tlu', points: '80', color: AppColors.red),
          _ScoreLine(
            label: 'Spremnik goriva',
            points: '100 + gorivo',
            color: AppColors.green,
          ),
          _ScoreLine(
            label: 'Raketa na kraju 6. faze',
            points: '1000',
            color: AppColors.violet,
          ),
        ],
      ),
      const _InfoCard(
        icon: Icons.lightbulb_rounded,
        accent: AppColors.pink,
        title: 'SAVJETI',
        children: [
          _Bullet(
            'Bombe eksplodiraju u krugu i čiste i zračne i kopnene ciljeve — štedi ih za gomile.',
          ),
          _Bullet(
            'Topovi na tlu lansiraju rakete koje te slijede. Uništi ih laserom s udaljenosti.',
          ),
          _Bullet('U špiljama pazi na strop — drži brod po sredini prolaza.'),
          _Bullet(
            'Raketa u 6. fazi ima 4 pogotka. Počni je gađati na vrijeme, prije nego izleti s ekrana.',
          ),
        ],
      ),
    ];

    return Scaffold(
      body: StarfieldBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                children: [
                  _Header(onBack: () => _close(context)),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 780;
                        if (wide) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    children: [
                                      cards[0],
                                      const SizedBox(height: 14),
                                      cards[1],
                                      const SizedBox(height: 14),
                                      cards[2],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    children: [
                                      cards[3],
                                      const SizedBox(height: 14),
                                      cards[4],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                          child: Column(
                            children: [
                              for (var i = 0; i < cards.length; i++) ...[
                                cards[i],
                                if (i < cards.length - 1)
                                  const SizedBox(height: 14),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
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
            child: Column(
              children: [
                Text(
                  'KAKO IGRAŠ',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.4,
                    color: AppColors.text,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'SAVJETI ZA PREŽIVLJAVANJE',
                  style: TextStyle(
                    fontFamily: 'Rajdhani',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      accent: accent,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          height: 1.4,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 7, right: 10),
            child: Icon(Icons.circle, size: 5, color: AppColors.cyan),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.38,
                color: AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.label,
    required this.points,
    required this.color,
  });

  final String label;
  final String points;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          Text(
            points,
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
