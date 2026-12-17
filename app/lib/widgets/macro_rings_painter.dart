import 'dart:math';
import 'package:flutter/material.dart';

class RingMetric {
  final String label;
  final double current;
  final double target;
  final Color color;

  const RingMetric(this.label, this.current, this.target, this.color);
  double get progress => target > 0 ? (current / target).clamp(0.0, 1.5) : 0.0;
}

class MacroRingsWidget extends StatelessWidget {
  final List<RingMetric> metrics;
  const MacroRingsWidget({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (_, anim, __) => SizedBox(
        width: 240,
        height: 240,
        child: CustomPaint(painter: _MacroRingsPainter(metrics, anim)),
      ),
    );
  }
}

class _MacroRingsPainter extends CustomPainter {
  final List<RingMetric> metrics;
  final double anim;
  _MacroRingsPainter(this.metrics, this.anim);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 14.0;
    const gap = 5.0;
    double r = (min(size.width, size.height) / 2) - stroke;

    for (final m in metrics) {
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = m.color.withOpacity(0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -pi / 2,
        2 * pi * min(m.progress, 1.0) * anim,
        false,
        Paint()
          ..color = m.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      r -= (stroke + gap);
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRingsPainter old) => old.anim != anim || old.metrics != metrics;
}
