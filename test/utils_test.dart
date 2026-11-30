import 'package:flutter_test/flutter_test.dart';

import 'package:ajly_pass/core/utils.dart';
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
  });
}
