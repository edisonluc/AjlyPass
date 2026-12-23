import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/core/utils.dart';
import 'package:ajly_pass/pages/nav_helpers.dart';
import 'package:ajly_pass/services/api_client.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/ble_locker.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class GatePage extends StatefulWidget {
  const GatePage({super.key});

  @override
  State<GatePage> createState() => _GatePageState();
}

class _GatePageState extends State<GatePage> {
  bool _loading = true;
  bool _syncing = false;
  int _loadSeq = 0;
  String? _error;
  List<Map<String, dynamic>> _doors = [];
  // key: door id 字符串, value: 'remote' | 'ble'
  final Map<String, String> _openingMode = {};
  int _filterIdx = 0; // 0=全部, 1=远程支持, 2=仅蓝牙

  @override
  void initState() {
    super.initState();
    homeRefresh.addListener(_onSignal);
    gateRefreshReq.addListener(_onGateReqSignal);
    activeTabSignal.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    homeRefresh.removeListener(_onSignal);
    gateRefreshReq.removeListener(_onGateReqSignal);
    activeTabSignal.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _onSignal() async {
    await _load(silent: _doors.isNotEmpty);
  }

  Future<void> _onGateReqSignal() async {
    await _load(silent: _doors.isNotEmpty);
  }

  void _onTabChanged() {
    if (activeTabSignal.value == 1 &&
        !_loading &&
        !_syncing &&
        cfgVal('token').isNotEmpty &&
        (_error != null || _doors.isEmpty)) {
      _load();
    }
  }

  void _log(String s) => appLog(s);

  String _gateAlias(Map<String, dynamic> door) => LocationPrivacy.gateAlias(
    _doors.indexWhere((item) => item['id'] == door['id']),
  );

  Future<void> _load({bool silent = false}) async {
    final seq = ++_loadSeq;
    if (cfgVal('token').isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _syncing = false;
        _doors = [];
        _error = '绑定住处后，就能在这里打开社区门禁';
      });
      return;
    }

    final showFullLoading = !silent || _doors.isEmpty;
    setState(() {
      if (showFullLoading) {
        _loading = true;
      } else {
        _syncing = true;
      }
      _error = null;
    });

