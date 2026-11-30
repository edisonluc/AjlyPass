import 'package:flutter/material.dart';

import 'package:ajly_pass/app.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemePref();
  AutoUnlockBridge.init();
  runApp(const AjlyPassApp());
}
