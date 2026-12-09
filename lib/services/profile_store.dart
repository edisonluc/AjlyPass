import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/core/utils.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/compliance_service.dart';

const String kDemoToken = 'DEMO_MODE_TOKEN';
const Set<String> _kDemoAliases = {
  'DEMO',
  'DEMO-2026',
  'DEMO-AJLY-2026',
  'DEMO_MODE_TOKEN',
  '888888',
};

const List<String> kAllCfgKeys = [
  'token',
  'mac',
  'tenant_id',
  'company_id',
  'customer_id',
  'ios_id',
  'address',
  'battery',
  'wx_app_id',
];

String _cachedWxAppId = '';

final Map<String, String> _cfg = {};
String cfgVal(String key) => _cfg[key] ?? '';
bool isDemoMode() => cfgVal('token') == kDemoToken;

final Map<String, Map<String, String>> profiles = {};
String activeProfile = '';
String toastAfterSettings = '';

void applyActiveProfile() {
  final prof = profiles[activeProfile] ?? {};
  for (final k in kAllCfgKeys) {
    _cfg[k] = prof[k] ?? '';
  }
}

Future<void> saveProfileField(String key, String val) async {
  if (activeProfile.isEmpty) return;
  (profiles[activeProfile] ??= <String, String>{})[key] = val;
  _cfg[key] = val;
  await saveProfiles();
}

Future<String> activateDemoProfile() async {
  const demoName = '示例704房';
  profiles[demoName] = {
    'token': kDemoToken,
    'tenant_id': 'DEMO-10704',
    'company_id': 'SZ-01',
    'mac': 'A4C138704B1E',
    'address': '云栖智寓A栋704房',
    'battery': '86',
    'ios_id': '00000000-0000-0000-0000-000000000704',
  };
  activeProfile = demoName;
  applyActiveProfile();
  await saveProfiles();
  homeRefresh.value++;
  gateRefreshReq.value++;
  meterRefreshReq.value++;
  appLog('已加载离线示例房源：$demoName');
  return '已载入示例房源';
}

abstract final class ProfileStore {
  static Future<void> clearAllData() => clearAllLocalData();
}

Future<void> clearAllLocalData() async {
  final p = await SharedPreferences.getInstance();
  await p.remove('profiles_v2');
  await p.remove('active_profile');
  await p.remove('gate_ios_ids_v1');
  await p.remove('cached_wx_app_id');
  for (final k in kAllCfgKeys) {
    await p.remove('cfg_$k');
  }
  await p.remove('custom_token');
  await p.remove('hide_location_details');
  await p.remove('ns_theme_mode');
  await p.remove('compliance_public_meta_v1');
  for (final k in p.getKeys().toList()) {
    if (k.startsWith('meter_daily_snapshots_v1')) {
      await p.remove(k);
    }
  }

  // 必须等待 iOS 原生端确认停止待命、销毁 Live Activity 并清空 UserDefaults 全部残留
  await AutoUnlockBridge.clearAllNativeData();

  profiles.clear();
  activeProfile = '';
  _cfg.clear();
  _cachedWxAppId = '';
  gLogs.value = [];
  await LocationPrivacy.load();
  await loadThemePref();
  await ComplianceService.loadCache();
  homeRefresh.value++;
  gateRefreshReq.value++;
  meterRefreshReq.value++;
}

String effectiveWxAppId([String? preferred]) {
  if (preferred != null && preferred.trim().isNotEmpty) {
    return preferred.trim();
  }
  final fromCfg = cfgVal('wx_app_id').trim();
  if (fromCfg.isNotEmpty) return fromCfg;
  if (_cachedWxAppId.isNotEmpty) return _cachedWxAppId;
  return kDefaultWxMiniAppId;
}

Map<String, String> buildHeadersWith({
  required String token,
  String tenantId = '',
  String companyId = '',
  String customerId = '',
  String wxMiniAppId = '',
}) {
  final appId = effectiveWxAppId(wxMiniAppId);
  return {
    'applet-token': token,
    'tenantId': tenantId,
    'companyId': companyId,
    'customerId': customerId,
    'businessType': '1',
    'cohabitId': '0',
    'sessionId': '',
    'platform': 'MiniApp',
    'version': '1',
    'Content-Type': 'application/json; charset=UTF-8',
    if (appId.isNotEmpty) 'wxMiniAppId': appId,
    'model': kModel,
    'system': kSystem,
    'appVersion': kAppVersion,
    'user-agent': kUserAgent,
  };
}

/// 从抓包请求头、User-Agent、Referer 或绑定链接中提取小程序标识（如存在）
String? extractWxAppIdFromAnyText(String raw) {
  final m = RegExp(
    r'(?:wxMiniAppId|miniProgram|servicewechat\.com|appid)\s*[/:="\x27]?\s*(wx[0-9a-fA-F]{16})',
    caseSensitive: false,
  ).firstMatch(raw);
  if (m != null) return m.group(1)!.toLowerCase();
  return null;
}

