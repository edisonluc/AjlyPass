import 'dart:async';

import 'package:flutter/material.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/app.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/compliance_service.dart';
import 'package:ajly_pass/services/profile_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    loadThemePref(),
    loadProfiles(),
    LocationPrivacy.load(),
    ComplianceService.loadCache(),
    ComplianceService.loadAppVersion(),
  ]);
  AutoUnlockBridge.init();
  unawaited(ComplianceService.refresh());
  runApp(const AjlyPassApp());
}
