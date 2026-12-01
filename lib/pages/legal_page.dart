import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajly_pass/core/theme.dart';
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
          '欢迎使用智寓钥匙',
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
                '1. 独立工具声明：本应用为独立第三方智能门锁、门禁与表计辅助管理工具，仅在您本人合法持有在租房源授权的前提下协助管理设备，与任何公寓运营方或门锁品牌无隶属关系。\n\n'
                '2. 本地隐私保护：您导入的通行凭证与蓝牙设备标识仅保存在本机系统存储中，仅在您发起操作时直连对应服务端接口，开发者不设中转服务器，绝不收集、上传或共享您的个人信息。\n\n'
                '3. 按需使用权限：蓝牙权限仅用于点击开锁或限时回家待命窗口内的门锁连接，进门或超时后即刻自动休眠。',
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

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final isPrivacy = type == LegalDocType.privacy;
    final title = isPrivacy ? '隐私政策' : '用户协议';
    final sections = isPrivacy ? _privacySections : _termsSections;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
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
                              ? '智寓钥匙（SmartStay Key）隐私政策'
                              : '智寓钥匙（SmartStay Key）用户协议',
                          style: TextStyle(
                            color: p.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '生效日期：2026 年 11 月 30 日',
                          style: TextStyle(color: p.muted, fontSize: 11.5),
                        ),
                        const SizedBox(height: 14),
                        ...sections.map(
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
                                  style: TextStyle(
                                    color: p.sub,
                                    fontSize: 12.5,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const List<(String, String)> _privacySections = [
  (
    '一、我们如何处理和存储您的数据',
    '智寓钥匙（SmartStay Key）采用纯本地直连架构，不设任何开发者自有业务服务器或云端数据库。您主动导入的通行授权凭证、租约房间标识及蓝牙外设配对 UUID 仅存储在您当前 iPhone 设备的本地应用沙盒（UserDefaults / SharedPreferences）内，绝不会上传给开发者或任何第三方统计、广告平台。',
  ),
  (
    '二、系统权限用途说明',
    '1. 蓝牙权限（Bluetooth）：用于在您点击「开锁」、使用快捷指令开门或处于限时「回家待命窗口」期间，扫描并连接您房间与社区公区的蓝牙智能门锁设备以发送开门指令。平时应用处于零扫描休眠态。\n'
    '2. 通知权限（Notifications，可选）：仅用于在限时回家待命自动开启房门或待命超时恢复休眠时向您发送本地状态提醒。\n'
    '3. 剪贴板读取（用户主动触发）：仅在您点击「从剪贴板粘贴并自动绑定」按钮时读取一次剪贴板文本用于解析通行凭证，应用绝不在后台自动读取剪贴板。',
  ),
  (
    '三、第三方 SDK 与数据追踪声明',
    '本应用未集成任何广告 SDK、第三方行为分析 SDK 或跨应用追踪代码，不读取广告标识符（IDFA），不进行任何用户画像或追踪。',
  ),
  (
    '四、数据删除与撤回同意',
    '您可随时在「设置与通行凭证」页面点击单个房源右侧的删除图标移除对应配置，或点击底部「清除全部本地数据」一键销毁本机保存的所有凭证、门禁缓存与运行日志。卸载本应用亦会由 iOS 系统彻底清除全部本地沙盒数据。',
  ),
  (
    '五、联系我们',
    '如您对本隐私政策或数据处理方式有任何疑问、建议或投诉，可通过 App Store 产品页公示的技术支持邮箱或支持网页与开发者取得联系。',
  ),
];

const List<(String, String)> _termsSections = [
  (
    '一、独立第三方工具声明',
    '智寓钥匙（SmartStay Key）是由独立开发者开发的智能门锁、门禁与水电表便捷管理辅助工具。本应用与任何公寓租赁运营企业、物业管理方或门锁硬件制造商均不存在隶属、合作、赞助或官方授权关系。界面中展示的房源名称、设备编号及表计读数均来自用户本人合法授权绑定的名下在租房源。',
  ),
  (
    '二、合法使用规范',
    '1. 您承诺仅对本人合法承租或已获得明确通行授权的房间门锁、单元门禁及表计设备使用本应用。\n'
    '2. 请妥善保管您的个人通行凭证及已登录本应用的手机设备，切勿将个人通行凭证分享给无关人员，亦勿将本应用用于任何未经授权的访问测试。',
  ),
  (
    '三、门锁安全与免责提示',
    '蓝牙连接与远程开门受手机电量、无线信号遮挡、门锁电池电量及网络状况影响。出门或使用「回家待命自动开锁」功能时，请务必保留备用开门方式（如手机常规联网或机械/密码方式），并在进门后确认房门已可靠落锁。因门锁硬件没电、信号中断或用户操作不当造成的通行延误，开发者在法律允许范围内不承担连带责任。',
  ),
];