/// 从绑定链接、授权头、JSON 或纯凭证文本中提取通行授权 Token
String? extractTokenFromAnyText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  if (_kDemoAliases.contains(text.toUpperCase())) {
    return kDemoToken;
  }

  // 1. URL Scheme 参数 (smartkey://import?token=... 或 ajlypass://import?token=...)
  final urlMatch = RegExp(
    r'(?:[?&])(?:token|applet-token|appletToken|code|text)=([^&#\s]+)',
    caseSensitive: false,
  ).firstMatch(text);
  if (urlMatch != null) {
    try {
      final decoded = Uri.decodeComponent(urlMatch.group(1)!)
          .trim()
          .replaceAll(' ', '+');
      final inner = extractTokenFromAnyText(decoded);
      if (inner != null) return inner;
    } catch (_) {}
  }

  // 2. 请求头键值对格式
  final headerMatch = RegExp(
    r'applet-token\s*[' "'" r'"]?\s*[:=]\s*[' "'" r'"]?\s*([A-Za-z0-9+/=_-]{40,})',
    caseSensitive: false,
  ).firstMatch(text);
  if (headerMatch != null) {
    return headerMatch.group(1)!.trim();
  }

  // 3. JSON 字段格式
  final jsonMatch = RegExp(
    r'"(?:appletToken|applet-token|token)"\s*:\s*"([A-Za-z0-9+/=_-]{40,})"',
    caseSensitive: false,
  ).firstMatch(text);
  if (jsonMatch != null) {
    return jsonMatch.group(1)!.trim();
  }

  // 4. 纯 Base64 凭证字符串
  final compact = text.replaceAll(RegExp(r'\s+'), '');
  if (RegExp(r'^[A-Za-z0-9+/=_-]{50,512}$').hasMatch(compact)) {
    return compact;
  }

  return null;
}

