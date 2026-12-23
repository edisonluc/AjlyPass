import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/core/utils.dart';
import 'package:ajly_pass/pages/legal_page.dart';
import 'package:ajly_pass/pages/nav_helpers.dart';
import 'package:ajly_pass/services/compliance_service.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _tokenCtrl;
  String _current = activeProfile;
  bool _syncing = false;
  bool _savingPrivacy = false;

  Future<void> _setPrivacy(bool value) async {
    if (_savingPrivacy) return;
    setState(() => _savingPrivacy = true);
    try {
      await LocationPrivacy.save(value);
      HapticFeedback.selectionClick();
    } catch (_) {
      if (mounted) showNsToast(context, '设置没有保存，请再试一次');
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  String _profileLabel(String name) {
    if (!LocationPrivacy.enabled) return name;
    if (profiles.length < 2) return '我的家';
    return '住处 ${profiles.keys.toList().indexOf(name) + 1}';
  }

  @override
  void initState() {
    super.initState();
    final rawTok = (profiles[_current] ?? const {})['token'] ?? '';
    _tokenCtrl = TextEditingController(
      text: rawTok == kDemoToken ? '' : rawTok,
    );
    unawaited(ComplianceService.loadAppVersion());
    unawaited(ComplianceService.refresh());
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _switchTo(String name) async {
    if (name == _current) return;
    HapticFeedback.selectionClick();
    _current = name;
    activeProfile = name;
    await saveProfiles();
    applyActiveProfile();
    homeRefresh.value++;
    gateRefreshReq.value++;
    meterRefreshReq.value++;
    final rawTok = (profiles[name] ?? const {})['token'] ?? '';
    setState(() {
      _tokenCtrl.text = rawTok == kDemoToken ? '' : rawTok;
    });
  }

  Future<void> _deleteProfile() async {
    if (_current.isEmpty) return;
    final p = NsPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('移除当前房源配置', style: TextStyle(color: p.text, fontSize: 15)),
        content: Text(
          '确定移除「${_profileLabel(_current)}」已保存的本机配置吗？',
          style: TextStyle(color: p.sub, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: TextStyle(color: p.sub)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    profiles.remove(_current);
    _current = profiles.isNotEmpty ? profiles.keys.first : '';
    activeProfile = _current;
    await saveProfiles();
    applyActiveProfile();
    homeRefresh.value++;
    gateRefreshReq.value++;
    meterRefreshReq.value++;
    final rawTok = (profiles[_current] ?? const {})['token'] ?? '';
    setState(() {
      _tokenCtrl.text = rawTok == kDemoToken ? '' : rawTok;
    });
  }

  Future<void> _confirmClearAllData() async {
    final p = NsPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('清除全部本地数据', style: TextStyle(color: p.text, fontSize: 15)),
        content: Text(
          '将立即停止后台归家待命，并彻底清空本机沙盒保存的所有通行凭证、门禁配对缓存、偏好设置与诊断日志（不影响房源运营方管理的租约权限）。确定继续吗？',
          style: TextStyle(color: p.sub, fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: TextStyle(color: p.sub)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('全部清除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ProfileStore.clearAllData();
    } catch (_) {
      if (mounted) {
        showNsToast(context, '本地数据未能完全清除，请稍后重试');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _current = '';
      _tokenCtrl.clear();
    });
    showNsToast(context, '已清空本机保存的所有房源数据与缓存');
  }

  Future<void> _syncFromClipboard() async {
    if (_syncing) return;
    HapticFeedback.lightImpact();
    setState(() => _syncing = true);
    try {
      final summary = await importFromClipboard();
      if (!mounted) return;
      final rawTok = cfgVal('token');
      setState(() {
        _current = activeProfile;
        _tokenCtrl.text = rawTok == kDemoToken ? '' : rawTok;
      });
      HapticFeedback.mediumImpact();
      toastAfterSettings = summary;
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showNsToast(context, '$e', privateText: '绑定未完成，请检查凭证后再试一次');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _syncFromInput() async {
    if (_syncing) return;
    final raw = _tokenCtrl.text.trim();
    if (raw.isEmpty) {
      showNsToast(context, '请先粘贴通行授权凭证或绑定码');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _syncing = true);
    try {
      final summary = await autoDiscoverAndSaveFromToken(raw);
      if (!mounted) return;
      final rawTok = cfgVal('token');
      setState(() {
        _current = activeProfile;
        _tokenCtrl.text = rawTok == kDemoToken ? '' : rawTok;
      });
      HapticFeedback.mediumImpact();
      toastAfterSettings = summary;
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showNsToast(context, '$e', privateText: '绑定未完成，请检查凭证后再试一次');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _enterDemoMode() async {
    HapticFeedback.mediumImpact();
    final summary = await activateDemoProfile();
    if (!mounted) return;
    toastAfterSettings = summary;
    Navigator.pop(context);
  }

  Widget _buildThemeSelector(NsPalette p) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: gThemeMode,
      builder: (context, mode, child) {
        final items = [
          (ThemeMode.dark, '深色'),
          (ThemeMode.light, '浅色'),
          (ThemeMode.system, '跟随系统'),
        ];
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: p.segBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: items.map((it) {
              final active = mode == it.$1;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    saveThemePref(it.$1);
                  },
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? p.segActive : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      it.$2,
                      style: TextStyle(
                        color: active ? p.text : p.sub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildSupportRow({
    required NsPalette p,
    required IconData icon,
    required String label,
    String? trailingText,
    bool externalLink = false,
    Color? tint,
    Key? rowKey,
    required VoidCallback onTap,
  }) {
    return NsPressable(
      key: rowKey,
      pressedScale: 0.99,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 16, color: tint ?? p.blueText),
              const SizedBox(width: 10),
              if (trailingText == null)
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: tint ?? p.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              else ...[
                Text(
                  label,
                  style: TextStyle(
                    color: tint ?? p.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    trailingText,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.sub,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                externalLink
                    ? CupertinoIcons.arrow_up_right
                    : CupertinoIcons.chevron_right,
                size: externalLink ? 13.5 : 14,
                color: p.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final hideLocation = LocationPrivacy.of(context);
    final curProf = profiles[_current] ?? const <String, String>{};
    final curTenant = curProf['tenant_id'] ?? '';
    final curCompany = curProf['company_id'] ?? '';
    final curMac = curProf['mac'] ?? '';
    final curAddr = curProf['address'] ?? '';
    final hasIosId = (curProf['ios_id'] ?? '').isNotEmpty;
    final demoActive = isDemoMode();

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
                        '设置与通行凭证',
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
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 7),
                    child: Text(
                      '界面外观',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  _buildThemeSelector(p),
                  const SizedBox(height: 10),
                  NsCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile.adaptive(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        title: Text(
                          '隐藏地点',
                          style: TextStyle(
                            color: p.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '把住址、房号和门禁名称换成通用称呼。',
                          style: TextStyle(color: p.sub, fontSize: 13),
                        ),
                        value: hideLocation,
                        activeTrackColor: p.blue,
                        onChanged: _savingPrivacy ? null : _setPrivacy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
                    child: Text(
                      '绑定我的钥匙',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  NsCard(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _syncing ? null : _syncFromClipboard,
                            icon: _syncing
                                ? const CupertinoActivityIndicator(
                                    radius: 8,
                                    color: Colors.white,
                                  )
                                : const Icon(
                                    CupertinoIcons.doc_on_clipboard_fill,
                                    size: 17,
                                  ),
                            label: Text(
                              _syncing ? '正在绑定钥匙…' : '从剪贴板绑定钥匙',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '先复制你名下住处的通行凭证或绑定链接，点上方按钮后选择「允许粘贴」。\n'
                          '第一次用自动开门，请在房门旁点一次「开房门」，让钥匙认得你的门锁。',
                          style: TextStyle(
                            color: p.sub,
                            fontSize: 11.5,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (profiles.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
                      child: Row(
                        children: [
                          Text(
                            '当前已绑定房源',
                            style: TextStyle(
                              color: p.sub,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (demoActive) ...[
                            const SizedBox(width: 8),
                            NsBadge(
                              text: '示例演示模式',
                              fg: p.amber,
                              bg: p.amberSoft,
                            ),
                          ],
                        ],
                      ),
                    ),
                    NsCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 46,
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.house,
                                  size: 16,
                                  color: p.blueText,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '当前房源',
                                  style: TextStyle(
                                    color: p.sub,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: profiles.length > 1
                                        ? DropdownButton<String>(
                                            isExpanded: true,
                                            value: _current.isEmpty
                                                ? null
                                                : _current,
                                            underline: const SizedBox(),
                                            dropdownColor: p.cardElev,
                                            iconEnabledColor: p.blueText,
                                            style: TextStyle(
                                              color: p.text,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            items: profiles.keys
                                                .map(
                                                  (n) => DropdownMenuItem(
                                                    value: n,
                                                    child: Text(
                                                      _profileLabel(n),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                )
                                                .toList(),
                                            onChanged: (v) {
                                              if (v != null) _switchTo(v);
                                            },
                                          )
                                        : Text(
                                            hideLocation
                                                ? _profileLabel(_current)
                                                : (curAddr.isNotEmpty
                                                      ? curAddr
                                                      : _current),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.text,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Tooltip(
                                  message: '移除当前房源配置',
                                  child: NsPressable(
                                    pressedScale: 0.90,
                                    onTap: _deleteProfile,
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Icon(
                                        CupertinoIcons.trash,
                                        size: 16,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, thickness: 1, color: p.divider),
                          SizedBox(
                            height: 46,
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.doc_text,
                                  size: 16,
                                  color: p.blueText,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '房间标识',
                                  style: TextStyle(
                                    color: p.sub,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  hideLocation
                                      ? '已隐藏'
                                      : [
                                          if (curTenant.isNotEmpty)
                                            '编号 $curTenant',
                                          if (curCompany.isNotEmpty)
                                            '分区 $curCompany',
                                        ].join(' · '),
                                  style: TextStyle(
                                    color: p.text,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Menlo',
                                    fontFeatures: kTabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, thickness: 1, color: p.divider),
                          SizedBox(
                            height: 46,
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.bluetooth,
                                  size: 16,
                                  color: p.blueText,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '门锁硬件',
                                  style: TextStyle(
                                    color: p.sub,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                if (hasIosId)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 7),
                                    child: NsBadge(
                                      text: demoActive ? '模拟设备' : '蓝牙已配对',
                                      fg: p.green,
                                      bg: p.greenSoft,
                                    ),
                                  ),
                                Text(
                                  hideLocation
                                      ? '已隐藏'
                                      : curMac.isNotEmpty
                                      ? prettyMac(curMac)
                                      : '自动识别',
                                  style: TextStyle(
                                    color: p.text,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Menlo',
                                    fontFeatures: kTabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
                    child: Text(
                      '手动输入通行凭证',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  NsCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _tokenCtrl,
                          obscureText: hideLocation,
                          maxLines: hideLocation ? 1 : 3,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          style: TextStyle(
                            color: p.text,
                            fontSize: 12,
                            fontFamily: 'Menlo',
                          ),
                          decoration: InputDecoration(
                            hintText: '输入或粘贴通行授权凭证 / 绑定码...',
                            hintStyle: TextStyle(color: p.muted, fontSize: 12),
                            filled: true,
                            fillColor: p.cardElev,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: p.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: p.blue, width: 1.2),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: NsPressable(
                            pressedScale: 0.98,
                            onTap: _syncing ? null : _syncFromInput,
                            child: Container(
                              decoration: BoxDecoration(
                                color: p.blueSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: p.blue.withValues(alpha: 0.28),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '校验凭证并绑定房源',
                                style: TextStyle(
                                  color: p.blueText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!demoActive) ...[
                          const SizedBox(height: 10),
                          Center(
                            child: NsPressable(
                              pressedScale: 0.97,
                              onTap: _enterDemoMode,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 10,
                                ),
                                child: Text(
                                  '暂未入住？加载示例房源预览完整功能 ›',
                                  style: TextStyle(
                                    color: p.sub,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
                    child: Text(
                      '帮助与隐私',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<ComplianceMeta>(
                    valueListenable: ComplianceService.notifier,
                    builder: (context, meta, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          NsCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 2,
                            ),
                            child: Column(
                              children: [
                                _buildSupportRow(
                                  p: p,
                                  icon: CupertinoIcons.waveform_path_ecg,
                                  label: '连接与诊断日志',
                                  onTap: () => pushLogs(context),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: p.divider,
                                ),
                                _buildSupportRow(
                                  rowKey: const ValueKey(
                                    'settings_support_row',
                                  ),
                                  p: p,
                                  icon: CupertinoIcons.question_circle,
                                  label: '技术支持与常见问题',
                                  externalLink: true,
                                  onTap: () =>
                                      ComplianceService.openExternalUrl(
                                        context,
                                        meta.supportUrl,
                                      ),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: p.divider,
                                ),
                                _buildSupportRow(
                                  p: p,
                                  icon: CupertinoIcons.hand_raised,
                                  label: '隐私政策',
                                  onTap: () =>
                                      pushLegal(context, LegalDocType.privacy),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: p.divider,
                                ),
                                _buildSupportRow(
                                  p: p,
                                  icon: CupertinoIcons.doc_plaintext,
                                  label: '用户协议',
                                  onTap: () =>
                                      pushLegal(context, LegalDocType.terms),
                                ),
                                if (meta.hasIcp) ...[
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: p.divider,
                                  ),
                                  _buildSupportRow(
                                    rowKey: const ValueKey('settings_icp_row'),
                                    p: p,
                                    icon: CupertinoIcons.checkmark_shield,
                                    label: 'ICP 备案号',
                                    trailingText: meta.icpNumber,
                                    externalLink: true,
                                    onTap: () =>
                                        ComplianceService.openExternalUrl(
                                          context,
                                          meta.icpUrl,
                                        ),
                                  ),
                                ],
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: p.divider,
                                ),
                                _buildSupportRow(
                                  p: p,
                                  icon: CupertinoIcons.trash_circle,
                                  label: '清除全部本地数据',
                                  tint: p.red,
                                  onTap: _confirmClearAllData,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Center(
                            child: Column(
                              children: [
                                ValueListenableBuilder<String>(
                                  valueListenable:
                                      ComplianceService.appVersionNotifier,
                                  builder: (context, ver, _) => Text(
                                    '$kAppDisplayName（LeYu Key） v$ver',
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (meta.hasIcp) ...[
                                  const SizedBox(height: 4),
                                  Semantics(
                                    button: true,
                                    link: true,
                                    label:
                                        'ICP 备案号：${meta.icpNumber}，点击前往工信部备案管理系统查询',
                                    child: NsPressable(
                                      key: const ValueKey(
                                        'settings_icp_footer',
                                      ),
                                      pressedScale: 0.98,
                                      onTap: () =>
                                          ComplianceService.openExternalUrl(
                                            context,
                                            meta.icpUrl,
                                          ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                'ICP 备案号：${meta.icpNumber}',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: p.sub,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Icon(
                                              CupertinoIcons.arrow_up_right,
                                              size: 11,
                                              color: p.muted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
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
