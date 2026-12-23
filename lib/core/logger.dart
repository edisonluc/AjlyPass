import 'package:flutter/material.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/theme.dart';

// 全局日志中心（性能：日志不重建业务页面）
final ValueNotifier<List<String>> gLogs = ValueNotifier<List<String>>([]);

// 全局数据刷新信号
final ValueNotifier<int> homeRefresh = ValueNotifier<int>(0);
final ValueNotifier<int> gateRefreshReq = ValueNotifier<int>(0);
final ValueNotifier<int> meterRefreshReq = ValueNotifier<int>(0);
final ValueNotifier<int> activeTabSignal = ValueNotifier<int>(0);

void appLog(String s) {
  final n = DateTime.now();
  String t(int v) => v.toString().padLeft(2, '0');
  final line = '${t(n.hour)}:${t(n.minute)}:${t(n.second)}  $s';
  appLogRaw(line);
}

void appLogRaw(String line) {
  final next = List<String>.from(gLogs.value)..add(line);
  if (next.length > 300) next.removeRange(0, next.length - 300);
  gLogs.value = next;
}

void showNsToast(BuildContext context, String msg, {String? privateText}) {
  final p = NsPalette.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Builder(
          builder: (context) => Text(
            privateText != null && LocationPrivacy.of(context)
                ? privateText
                : msg,
            style: TextStyle(
              color: p.text,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        backgroundColor:
            p.isDark ? const Color(0xE01C2028) : const Color(0xF2FFFFFF),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        margin: const EdgeInsets.fromLTRB(18, 0, 18, 84),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}
