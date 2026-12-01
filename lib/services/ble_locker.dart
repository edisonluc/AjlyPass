import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/utils.dart';

class LockLink {
  final BluetoothDevice dev;
  final BluetoothCharacteristic notifyCh;
  final BluetoothCharacteristic writeCh;
  LockLink(this.dev, this.notifyCh, this.writeCh);

  Future<void> close() async {
    try {
      await dev.disconnect();
    } catch (_) {}
  }
}

Future<void> ensureBlePermissions(void Function(String)? log) async {
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    log?.call('iOS 蓝牙授权由系统自动管理');
    return;
  }
  final statuses = await [
    Permission.locationWhenInUse,
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
  ].request();
  final denied = statuses.entries
      .where((e) => !e.value.isGranted && !e.value.isLimited)
      .toList();
  if (denied.isNotEmpty) {
    throw '蓝牙/定位权限未授予，请到系统设置里开启';
  }
}

Future<Map<String, String>> loadGateIosIds() async {
  final p = await SharedPreferences.getInstance();
  final raw = p.getString('gate_ios_ids_v1');
  if (raw == null) return {};
  try {
    return Map<String, String>.from(jsonDecode(raw) as Map);
  } catch (_) {
    return {};
  }
}

Future<void> saveGateIosId(String doorId, String iosId) async {
  final p = await SharedPreferences.getInstance();
  final map = await loadGateIosIds();
  map[doorId] = iosId;
  await p.setString('gate_ios_ids_v1', jsonEncode(map));
}

bool _preDiscoverRunning = false;

/// 在前台打开首页且尚未缓存门锁 iOS 外设 UUID 时，静默扫描一次广播自动补齐直连标识，保障锁屏硬件唤醒可用
Future<String?> silentPreDiscoverRoomIosId(String mac) async {
  if (_preDiscoverRunning) return null;
  if (defaultTargetPlatform != TargetPlatform.iOS &&
      defaultTargetPlatform != TargetPlatform.macOS) {
    return null;
  }
  final macClean = mac.toUpperCase().replaceAll(':', '').trim();
  if (macClean.length != 12) return null;
  final macBytes = <int>[
    for (var i = 0; i < 12; i += 2)
      int.parse(macClean.substring(i, i + 2), radix: 16),
  ];

  _preDiscoverRunning = true;
  StreamSubscription<List<ScanResult>>? sub;
  try {
    final state = await FlutterBluePlus.adapterState
        .where(
          (s) =>
              s == BluetoothAdapterState.on ||
              s == BluetoothAdapterState.off ||
              s == BluetoothAdapterState.unauthorized,
        )
        .first
        .timeout(
          const Duration(seconds: 3),
          onTimeout: () => BluetoothAdapterState.unknown,
        );
    if (state != BluetoothAdapterState.on) return null;
    if (FlutterBluePlus.isScanningNow) return null;

    final found = Completer<String?>();
    sub = FlutterBluePlus.scanResults.listen((rs) {
      if (found.isCompleted) return;
      for (final r in rs) {
        var hit = false;
        for (final d in r.advertisementData.manufacturerData.values) {
          if (bytesContain(d, macBytes)) {
            hit = true;
            break;
          }
        }
        if (!hit) {
          for (final d in r.advertisementData.serviceData.values) {
            if (bytesContain(d, macBytes)) {
              hit = true;
              break;
            }
          }
        }
        if (hit) {
          found.complete(r.device.remoteId.str);
          break;
        }
      }
    });

    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));
    final id = await found.future.timeout(
      const Duration(milliseconds: 4300),
      onTimeout: () => null,
    );
    return id;
  } catch (_) {
    return null;
  } finally {
    try {
      await sub?.cancel();
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
    } catch (_) {}
    _preDiscoverRunning = false;
  }
}

Future<LockLink> _finishLink(
  BluetoothDevice dev, {
  String serviceUuid = kRoomServiceUuid,
  void Function(String deviceId)? onDeviceId,
}) async {
  final services = await dev.discoverServices();
  BluetoothCharacteristic? notifyCh, writeCh;
  BluetoothService? svc;
  for (final s in services) {
    if (s.uuid.str128.toLowerCase() == serviceUuid) svc = s;
  }
  if (svc != null) {
    for (final c in svc.characteristics) {
      if (notifyCh == null && (c.properties.notify || c.properties.indicate)) {
        notifyCh = c;
      }
      if (writeCh == null &&
          (c.properties.write || c.properties.writeWithoutResponse)) {
        writeCh = c;
      }
    }
  }
  if (notifyCh == null || writeCh == null) {
    for (final s in services) {
      for (final c in s.characteristics) {
        final u = c.uuid.str128.toLowerCase();
        if (u == kWriteCharUuid) writeCh ??= c;
        if (u == kNotifyCharUuid) notifyCh ??= c;
      }
    }
  }
  if (notifyCh == null || writeCh == null) {
    throw '缺少 notify/write 特征';
  }
  if (onDeviceId != null) onDeviceId(dev.remoteId.str);
  return LockLink(dev, notifyCh, writeCh);
}

