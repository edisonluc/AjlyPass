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
  final Color cardGlass;
  final Color cardGlassTop;
  final Color cardElev;
  final Color border;
  final Color specularRim;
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
    required this.cardGlass,
    required this.cardGlassTop,
    required this.cardElev,
    required this.border,
    required this.specularRim,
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
    bg: Color(0xFF04060A),
    card: Color(0xFF151820),
    cardGlass: Color(0x47151A24),
    cardGlassTop: Color(0x6B252D3B),
    cardElev: Color(0x6E242B38),
    border: Color(0x1EFFFFFF),
    specularRim: Color(0x52FFFFFF),
    divider: Color(0x16FFFFFF),
    text: Color(0xFFF6F8FB),
    sub: Color(0xFFA4AAB6),
    muted: Color(0xFF6B7280),
    blue: Color(0xFF0A84FF),
    blueText: Color(0xFF54ABFF),
    blueSoft: Color(0x2E0A84FF),
    nodeIdle: Color(0x78172B42),
    green: Color(0xFF32D760),
    greenSoft: Color(0x2832D760),
    amber: Color(0xFFFFA826),
    amberSoft: Color(0x2BFFA826),
    red: Color(0xFFFF4D42),
    redSoft: Color(0x28FF4D42),
    ringTrack: Color(0x20FFFFFF),
    tabBar: Color(0x78141822),
    tabBarBorder: Color(0x2EFFFFFF),
    tabActiveBg: Color(0x24FFFFFF),
    circleBtn: Color(0x5E202633),
    segBg: Color(0x5C161B24),
    segActive: Color(0x8C313A4A),
  );

  static const NsPalette light = NsPalette(
    isDark: false,
    bg: Color(0xFFE7ECF4),
    card: Color(0xFFFFFFFF),
    cardGlass: Color(0x6EFFFFFF),
    cardGlassTop: Color(0x9EFFFFFF),
    cardElev: Color(0x8CE8EEF6),
    border: Color(0x18102034),
    specularRim: Color(0xF0FFFFFF),
    divider: Color(0x143C3C43),
    text: Color(0xFF101319),
    sub: Color(0xFF5D6472),
    muted: Color(0xFF8C93A2),
    blue: Color(0xFF007AFF),
    blueText: Color(0xFF0066DC),
    blueSoft: Color(0x1E007AFF),
    nodeIdle: Color(0x1C007AFF),
    green: Color(0xFF248A3D),
    greenSoft: Color(0x2434C759),
    amber: Color(0xFFC96A00),
    amberSoft: Color(0x24FF9500),
    red: Color(0xFFD70015),
    redSoft: Color(0x20FF3B30),
    ringTrack: Color(0x16000000),
    tabBar: Color(0x8FFFFFFF),
    tabBarBorder: Color(0x220E1A2A),
    tabActiveBg: Color(0x1C007AFF),
    circleBtn: Color(0x8EFFFFFF),
    segBg: Color(0x78DCE3EE),
    segActive: Color(0xCCFFFFFF),
  );

  static NsPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

const List<FontFeature> kTabular = [FontFeature.tabularFigures()];
