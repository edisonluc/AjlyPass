import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/logger.dart';

const String kCompileAppIcpNumber = String.fromEnvironment('APP_ICP_NUMBER');
const String kCompileAppIcpUrl = String.fromEnvironment(
  'APP_ICP_URL',
  defaultValue: 'https://beian.miit.gov.cn/',
);
const String kCompileOfficialSiteBaseUrl = String.fromEnvironment(
  'OFFICIAL_SITE_BASE_URL',
);

const String kDefaultMiitIcpUrl = 'https://beian.miit.gov.cn/';
const String kDefaultSupportUrl =
    'https://edisonluc.github.io/AjlyPass/support.html';
const String kDefaultPrivacyUrl =
    'https://edisonluc.github.io/AjlyPass/privacy.html';
const String kAppDisplayName = '乐寓钥匙';
const String kAppDisplayVersion = '1.0.2';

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

  static String? _testCompileIcpNumber;
  static String? _testCompileIcpUrl;
  static String? _testOfficialSiteBaseUrl;

  static String _cachedRemoteIcpNumber = '';
  static String _cachedRemoteIcpUrl = '';
  static String _cachedRemotePrivacyUrl = '';
  static String _cachedRemoteSupportUrl = '';
  static Future<void>? _inflightRefresh;

  static final ValueNotifier<ComplianceMeta> notifier =
      ValueNotifier<ComplianceMeta>(_composeMeta());

  static ComplianceMeta get current => notifier.value;

  static String get _effectiveCompileIcpNumber =>
      (_testCompileIcpNumber ?? kCompileAppIcpNumber).trim();

  static String get _effectiveCompileIcpUrl =>
      (_testCompileIcpUrl ?? kCompileAppIcpUrl).trim();

  static String get _effectiveOfficialSiteBaseUrl =>
      (_testOfficialSiteBaseUrl ?? kCompileOfficialSiteBaseUrl).trim();

  /// 仅允许 https:// 且无凭据字段的合法 URL
  static String? sanitizeHttpsUrl(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    if (uri.scheme.toLowerCase() != 'https') return null;
    if (uri.userInfo.isNotEmpty || uri.host.trim().isEmpty) return null;
    return uri.toString();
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

  /// 仅允许 http:// 或 https:// 供系统浏览器打开
  static String? sanitizeExternalHttpUrl(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return null;
    if (uri.userInfo.isNotEmpty || uri.host.trim().isEmpty) return null;
    return uri.toString();
  }

  static String _sanitizeIcpNumber(Object? raw) {
    if (raw is! String) return '';
    final cleaned = raw
        .replaceAll(RegExp(r'[\r\n\t]'), ' ')
        .trim();
    if (cleaned.isEmpty || cleaned.length > 80) return '';
    return cleaned;
  }

  static ComplianceMeta _composeMeta() {
    final compileIcp = _sanitizeIcpNumber(_effectiveCompileIcpNumber);
    final icpNumber = compileIcp.isNotEmpty
        ? compileIcp
        : _cachedRemoteIcpNumber;

    final compileMiit = sanitizeMiitUrl(_effectiveCompileIcpUrl);
    final remoteMiit = sanitizeMiitUrl(_cachedRemoteIcpUrl);
    String icpUrl = kDefaultMiitIcpUrl;
    if (compileIcp.isNotEmpty && compileMiit != null) {
      icpUrl = compileMiit;
    } else if (remoteMiit != null) {
      icpUrl = remoteMiit;
    } else if (compileMiit != null) {
      icpUrl = compileMiit;
    }

    final privacyUrl =
        sanitizeHttpsUrl(_cachedRemotePrivacyUrl) ?? kDefaultPrivacyUrl;
    final supportUrl =
        sanitizeHttpsUrl(_cachedRemoteSupportUrl) ?? kDefaultSupportUrl;

    return ComplianceMeta(
      icpNumber: icpNumber,
      icpUrl: icpUrl,
      privacyUrl: privacyUrl,
      supportUrl: supportUrl,
    );
  }

  static void _emit() {
    notifier.value = _composeMeta();
  }

  static Future<void> loadCache() async {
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
    _cachedRemoteIcpNumber = _sanitizeIcpNumber(map['icpNumber']);
    _cachedRemoteIcpUrl = sanitizeMiitUrl(map['icpUrl']?.toString()) ?? '';
    _cachedRemotePrivacyUrl =
        sanitizeHttpsUrl(map['privacyUrl']?.toString()) ?? '';
    _cachedRemoteSupportUrl =
        sanitizeHttpsUrl(map['supportUrl']?.toString()) ?? '';
  }

  /// 纯匿名拉取公共合规元数据（不携带任何住户 token、房源 ID 或设备标识）
  static Future<void> refresh({http.Client? client}) async {
    final rawBase = sanitizeHttpsUrl(_effectiveOfficialSiteBaseUrl);
    if (rawBase == null) {
      _emit();
      return;
    }
    if (client == null && _inflightRefresh != null) {
      return _inflightRefresh!;
    }

    final future = _doRefresh(rawBase, client: client);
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

  static Future<void> _doRefresh(String validBase, {http.Client? client}) async {
    final normalizedBase = validBase.endsWith('/')
        ? validBase.substring(0, validBase.length - 1)
        : validBase;
    final endpoint = Uri.tryParse('$normalizedBase/api/v1/app-meta.json');
    if (endpoint == null) return;

    final ownClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final resp = await httpClient
          .get(
            endpoint,
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_kFetchTimeout);
      if (resp.statusCode != 200) return;

      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      _applyRemoteMap(map);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kCachePrefsKey,
        jsonEncode({
          'icpNumber': _cachedRemoteIcpNumber,
          'icpUrl': _cachedRemoteIcpUrl,
          'privacyUrl': _cachedRemotePrivacyUrl,
          'supportUrl': _cachedRemoteSupportUrl,
        }),
      );
      _emit();
    } catch (_) {
      // 离线、超时或解析异常时静默降级，绝不阻塞任何开门流程
    } finally {
      if (ownClient) {
        httpClient.close();
      }
    }
  }

  /// 调用原生系统浏览器打开外部链接；不支持或失败时自动复制链接并提示
  static Future<bool> openExternalUrl(
    BuildContext context,
    String rawUrl,
  ) async {
    final cleanUrl = sanitizeExternalHttpUrl(rawUrl);
    if (cleanUrl == null) {
      if (context.mounted) {
        showNsToast(context, '无效的外部链接');
      }
      return false;
    }

    HapticFeedback.selectionClick();
    bool opened = false;
    try {
      final res = await systemChannel.invokeMethod<bool>('openExternalUrl', {
        'url': cleanUrl,
      });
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
    String? compileIcpUrl,
    String? officialSiteBaseUrl,
  }) {
    _testCompileIcpNumber = compileIcpNumber;
    _testCompileIcpUrl = compileIcpUrl;
    _testOfficialSiteBaseUrl = officialSiteBaseUrl;
    _emit();
  }

  @visibleForTesting
  static void resetForTesting() {
    _testCompileIcpNumber = null;
    _testCompileIcpUrl = null;
    _testOfficialSiteBaseUrl = null;
    _cachedRemoteIcpNumber = '';
    _cachedRemoteIcpUrl = '';
    _cachedRemotePrivacyUrl = '';
    _cachedRemoteSupportUrl = '';
    _inflightRefresh = null;
    _emit();
  }
}
