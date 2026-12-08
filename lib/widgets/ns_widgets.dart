import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/theme.dart';

class NsPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final double pressedOpacity;
  final HitTestBehavior behavior;

  const NsPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
    this.pressedOpacity = 0.78,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<NsPressable> createState() => _NsPressableState();
}

class _NsPressableState extends State<NsPressable> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down == v) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dur =
        reduceMotion ? Duration.zero : Duration(milliseconds: _down ? 80 : 180);

    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) => _setDown(true),
      onTapUp: (_) => _setDown(false),
      onTapCancel: () => _setDown(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: (_down && !reduceMotion) ? widget.pressedScale : 1.0,
        duration: dur,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _down ? widget.pressedOpacity : 1.0,
          duration: dur,
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

class NsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  const NsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? p.border, width: 1),
        boxShadow: p.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x07000000),
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (onTap != null) {
      return NsPressable(
        onTap: onTap,
        pressedScale: 0.985,
        pressedOpacity: 0.88,
        child: box,
      );
    }
    return box;
  }
}

class NsCircleIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onTap;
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
    final btn = Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: NsPressable(
        pressedScale: 0.92,
        pressedOpacity: 0.75,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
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
                boxShadow: p.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x08000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
              ),
              alignment: Alignment.center,
              child: IconTheme(
                data: IconThemeData(color: tint ?? p.blueText, size: 17),
                child: icon,
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, excludeFromSemantics: true, child: btn);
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
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final target = progress.clamp(0.0, 1.0);
    if (reduceMotion) {
      return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _NsRingPainter(
            progress: target,
            color: color,
            trackColor: trackColor,
            strokeWidth: strokeWidth,
          ),
          child: Center(child: child),
        ),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, animProgress, w) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _NsRingPainter(
              progress: animProgress,
              color: color,
              trackColor: trackColor,
              strokeWidth: strokeWidth,
            ),
            child: Center(child: child),
          ),
        );
      },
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
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 78,
          height: 30,
          decoration: BoxDecoration(
            color: p.cardElev,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: p.border),
          ),
          child:
              Center(child: Container(width: 1, height: 14, color: p.divider)),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 44,
              child: IconButton(
                tooltip: '减少一分钟',
                onPressed: onMinus,
                iconSize: 14,
                color: p.blueText,
                icon: const Icon(CupertinoIcons.minus),
              ),
            ),
            SizedBox.square(
              dimension: 44,
              child: IconButton(
                tooltip: '增加一分钟',
                onPressed: onPlus,
                iconSize: 14,
                color: p.blueText,
                icon: const Icon(CupertinoIcons.plus),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
