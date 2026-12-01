import 'package:flutter/cupertino.dart';

import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/pages/legal_page.dart';
import 'package:ajly_pass/pages/log_page.dart';
import 'package:ajly_pass/pages/meter_record_page.dart';
import 'package:ajly_pass/pages/settings_page.dart';
import 'package:ajly_pass/services/profile_store.dart';

Future<void> pushSettings(BuildContext context) async {
  await Navigator.push(
    context,
    CupertinoPageRoute(builder: (_) => const SettingsPage()),
  );
  homeRefresh.value++;
  if (!context.mounted) return;
  if (toastAfterSettings.isNotEmpty) {
    showNsToast(context, toastAfterSettings);
    toastAfterSettings = '';
  }
}

void pushLogs(BuildContext context) {
  Navigator.push(context, CupertinoPageRoute(builder: (_) => const LogPage()));
}

void pushLegal(BuildContext context, LegalDocType type) {
  Navigator.push(
    context,
    CupertinoPageRoute(builder: (_) => LegalPage(type: type)),
  );
}

void pushMeterRecords(
  BuildContext context, {
  required bool isElectric,
  required Map<String, dynamic> meterData,
}) {
  Navigator.push(
    context,
    CupertinoPageRoute(
      builder: (_) =>
          MeterRecordPage(isElectric: isElectric, meterData: meterData),
    ),
  );
}
