import 'dart:async';
import 'dart:convert';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/pages/legal_page.dart';
import 'package:ajly_pass/pages/settings_page.dart';
import 'package:ajly_pass/services/compliance_service.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrapPage(Widget page) => MaterialApp(
    builder: (_, child) => LocationPrivacy(child: child!),
    home: page,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ComplianceService.resetForTesting();
    await LocationPrivacy.load();
    profiles.clear();
    activeProfile = '';
    applyActiveProfile();
  });

  tearDown(() {
    ComplianceService.resetForTesting();
  });

  Finder listScrollable() => find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  testWidgets('默认未配置备案号时 SettingsPage 与 LegalPage 不渲染备案号行', (tester) async {
    expect(profiles, isEmpty);

    await tester.pumpWidget(wrapPage(const SettingsPage()));
    await tester.pumpAndSettle();

    expect(find.text('ICP 备案号'), findsNothing);
    expect(find.textContaining('ICP 备案号：'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('技术支持与常见问题'),
      200,
      scrollable: listScrollable(),
    );
    expect(find.text('技术支持与常见问题'), findsOneWidget);

    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.privacy)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ICP 备案号'), findsNothing);
    expect(find.text('Privacy Policy (English)'), findsOneWidget);

    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.terms)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ICP 备案号'), findsNothing);
  });

  testWidgets('配置备案号后，未绑定任何房源的 SettingsPage 与 LegalPage 均显著渲染且点击跳转工信部', (
    tester,
  ) async {
    const icp = '粤ICP备2026000000号-1A';
    ComplianceService.debugConfigureOverrides(compileIcpNumber: icp);
    expect(profiles, isEmpty);

    final openedUrls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ComplianceService.systemChannel, (
      call,
    ) async {
      if (call.method == 'openExternalUrl') {
        final args = call.arguments;
        if (args is Map) {
          openedUrls.add(args['url'] as String);
        } else if (args is String) {
          openedUrls.add(args);
        }
        return true;
      }
      return false;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        ComplianceService.systemChannel,
        null,
      ),
    );

    // 1. 未绑定任何房源的 SettingsPage：卡片行与底部页脚均显著可见可点
    await tester.pumpWidget(wrapPage(const SettingsPage()));
    await tester.pumpAndSettle();

    final cardRow = find.byKey(const ValueKey('settings_icp_row'));
    await tester.scrollUntilVisible(
      cardRow,
      220,
      scrollable: listScrollable(),
    );
    await tester.ensureVisible(cardRow);
    await tester.pumpAndSettle();
    expect(find.text('ICP 备案号'), findsOneWidget);
    expect(find.text(icp), findsOneWidget);
    await tester.tap(cardRow);
    await tester.pumpAndSettle();
    expect(openedUrls, ['https://beian.miit.gov.cn/']);

    final footer = find.byKey(const ValueKey('settings_icp_footer'));
    await tester.scrollUntilVisible(
      footer,
      180,
      scrollable: listScrollable(),
    );
    await tester.ensureVisible(footer);
    await tester.pumpAndSettle();
    expect(find.text('ICP 备案号：$icp'), findsOneWidget);
    await tester.tap(footer);
    await tester.pumpAndSettle();
    expect(openedUrls, [
      'https://beian.miit.gov.cn/',
      'https://beian.miit.gov.cn/',
    ]);

    // 2. LegalPage（隐私政策）：底部展示备案号与工信部跳转
    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.privacy)),
    );
    await tester.pumpAndSettle();
    final privacyIcp = find.byKey(const ValueKey('legal_icp_card'));
    await tester.scrollUntilVisible(
      privacyIcp,
      300,
      scrollable: listScrollable(),
    );
    await tester.ensureVisible(privacyIcp);
    await tester.pumpAndSettle();
    expect(find.text('ICP 备案号：$icp'), findsOneWidget);
    await tester.tap(privacyIcp);
    await tester.pumpAndSettle();
    expect(openedUrls.length, 3);
    expect(openedUrls.last, 'https://beian.miit.gov.cn/');

    // 3. LegalPage（用户协议）：底部同样展示备案号与工信部跳转
    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.terms)),
    );
    await tester.pumpAndSettle();
    final termsIcp = find.byKey(const ValueKey('legal_icp_card'));
    await tester.scrollUntilVisible(
      termsIcp,
      300,
      scrollable: listScrollable(),
    );
    await tester.ensureVisible(termsIcp);
    await tester.pumpAndSettle();
    expect(find.text('ICP 备案号：$icp'), findsOneWidget);
    await tester.tap(termsIcp);
    await tester.pumpAndSettle();
    expect(openedUrls.length, 4);
    expect(openedUrls.last, 'https://beian.miit.gov.cn/');
  });

  testWidgets('原生浏览器外链通道不可用或返回 false 时自动回退为复制链接并提示', (tester) async {
    ComplianceService.debugConfigureOverrides(
      compileIcpNumber: '粤ICP备2026000000号-1A',
    );
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      ComplianceService.systemChannel,
      (_) async => false,
    );
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = call.arguments['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(ComplianceService.systemChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(wrapPage(const SettingsPage()));
    await tester.pumpAndSettle();
    final cardRow = find.byKey(const ValueKey('settings_icp_row'));
    await tester.scrollUntilVisible(
      cardRow,
      220,
      scrollable: listScrollable(),
    );
    await tester.ensureVisible(cardRow);
    await tester.pumpAndSettle();
    await tester.tap(cardRow);
    await tester.pump();

    expect(copiedText, 'https://beian.miit.gov.cn/');
    expect(
      find.textContaining('已复制链接：https://beian.miit.gov.cn/'),
      findsOneWidget,
    );
  });

  group('ComplianceService 匿名元数据解析、安全校验与静默降级', () {
    test('纯匿名拉取 /api/v1/app-meta.json 并持久化缓存，绝不携带任何住户凭据或设备标识', () async {
      // 即便本机已绑定带 token / tenant_id / mac 的房源，元数据请求也必须零凭据泄露
      profiles['测试房源'] = {
        'token': 'SENSITIVE_RESIDENT_TOKEN_123456',
        'tenant_id': 'TENANT_999',
        'company_id': 'SZ_01',
        'mac': 'AA:BB:CC:DD:EE:FF',
        'wx_app_id': 'wx1234567890abcdef',
      };
      activeProfile = '测试房源';
      applyActiveProfile();

      ComplianceService.debugConfigureOverrides(
        officialSiteBaseUrl: 'https://leyu.example.com/',
      );

      late http.Request capturedReq;
      final client = MockClient((req) async {
        capturedReq = req;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'icpNumber': '粤ICP备2026888888号-1A',
              'icpUrl': 'https://beian.miit.gov.cn/',
              'privacyUrl': 'https://leyu.example.com/privacy.html',
              'supportUrl': 'https://leyu.example.com/support.html',
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      await ComplianceService.refresh(client: client);

      expect(
        capturedReq.url.toString(),
        'https://leyu.example.com/api/v1/app-meta.json',
      );
      expect(capturedReq.method, 'GET');
      final headerKeysLower =
          capturedReq.headers.keys.map((k) => k.toLowerCase()).toSet();
      expect(headerKeysLower.contains('applet-token'), isFalse);
      expect(headerKeysLower.contains('authorization'), isFalse);
      expect(headerKeysLower.contains('tenantid'), isFalse);
      expect(headerKeysLower.contains('companyid'), isFalse);
      expect(headerKeysLower.contains('wxminiappid'), isFalse);
      expect(capturedReq.url.query, isEmpty);

      expect(ComplianceService.current.icpNumber, '粤ICP备2026888888号-1A');
      expect(ComplianceService.current.icpUrl, 'https://beian.miit.gov.cn/');
      expect(
        ComplianceService.current.privacyUrl,
        'https://leyu.example.com/privacy.html',
      );
      expect(
        ComplianceService.current.supportUrl,
        'https://leyu.example.com/support.html',
      );

      // 重置内存态后验证 SharedPreferences 离线缓存恢复
      ComplianceService.resetForTesting();
      await ComplianceService.loadCache();
      expect(ComplianceService.current.icpNumber, '粤ICP备2026888888号-1A');
      expect(
        ComplianceService.current.supportUrl,
        'https://leyu.example.com/support.html',
      );
    });

    test('拦截非 HTTPS 或非工信部域名的链接，且编译期非空 APP_ICP_NUMBER 优先', () async {
      ComplianceService.debugConfigureOverrides(
        compileIcpNumber: '粤ICP备2026111111号-1A',
        officialSiteBaseUrl: 'https://leyu.example.com',
      );

      final client = MockClient((_) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'icpNumber': '粤ICP备2026999999号-2A',
              'icpUrl': 'https://evil-miit.gov.cn/fake',
              'privacyUrl': 'http://leyu.example.com/insecure-privacy.html',
              'supportUrl': 'https://attacker@leyu.example.com/support.html',
            }),
          ),
          200,
        );
      });

      await ComplianceService.refresh(client: client);

      // 编译期非空 APP_ICP_NUMBER 优先
      expect(ComplianceService.current.icpNumber, '粤ICP备2026111111号-1A');
      // 伪造域名 evil-miit.gov.cn 被拦截并回退为官方工信部 HTTPS 地址
      expect(ComplianceService.current.icpUrl, kDefaultMiitIcpUrl);
      // 非 HTTPS privacyUrl 与带 userInfo 的 supportUrl 均被拦截回退
      expect(ComplianceService.current.privacyUrl, kDefaultPrivacyUrl);
      expect(ComplianceService.current.supportUrl, kDefaultSupportUrl);

      // 单独校验 URL 过滤器边界
      expect(
        ComplianceService.sanitizeMiitUrl('https://beian.miit.gov.cn/'),
        'https://beian.miit.gov.cn/',
      );
      expect(
        ComplianceService.sanitizeMiitUrl('https://wap.miit.gov.cn/'),
        'https://wap.miit.gov.cn/',
      );
      expect(
        ComplianceService.sanitizeMiitUrl('http://beian.miit.gov.cn/'),
        isNull,
      );
      expect(
        ComplianceService.sanitizeMiitUrl('https://fakebeian.miit.gov.cn.evil.com/'),
        isNull,
      );
      expect(
        ComplianceService.sanitizeMiitUrl('https://evil@beian.miit.gov.cn/'),
        isNull,
      );
    });

    test('非 HTTPS 官方站点地址直接拒绝请求，网络超时或异常响应静默降级不抛错', () async {
      bool requested = false;
      ComplianceService.debugConfigureOverrides(
        officialSiteBaseUrl: 'http://leyu.example.com',
      );
      final insecureClient = MockClient((_) async {
        requested = true;
        return http.Response('{}', 200);
      });
      await ComplianceService.refresh(client: insecureClient);
      expect(requested, isFalse);

      ComplianceService.debugConfigureOverrides(
        officialSiteBaseUrl: 'https://leyu.example.com',
      );
      final failingClient = MockClient((_) async {
        throw TimeoutException('network timeout');
      });
      await expectLater(
        ComplianceService.refresh(client: failingClient),
        completes,
      );
      expect(ComplianceService.current.hasIcp, isFalse);
      expect(ComplianceService.current.supportUrl, kDefaultSupportUrl);
    });
  });
}
