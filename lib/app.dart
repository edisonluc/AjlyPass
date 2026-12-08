import 'package:flutter/material.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/pages/main_shell.dart';

class AjlyPassApp extends StatelessWidget {
  const AjlyPassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: gThemeMode,
      builder: (context, mode, child) {
        return MaterialApp(
          title: 'LeYu Key',
          onGenerateTitle: (ctx) {
            final lang = View.of(ctx).platformDispatcher.locale.languageCode;
            return lang == 'zh' ? '乐寓钥匙' : 'LeYu Key';
          },
          debugShowCheckedModeBanner: false,
          builder: (_, child) => LocationPrivacy(child: child!),
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            scaffoldBackgroundColor: NsPalette.light.bg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: NsPalette.light.blue,
              brightness: Brightness.light,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: NsPalette.dark.bg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: NsPalette.dark.blue,
              brightness: Brightness.dark,
            ),
          ),
          home: const MainShell(),
        );
      },
    );
  }
}
