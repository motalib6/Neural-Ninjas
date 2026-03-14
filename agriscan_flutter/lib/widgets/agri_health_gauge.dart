import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../theme/m3_theme.dart';

/// M3 styled circular health gauge for Android
/// Auto-colors: green (≥70), orange (≥40), red (<40)
class AgriHealthGauge extends StatefulWidget {
  final double score;
  final double size;
  final bool showLabel;
  final bool animate;

  const AgriHealthGauge({
    super.key,
    required this.score,
    this.size = 140,
    this.showLabel = true,
    this.animate = true,
  });

  @override
  State<AgriHealthGauge> createState() => _AgriHealthGaugeState();
}

class _AgriHealthGaugeState extends State<AgriHealthGauge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _anim = Tween<double>(begin: 0, end: widget.score).animate(_ctrl);
    if (widget.animate) {
      _ctrl.forward();
    } else {
      _ctrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(AgriHealthGauge old) {
    super.didUpdateWidget(old);
    if (old.score != widget.score) {
      _anim = Tween<double>(begin: 0, end: widget.score).animate(_ctrl);
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String get label {
    if (widget.score >= 70) return 'Healthy 🌿';
    if (widget.score >= 40) return 'Stressed ⚠️';
    return 'Critical 🔴';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _anim,
      builder: (ctx, _) {
        final val = _anim.value;
        final color = AgriM3Theme.healthColor(val);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _M3GaugePainter(
                  progress: val / 100,
                  color: color,
                  trackColor: scheme.surfaceContainerHighest,
                  strokeWidth: widget.size * 0.1,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${val.round()}%',
                        style: TextStyle(
                          fontSize: widget.size * 0.24,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      if (widget.showLabel)
                        Text(
                          'Health',
                          style: TextStyle(
                            fontSize: widget.size * 0.1,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.showLabel) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _M3GaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  _M3GaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    const startAngle = math.pi * 0.75;
    const sweepMax = math.pi * 1.5;

    // Track
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepMax,
      false,
      Paint()
        ..color = trackColor
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Fill
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepMax * progress,
        false,
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _M3GaugePainter old) =>
      old.progress != progress || old.color != color;
}
