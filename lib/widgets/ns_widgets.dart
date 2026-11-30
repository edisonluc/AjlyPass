import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/theme.dart';

class NsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  const NsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? p.border, width: 1),
      ),
      child: child,
    );
  }
}

class NsCircleIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? tint;

  const NsCircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final btn = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.circleBtn,
              shape: BoxShape.circle,
              border: Border.all(color: p.border, width: 1),
            ),
            alignment: Alignment.center,
            child: IconTheme(
              data: IconThemeData(color: tint ?? p.blueText, size: 17),
              child: icon,
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

class NsRingGauge extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final double progress;
  final Color color;
  final Color trackColor;
  final Widget child;

  const NsRingGauge({
    super.key,
    required this.size,
    this.strokeWidth = 3.6,
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NsRingPainter(
          progress: progress.clamp(0.0, 1.0),
          color: color,
          trackColor: trackColor,
          strokeWidth: strokeWidth,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _NsRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _NsRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0.005) {
      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NsRingPainter old) {
    return old.progress != progress ||
        old.color != color ||
        old.trackColor != trackColor ||
        old.strokeWidth != strokeWidth;
  }
}

class NsBadge extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  final bool mono;

  const NsBadge({
    super.key,
    required this.text,
    required this.fg,
    required this.bg,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFeatures: mono ? kTabular : null,
        ),
      ),
    );
  }
}

class NsGlowDot extends StatelessWidget {
  final Color color;
  const NsGlowDot({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.55),
            blurRadius: 7,
            spreadRadius: 0.5,
          ),
        ],
      ),
    );
  }
}

class NsCompactStepper extends StatelessWidget {
  final NsPalette p;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  const NsCompactStepper({
    super.key,
    required this.p,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: p.cardElev,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onMinus,
            child: SizedBox(
              width: 34,
              height: 30,
              child: Icon(
                CupertinoIcons.minus,
                size: 13,
                color: onMinus != null ? p.blueText : p.muted,
              ),
            ),
          ),
          Container(width: 1, height: 14, color: p.divider),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPlus,
            child: SizedBox(
              width: 34,
              height: 30,
              child: Icon(
                CupertinoIcons.plus,
                size: 13,
                color: onPlus != null ? p.blueText : p.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