/// 凭通行授权凭证自动查询在租房间列表与门锁详情，并继承蓝牙外设缓存标识
Future<String> autoDiscoverAndSaveFromToken(String rawInput) async {
  final token = extractTokenFromAnyText(rawInput);
  if (token == null || token.isEmpty) {
    throw '未识别到有效的通行授权凭证，请核对凭证内容后重试';
  }
  if (token == kDemoToken) {
    return activateDemoProfile();
  }

  final detectedAppId = extractWxAppIdFromAnyText(rawInput);
  final appId = effectiveWxAppId(detectedAppId);
  if (detectedAppId != null && detectedAppId.isNotEmpty) {
    _cachedWxAppId = detectedAppId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_wx_app_id', detectedAppId);
  }

  appLog('正在验证通行凭证并同步房源设备...');
  final contractResp = await http
      .get(
        Uri.parse(kBaseUrl + kPathContractList),
        headers: buildHeadersWith(token: token, wxMiniAppId: appId),
      )
      .timeout(const Duration(seconds: 25));

  Map<String, dynamic> contractMap;
  try {
    contractMap =
        jsonDecode(utf8.decode(contractResp.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    throw '房源服务响应异常 (HTTP ${contractResp.statusCode})，请检查网络或更新通行凭证';
  }

  final cCode = contractMap['code'];
  if (contractResp.statusCode == 401 || cCode == 401 || cCode == 402) {
    throw '该通行授权凭证已过期，请获取最新凭证后重新绑定';
  }
  if (cCode != 200 || contractMap['data'] is! List) {
    final msg = '${contractMap['msg'] ?? cCode}';
    if (appId.isEmpty && msg.contains('wxMiniAppId')) {
      throw '首次绑定请复制完整请求报文或 cURL（需包含 wxMiniAppId 或 User-Agent），或在编译时传入 WX_MINI_APP_ID';
    }
    throw '查询名下房源失败: $msg';
  }

  final rawList = (contractMap['data'] as List)
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
  if (rawList.isEmpty) {
    throw '当前凭证名下未查询到有效在租房源';
  }

  // 若此前处于演示模式，绑定真实房源时自动移除示例档案
  profiles.remove('示例704房');

  // 优先筛选在租状态 (contractStatus == 0)
  final activeLeases =
      rawList.where((e) => '${e['contractStatus'] ?? 0}' == '0').toList();
  final leases = activeLeases.isNotEmpty ? activeLeases : rawList;

  // 预先收集已缓存的 iOS 蓝牙直连标识（按 MAC 与档案名双重索引，更新凭证不丢直连）
  final oldIosByMac = <String, String>{};
  final oldIosByName = <String, String>{};
  profiles.forEach((name, data) {
    final iosId = (data['ios_id'] ?? '').trim();
    if (iosId.isEmpty) return;
    oldIosByName[name] = iosId;
    final mClean = (data['mac'] ?? '').toUpperCase().replaceAll(':', '').trim();
    if (mClean.isNotEmpty) oldIosByMac[mClean] = iosId;
  });

  final discoveredNames = <String>[];
  for (final lease in leases) {
    final tenantId = '${lease['tenant_id'] ?? ''}'.trim();
    if (tenantId.isEmpty) continue;
    final companyId = '${lease['company_id'] ?? ''}'.trim();
    final propName = '${lease['property_adrr_name'] ?? ''}'.trim();
    final doorNum =
        '${lease['door_number'] ?? lease['room_number'] ?? ''}'.trim();

    String profName;
    if (leases.length == 1 && doorNum.isNotEmpty) {
      profName = doorNum.endsWith('房') ? doorNum : '$doorNum房';
    } else if (propName.isNotEmpty && doorNum.isNotEmpty) {
      profName = '$propName$doorNum';
    } else if (doorNum.isNotEmpty) {
      profName = doorNum.endsWith('房') ? doorNum : '$doorNum房';
    } else {
      profName = '房源$tenantId';
    }

    String mac = '';
    String battery = '';
    String address = '$propName$doorNum';
    try {
      final lockResp = await http
          .get(
            Uri.parse(kBaseUrl + kPathDetail),
            headers: buildHeadersWith(
              token: token,
              tenantId: tenantId,
              companyId: companyId,
              wxMiniAppId: appId,
            ),
          )
          .timeout(const Duration(seconds: 20));
      final lockMap =
          jsonDecode(utf8.decode(lockResp.bodyBytes)) as Map<String, dynamic>;
      if (lockMap['code'] == 200 && lockMap['data'] is Map) {
        final ld = Map<String, dynamic>.from(lockMap['data'] as Map);
        mac = '${ld['mac'] ?? ''}'.trim();
        final bat = '${ld['batteryLevel'] ?? ''}'.trim();
        if (bat.isNotEmpty && bat != 'null') battery = bat;
        final lAddr = '${ld['address'] ?? ''}'.trim();
        if (lAddr.isNotEmpty) address = lAddr;
      }
    } catch (e) {
      appLog('自动查询门锁详情异常($profName): $e');
    }

    final cleanMac = mac.toUpperCase().replaceAll(':', '').trim();
    final inheritedIosId =
        (cleanMac.isNotEmpty ? oldIosByMac[cleanMac] : null) ??
        oldIosByName[profName] ??
        '';

    final entry = <String, String>{
      'token': token,
      'tenant_id': tenantId,
      if (companyId.isNotEmpty) 'company_id': companyId,
      if (mac.isNotEmpty) 'mac': mac,
      if (address.isNotEmpty) 'address': address,
      if (battery.isNotEmpty) 'battery': battery,
      if (appId.isNotEmpty) 'wx_app_id': appId,
      if (inheritedIosId.isNotEmpty) 'ios_id': inheritedIosId,
    };
    profiles[profName] = entry;
    discoveredNames.add(profName);
  }

  if (discoveredNames.isEmpty) {
    throw '房源信息中缺少有效房间标识';
  }

  if (!discoveredNames.contains(activeProfile)) {
    activeProfile = discoveredNames.first;
  }
  applyActiveProfile();
  await saveProfiles();
  homeRefresh.value++;

  final cur = profiles[activeProfile] ?? {};
  final curMac = (cur['mac'] ?? '').isNotEmpty
      ? prettyMac(cur['mac']!)
      : '将在开门时自动识别';
  appLog('房源配置同步完成：$activeProfile ($curMac)');
  return '房源已绑定，钥匙准备好了';
}

Future<String> importFromClipboard() async {
  final clip = await Clipboard.getData(Clipboard.kTextPlain);
  final raw = (clip?.text ?? '').trim();
  if (raw.isEmpty) {
    throw '剪贴板为空，请先复制您的通行授权凭证或绑定链接';
  }
  return autoDiscoverAndSaveFromToken(raw);
}

Future<void> saveProfiles() async {
  final p = await SharedPreferences.getInstance();
  final encoded = jsonEncode(
    profiles.map(
      (name, v) => MapEntry(name, v.map((k, x) => MapEntry(k, x))),
    ),
  );
  await p.setString('profiles_v2', encoded);
  await p.setString('active_profile', activeProfile);
  await AutoUnlockBridge.syncProfile(encoded, activeProfile);
}

Future<void> loadProfiles() async {
  final p = await SharedPreferences.getInstance();
  _cachedWxAppId = p.getString('cached_wx_app_id') ?? '';
  profiles.clear();
  final raw = p.getString('profiles_v2');
  if (raw != null) {
    try {
      (jsonDecode(raw) as Map<String, dynamic>).forEach((name, v) {
        profiles[name] = Map<String, String>.from(v as Map);
      });
    } catch (_) {}
  }
  activeProfile = p.getString('active_profile') ?? '';
  if (profiles.isEmpty) {
    final legacy = <String, String>{};
    for (final k in kAllCfgKeys) {
      final v = p.getString('cfg_$k') ?? '';
      if (v.isNotEmpty) legacy[k] = v;
    }
    final oldToken = p.getString('custom_token') ?? '';
    if (oldToken.isNotEmpty && (legacy['token'] ?? '').isEmpty) {
      legacy['token'] = oldToken;
    }
    if (legacy.isNotEmpty) {
      profiles['默认'] = legacy;
      activeProfile = '默认';
      await saveProfiles();
    }
  }
  if ((activeProfile.isEmpty || !profiles.containsKey(activeProfile)) &&
      profiles.isNotEmpty) {
    activeProfile = profiles.keys.first;
  }
  applyActiveProfile();
}
