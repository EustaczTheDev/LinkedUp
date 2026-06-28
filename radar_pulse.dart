// lib/ui/widgets/radar_pulse.dart
import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Animated radar-style pulse — shown while scanning for devices
class RadarPulse extends StatefulWidget {
  final bool active;
  final double size;

  const RadarPulse({super.key, required this.active, this.size = 200});

  @override
  State<RadarPulse> createState() => _RadarPulseState();
}

class _RadarPulseState extends State<RadarPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _anim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(RadarPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (_, __) => CustomPaint(
          painter: _RadarPainter(
            progress: _anim.value,
            active: widget.active,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final bool active;

  _RadarPainter({required this.progress, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // Static rings
    for (int i = 1; i <= 3; i++) {
      final paint = Paint()
        ..color = AppTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawCircle(center, maxRadius * i / 3, paint);
    }

    // Center dot
    canvas.drawCircle(
      center,
      6,
      Paint()..color = AppTheme.accent,
    );

    if (!active) return;

    // Expanding pulse ring
    final pulseRadius = maxRadius * progress;
    final alpha = (1.0 - progress);
    final pulsePaint = Paint()
      ..color = AppTheme.accent.withOpacity(alpha * 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, pulseRadius, pulsePaint);

    // Sweep line
    final sweepAngle = progress * 2 * pi;
    final sweepEnd = Offset(
      center.dx + maxRadius * cos(sweepAngle - pi / 2),
      center.dy + maxRadius * sin(sweepAngle - pi / 2),
    );
    canvas.drawLine(
      center,
      sweepEnd,
      Paint()
        ..color = AppTheme.accent.withOpacity(0.5)
        ..strokeWidth = 1.5,
    );

    // Gradient sweep fill
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: sweepAngle - pi / 2 - 0.8,
        endAngle: sweepAngle - pi / 2,
        colors: [
          AppTheme.accent.withOpacity(0),
          AppTheme.accent.withOpacity(0.15),
        ],
        transform: GradientRotation(sweepAngle - pi / 2 - 0.8),
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: maxRadius),
        sweepAngle - pi / 2 - 0.8,
        0.8,
        false,
      )
      ..close();
    canvas.drawPath(path, sweepPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.progress != progress || old.active != active;
}
