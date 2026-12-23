import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/core/utils.dart';
import 'package:ajly_pass/pages/legal_page.dart';
import 'package:ajly_pass/pages/nav_helpers.dart';
import 'package:ajly_pass/services/api_client.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/ble_locker.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:ajly_pass/widgets/auto_unlock_section.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _busy = false;
  bool _success = false;
  int _step = -1;
  String? _errorMsg;
  String _lockIdStr = '';
  String _lockMac = '';
  String _lockAddr = '';
  String _batteryLevel = '';
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _lockMac = cfgVal('mac');
    _lockAddr = cfgVal('address');
    _batteryLevel = cfgVal('battery');
    FlutterBluePlus.adapterState.first.then((_) {}).catchError((_) {});
    homeRefresh.addListener(_onRefreshSignal);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _refreshLockInfo();
      if (mounted) {
        await maybeShowPrivacyConsent(context);
      }
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    homeRefresh.removeListener(_onRefreshSignal);
    super.dispose();
  }

  Future<void> _onRefreshSignal() async {
    await loadProfiles();
    if (mounted) {
      setState(() {
        _lockMac = cfgVal('mac');
        _lockAddr = cfgVal('address');
        _batteryLevel = cfgVal('battery');
        if (cfgVal('token').isEmpty) {
          _lockIdStr = '';
          _batteryLevel = '';
        }
      });
      _refreshLockInfo();
    }
  }

  Future<void> _refreshLockInfo() async {
    if (cfgVal('token').isEmpty) return;
    try {
      final d = await apiRequest('GET', kPathDetail, null);
      if (d['code'] == 200 && d['data'] is Map) {
        final lock = Map<String, dynamic>.from(d['data'] as Map);
        if (!mounted) return;
        final bat = (lock['batteryLevel'] ?? '').toString().trim();
        setState(() {
          _lockIdStr = (lock['id'] ?? '').toString();
          _lockMac = (lock['mac'] ?? cfgVal('mac')).toString();
          _lockAddr = (lock['address'] ?? '').toString();
          if (bat.isNotEmpty && bat != 'null') {
            _batteryLevel = bat;
          }
        });
        if (_lockAddr.isNotEmpty && _lockAddr != cfgVal('address')) {
          saveProfileField('address', _lockAddr);
        }
        if (bat.isNotEmpty && bat != 'null' && bat != cfgVal('battery')) {
          saveProfileField('battery', bat);
        }
        if (_lockMac.isNotEmpty && _lockMac != cfgVal('mac')) {
          await saveProfileField('mac', _lockMac);
        }
        _log('门锁信息已刷新 (id=$_lockIdStr)');
        _maybePreCacheIosId();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _lockMac = cfgVal('mac'));
      _log('门锁信息获取失败: $e');
      _maybePreCacheIosId();
    }
  }

  Future<void> _maybePreCacheIosId() async {
    if (_busy || isDemoMode()) return;
    final mac = (_lockMac.isNotEmpty ? _lockMac : cfgVal('mac')).trim();
    if (mac.isEmpty || cfgVal('ios_id').isNotEmpty) return;
    final discoveredId = await silentPreDiscoverRoomIosId(mac);
    if (discoveredId != null &&
        discoveredId.isNotEmpty &&
        cfgVal('ios_id').isEmpty) {
      await saveProfileField('ios_id', discoveredId);
      _log('已自动识别并缓存门锁蓝牙标识，锁屏自动开锁已就绪');
    }
  }

  void _log(String s) => appLog(s);

  void _stepTo(int i, String msg) {
    if (!mounted) return;
    setState(() {
      _step = i;
      _errorMsg = null;
      _success = false;
    });
    _log(msg);
  }

  Future<void> _open() async {
    if (_busy) return;
    if (cfgVal('token').isEmpty) {
      pushSettings(context);
      return;
    }
    _resetTimer?.cancel();
    HapticFeedback.lightImpact();
    setState(() {
      _busy = true;
      _success = false;
      _errorMsg = null;
      _step = 0;
    });

    if (isDemoMode()) {
      try {
        _stepTo(0, '演示模式：生成一次性开门指令...');
        await Future<void>.delayed(const Duration(milliseconds: 360));
        _stepTo(1, '演示模式：模拟蓝牙近场连接...');
        await Future<void>.delayed(const Duration(milliseconds: 380));
        _stepTo(2, '演示模式：下发加密开门指令...');
        await Future<void>.delayed(const Duration(milliseconds: 340));
        if (!mounted) return;
        setState(() {
          _step = 3;
          _success = true;
          _errorMsg = null;
        });
        HapticFeedback.mediumImpact();
        showNsToast(context, '演示完成，房门已模拟打开');
        _resetTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _success = false);
        });
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    LockLink? link;
    Future<LockLink>? linkFuture;
    await AutoUnlockBridge.suspendManual(true);
    try {
      await ensureBlePermissions((m) => _log(m));

      var mac = cfgVal('mac');
      if (mac.isEmpty) {
        _stepTo(0, '查询门锁信息...');
        try {
          final d = await apiRequest('GET', kPathDetail, null);
          if (d['code'] == 200 && d['data'] is Map) {
            final data = Map<String, dynamic>.from(d['data'] as Map);
            mac = (data['mac'] ?? '').toString();
            _lockAddr = (data['address'] ?? _lockAddr).toString();
            _lockIdStr = (data['id'] ?? _lockIdStr).toString();
          }
        } catch (e) {
          _log('查询门锁信息失败: $e');
        }
        if (mac.isEmpty) {
          throw '尚未绑定房源，请点击右上角设置完成配置';
        }
      }

      _stepTo(0, '并行获取指令与连接门锁...');
      final cmdFuture = apiRequest('POST', kPathOpen, {});
      linkFuture = connectLock(
        mac: mac,
        iosId: cfgVal('ios_id'),
        onDeviceId: (id) {
          if (id.isNotEmpty && id != cfgVal('ios_id')) {
            saveProfileField('ios_id', id);
          }
        },
        log: (m) => _log(m),
      );

      final c = await cmdFuture;
      if (c['code'] != 200 || c['data'] is! Map) {
        throw '获取开门指令失败: ${c['msg'] ?? c}';
      }
      final cmdData = Map<String, dynamic>.from(c['data'] as Map);
      final lockId = cmdData['id'];
      final packets = cmdData['command']
          .toString()
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .map(hexToBytes)
          .toList();
      if (packets.isEmpty) throw '开门指令为空，请重试';
      _log('已取新指令 id=$lockId，共 ${packets.length} 包');

      _stepTo(1, '等待蓝牙连接...');
      link = await linkFuture;

      _stepTo(2, '发送开门指令...');
      final ok = await sendCommand(
        link: link,
        packets: packets,
        successHex: kRoomOk,
        log: (m) => _log(m),
      );
      if (!mounted) return;

      if (!ok) {
        setState(() {
          _errorMsg = '未收到门锁响应，请走近门锁面板后重试';
        });
        _log('未收到门锁确认响应');
        return;
      }

      setState(() {
        _step = 3;
        _success = true;
        _errorMsg = null;
      });
      HapticFeedback.mediumImpact();
      _resetTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _success = false);
      });

      _log('同步开门记录...');
      try {
        await apiRequest('POST', kPathRecord, {
          'id': lockId,
          'openResult': '',
          'openTime': formatOpenTime(),
        });
        _log('记录同步完成');
      } catch (e) {
        _log('记录同步异常(不影响开门): $e');
      }
    } catch (e) {
      linkFuture?.then((l) => l.close()).ignore();
      if (!mounted) return;
      setState(() {
        _errorMsg = '$e';
      });
      _log('开门失败: $e');
    } finally {
      link?.close();
      await AutoUnlockBridge.suspendManual(false);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildWelcomeCard(NsPalette p) {
    return NsCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.house, size: 32, color: p.blueText),
          const SizedBox(height: 14),
          Text(
            '添加你的第一把钥匙',
            style: TextStyle(
                color: p.text, fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Text(
            '绑定住处后，就可以用手机开门、查看家里的水电。',
            style: TextStyle(color: p.sub, fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(88, 46),
                ),
                onPressed: () => pushSettings(context),
                child: const Text('绑定我的房源'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: p.blueText,
                  minimumSize: const Size(88, 46),
                ),
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  final message = await activateDemoProfile();
                  if (mounted) showNsToast(context, message);
                },
                child: const Text('体验示例房源'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    NsPalette p,
    RoomTitleParts parts,
    Map<String, dynamic> au,
    bool private,
  ) {
    final waiting = au['state'] == 'returningHome';
    final opening = _busy || au['state'] == 'unlockingRoom';
    final failed = _errorMsg != null;
    final demo = isDemoMode();
    final bleReady = defaultTargetPlatform == TargetPlatform.iOS
        ? au['hasRoomIosId'] == true || cfgVal('ios_id').isNotEmpty
        : _lockMac.isNotEmpty;
    final reading =
        int.tryParse(_batteryLevel.trim().replaceFirst(RegExp(r'%$'), ''));
    final battery =
        reading != null && reading >= 0 && reading <= 100 ? reading : null;
    final low = battery != null && battery <= 20;
    final batteryText = battery == null ? '电量未知' : '电量 $battery%';
    final badgeText = _success
        ? '门锁已响应'
        : opening
            ? '正在开门'
            : demo
                ? '演示模式'
                : bleReady
                    ? '蓝牙就绪'
                    : '钥匙已绑定';
    final stateText = _success
        ? (demo ? '房门已模拟打开' : '房门已开启')
        : opening
            ? switch (_busy ? _step : 2) {
                0 => '正在准备钥匙…',
                1 => '正在连接蓝牙…',
                _ => '等待门锁响应…',
              }
            : failed
                ? '点击右侧重试'
                : waiting
                    ? '走近房门，尝试开锁'
                    : '点击右侧开锁';
    final ringLabel = _success
        ? '已开门'
        : opening
            ? '开门中'
            : failed
                ? '重试'
                : '开锁';
    final ringIcon = _success
        ? CupertinoIcons.checkmark_alt
        : opening
            ? CupertinoIcons.lock_open
            : CupertinoIcons.lock;
    final statusColor = _success
        ? p.green
        : opening
            ? p.blueText
            : failed || waiting
                ? p.amber
                : p.green;
    final badgeColor = demo && !opening && !_success
        ? p.amber
        : (_success ? p.green : p.blueText);
    final badgeFill = demo && !opening && !_success
        ? p.amberSoft
        : (_success ? p.greenSoft : p.blueSoft);
    final ringColor = low ? p.amber : p.blue;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final VoidCallback? open = opening || _success ? null : _open;

    return NsCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NsGlowDot(color: statusColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parts.heroName,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        NsBadge(text: badgeText, fg: badgeColor, bg: badgeFill),
                        Semantics(
                          liveRegion: true,
                          child: Text(stateText,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (!private && _lockMac.isNotEmpty)
                          Text('MAC ${prettyMac(_lockMac)}',
                              style: TextStyle(
                                color: p.sub,
                                fontSize: 11,
                                fontFeatures: kTabular,
                              )),
                        Text(batteryText,
                            style: TextStyle(
                              color: low ? p.amber : p.sub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabular,
                            )),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                button: true,
                enabled: open != null,
                label: ringLabel,
                value: '门锁$batteryText',
                onTap: open,
                excludeSemantics: true,
                child: NsPressable(
                  pressedScale: 0.94,
                  onTap: open,
                  child: NsRingGauge(
                    size: 66,
                    strokeWidth: 3.8,
                    progress: (battery ?? 0) / 100,
                    color: ringColor,
                    trackColor: p.ringTrack,
                    child: Container(
                      width: 52,
                      height: 52,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.3, -0.35),
                          colors: [
                            ringColor.withValues(alpha: p.isDark ? 0.24 : 0.16),
                            ringColor.withValues(alpha: p.isDark ? 0.08 : 0.05),
                          ],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ringColor.withValues(
                            alpha: p.isDark ? 0.36 : 0.24,
                          ),
                          width: 0.65,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedSwitcher(
                            duration: motion,
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Icon(ringIcon,
                                key: ValueKey(ringIcon),
                                size: 19,
                                color: _success ? p.green : p.text),
                          ),
                          const SizedBox(height: 2),
                          Flexible(
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  ringLabel,
                                  style: TextStyle(
                                    color: _success ? p.green : p.blueText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (failed) ...[
            const SizedBox(height: 12),
            Text(private ? '开门未完成，请检查蓝牙和网络后重试。' : _errorMsg!,
                style: TextStyle(color: p.amber, fontSize: 13)),
            if (cfgVal('token').isEmpty || _errorMsg!.contains('过期'))
              TextButton(
                  onPressed: () => pushSettings(context),
                  child: const Text('更新通行凭证')),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final private = LocationPrivacy.of(context);
    final parts = private
        ? const RoomTitleParts('我的家', '我的房门', '房门')
        : parseRoomParts(_lockAddr, activeProfile: activeProfile);
    final hasToken = cfgVal('token').isNotEmpty;
    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: AutoUnlockBridge.status,
        builder: (context, au, _) {
          final active = au['state'] != null && au['state'] != 'idle';
          final caption = active
              ? '归家感应中'
              : private
                  ? (hasToken ? '地点已隐藏' : '尚未绑定')
                  : _lockIdStr.isNotEmpty
                      ? '编号 $_lockIdStr'
                      : activeProfile.isNotEmpty
                          ? activeProfile
                          : '尚未绑定';

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: Row(
                  children: [
                    const SizedBox(width: 44),
                    Expanded(
                      child: Text(
                        parts.building,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: p.sub,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                    NsCircleIconButton(
                      icon: const Icon(CupertinoIcons.gear_alt, size: 17),
                      tooltip: '设置与通行凭证',
                      onTap: () => pushSettings(context),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('门锁',
                        style: TextStyle(
                            color: p.text,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: active ? p.amber : p.sub,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabular,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: p.blueText,
                  backgroundColor: p.card,
                  onRefresh: _refreshLockInfo,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 108),
                    children: [
                      if (!hasToken)
                        _buildWelcomeCard(p)
                      else ...[
                        _buildHeroCard(p, parts, au, private),
                        if (defaultTargetPlatform == TargetPlatform.iOS)
                          NsAutoUnlockSection(
                              au: au, roomShortNode: parts.shortNode),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
