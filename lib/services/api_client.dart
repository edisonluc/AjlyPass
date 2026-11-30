import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/services/profile_store.dart';

Map<String, String> apiHeaders() => buildHeadersWith(
  token: cfgVal('token'),
  tenantId: cfgVal('tenant_id'),
  companyId: cfgVal('company_id'),
  customerId: cfgVal('customer_id'),
);

Map<String, dynamic> _demoResponseFor(String path) {
  if (path == kPathDetail) {
    return {
      'code': 200,
      'data': {
        'id': '70401',
        'mac': 'A4C138704B1E',
        'address': '云栖智寓A栋704房',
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
          'instantValue': 1284.60,
          'price': 0.70,
          'unPaidQuantity': 42.50,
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
          'instantValue': 86.40,
          'price': 4.85,
          'unPaidQuantity': 3.20,
          'usedQuantity': 86.40,
          'onlineState': 1,
          'updateTime': '2026-11-30 12:00:00',
        },
      ],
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
