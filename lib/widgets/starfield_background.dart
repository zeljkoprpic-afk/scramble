import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Animirana zvjezdana pozadina za menije.
class StarfieldBackground extends StatefulWidget {
  const StarfieldBackground({super.key, this.child});

  final Widget? child;

  @override
  State<StarfieldBackground> createState() => _StarfieldBackgroundState();
}

class _StarfieldBackgroundState extends State<StarfieldBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _StarfieldPainter(_controller),
      child: widget.child,
    );
  }
}

class _StarfieldPainter extends CustomPainter {
  _StarfieldPainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.background, Color(0xFF0A1024), Color(0xFF04060D)],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = background);

    _blob(canvas, size, const Offset(0.2, 0.24), AppColors.pink, 0.055);
    _blob(canvas, size, const Offset(0.85, 0.66), AppColors.cyan, 0.05);
    _blob(canvas, size, const Offset(0.5, 0.48), AppColors.violet, 0.04);

    final t = animation.value;
    for (var i = 0; i < 130; i++) {
      final x = _seed(i) * size.width;
      final speed = 0.02 + _seed(i + 1000) * 0.06;
      final y = ((_seed(i + 2000) + t * speed * 10) % 1.0) * size.height;
      final layer = i % 3;
      final radius = 0.7 + layer * 0.7;
      final alpha = 0.24 + layer * 0.22;
      final color = layer == 2 ? AppColors.cyan : Colors.white;
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    final vignette = const RadialGradient(
      center: Alignment.center,
      radius: 1.0,
      colors: [Colors.transparent, Color(0x90000000)],
      stops: [0.55, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = vignette);
  }

  void _blob(
    Canvas canvas,
    Size size,
    Offset center,
    Color color,
    double opacity,
  ) {
    final radius = size.width * 0.7;
    final rect = Rect.fromCircle(
      center: Offset(center.dx * size.width, center.dy * size.height),
      radius: radius,
    );
    final shader = RadialGradient(
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: 0),
      ],
    ).createShader(rect);
    canvas.drawCircle(rect.center, radius, Paint()..shader = shader);
  }

  double _seed(int i) {
    final value = math.sin(i * 12.9898) * 43758.5453;
    return value - value.floorToDouble();
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) => false;
}