    try {
      final d = await apiRequest('GET', kPathGateList, null);
      if (seq != _loadSeq || !mounted) return;
      if (d['code'] == 200 && d['data'] is List) {
        final nextDoors = (d['data'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _doors = nextDoors;
        _error = null;
        _log('获取到 ${_doors.length} 台门禁');
        final iosIds = await loadGateIosIds();
        await AutoUnlockBridge.syncGates(_doors, iosIds);
      } else {
        if (_doors.isEmpty) {
          _error = '获取失败: ${d['msg'] ?? d['code']}';
        } else if (mounted) {
          showNsToast(
            context,
            '刷新门禁失败: ${d['msg'] ?? d['code']}',
            privateText: '门禁列表未能刷新',
          );
        }
      }
    } catch (e) {
      if (seq != _loadSeq || !mounted) return;
      if (_doors.isEmpty) {
        _error = '$e';
      } else {
        showNsToast(context, '$e', privateText: '操作未完成，请稍后再试');
      }
    } finally {
      if (seq == _loadSeq && mounted) {
        setState(() {
          _loading = false;
          _syncing = false;
        });
      }
    }
  }

  Future<void> _openDoor(Map<String, dynamic> door) async {
    final idStr = '${door['id']}';
    final name = door['deviceName'] ?? '门禁';
    HapticFeedback.lightImpact();
    setState(() => _openingMode[idStr] = 'remote');
    _log('远程开门: $name (id=$idStr) ...');
    try {
      final r = await apiRequest('POST', kPathGateRemoteOpen, {
        'extCommunityId': door['extCommunityId'],
        'devSn': (door['deviceSn'] ?? '').toString(),
      });
      if (r['code'] == 200) {
        _log('$name 远程开门成功');
        if (mounted) {
          showNsToast(
            context,
            '$name 已远程开启',
            privateText: '${_gateAlias(door)} 已远程开启',
          );
        }
        HapticFeedback.mediumImpact();
        if (AutoUnlockBridge.shouldLinkThisGate(idStr, '$name')) {
          AutoUnlockBridge.startReturningHome(
            fromFirstFloor: true,
            reason: '开启归家门禁',
          );
        }
      } else {
        _log('$name 失败: code=${r['code']} msg=${r['msg']}');
        if (mounted) {
          showNsToast(
            context,
            '失败: ${r['msg'] ?? r['code']}',
            privateText: '门禁未能开启，请再试一次',
          );
        }
      }
    } catch (e) {
      _log('$name 异常: $e');
      if (mounted) showNsToast(context, '$e', privateText: '操作未完成，请稍后再试');
    } finally {
      if (mounted) setState(() => _openingMode.remove(idStr));
    }
  }

  Future<void> _bleOpen(Map<String, dynamic> door) async {
    final idStr = '${door['id']}';
    final name = door['deviceName'] ?? '门禁';
    final mac = (door['deviceMac'] ?? '').toString();
    final miniKey = (door['miniKey'] ?? '').toString();
    if (mac.isEmpty || miniKey.isEmpty) {
      showNsToast(context, '该门禁缺少蓝牙开门所需信息');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _openingMode[idStr] = 'ble');
    if (isDemoMode()) {
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (mounted) {
        HapticFeedback.mediumImpact();
        showNsToast(context, '示例演示：$name 蓝牙已开启', privateText: '示例门禁已开启');
        setState(() => _openingMode.remove(idStr));
      }
      return;
    }
    _log('蓝牙开门: $name ($mac) ...');
    LockLink? link;
    await AutoUnlockBridge.suspendManual(true);
    try {
      await ensureBlePermissions((m) => _log(m));
      final iosIds = await loadGateIosIds();
      final iosId = iosIds[idStr];
      link = await connectLock(
        mac: mac,
        iosId: iosId,
        serviceUuid: kDoorServiceUuid,
        onDeviceId: (devId) async {
          if (devId.isNotEmpty && devId != iosId) {
            await saveGateIosId(idStr, devId);
            final latest = await loadGateIosIds();
            await AutoUnlockBridge.syncGates(_doors, latest);
          }
        },
        log: (m) => _log(m),
      );
      final ok = await sendCommand(
        link: link,
        packets: [hexToBytes(miniKey)],
        successHex: kDoorOk,
        log: (m) => _log(m),
      );
      if (ok) {
        _log('$name 蓝牙开门成功');
        if (mounted) {
          showNsToast(
            context,
            '$name 已开启',
            privateText: '${_gateAlias(door)} 已开启',
          );
        }
        HapticFeedback.mediumImpact();
        if (AutoUnlockBridge.shouldLinkThisGate(idStr, '$name')) {
          AutoUnlockBridge.startReturningHome(
            fromFirstFloor: true,
            reason: '蓝牙开启归家门禁',
          );
        }
      } else {
        _log('$name 未收到确认($kDoorOk)');
        if (mounted) showNsToast(context, '开门失败：未收到门禁确认');
      }
    } catch (e) {
      _log('$name 蓝牙开门异常: $e');
      if (mounted) showNsToast(context, '$e', privateText: '操作未完成，请稍后再试');
    } finally {
      link?.close();
      await AutoUnlockBridge.suspendManual(false);
      if (mounted) setState(() => _openingMode.remove(idStr));
    }
  }

  Widget _buildSegBar(NsPalette p) {
    const labels = ['全部门禁', '可远程开门', '仅蓝牙'];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.segBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = _filterIdx == i;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _filterIdx = i);
              },
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: active ? p.segActive : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: TextStyle(
                    color: active ? p.text : p.sub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildGateCard(
    NsPalette p,
    Map<String, dynamic> d,
    Map<String, dynamic> auState,
  ) {
    final idStr = '${d['id']}';
    final hideLocation = LocationPrivacy.of(context);
    final nameStr = (d['deviceName'] ?? '门禁').toString();
    final addrStr = (d['address'] ?? '').toString();
    final macStr = (d['deviceMac'] ?? '').toString();
    final remote = d['isSupportRemote'] == '1';
    final hasBle =
        (d['miniKey'] ?? '').toString().isNotEmpty && macStr.isNotEmpty;
    final mode = _openingMode[idStr];
    final busy = mode != null;

    final prefId = (auState['preferredGateId'] ?? '').toString();
    final isMainGate = prefId.isNotEmpty
        ? prefId == idStr
        : (nameStr.contains('大门') || nameStr.contains('单元门'));

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NsCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NsGlowDot(color: remote ? p.green : p.blue),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    hideLocation ? _gateAlias(d) : nameStr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (defaultTargetPlatform == TargetPlatform.iOS)
                  NsPressable(
                    pressedScale: 0.94,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      AutoUnlockBridge.setPreferredGateId(idStr);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: isMainGate
                          ? NsBadge(
                              text: '归家门禁',
                              fg: p.blueText,
                              bg: p.blueSoft,
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.cardElev,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                '设为归家门禁',
                                style: TextStyle(
                                  color: p.sub,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (!hideLocation && addrStr.isNotEmpty) addrStr,
                if (!remote && hasBle)
                  '请到门前用蓝牙开门'
                else if (hideLocation || addrStr.isEmpty)
                  '社区门禁',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.sub,
                fontSize: 11.5,
                fontFeatures: kTabular,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (remote) ...[
                  Expanded(
                    child: _GateActionBtn(
                      p: p,
                      icon: CupertinoIcons.wifi,
                      label: '远程开门',
                      primary: true,
                      busy: mode == 'remote',
                      onTap: busy ? null : () => _openDoor(d),
                    ),
                  ),
                  if (hasBle) const SizedBox(width: 9),
                ],
                if (hasBle)
                  Expanded(
                    child: _GateActionBtn(
                      p: p,
                      icon: CupertinoIcons.bluetooth,
                      label: remote ? '蓝牙开门' : '靠近开门',
                      primary: false,
                      busy: mode == 'ble',
                      onTap: busy ? null : () => _bleOpen(d),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final filtered = _doors.where((d) {
      final remote = d['isSupportRemote'] == '1';
      if (_filterIdx == 1) return remote;
      if (_filterIdx == 2) return !remote;
      return true;
    }).toList();

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(
              children: [
                const SizedBox(width: 44),
                Expanded(
                  child: Center(
                    child: Text(
                      '社区门禁',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                NsCircleIconButton(
                  icon: _syncing
                      ? CupertinoActivityIndicator(radius: 8, color: p.blueText)
                      : const Icon(CupertinoIcons.refresh, size: 16),
                  tooltip: '刷新门禁',
                  onTap: (_loading || _syncing) ? null : () => _load(),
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
                  '公区',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  (_loading || _syncing)
                      ? '同步中...'
                      : (_error != null ? '未同步' : '共 ${_doors.length} 扇门'),
                  style: TextStyle(
                    color: (_loading || _syncing) ? p.blueText : p.sub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: kTabular,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? Center(
                    child: CupertinoActivityIndicator(
                      color: p.blueText,
                      radius: 12,
                    ),
                  )
                : _error != null
                ? RefreshIndicator(
                    color: p.blue,
                    backgroundColor: p.card,
                    onRefresh: () => _load(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 48, 24, 100),
                      children: [
                        Icon(
                          cfgVal('token').isEmpty
                              ? CupertinoIcons.person_crop_circle_badge_exclam
                              : CupertinoIcons.wifi_exclamationmark,
                          size: 36,
                          color: p.amber,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          LocationPrivacy.of(context) &&
                                  cfgVal('token').isNotEmpty
                              ? '暂时无法读取门禁，请再试一次'
                              : _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: p.sub,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: cfgVal('token').isEmpty
                              ? FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: p.blue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => pushSettings(context),
                                  child: const Text(
                                    '前往设置绑定房源',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                )
                              : TextButton.icon(
                                  onPressed: () => _load(),
                                  icon: Icon(
                                    CupertinoIcons.refresh,
                                    size: 15,
                                    color: p.blueText,
                                  ),
                                  label: Text(
                                    '重新加载门禁列表',
                                    style: TextStyle(
                                      color: p.blueText,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  )
                : ValueListenableBuilder<Map<String, dynamic>>(
                    valueListenable: AutoUnlockBridge.status,
                    builder: (context, auState, child) {
                      final linkEn = auState['linkAppGateOpen'] == true;
                      return RefreshIndicator(
                        color: p.blue,
                        backgroundColor: p.card,
                        onRefresh: () => _load(silent: true),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 2, 14, 104),
                          children: [
                            _buildSegBar(p),
                            const SizedBox(height: 10),
                            if (defaultTargetPlatform == TargetPlatform.iOS)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: NsCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.bolt_horizontal,
                                        size: 17,
                                        color: p.blueText,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                              '打开归家门禁后，自动等我到房门前',
                                          style: TextStyle(
                                            color: p.text,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      CupertinoSwitch(
                                        value: linkEn,
                                        activeTrackColor: p.blue,
                                        onChanged: (v) =>
                                            AutoUnlockBridge.setLinkAppGateOpen(
                                              v,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (filtered.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 40,
                                ),
                                child: Center(
                                  child: Text(
                                        '这里还没有这种门禁',
                                    style: TextStyle(
                                      color: p.sub,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              )
                            else
                              ...filtered.map(
                                (d) => _buildGateCard(p, d, auState),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _GateActionBtn extends StatelessWidget {
  final NsPalette p;
  final IconData icon;
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback? onTap;

  const _GateActionBtn({
    required this.p,
    required this.icon,
    required this.label,
    required this.primary,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NsPressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: primary ? p.blueSoft : p.cardElev,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: primary ? p.blue.withValues(alpha: 0.32) : p.border,
            width: 0.65,
          ),
        ),
        alignment: Alignment.center,
        child: busy
            ? CupertinoActivityIndicator(
                radius: 8,
                color: primary ? p.blueText : p.text,
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: primary ? p.blueText : p.sub),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      color: primary ? p.blueText : p.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
