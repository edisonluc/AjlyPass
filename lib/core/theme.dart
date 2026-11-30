import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

final ValueNotifier<ThemeMode> gThemeMode = ValueNotifier<ThemeMode>(
  ThemeMode.dark,
);

Future<void> loadThemePref() async {
  try {
    final p = await SharedPreferences.getInstance();
    final mode = p.getString('ns_theme_mode') ?? 'dark';
    if (mode == 'light') {
      gThemeMode.value = ThemeMode.light;
    } else if (mode == 'system') {
      gThemeMode.value = ThemeMode.system;
    } else {
      gThemeMode.value = ThemeMode.dark;
    }
  } catch (_) {}
}

Future<void> saveThemePref(ThemeMode mode) async {
  gThemeMode.value = mode;
  try {
    final p = await SharedPreferences.getInstance();
    final str = mode == ThemeMode.light
        ? 'light'
        : (mode == ThemeMode.system ? 'system' : 'dark');
    await p.setString('ns_theme_mode', str);
  } catch (_) {}
}

class NsPalette {
  final bool isDark;
  final Color bg;
  final Color card;
  final Color cardElev;
  final Color border;
  final Color divider;
  final Color text;
  final Color sub;
  final Color muted;
  final Color blue;
  final Color blueText;
  final Color blueSoft;
  final Color nodeIdle;
  final Color green;
  final Color greenSoft;
  final Color amber;
  final Color amberSoft;
  final Color red;
  final Color redSoft;
  final Color ringTrack;
  final Color tabBar;
  final Color tabBarBorder;
  final Color tabActiveBg;
  final Color circleBtn;
  final Color segBg;
  final Color segActive;

  const NsPalette({
    required this.isDark,
    required this.bg,
    required this.card,
    required this.cardElev,
    required this.border,
    required this.divider,
    required this.text,
    required this.sub,
    required this.muted,
    required this.blue,
    required this.blueText,
    required this.blueSoft,
    required this.nodeIdle,
    required this.green,
    required this.greenSoft,
    required this.amber,
    required this.amberSoft,
    required this.red,
    required this.redSoft,
    required this.ringTrack,
    required this.tabBar,
    required this.tabBarBorder,
    required this.tabActiveBg,
    required this.circleBtn,
    required this.segBg,
    required this.segActive,
  });

  static const NsPalette dark = NsPalette(
    isDark: true,
    bg: Color(0xFF000000),
    card: Color(0xFF17171A),
    cardElev: Color(0xFF222227),
    border: Color(0x12FFFFFF),
    divider: Color(0x10FFFFFF),
    text: Color(0xFFF5F5F7),
    sub: Color(0xFF98989F),
    muted: Color(0xFF636369),
    blue: Color(0xFF0A84FF),
    blueText: Color(0xFF389BFF),
    blueSoft: Color(0x290A84FF),
    nodeIdle: Color(0xFF132538),
    green: Color(0xFF30D158),
    greenSoft: Color(0x2630D158),
    amber: Color(0xFFFF9F0A),
    amberSoft: Color(0x29FF9F0A),
    red: Color(0xFFFF453A),
    redSoft: Color(0x26FF453A),
    ringTrack: Color(0x16FFFFFF),
    tabBar: Color(0xDF1A1A1E),
    tabBarBorder: Color(0x1AFFFFFF),
    tabActiveBg: Color(0x18FFFFFF),
    circleBtn: Color(0xFF18181C),
    segBg: Color(0xFF17171A),
    segActive: Color(0xFF2B2B30),
  );

  static const NsPalette light = NsPalette(
    isDark: false,
    bg: Color(0xFFF3F4F7),
    card: Color(0xFFFFFFFF),
    cardElev: Color(0xFFEFEFF4),
    border: Color(0x10000000),
    divider: Color(0x143C3C43),
    text: Color(0xFF111114),
    sub: Color(0xFF6C6C74),
    muted: Color(0xFF9898A0),
    blue: Color(0xFF007AFF),
    blueText: Color(0xFF0066DC),
    blueSoft: Color(0x1C007AFF),
    nodeIdle: Color(0x18007AFF),
    green: Color(0xFF248A3D),
    greenSoft: Color(0x2234C759),
    amber: Color(0xFFC96A00),
    amberSoft: Color(0x22FF9500),
    red: Color(0xFFD70015),
    redSoft: Color(0x1FFF3B30),
    ringTrack: Color(0x14000000),
    tabBar: Color(0xE3FFFFFF),
    tabBarBorder: Color(0x14000000),
    tabActiveBg: Color(0x18007AFF),
    circleBtn: Color(0xFFFFFFFF),
    segBg: Color(0xFFE6E7EC),
    segActive: Color(0xFFFFFFFF),
  );

  static NsPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

const List<FontFeature> kTabular = [FontFeature.tabularFigures()];
