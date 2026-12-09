import 'package:flutter/foundation.dart'
    show TargetPlatform, ValueNotifier, defaultTargetPlatform;
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/logger.dart';

class AutoUnlockBridge {
  static const MethodChannel _ch = MethodChannel('com.luchong.smartstaykey/auto_unlock');
  static const Map<String, dynamic> kDefaultStatus = {
    'state': 'idle',
    'remainingSec': 0,
    'windowMinutes': 8,
    'roomRssiThreshold': -66,
    'lastRoomRssi': -99,
    'probeCount': 0,
    'hasRoomIosId': false,
    'locationAuth': 'notDetermined',
    'linkAppGateOpen': true,
    'preferredGateId': '',
    'preferredGateName': '单元门-大门',
  };
  static final ValueNotifier<Map<String, dynamic>> status =
      ValueNotifier<Map<String, dynamic>>(
        Map<String, dynamic>.from(kDefaultStatus),
      );

  static final ValueNotifier<String> incomingUrl = ValueNotifier<String>('');

  static bool get isSupported => defaultTargetPlatform == TargetPlatform.iOS;

  static void init() {
    if (!isSupported) return;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onStateChanged' && call.arguments is Map) {
        status.value = Map<String, dynamic>.from(call.arguments as Map);
      } else if (call.method == 'onLog' && call.arguments is String) {
        appLog(call.arguments as String);
      } else if (call.method == 'onRawLog' && call.arguments is String) {
        appLogRaw(call.arguments as String);
      } else if (call.method == 'onIncomingUrl' && call.arguments is String) {
        incomingUrl.value = call.arguments as String;
      }
    });
    refresh();
  }

  static Future<void> refresh() async {
    if (!isSupported) return;
    try {
      final res = await _ch.invokeMethod('getStatus');
      if (res is Map) status.value = Map<String, dynamic>.from(res);
    } catch (_) {}
  }

  static Future<void> setWindowMinutes(int minutes) async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('setWindowMinutes', {
      'minutes': minutes.clamp(1, 30),
    });
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> setRoomRssiThreshold(int rssi) async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('setRoomRssiThreshold', {'rssi': rssi});
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> setLinkAppGateOpen(bool en) async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('setLinkAppGateOpen', {'enabled': en});
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> setPreferredGateId(String gateId) async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('setPreferredGateId', {
      'gateId': gateId,
    });
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> startReturningHome({
    required bool fromFirstFloor,
    required String reason,
  }) async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('startReturningHome', {
      'fromFirstFloor': fromFirstFloor,
      'reason': reason,
    });
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> stopAndSleep() async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('stopAndSleep');
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> requestKeepAlivePermission() async {
    if (!isSupported) return;
    final res = await _ch.invokeMethod('requestKeepAlivePermission');
    if (res is Map) status.value = Map<String, dynamic>.from(res);
  }

  static Future<void> openSystemSettings() async {
    if (!isSupported) return;
    await _ch.invokeMethod('openSystemSettings');
  }

  static Future<void> suspendManual(bool suspend) async {
    if (!isSupported) return;
    try {
      await _ch.invokeMethod('suspendManual', {'suspend': suspend});
    } catch (_) {}
  }

  static Future<void> syncProfile(String profilesJson, String active) async {
    if (!isSupported) return;
    try {
      final res = await _ch.invokeMethod('syncProfile', {
        'profiles_v2': profilesJson,
        'active_profile': active,
      });
      if (res is Map) status.value = Map<String, dynamic>.from(res);
    } catch (_) {}
  }

  static Future<void> syncGates(
    List<Map<String, dynamic>> gates,
    Map<String, String> gateIosIds,
  ) async {
    if (!isSupported) return;
    try {
      final res = await _ch.invokeMethod('syncGates', {
        'gates': gates,
        'gateIosIds': gateIosIds,
      });
      if (res is Map) status.value = Map<String, dynamic>.from(res);
    } catch (_) {}
  }

  static Future<void> clearAllNativeData() async {
    if (!isSupported) {
      status.value = Map<String, dynamic>.from(kDefaultStatus);
      incomingUrl.value = '';
      return;
    }
    final res = await _ch
        .invokeMethod<Object?>('clearAllNativeData')
        .timeout(const Duration(seconds: 5));
    if (res != true) {
      throw StateError('iOS 原生缓存与待命状态未能确认清除');
    }
    status.value = Map<String, dynamic>.from(kDefaultStatus);
    incomingUrl.value = '';
  }

  static bool shouldLinkThisGate(String doorId, String doorName) {
    if (!isSupported) return false;
    if (status.value['linkAppGateOpen'] != true) return false;
    final pref = (status.value['preferredGateId'] ?? '').toString();
    if (pref.isNotEmpty) return pref == doorId;
    return doorName.contains('大门') || doorName.contains('单元门');
  }
}
