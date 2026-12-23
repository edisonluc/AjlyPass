import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/services/compliance_service.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

enum LegalDocType { privacy, terms }

const String _kPrivacyAcceptedKey = 'privacy_consent_accepted_v1';

Future<void> maybeShowPrivacyConsent(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_kPrivacyAcceptedKey) == true) return;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final p = NsPalette.of(ctx);
      return AlertDialog(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          '欢迎使用乐寓钥匙',
          style: TextStyle(
            color: p.text,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '在开始使用前，请您了解并确认以下隐私与合规说明：\n\n'
                '1. 独立工具声明：本应用为面向兼容公寓在租住户的独立辅助工具，仅在您本人合法持有有效通行凭证的前提下协助操作设备，与任何公寓运营方或门锁品牌无隶属关系。\n\n'
                '2. 本机沙盒存储与直连机制：您主动导入的通行凭证、房源标识及蓝牙配对 UUID 仅保存在本机 iPhone 沙盒中，开发者不收集、不存储、不中转任何个人数据；绑定房源后打开首页刷新门锁状态，以及您执行开锁、门禁或查表操作时，iPhone 会直接向对应的第三方房源服务平台发起请求以核验权限（官方静态合规站点仅提供纯匿名公开元数据且关闭访问日志）。\n\n'
                '3. 按需使用蓝牙权限：蓝牙用于点击开锁、主动启动的限时归家待命窗口，以及已绑定房源尚未缓存本机门锁蓝牙标识时打开首页的短时预扫描（约 4 秒）；完成后即刻恢复休眠。',
                style: TextStyle(color: p.sub, fontSize: 12.5, height: 1.55),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        ctx,
                        CupertinoPageRoute(
                          builder: (_) =>
                              const LegalPage(type: LegalDocType.privacy),
                        ),
                      );
                    },
                    child: Text(
                      '阅读《隐私政策》',
                      style: TextStyle(
                        color: p.blueText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        ctx,
                        CupertinoPageRoute(
                          builder: (_) =>
                              const LegalPage(type: LegalDocType.terms),
                        ),
                      );
                    },
                    child: Text(
                      '阅读《用户协议》',
                      style: TextStyle(
                        color: p.blueText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 42,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: p.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                await prefs.setBool(_kPrivacyAcceptedKey, true);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text(
                '同意并继续',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class LegalPage extends StatelessWidget {
  final LegalDocType type;
  const LegalPage({super.key, required this.type});

  Widget _buildSectionList(NsPalette p, List<(String, String)> sections) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: sections
          .map(
            (sec) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sec.$1,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    sec.$2,
                    style: TextStyle(color: p.sub, fontSize: 12.5, height: 1.6),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final isPrivacy = type == LegalDocType.privacy;
    final title = isPrivacy ? '隐私政策' : '用户协议';
    final sections = isPrivacy ? _privacySectionsZh : _termsSections;

    return Scaffold(
      backgroundColor: p.bg,
      body: NsAmbientBackdrop(
        child: SafeArea(
          child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
              child: Row(
                children: [
                  NsCircleIconButton(
                    icon: const Icon(CupertinoIcons.back),
                    onTap: () => Navigator.pop(context),
                    tooltip: '返回',
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 32),
                children: [
                  NsCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPrivacy
                              ? '乐寓钥匙（LeYu Key）隐私政策'
                              : '乐寓钥匙（LeYu Key）用户协议',
                          style: TextStyle(
                            color: p.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '生效日期：2026 年 11 月 30 日 · 最近修订：2026 年 12 月 9 日',
                          style: TextStyle(color: p.muted, fontSize: 11.5),
                        ),
                        ValueListenableBuilder<ComplianceMeta>(
                          valueListenable: ComplianceService.notifier,
                          builder: (context, meta, _) {
                            if (!meta.hasIcp) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Semantics(
                                button: true,
                                link: true,
                                label:
                                    'APP 备案号：${meta.icpNumber}（点击前往工信部查询）',
                                child: NsPressable(
                                  key: const ValueKey('legal_icp_top_banner'),
                                  pressedScale: 0.985,
                                  onTap: () =>
                                      ComplianceService.openExternalUrl(
                                        context,
                                        meta.icpUrl,
                                      ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.blueSoft,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: p.blue.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          CupertinoIcons.checkmark_shield,
                                          size: 14.5,
                                          color: p.blueText,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            'APP 备案号：${meta.icpNumber}（点击前往工信部查询）',
                                            style: TextStyle(
                                              color: p.blueText,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          CupertinoIcons.arrow_up_right,
                                          size: 12.5,
                                          color: p.blueText,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        _buildSectionList(p, sections),
                        if (isPrivacy) ...[
                          Divider(height: 24, thickness: 1, color: p.divider),
                          Text(
                            'Privacy Policy (English)',
                            style: TextStyle(
                              color: p.text,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Effective Date: November 30, 2026 · Last Updated: December 9, 2026',
                            style: TextStyle(color: p.muted, fontSize: 11.5),
                          ),
                          const SizedBox(height: 14),
                          _buildSectionList(p, _privacySectionsEn),
                        ],
                      ],
                    ),
                  ),
                  ValueListenableBuilder<ComplianceMeta>(
                    valueListenable: ComplianceService.notifier,
                    builder: (context, meta, _) {
                      if (!meta.hasIcp) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: NsCard(
                          key: const ValueKey('legal_icp_card'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          onTap: () => ComplianceService.openExternalUrl(
                            context,
                            meta.icpUrl,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.checkmark_shield,
                                size: 16,
                                color: p.blueText,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ICP 备案号：${meta.icpNumber}',
                                      style: TextStyle(
                                        color: p.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '点击前往工业和信息化部政务服务平台查询（beian.miit.gov.cn）',
                                      style: TextStyle(
                                        color: p.sub,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                CupertinoIcons.arrow_up_right,
                                size: 14,
                                color: p.muted,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

const List<(String, String)> _privacySectionsZh = [
  (
    '一、本机沙盒存储与开发者零收集原则',
    '您主动导入的通行授权凭证、房源标识及蓝牙外设配对 UUID 仅保存在您当前 iPhone 设备的本地应用沙盒（UserDefaults / SharedPreferences）内。开发者不设任何用户账号体系或业务中转数据库，不收集、不存储、不中转、不出售或共享您的任何个人数据或通行凭证。',
  ),
  (
    '二、与第三方房源服务平台的直接通信说明',
    '在您已绑定房源后打开首页自动刷新一次门锁状态与电量信息时，以及您主动执行开锁、开启社区公区门禁、校验绑定房源或刷新水电表读数时，您的 iPhone 会携带本机保存的住户授权凭证与房源标识，直接向对应的第三方房源服务平台发起 HTTPS 请求，以实时核验您的在租住户权限并获取门锁详情、一次性开门指令、门禁列表或表计抄表读数。上述通信由您的手机与对应第三方房源服务平台直接完成，不经过任何开发者中转服务器；房源服务平台对其服务端数据的处理适用其各自的隐私政策。',
  ),
  (
    '三、官方合规与技术支持站点的匿名访问与零日志策略',
    '若客户端配置了官方合规与技术支持站点，应用仅通过禁止跨域重定向的纯匿名 GET 请求读取公开的 APP 备案信息、隐私政策链接、技术支持入口与版本公告（/api/v1/app-meta.json），绝不携带或上传任何住户通行凭证、房源标识、住址或设备唯一标识符。官方静态合规站点服务端已关闭全部 HTTP/HTTPS 访问日志（access_log off），不留存任何客户端 IP 地址或访问记录；网络离线或超时时将自动静默降级，不影响任何开门功能。',
  ),
  (
    '四、系统权限用途与零第三方追踪声明',
    '1. 蓝牙权限（Bluetooth）：用于您点击开锁、运行快捷指令或主动启动限时「归家待命」时段内的门锁与门禁通信；此外，当已绑定房源尚未缓存本机 iOS 蓝牙外设标识（UUID）时，前台打开首页会执行一次约 4 秒的短时蓝牙预扫描以自动补齐直连缓存，其余日常时段均处于零扫描休眠态。\n'
    '2. 实时活动与灵动岛（Live Activities）：仅在主动启动的归家待命期间由本机计时器显示剩余时间（不使用远程推送令牌），锁屏与灵动岛自动隐去具体楼栋和房号。\n'
    '3. 通知权限（Notifications，可选）：仅用于发送归家待命状态变化的本地通知。\n'
    '4. 剪贴板读取（仅用户主动触发）：仅在您点击「从剪贴板绑定钥匙」按钮时读取一次剪贴板内容以解析凭证，绝不在后台静默读取。\n'
    '5. 零追踪 SDK：本应用未集成任何广告 SDK、第三方行为统计 SDK 或跨应用追踪代码，不读取广告标识符（IDFA）。',
  ),
  (
    '五、「清除全部本地数据」的作用范围',
    '您可随时在「设置与通行凭证」底部点击「清除全部本地数据」：该操作将立即停止归家待命与锁屏实时活动、取消在途请求，并同步彻底清空 Flutter 与 iOS 原生沙盒（SharedPreferences / UserDefaults）内的全部通行凭证、房源档案、门禁缓存与蓝牙配对标识、归家待命偏好设置及本地诊断日志（卸载应用亦会由 iOS 系统销毁全部本机沙盒数据）。此操作仅清理您手机本地保存的数据，不影响房源运营方在其平台上管理的租约状态与通行权限。',
  ),
  (
    '六、联系我们',
    '如您对本隐私政策或数据处理方式有任何疑问、建议或反馈，请通过设置页「技术支持与常见问题」或发送邮件至 luchong1999@outlook.com 与开发者取得联系。',
  ),
];

const List<(String, String)> _privacySectionsEn = [
  (
    '1. On-Device Sandbox Storage & No Personal Data Collection',
    'Access credentials, unit identifiers, and Bluetooth peripheral pairing UUIDs that you explicitly import are stored exclusively inside your iPhone\'s local app sandbox (UserDefaults / SharedPreferences). The developer does not operate any user account system or relay database, and does not collect, store, relay, sell, or share any personal data or access credentials.',
  ),
  (
    '2. Direct Requests to Third-Party Property Service Platforms',
    'When you open the Home screen with an already-bound residence (which refreshes lock status and battery level once), or when you actively unlock a room door, open a community gate, bind a residence, or refresh utility meter readings, your iPhone sends direct HTTPS requests containing your locally stored resident authorization credentials and unit identifiers to the corresponding third-party property service platform to verify your resident permissions and obtain lock details, one-time lock commands, gate lists, or meter readings. These requests occur directly between your iPhone and the property service platform without passing through any developer server; the property platform\'s processing of service requests is governed by its own privacy policy.',
  ),
  (
    '3. Anonymous Public Metadata & Zero-Log Official Compliance Site',
    'When an official compliance and support website is configured, the client performs only a non-redirecting, strictly anonymous GET request to retrieve public APP ICP filing metadata, privacy policy links, support links, and release notices (/api/v1/app-meta.json). No resident credentials, unit identifiers, addresses, or device identifiers are ever sent or uploaded. All HTTP and HTTPS access logs on the official static compliance server are disabled (access_log off), so no client IP addresses or access logs are retained. Offline or timed-out requests degrade silently without blocking door access.',
  ),
  (
    '4. System Permissions & Zero Third-Party Tracking',
    '• Bluetooth: Used when you tap Unlock, run an App Shortcut, or explicitly start a time-bounded Return-Home standby window to communicate with authorized door locks and gates; additionally, if a bound residence does not yet have a cached iOS Bluetooth peripheral UUID on this device, opening the Home screen in the foreground performs a brief (~4-second) Bluetooth pre-scan to cache the peripheral identifier. Otherwise, the app remains idle with zero background scanning.\n'
    '• Live Activities & Dynamic Island: Driven purely on-device (pushType: nil) during active Return-Home standby, omitting building and room numbers on the Lock Screen.\n'
    '• Notifications (Optional) & Clipboard: Local notifications are used only for Return-Home status alerts; the clipboard is read once only when you tap "Bind from Clipboard" and never accessed silently in the background.\n'
    '• Zero Tracking: No advertising SDKs, no third-party analytics SDKs, and no IDFA or cross-app tracking.',
  ),
  (
    '5. Scope of "Clear All Local Data"',
    'You can tap "Settings & Credentials → Clear All Local Data" at any time to immediately stop Return-Home standby and Live Activities, cancel in-flight requests, and synchronously erase all credentials, unit profiles, gate caches, Bluetooth pairing UUIDs, Return-Home preferences, and diagnostic logs across both Flutter and native iOS UserDefaults in your device\'s local sandbox (uninstalling the app likewise removes the entire app sandbox via iOS). Clearing local data affects only this device and does not alter or revoke lease permissions managed by your property operator.',
  ),
  (
    '6. Contact Us',
    'If you have questions or requests regarding this Privacy Policy, please visit the Support page in Settings or email the developer at luchong1999@outlook.com.',
  ),
];

const List<(String, String)> _termsSections = [
  (
    '一、独立第三方工具声明',
    '乐寓钥匙（LeYu Key）是由独立开发者开发的智能门锁、社区门禁与水电表便捷管理辅助工具，面向兼容公寓的合法在租住户使用。本应用与任何公寓租赁运营企业、物业管理方或门锁硬件制造商均不存在隶属、合作、赞助或官方授权关系。界面展示的房源、门禁及表计数据均取决于住户本人有效通行凭证所对应的房源接入情况。',
  ),
  (
    '二、合法使用规范',
    '1. 您承诺仅对本人合法承租或已获得明确通行授权的房间门锁、社区公区门禁及表计设备使用本应用；若租约到期或通行凭证失效，相关联网权限核验将由对应房源平台自动拒绝。\n'
    '2. 请妥善保管您的个人通行凭证及已绑定本应用的手机设备，切勿将个人通行凭证转交无关人员，亦勿将本应用用于任何未经授权的访问尝试。',
  ),
  (
    '三、门锁安全与免责提示',
    '蓝牙连接与联网核验受手机电量、无线信号遮挡、门锁电池电量及网络状况影响。出门或使用「归家待命」功能时，请务必保留房源运营方提供的常规开门方式或备用钥匙/密码，并在进门后确认房门已可靠落锁。因门锁硬件亏电、网络中断、凭证过期或用户操作不当造成的通行延误，开发者在法律允许范围内不承担连带责任。',
  ),
];
