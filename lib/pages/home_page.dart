import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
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
        showNsToast(context, '示例演示：704 房门锁已模拟开启');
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
      padding: const EdgeInsets.all(15),
      borderColor: p.blue.withValues(alpha: 0.28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.sparkles, size: 17, color: p.blueText),
              const SizedBox(width: 8),
              Text(
                '开始绑定您的公寓门锁',
                style: TextStyle(
                  color: p.text,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '绑定名下在租房源的通行凭证后，即可使用蓝牙极速开房门、社区单元门远程开门及水电表实时监控。',
            style: TextStyle(color: p.sub, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 38,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => pushSettings(context),
                    child: const Text(
                      '前往绑定房源',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              NsPressable(
                pressedScale: 0.96,
                onTap: () async {
                  HapticFeedback.mediumImpact();
                  final msg = await activateDemoProfile();
                  if (mounted) showNsToast(context, msg);
                },
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: p.cardElev,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '体验示例房源',
                    style: TextStyle(
                      color: p.text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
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
  ) {
    final st = (au['state'] ?? 'idle').toString();
    final isArmed = st != 'idle';
    final lastRssi = (au['lastRoomRssi'] as num?)?.toInt() ?? -99;
    final hasToken = cfgVal('token').isNotEmpty;
    final demoActive = isDemoMode();

    Color dotColor = hasToken ? p.green : p.amber;
    String badgeText = demoActive
        ? '演示模式'
        : (hasToken ? '蓝牙就绪' : '待绑定');
    Color badgeFg = demoActive ? p.amber : p.blueText;
    Color badgeBg = demoActive ? p.amberSoft : p.blueSoft;
    String stateWord = hasToken ? '点击右侧开锁' : '请先绑定房源';
    Color stateColor = hasToken ? p.green : p.amber;

    double ringProgress = 0.78;
    Color ringColor = p.blue;
    String ringLabel = hasToken ? '开锁' : '去绑定';
    IconData ringIcon = CupertinoIcons.lock;

    if (_busy) {
      dotColor = p.blue;
      ringColor = p.blue;
      ringIcon = CupertinoIcons.lock_open;
      ringLabel = '开门中';
      if (_step <= 0) {
        ringProgress = 0.30;
        badgeText = '准备指令';
        stateWord = '正在获取授权...';
      } else if (_step == 1) {
        ringProgress = 0.58;
        badgeText = '连接门锁';
        stateWord = '正在连接蓝牙...';
      } else {
        ringProgress = 0.86;
        badgeText = '发送指令';
        stateWord = '等待门锁响应...';
      }
      stateColor = p.blueText;
    } else if (_success) {
      dotColor = p.green;
      ringColor = p.green;
      ringProgress = 1.0;
      ringIcon = CupertinoIcons.checkmark_alt;
      ringLabel = '已开启';
      badgeText = '门锁已响应';
      badgeFg = p.green;
      badgeBg = p.greenSoft;
      stateWord = '房门已开启';
      stateColor = p.green;
    } else if (isArmed) {
      dotColor = p.amber;
      ringColor = p.amber;
      ringProgress = 0.72;
      ringIcon = CupertinoIcons.lock_open;
      ringLabel = '直接开';
      if (lastRssi > -99 && lastRssi < 0) {
        badgeText = '$lastRssi dBm';
      } else {
        badgeText = '归家感应';
      }
      badgeFg = p.amber;
      badgeBg = p.amberSoft;
      stateWord = st == 'unlockingRoom' ? '门前开启中...' : '走近即开';
      stateColor = p.amber;
    } else if (_errorMsg != null) {
      dotColor = p.amber;
      stateWord = '点击右侧重试';
      stateColor = p.amber;
    }

    final batNum = int.tryParse(_batteryLevel);
    final lowBat = batNum != null && batNum <= 20;

    return NsCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NsGlowDot(color: dotColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parts.heroName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                        NsBadge(
                          text: badgeText,
                          fg: badgeFg,
                          bg: badgeBg,
                          mono: true,
                        ),
                        Text(
                          stateWord,
                          style: TextStyle(
                            color: stateColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    if (_lockMac.isNotEmpty || batNum != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_lockMac.isNotEmpty)
                            Text(
                              'MAC ${prettyMac(_lockMac)}',
                              style: TextStyle(
                                color: p.muted,
                                fontSize: 11,
                                fontFeatures: kTabular,
                              ),
                            ),
                          if (batNum != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  lowBat
                                      ? CupertinoIcons.battery_25
                                      : CupertinoIcons.battery_100,
                                  size: 13,
                                  color: lowBat ? p.amber : p.sub,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$batNum%',
                                  style: TextStyle(
                                    color: lowBat ? p.amber : p.sub,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: kTabular,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                button: true,
                label: '${parts.heroName}，$ringLabel',
                child: NsPressable(
                  pressedScale: 0.92,
                  pressedOpacity: 0.85,
                  onTap: _busy ? null : _open,
                  child: NsRingGauge(
                    size: 66,
                    strokeWidth: 3.8,
                    progress: ringProgress,
                    color: ringColor,
                    trackColor: p.ringTrack,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ringColor.withValues(
                          alpha: p.isDark ? 0.12 : 0.08,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Icon(
                              ringIcon,
                              key: ValueKey<IconData>(ringIcon),
                              size: 19,
                              color: _success ? p.green : p.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ringLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _success
                                  ? p.green
                                  : (isArmed ? p.amber : p.blueText),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_errorMsg != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: p.amberSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.exclamationmark_circle,
                    size: 15,
                    color: p.amber,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _errorMsg!,
                      style: TextStyle(color: p.amber, fontSize: 12),
                    ),
                  ),
                  if (cfgVal('token').isEmpty || _errorMsg!.contains('过期'))
                    NsPressable(
                      onTap: () => pushSettings(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          '更新凭证 ›',
                          style: TextStyle(
                            color: p.blueText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final parts = parseRoomParts(_lockAddr, activeProfile: activeProfile);
    final hasToken = cfgVal('token').isNotEmpty;

    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: AutoUnlockBridge.status,
        builder: (context, au, _) {
          final st = (au['state'] ?? 'idle').toString();
          final isArmed = st != 'idle';
          final lastRssi = (au['lastRoomRssi'] as num?)?.toInt() ?? -99;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                child: Row(
                  children: [
                    const SizedBox(width: 44),
                    Expanded(
                      child: Center(
                        child: Text(
                          parts.building,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.sub,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (isArmed) ...[
                      NsCircleIconButton(
                        icon: const Icon(CupertinoIcons.stop_fill, size: 14),
                        tint: p.amber,
                        tooltip: '停止待命并休眠',
                        onTap: () async {
                          await AutoUnlockBridge.stopAndSleep();
                          if (context.mounted) {
                            showNsToast(context, '已进入零检测休眠状态');
                          }
                        },
                      ),
                      const SizedBox(width: 2),
                    ],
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '门锁',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      isArmed
                          ? (lastRssi >= -78 && lastRssi < 0
                                ? '近场热备就绪'
                                : '归家感应中')
                          : (_lockIdStr.isNotEmpty
                                ? '编号 $_lockIdStr'
                                : (activeProfile.isNotEmpty
                                      ? activeProfile
                                      : '尚未绑定')),
                      style: TextStyle(
                        color: isArmed ? p.amber : p.sub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: RefreshIndicator(
                  color: p.blue,
                  backgroundColor: p.card,
                  onRefresh: _refreshLockInfo,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 100),
                    children: [
                      if (!hasToken) ...[
                        _buildWelcomeCard(p),
                        const SizedBox(height: 12),
                      ],
                      _buildHeroCard(p, parts, au),
                      if (defaultTargetPlatform == TargetPlatform.iOS) ...[
                        const SizedBox(height: 14),
                        NsAutoUnlockSection(
                          au: au,
                          roomShortNode: parts.shortNode,
                        ),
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
