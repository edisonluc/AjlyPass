import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/logger.dart';

const String kCompileAppIcpNumber = String.fromEnvironment('APP_ICP_NUMBER');
const String kCompileOfficialSiteBaseUrl = String.fromEnvironment(
  'OFFICIAL_SITE_BASE_URL',
);

/// 工信部政务服务平台备案查询地址（固定官方 HTTPS 地址，不接受外部篡改）
const String kDefaultMiitIcpUrl = 'https://beian.miit.gov.cn/';
const String kDefaultSupportUrl =
    'https://edisonluc.github.io/AjlyPass/support.html';
const String kDefaultPrivacyUrl =
    'https://edisonluc.github.io/AjlyPass/privacy.html';
const String kAppDisplayName = '乐寓钥匙';
const String kFallbackAppVersion = '1.0.2';
const String kFallbackAppBuild = '4';

class ComplianceMeta {
  final String icpNumber;
  final String icpUrl;
  final String privacyUrl;
  final String supportUrl;

  const ComplianceMeta({
    this.icpNumber = '',
    this.icpUrl = kDefaultMiitIcpUrl,
    this.privacyUrl = kDefaultPrivacyUrl,
    this.supportUrl = kDefaultSupportUrl,
  });

  bool get hasIcp => icpNumber.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    return other is ComplianceMeta &&
        other.icpNumber == icpNumber &&
        other.icpUrl == icpUrl &&
        other.privacyUrl == privacyUrl &&
        other.supportUrl == supportUrl;
  }

  @override
  int get hashCode => Object.hash(icpNumber, icpUrl, privacyUrl, supportUrl);
}

class ComplianceService {
  static const MethodChannel systemChannel = MethodChannel(
    'com.luchong.smartstaykey/system',
  );
  static const String _kCachePrefsKey = 'compliance_public_meta_v1';
  static const Duration _kFetchTimeout = Duration(seconds: 4);
  static const Duration _kChannelTimeout = Duration(seconds: 3);

  static String? _testCompileIcpNumber;
  static String? _testOfficialSiteBaseUrl;

  static String _cachedRemoteIcpNumber = '';
  static String _cachedRemotePrivacyUrl = '';
  static String _cachedRemoteSupportUrl = '';
  static Future<void>? _inflightRefresh;

  static final ValueNotifier<ComplianceMeta> notifier =
      ValueNotifier<ComplianceMeta>(_composeMeta());

  static final ValueNotifier<String> appVersionNotifier =
      ValueNotifier<String>(
        formatVersionLabel(kFallbackAppVersion, kFallbackAppBuild),
      );

  static ComplianceMeta get current => notifier.value;

  static String get _effectiveCompileIcpNumber =>
      (_testCompileIcpNumber ?? kCompileAppIcpNumber).trim();

  static String get _effectiveOfficialSiteBaseUrl =>
      (_testOfficialSiteBaseUrl ?? kCompileOfficialSiteBaseUrl).trim();

  static String formatVersionLabel(String version, [String build = '']) {
    final v = version.trim().isEmpty ? kFallbackAppVersion : version.trim();
    final b = build.trim();
    return b.isEmpty ? v : '$v ($b)';
  }

  /// 仅允许无 user/password 凭据且带合法主机的 https:// URL
  static String? sanitizeHttpsUrl(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    if (uri.scheme.toLowerCase() != 'https') return null;
    if (uri.userInfo.isNotEmpty || uri.host.trim().isEmpty) return null;
    return uri.toString();
  }

  /// 校验 OFFICIAL_SITE_BASE_URL 必须为纯 HTTPS Origin（无额外路径、无 query、无 fragment、无凭据）
  static Uri? sanitizeHttpsOrigin(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    if (uri.scheme.toLowerCase() != 'https') return null;
    if (uri.userInfo.isNotEmpty || uri.host.trim().isEmpty) return null;
    if (uri.hasQuery || uri.hasFragment) return null;
    if (uri.path.isNotEmpty && uri.path != '/') return null;
    return Uri(
      scheme: 'https',
      host: uri.host.toLowerCase(),
      port: uri.hasPort ? uri.port : null,
    );
  }

  /// 仅接受 https://beian.miit.gov.cn 或 https://*.miit.gov.cn 链接
  static String? sanitizeMiitUrl(String? raw) {
    final clean = sanitizeHttpsUrl(raw);
    if (clean == null) return null;
    final uri = Uri.parse(clean);
    final host = uri.host.toLowerCase();
    if (host == 'beian.miit.gov.cn' || host.endsWith('.miit.gov.cn')) {
      return uri.toString();
    }
    return null;
  }

  static String _sanitizeIcpNumber(Object? raw) {
    if (raw is! String) return '';
    final cleaned = raw.replaceAll(RegExp(r'[\r\n\t]'), ' ').trim();
    if (cleaned.isEmpty || cleaned.length > 80) return '';
    return cleaned;
  }

  static ComplianceMeta _composeMeta() {
    final compileIcp = _sanitizeIcpNumber(_effectiveCompileIcpNumber);
    final icpNumber = compileIcp.isNotEmpty
        ? compileIcp
        : _cachedRemoteIcpNumber;

    final privacyUrl =
        sanitizeHttpsUrl(_cachedRemotePrivacyUrl) ?? kDefaultPrivacyUrl;
    final supportUrl =
        sanitizeHttpsUrl(_cachedRemoteSupportUrl) ?? kDefaultSupportUrl;

    return ComplianceMeta(
      icpNumber: icpNumber,
      icpUrl: kDefaultMiitIcpUrl,
      privacyUrl: privacyUrl,
      supportUrl: supportUrl,
    );
  }

