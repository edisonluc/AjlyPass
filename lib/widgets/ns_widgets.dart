import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/theme.dart';

/// 通透氛围光底布：为磨砂玻璃卡片提供柔和流动的光影背景，滚动时可感知玻璃折射层次
class NsAmbientBackdrop extends StatelessWidget {
  final Widget child;
  const NsAmbientBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: p.bg),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _AmbientGlowPainter(
                  isDark: p.isDark,
                  accent: p.blue,
                  secondary: p.green,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _AmbientGlowPainter extends CustomPainter {
  final bool isDark;
  final Color accent;
  final Color secondary;

  const _AmbientGlowPainter({
    required this.isDark,
    required this.accent,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 右上角通透冷蓝光斑（位于顶部主卡后方，透过毛玻璃产生清透折射）
    final topCenter = Offset(size.width * 0.80, size.height * 0.14);
    final topRadius = math.max(size.width * 0.78, 250.0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (isDark ? const Color(0xFF1A84FF) : const Color(0xFF4BA0FF))
                .withValues(alpha: isDark ? 0.25 : 0.22),
            (isDark ? const Color(0xFF104A9E) : const Color(0xFF8CC4FF))
                .withValues(alpha: isDark ? 0.10 : 0.10),
            Colors.transparent,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(center: topCenter, radius: topRadius)),
    );

    // 2. 左侧中部靛蓝雾光（横跨归家联动卡后方，强化中段玻璃通透感）
    final midCenter = Offset(size.width * 0.14, size.height * 0.44);
    final midRadius = math.max(size.width * 0.76, 240.0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (isDark ? const Color(0xFF5674E8) : const Color(0xFF7FA4FF))
                .withValues(alpha: isDark ? 0.18 : 0.16),
            Colors.transparent,
          ],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: midCenter, radius: midRadius)),
    );

    // 3. 右下角微青碧柔光（位于参数卡与悬浮底栏之间）
    final botCenter = Offset(size.width * 0.84, size.height * 0.78);
    final botRadius = math.max(size.width * 0.68, 220.0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (isDark ? const Color(0xFF28B884) : secondary)
                .withValues(alpha: isDark ? 0.14 : 0.12),
            Colors.transparent,
          ],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: botCenter, radius: botRadius)),
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientGlowPainter old) =>
      old.isDark != isDark ||
      old.accent != accent ||
      old.secondary != secondary;
}

/// 沿圆角精确贴合的 0.65px 物理细丝方向高光描边（左上受光、右下微反光）
class NsGlassRimPainter extends CustomPainter {
  final double radius;
  final bool isDark;
  final Color? tintColor;
  final double strokeWidth;

  const NsGlassRimPainter({
    required this.radius,
    required this.isDark,
    this.tintColor,
    this.strokeWidth = 0.65,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      math.max(0, size.width - strokeWidth),
      math.max(0, size.height - strokeWidth),
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.max(0, radius - inset)),
    );

    final List<Color> colors;
    if (tintColor != null) {
      colors = [
        tintColor!.withValues(alpha: isDark ? 0.52 : 0.44),
        tintColor!.withValues(alpha: isDark ? 0.18 : 0.16),
        tintColor!.withValues(alpha: isDark ? 0.30 : 0.24),
      ];
    } else if (isDark) {
      colors = const [
        Color(0x62FFFFFF), // 左上细腻玻璃高光
        Color(0x16FFFFFF), // 中段自然隐去
        Color(0x0AFFFFFF), // 暗部微弱边缘
        Color(0x26FFFFFF), // 右下轻微环境反光
      ];
    } else {
      colors = const [
        Color(0xF5FFFFFF), // 浅色模式左上纯白晶边
        Color(0x52FFFFFF),
        Color(0x1814243A),
        Color(0x99FFFFFF),
      ];
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: colors.length == 4 ? const [0.0, 0.34, 0.68, 1.0] : null,
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant NsGlassRimPainter old) =>
      old.radius != radius ||
      old.isDark != isDark ||
      old.tintColor != tintColor ||
      old.strokeWidth != strokeWidth;
}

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

/// 通透磨砂玻璃卡片：低不透明度毛玻璃折射 + 沿圆角贴合的 0.65px 细腻方向高光边框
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
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    const corner = 20.0;
    final radius = BorderRadius.circular(corner);

    Widget surface = CustomPaint(
      foregroundPainter: highContrast
          ? null
          : NsGlassRimPainter(
              radius: corner,
              isDark: p.isDark,
              tintColor: borderColor,
              strokeWidth: 0.65,
            ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: highContrast
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    p.cardGlassTop,
                    p.cardGlass,
                    p.isDark
                        ? const Color(0x521C2432)
                        : const Color(0x80F6F9FE),
                  ],
                  stops: const [0.0, 0.56, 1.0],
                ),
          color: highContrast ? p.card : null,
          borderRadius: radius,
          border: highContrast
              ? Border.all(color: borderColor ?? p.border, width: 1)
              : null,
        ),
        child: Padding(
          padding: padding,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );

    if (!highContrast) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: surface,
      );
    }

    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.30 : 0.06),
            blurRadius: p.isDark ? 22 : 16,
            offset: Offset(0, p.isDark ? 8 : 5),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: radius, child: surface),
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
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;

    Widget circle = CustomPaint(
      foregroundPainter: highContrast
          ? null
          : NsGlassRimPainter(
              radius: 18,
              isDark: p.isDark,
              strokeWidth: 0.65,
            ),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: highContrast ? p.card : p.circleBtn,
          shape: BoxShape.circle,
          border: highContrast ? Border.all(color: p.border, width: 1) : null,
        ),
        alignment: Alignment.center,
        child: IconTheme(
          data: IconThemeData(color: tint ?? p.blueText, size: 17),
          child: icon,
        ),
      ),
    );

    if (!highContrast) {
      circle = ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: circle,
        ),
      );
    }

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
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: p.isDark ? 0.28 : 0.06,
                    ),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: circle,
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
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: fg.withValues(alpha: 0.20),
          width: 0.65,
        ),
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
        CustomPaint(
          foregroundPainter: NsGlassRimPainter(
            radius: 10,
            isDark: p.isDark,
            strokeWidth: 0.65,
          ),
          child: Container(
            width: 78,
            height: 30,
            decoration: BoxDecoration(
              color: p.cardElev,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Container(width: 0.8, height: 14, color: p.divider),
            ),
          ),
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
