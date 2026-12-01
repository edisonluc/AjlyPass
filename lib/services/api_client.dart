import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/services/profile_store.dart';

Map<String, String> apiHeaders() => buildHeadersWith(
  token: cfgVal('token'),
  tenantId: cfgVal('tenant_id'),
  companyId: cfgVal('company_id'),
  customerId: cfgVal('customer_id'),
  wxMiniAppId: cfgVal('wx_app_id'),
);

Map<String, dynamic> _demoResponseFor(String path) {
  if (path == kPathDetail) {
    return {
      'code': 200,
      'data': {
        'id': '70401',
        'mac': 'A4C138704B1E',
        'address': '云栖智寓A栋704房',
        'batteryLevel': '86',
      },
    };
  }
  if (path == kPathGateList) {
    return {
      'code': 200,
      'data': [
        {
          'id': '601',
          'deviceName': '首层单元门-大门',
          'address': '云栖智寓 A栋1层大堂',
          'deviceMac': 'D8A01D601A01',
          'miniKey': 'AA5501020304',
          'extCommunityId': '1001',
          'deviceSn': 'SN-GATE-601',
          'isSupportRemote': '1',
        },
        {
          'id': '602',
          'deviceName': '园区南门-人行主出入口',
          'address': '云栖智寓 社区南门',
          'deviceMac': 'D8A01D601A02',
          'miniKey': 'AA5501020305',
          'extCommunityId': '1001',
          'deviceSn': 'SN-GATE-602',
          'isSupportRemote': '1',
        },
        {
          'id': '603',
          'deviceName': '负一层车库电梯厅门禁',
          'address': '云栖智寓 A栋B1层',
          'deviceMac': 'D8A01D601A03',
          'miniKey': 'AA5501020306',
          'extCommunityId': '1001',
          'deviceSn': 'SN-GATE-603',
          'isSupportRemote': '0',
        },
      ],
    };
  }
  if (path == kPathGateRemoteOpen || path == kPathRecord) {
    return {'code': 200, 'msg': 'ok'};
  }
  if (path == kPathOpen) {
    return {
      'code': 200,
      'data': {'id': '990704', 'command': 'EE0102030405,EE060708090A'},
    };
  }
  if (path.startsWith(kPathMeterList)) {
    return {
      'code': 200,
      'data': [
        {
          'deviceId': 32289,
          'houseDeviceId': 32289,
          'ammeterSn': '010124050435',
          'deviceNo': '010124050435',
          'brandName': '深圳北电',
          'instantValue': 2258.13,
          'price': 0.70,
          'unPaidQuantity': 18.40,
          'usedQuantity': 42.50,
          'onlineState': 1,
          'updateTime': '2026-11-30 12:00:00',
        },
      ],
    };
  }
  if (path == kPathWaterInfo) {
    return {
      'code': 200,
      'data': [
        {
          'deviceId': 32306,
          'houseDeviceId': 32306,
          'ammeterSn': '00010524050089',
          'deviceNo': '00010524050089',
          'brandName': '深圳北电',
          'instantValue': 46.01,
          'price': 5.34,
          'unPaidQuantity': 1.20,
          'usedQuantity': 8.60,
          'onlineState': 1,
          'updateTime': '2026-11-30 12:00:00',
        },
      ],
    };
  }
  if (path.startsWith(kPathElectricRecord)) {
    return {
      'code': 200,
      'msg': '操作成功',
      'data': [
        {
          'id': 60430046,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2258.13,
          'thisValue': 2258.13,
          'lastValue': 2255.16,
          'usageElectricity': 2.97,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 2.97,
          'usageTime': '2026-11-30',
        },
        {
          'id': 60323826,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2255.16,
          'thisValue': 2255.16,
          'lastValue': 2253.95,
          'usageElectricity': 1.21,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 1.21,
          'usageTime': '2026-11-29',
        },
        {
          'id': 60218356,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2253.95,
          'thisValue': 2253.95,
          'lastValue': 2251.38,
          'usageElectricity': 2.57,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 2.57,
          'usageTime': '2026-11-28',
        },
        {
          'id': 60112760,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2251.38,
          'thisValue': 2251.38,
          'lastValue': 2251.18,
          'usageElectricity': 0.20,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 0.20,
          'usageTime': '2026-11-27',
        },
        {
          'id': 60007162,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2251.18,
          'thisValue': 2251.18,
          'lastValue': 2248.37,
          'usageElectricity': 2.81,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 2.81,
          'usageTime': '2026-11-26',
        },
        {
          'id': 59901544,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2248.37,
          'thisValue': 2248.37,
          'lastValue': 2248.17,
          'usageElectricity': 0.20,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 0.20,
          'usageTime': '2026-11-25',
        },
        {
          'id': 59790112,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2248.17,
          'thisValue': 2248.17,
          'lastValue': 2245.75,
          'usageElectricity': 2.42,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 2.42,
          'usageTime': '2026-11-24',
        },
        {
          'id': 58100201,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2198.50,
          'thisValue': 2198.50,
          'lastValue': 2196.55,
          'usageElectricity': 1.95,
          'publicUsageElectricity': 0.0,
          'totalUsageElectricity': 1.95,
          'usageTime': '2026-10-31',
        },
      ],
      'total': 8,
    };
  }
  if (path == kPathWaterRecord) {
    return {
      'code': 200,
      'msg': '操作成功',
      'data': {
        'todayUsed': 0.0,
        'mouthUsed': 0.40,
        'totalUsed': 8.60,
        'unPaidUsed': 1.20,
        'records': [
          {
            'recordId': 62052218,
            'deviceNo': '00010524050089',
            'totalUseWater': 46.01,
            'currentUseWater': 0.08,
            'readTime': '2026-11-30',
          },
          {
            'recordId': 61947104,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.93,
            'currentUseWater': 0.12,
            'readTime': '2026-11-29',
          },
          {
            'recordId': 61841386,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.81,
            'currentUseWater': 0.08,
            'readTime': '2026-11-28',
          },
          {
            'recordId': 61735896,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.73,
            'currentUseWater': 0.01,
            'readTime': '2026-11-27',
          },
          {
            'recordId': 61630092,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.72,
            'currentUseWater': 0.01,
            'readTime': '2026-11-26',
          },
          {
            'recordId': 61524154,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.71,
            'currentUseWater': 0.01,
            'readTime': '2026-11-25',
          },
          {
            'recordId': 61419002,
            'deviceNo': '00010524050089',
            'totalUseWater': 45.70,
            'currentUseWater': 0.09,
            'readTime': '2026-11-24',
          },
          {
            'recordId': 59801120,
            'deviceNo': '00010524050089',
            'totalUseWater': 43.82,
            'currentUseWater': 0.10,
            'readTime': '2026-10-31',
          },
        ],
      },
      'total': 8,
    };
  }
  return {'code': 200, 'data': {}};
}

Future<Map<String, dynamic>> apiRequest(
  String method,
  String path,
  Map<String, dynamic>? body,
) async {
  if (cfgVal('token').isEmpty) throw '尚未绑定房源凭证，请点击右上角设置完成绑定';
  if (isDemoMode()) {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    return _demoResponseFor(path);
  }
  final uri = Uri.parse(kBaseUrl + path);
  http.Response resp;
  try {
    if (method == 'GET') {
      resp = await http
          .get(uri, headers: apiHeaders())
          .timeout(const Duration(seconds: 30));
    } else {
      resp = await http
          .post(uri, headers: apiHeaders(), body: jsonEncode(body ?? {}))
          .timeout(const Duration(seconds: 30));
    }
  } catch (e) {
    throw '网络连接异常，请检查网络后重试';
  }
  Map<String, dynamic> map;
  try {
    map = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {
    throw '服务响应格式异常 (HTTP ${resp.statusCode})，请前往设置更新通行凭证';
  }
  final code = map['code'];
  if (resp.statusCode == 401 || code == 401 || code == 402) {
    throw '通行授权凭证已过期，请前往设置页更新';
  }
  return map;
}
