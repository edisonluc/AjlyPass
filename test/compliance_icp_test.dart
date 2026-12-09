import 'dart:async';
import 'dart:convert';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/pages/legal_page.dart';
import 'package:ajly_pass/pages/settings_page.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/compliance_service.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:flutter/foundation.dart';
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
    gLogs.value = [];
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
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
    expect(find.textContaining('APP 备案号：'), findsNothing);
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
    expect(find.textContaining('APP 备案号'), findsNothing);
    expect(find.text('Privacy Policy (English)'), findsOneWidget);

    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.terms)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ICP 备案号'), findsNothing);
    expect(find.textContaining('APP 备案号'), findsNothing);
  });

  testWidgets('配置备案号与动态版本号后，未绑定房源态设置页与法律页首屏/页底均显著可点', (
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
      if (call.method == 'getAppVersion') {
        return {'version': '1.0.9', 'build': '12'};
      }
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

    // 1. 未绑定任何房源的 SettingsPage：卡片行、动态版本号与底部页脚均显著可见可点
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
    expect(find.text('乐寓钥匙（LeYu Key） v1.0.9 (12)'), findsOneWidget);
    expect(find.text('ICP 备案号：$icp'), findsOneWidget);
    await tester.tap(footer);
    await tester.pumpAndSettle();
    expect(openedUrls.length, 2);

    // 2. LegalPage（隐私政策）：无需滚动，首屏紧接生效日期下方即可直接看到并点击备案胶囊
    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.privacy)),
    );
    await tester.pumpAndSettle();
    final topBannerPrivacy = find.byKey(const ValueKey('legal_icp_top_banner'));
    expect(
      find.text('APP 备案号：$icp（点击前往工信部查询）'),
      findsOneWidget,
    );
    await tester.tap(topBannerPrivacy);
    await tester.pumpAndSettle();
    expect(openedUrls.length, 3);
    expect(openedUrls.last, 'https://beian.miit.gov.cn/');

    // 页底备案卡片同样可点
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
    expect(openedUrls.length, 4);

    // 3. LegalPage（用户协议）：首屏同样直接可见可点
    await tester.pumpWidget(
      wrapPage(const LegalPage(type: LegalDocType.terms)),
    );
    await tester.pumpAndSettle();
    final topBannerTerms = find.byKey(const ValueKey('legal_icp_top_banner'));
    expect(find.text('APP 备案号：$icp（点击前往工信部查询）'), findsOneWidget);
    await tester.tap(topBannerTerms);
    await tester.pumpAndSettle();
    expect(openedUrls.length, 5);
    expect(openedUrls.last, 'https://beian.miit.gov.cn/');
  });

  testWidgets('原生浏览器外链通道不可用或返回 false 时自动回退为复制链接并提示，且拦截非 HTTPS', (
    tester,
  ) async {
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

    // 非 HTTPS 或带 userInfo 的链接直接拒绝打开
    final ctx = tester.element(find.byType(SettingsPage));
    expect(
      await ComplianceService.openExternalUrl(ctx, 'http://beian.miit.gov.cn/'),
      isFalse,
    );
    expect(
      await ComplianceService.openExternalUrl(
        ctx,
        'https://user:pass@beian.miit.gov.cn/',
      ),
      isFalse,
    );
  });

  group('清除全部本地数据（iOS 原生同步确认与失败保护）', () {
    const autoUnlockChannel = MethodChannel(
      'com.luchong.smartstaykey/auto_unlock',
    );

    testWidgets('iOS 真机通道返回 true 时同步清空原生待命态、缓存与 Flutter 档案', (tester) async {
      int clearCalls = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(autoUnlockChannel, (call) async {
        if (call.method == 'clearAllNativeData') {
          clearCalls++;
          return true;
        }
        return AutoUnlockBridge.kDefaultStatus;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(autoUnlockChannel, null);
      });

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await activateDemoProfile();
      await LocationPrivacy.save(true);
      AutoUnlockBridge.status.value = {
        ...AutoUnlockBridge.kDefaultStatus,
        'state': 'returningHome',
        'remainingSec': 320,
        'hasRoomIosId': true,
      };

      await tester.pumpWidget(wrapPage(const SettingsPage()));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('清除全部本地数据'),
        240,
        scrollable: listScrollable(),
      );
      await tester.ensureVisible(find.text('清除全部本地数据'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('清除全部本地数据'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('全部清除'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(clearCalls, 1);
      expect(profiles, isEmpty);
      expect(activeProfile, isEmpty);
      expect(LocationPrivacy.enabled, isFalse);
      expect(AutoUnlockBridge.status.value['state'], 'idle');
      expect(AutoUnlockBridge.status.value['hasRoomIosId'], isFalse);
      expect(find.text('已清空本机保存的所有房源数据与缓存'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('iOS 原生清理返回失败或异常时抛出错误，UI 绝不误报“已清空”', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(autoUnlockChannel, (call) async {
        if (call.method == 'clearAllNativeData') {
          return false;
        }
        return AutoUnlockBridge.kDefaultStatus;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(autoUnlockChannel, null);
      });

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await activateDemoProfile();

      await tester.pumpWidget(wrapPage(const SettingsPage()));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('清除全部本地数据'),
        240,
        scrollable: listScrollable(),
      );
      await tester.ensureVisible(find.text('清除全部本地数据'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('清除全部本地数据'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('全部清除'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('已清空本机保存的所有房源数据与缓存'), findsNothing);
      expect(find.text('本地数据未能完全清除，请稍后重试'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('ComplianceService 匿名防重定向、站端/端侧备案号拆分与安全校验', () {
    test('纯匿名禁止重定向拉取 appIcpNumber，绝不误用网页专用 siteIcpNumber', () async {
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

      late http.BaseRequest capturedReq;
      final client = MockClient.streaming((req, bodyStream) async {
        capturedReq = req;
        await bodyStream.drain<void>();
        final payload = utf8.encode(
          jsonEncode({
            'appIcpNumber': '粤ICP备2026888888号-1A',
            'siteIcpNumber': '粤ICP备2026888888号-1',
            'icpUrl': 'https://tampered.example.com/',
            'privacyUrl': 'https://leyu.example.com/privacy.html',
            'supportUrl': 'https://leyu.example.com/support.html',
          }),
        );
        return http.StreamedResponse(
          Stream.value(payload),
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
      expect(capturedReq.followRedirects, isFalse);
      expect(capturedReq.maxRedirects, 0);
      final headerKeysLower =
          capturedReq.headers.keys.map((k) => k.toLowerCase()).toSet();
      expect(headerKeysLower.contains('applet-token'), isFalse);
      expect(headerKeysLower.contains('authorization'), isFalse);
      expect(headerKeysLower.contains('tenantid'), isFalse);
      expect(headerKeysLower.contains('companyid'), isFalse);
      expect(headerKeysLower.contains('wxminiappid'), isFalse);

      // 客户端精确读取带 A 的 appIcpNumber，且 icpUrl 固定为官方工信部地址
      expect(ComplianceService.current.icpNumber, '粤ICP备2026888888号-1A');
      expect(ComplianceService.current.icpUrl, kDefaultMiitIcpUrl);
      expect(
        ComplianceService.current.privacyUrl,
        'https://leyu.example.com/privacy.html',
      );
      expect(
        ComplianceService.current.supportUrl,
        'https://leyu.example.com/support.html',
      );

      // 若服务端仅配置了网页备案号 siteIcpNumber 而 appIcpNumber 为空，客户端不得误渲染网页备案号
      final siteOnlyClient = MockClient((_) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'appIcpNumber': '',
              'siteIcpNumber': '粤ICP备2026888888号-1',
            }),
          ),
          200,
        );
      });
      await ComplianceService.refresh(client: siteOnlyClient);
      expect(ComplianceService.current.hasIcp, isFalse);
    });

    test('严格校验纯 HTTPS Origin，拒绝附加路径/查询/凭据及 302 重定向响应', () async {
      for (final badBase in [
        'http://leyu.example.com',
        'https://leyu.example.com/extra/path',
        'https://leyu.example.com?leak=1',
        'https://leyu.example.com#frag',
        'https://user:pass@leyu.example.com',
      ]) {
        expect(
          ComplianceService.sanitizeHttpsOrigin(badBase),
          isNull,
          reason: 'Should reject non-pure origin: $badBase',
        );
      }
      expect(
        ComplianceService.sanitizeHttpsOrigin('https://LEYU.EXAMPLE.COM/'),
        Uri.parse('https://leyu.example.com'),
      );

      // 服务端返回 302 重定向时绝不跟随且不污染状态
      ComplianceService.debugConfigureOverrides(
        officialSiteBaseUrl: 'https://leyu.example.com',
      );
      final redirectClient = MockClient.streaming((req, _) async {
        expect(req.followRedirects, isFalse);
        return http.StreamedResponse(
          const Stream.empty(),
          302,
          headers: {'location': 'https://evil.example.org/app-meta.json'},
        );
      });
      await ComplianceService.refresh(client: redirectClient);
      expect(ComplianceService.current.hasIcp, isFalse);
    });

    test('编译期非空 APP_ICP_NUMBER 优先，且拦截非 HTTPS 隐私/支持链接与网络超时静默降级', () async {
      ComplianceService.debugConfigureOverrides(
        compileIcpNumber: '粤ICP备2026111111号-1A',
        officialSiteBaseUrl: 'https://leyu.example.com',
      );

      final client = MockClient((_) async {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'appIcpNumber': '粤ICP备2026999999号-2A',
              'privacyUrl': 'http://leyu.example.com/insecure-privacy.html',
              'supportUrl': 'https://attacker@leyu.example.com/support.html',
            }),
          ),
          200,
        );
      });

      await ComplianceService.refresh(client: client);
      expect(ComplianceService.current.icpNumber, '粤ICP备2026111111号-1A');
      expect(ComplianceService.current.icpUrl, kDefaultMiitIcpUrl);
      expect(ComplianceService.current.privacyUrl, kDefaultPrivacyUrl);
      expect(ComplianceService.current.supportUrl, kDefaultSupportUrl);

      ComplianceService.resetForTesting();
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
    });
  });
}
