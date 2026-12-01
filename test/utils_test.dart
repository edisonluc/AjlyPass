import 'package:flutter_test/flutter_test.dart';

import 'package:ajly_pass/core/utils.dart';
import 'package:ajly_pass/pages/meter_record_page.dart';
import 'package:ajly_pass/services/profile_store.dart';

void main() {
  group('utils', () {
    test('hexToBytes & bytesHex round-trip', () {
      final bytes = hexToBytes('EE 08, AC01C8');
      expect(bytes, [0xEE, 0x08, 0xAC, 0x01, 0xC8]);
      expect(bytesHex(bytes), 'EE08AC01C8');
    });

    test('prettyMac formats 12-hex MAC cleanly', () {
      expect(prettyMac('1a2b3c4d5e6f'), '1A:2B:3C:4D:5E:6F');
      expect(prettyMac('1A:2B:3C:4D:5E:6F'), '1A:2B:3C:4D:5E:6F');
    });

    test('parseRoomParts extracts building and room title', () {
      final parts = parseRoomParts('阳光花园3栋802房');
      expect(parts.building, '阳光花园3栋');
      expect(parts.heroName, '802 房门锁');
      expect(parts.shortNode, '802 房门');
    });
  });

  group('extractTokenFromAnyText', () {
    const sampleToken =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=';

    test('extracts from smartkey:// and ajlypass:// URL schemes', () {
      final url1 =
          'smartkey://import?token=${Uri.encodeComponent(sampleToken)}';
      final url2 =
          'ajlypass://import?token=${Uri.encodeComponent(sampleToken)}';
      expect(extractTokenFromAnyText(url1), sampleToken);
      expect(extractTokenFromAnyText(url2), sampleToken);
    });

    test('extracts from header text', () {
      const header =
          "curl 'https://weapp.szajly.com/api' -H 'applet-token: $sampleToken'";
      expect(extractTokenFromAnyText(header), sampleToken);
    });

    test('recognizes App Review demo code', () {
      expect(extractTokenFromAnyText('DEMO-2026'), kDemoToken);
      expect(extractTokenFromAnyText('demo-ajly-2026'), kDemoToken);
    });

    test('extracts mini-app id from headers or user-agent dynamically', () {
      final dummyAppId = 'wx${'a1b2' * 4}';
      expect(
        extractWxAppIdFromAnyText('wxMiniAppId: $dummyAppId'),
        dummyAppId,
      );
      expect(
        extractWxAppIdFromAnyText('User-Agent: Mozilla miniProgram/$dummyAppId'),
        dummyAppId,
      );
    });
  });

  group('parseMeterHistoryPayload', () {
    test('parses electric usage payload accurately', () {
      final raw = [
        {
          'id': 60323826,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2255.16,
          'thisValue': 2255.16,
          'lastValue': 2253.95,
          'usageElectricity': 1.21,
          'publicUsageElectricity': 0,
          'usageTime': '2026-11-29',
        },
        {
          'id': 60430046,
          'deviceId': 32289,
          'deviceNo': '010124050435',
          'instantValue': 2258.13,
          'thisValue': 2258.13,
          'lastValue': 2255.16,
          'usageElectricity': 2.97,
          'publicUsageElectricity': 0.15,
          'usageTime': '2026-11-30',
        },
      ];
      final res = parseMeterHistoryPayload(raw, isElectric: true);
      expect(res.records.length, 2);
      expect(res.records.first.date, '2026-11-30');
      expect(res.records.first.reading, 2258.13);
      expect(res.records.first.usage, 2.97);
      expect(res.records.first.publicUsage, 0.15);
      expect(res.records.last.date, '2026-11-29');
    });

    test('parses water getMoreUseHistory payload accurately', () {
      final raw = {
        'todayUsed': 0,
        'mouthUsed': 0.08,
        'totalUsed': 0.31,
        'unPaidUsed': 0.0,
        'records': [
          {
            'deviceNo': '00010524050089',
            'deviceValue': 0.0,
            'totalUseWater': 46.01,
            'currentUseWater': 0.08,
            'readTime': '2026-11-30',
            'createTime': 1796058043000,
          },
          {
            'deviceNo': '00010524050089',
            'deviceValue': 0.0,
            'totalUseWater': 45.93,
            'currentUseWater': 0.12,
            'readTime': '2026-11-29',
            'createTime': 1795971643000,
          },
        ],
      };
      final res = parseMeterHistoryPayload(raw, isElectric: false);
      expect(res.unPaidUsed, 0.0);
      expect(res.totalUsed, 0.31);
      expect(res.records.length, 2);
      expect(res.records.first.date, '2026-11-30');
      expect(res.records.first.reading, 46.01);
      expect(res.records.first.usage, 0.08);
    });
  });
}