Future<LockLink> connectLock({
  required String mac,
  String? iosId,
  String serviceUuid = kRoomServiceUuid,
  required void Function(String) log,
  void Function(String deviceId)? onDeviceId,
}) async {
  final macClean = mac.toUpperCase().replaceAll(':', '');
  final macBytes = <int>[
    for (var i = 0; i < 12; i += 2)
      int.parse(macClean.substring(i, i + 2), radix: 16),
  ];
  final isIos =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  bool advHasMac(ScanResult r) {
    for (final d in r.advertisementData.manufacturerData.values) {
      if (bytesContain(d, macBytes)) return true;
    }
    for (final d in r.advertisementData.serviceData.values) {
      if (bytesContain(d, macBytes)) return true;
    }
    return false;
  }

  final state = await FlutterBluePlus.adapterState
      .where(
        (s) =>
            s == BluetoothAdapterState.on ||
            s == BluetoothAdapterState.off ||
            s == BluetoothAdapterState.unauthorized,
      )
      .first
      .timeout(
        const Duration(seconds: 4),
        onTimeout: () => BluetoothAdapterState.unknown,
      );
  if (state == BluetoothAdapterState.unauthorized) {
    throw '蓝牙权限被拒绝：请到系统设置 → 隐私与安全 → 蓝牙 里允许本应用';
  }
  if (state == BluetoothAdapterState.on) {
    // ok
  } else if (isIos) {
    throw '蓝牙未开启，请先到控制中心打开蓝牙';
  } else {
    log('蓝牙未开启，请求打开...');
    await FlutterBluePlus.turnOn();
    final ok = await FlutterBluePlus.adapterState
        .where((s) => s == BluetoothAdapterState.on)
        .first
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => BluetoothAdapterState.off,
        );
    if (ok != BluetoothAdapterState.on) {
      throw '蓝牙未能开启，请手动打开后重试';
    }
  }

  if (isIos && iosId != null && iosId.isNotEmpty) {
    log('用已保存的设备标识直连...');
    final d = BluetoothDevice.fromId(iosId);
    try {
      await d.connect(
        timeout: const Duration(seconds: 8),
        license: License.nonprofit,
      );
      final link = await _finishLink(
        d,
        serviceUuid: serviceUuid,
        onDeviceId: onDeviceId,
      );
      log('直连成功');
      return link;
    } catch (e) {
      log('直连失败($e)，改用扫描识别...');
      try {
        await d.disconnect();
      } catch (_) {}
    }
  }

  log(isIos ? '扫描门锁（广播识别 $mac）...' : '扫描门锁 $mac ...');
  final found = Completer<BluetoothDevice>();
  final scanSub = FlutterBluePlus.scanResults.listen((rs) {
    for (final r in rs) {
      if (found.isCompleted) break;
      if (isIos) {
        if (advHasMac(r)) found.complete(r.device);
      } else {
        final a = r.device.remoteId.str.toUpperCase().replaceAll(':', '');
        if (a == macClean) found.complete(r.device);
      }
    }
  });
  await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
  BluetoothDevice dev;
  try {
    dev = await found.future.timeout(
      const Duration(seconds: 9),
      onTimeout: () => throw '未发现门锁：请站在门边唤醒门锁面板后重试',
    );
  } finally {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    scanSub.cancel();
  }
  log(
    '发现设备: ${dev.platformName.isEmpty ? '(无名)' : dev.platformName} '
    '${dev.remoteId.str}',
  );

  for (var attempt = 1; attempt <= 3; attempt++) {
    try {
      log('连接中($attempt/3)...');
      await dev.connect(license: License.nonprofit);
      log('已连接，发现服务...');
      return await _finishLink(
        dev,
        serviceUuid: serviceUuid,
        onDeviceId: onDeviceId,
      );
    } catch (e) {
      if (attempt == 3) throw '连接失败: $e';
      log('连接失败($attempt/3): $e');
      try {
        await dev.disconnect();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 1000));
    }
  }
  throw '连接失败';
}

Future<bool> sendCommand({
  required LockLink link,
  required List<List<int>> packets,
  required String successHex,
  required void Function(String) log,
}) async {
  final n = link.notifyCh;
  final w = link.writeCh;
  final ee = Completer<void>();
  final vsub = n.onValueReceived.listen((value) {
    final hx = bytesHex(value);
    log('回包: $hx');
    if (hx.contains(successHex.toUpperCase()) && !ee.isCompleted) {
      ee.complete();
    }
  });
  try {
    await n.setNotifyValue(true);
    await Future.delayed(const Duration(milliseconds: 300));
    await Future.delayed(const Duration(milliseconds: 550));
    final withResp = w.properties.write;
    for (var i = 0; i < packets.length; i++) {
      await w.write(packets[i], withoutResponse: !withResp);
      log('发送 ${i + 1}/${packets.length}: ${bytesHex(packets[i])}');
      if (i < packets.length - 1) {
        await Future.delayed(const Duration(milliseconds: 250));
      }
    }
    log('等待锁确认 ($successHex) ...');
    try {
      await ee.future.timeout(const Duration(seconds: 20));
      return true;
    } on TimeoutException {
      return false;
    }
  } finally {
    vsub.cancel();
  }
}