  static void _emit() {
    notifier.value = _composeMeta();
  }

  static Future<void> loadAppVersion() async {
    try {
      final res = await systemChannel.invokeMethod<Map<Object?, Object?>>(
        'getAppVersion',
      );
      if (res != null) {
        final version = (res['version']?.toString() ?? '').trim();
        final build = (res['build']?.toString() ?? '').trim();
        if (version.isNotEmpty) {
          appVersionNotifier.value = formatVersionLabel(version, build);
          return;
        }
      }
    } catch (_) {
      // 非 iOS 或测试环境未挂载原生通道时静默使用回退版本号
    }
  }

  static Future<void> loadCache() async {
    _cachedRemoteIcpNumber = '';
    _cachedRemotePrivacyUrl = '';
    _cachedRemoteSupportUrl = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCachePrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _applyRemoteMap(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {
      // 本地缓存异常静默忽略，绝不阻塞主流程
    }
    _emit();
  }

  static void _applyRemoteMap(Map<String, dynamic> map) {
    // 优先读取 APP 专用备案号字段 appIcpNumber，向后兼容 icpNumber（忽略网页专用的 siteIcpNumber）
    final appIcp = _sanitizeIcpNumber(map['appIcpNumber']);
    _cachedRemoteIcpNumber = appIcp.isNotEmpty
        ? appIcp
        : _sanitizeIcpNumber(map['icpNumber']);
    _cachedRemotePrivacyUrl =
        sanitizeHttpsUrl(map['privacyUrl']?.toString()) ?? '';
    _cachedRemoteSupportUrl =
        sanitizeHttpsUrl(map['supportUrl']?.toString()) ?? '';
  }

  /// 纯匿名拉取公共合规元数据（严禁重定向、严禁携带任何住户 token、房源 ID 或设备标识）
  static Future<void> refresh({http.Client? client}) async {
    final origin = sanitizeHttpsOrigin(_effectiveOfficialSiteBaseUrl);
    if (origin == null) {
      _emit();
      return;
    }
    if (client == null && _inflightRefresh != null) {
      return _inflightRefresh!;
    }

    final future = _doRefresh(origin, client: client);
    if (client == null) {
      _inflightRefresh = future;
    }
    try {
      await future;
    } finally {
      if (client == null && identical(_inflightRefresh, future)) {
        _inflightRefresh = null;
      }
    }
  }

  static Future<void> _doRefresh(Uri origin, {http.Client? client}) async {
    final endpoint = origin.replace(
      path: '/api/v1/app-meta.json',
      query: null,
      fragment: null,
    );

    final ownClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..maxRedirects = 0
        ..headers['Accept'] = 'application/json';

      final streamed = await httpClient.send(request).timeout(_kFetchTimeout);
      if (streamed.statusCode != 200) return;

      final bodyBytes = await streamed.stream.toBytes().timeout(_kFetchTimeout);
      final decoded = jsonDecode(utf8.decode(bodyBytes));
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      _applyRemoteMap(map);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachePrefsKey,
        jsonEncode({
          'appIcpNumber': _cachedRemoteIcpNumber,
          'privacyUrl': _cachedRemotePrivacyUrl,
          'supportUrl': _cachedRemoteSupportUrl,
        }),
      );
      _emit();
    } catch (_) {
      // 离线、重定向拦截、超时或解析异常时静默降级，绝不阻塞任何开门流程
    } finally {
      if (ownClient) {
        httpClient.close();
      }
    }
  }

  /// 调用原生系统浏览器打开外部 HTTPS 链接（3 秒超时）；不支持或失败时自动复制链接并提示
  static Future<bool> openExternalUrl(
    BuildContext context,
    String rawUrl,
  ) async {
    final cleanUrl = sanitizeHttpsUrl(rawUrl);
    if (cleanUrl == null) {
      if (context.mounted) {
        showNsToast(context, '无效的外部安全链接');
      }
      return false;
    }

    HapticFeedback.selectionClick();
    bool opened = false;
    try {
      final res = await systemChannel
          .invokeMethod<bool>('openExternalUrl', {'url': cleanUrl})
          .timeout(_kChannelTimeout);
      opened = res == true;
    } catch (_) {
      opened = false;
    }

    if (!opened) {
      await Clipboard.setData(ClipboardData(text: cleanUrl));
      if (context.mounted) {
        showNsToast(context, '已复制链接：$cleanUrl');
      }
    }
    return opened;
  }

  @visibleForTesting
  static void debugConfigureOverrides({
    String? compileIcpNumber,
    String? officialSiteBaseUrl,
  }) {
    _testCompileIcpNumber = compileIcpNumber;
    _testOfficialSiteBaseUrl = officialSiteBaseUrl;
    _emit();
  }

  @visibleForTesting
  static void resetForTesting() {
    _testCompileIcpNumber = null;
    _testOfficialSiteBaseUrl = null;
    _cachedRemoteIcpNumber = '';
    _cachedRemotePrivacyUrl = '';
    _cachedRemoteSupportUrl = '';
    _inflightRefresh = null;
    appVersionNotifier.value = formatVersionLabel(
      kFallbackAppVersion,
      kFallbackAppBuild,
    );
    _emit();
  }
}
