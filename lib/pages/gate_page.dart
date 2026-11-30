import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  String? _error;
  List<Map<String, dynamic>> _doors = [];
  final Set<int> _opening = {};
  int _filterIdx = 0; // 0=全部, 1=远程支持, 2=仅蓝牙

  @override
  void initState() {
    super.initState();
    homeRefresh.addListener(_onSignal);
    gateRefreshReq.addListener(_onSignal);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    homeRefresh.removeListener(_onSignal);
    gateRefreshReq.removeListener(_onSignal);
    super.dispose();
  }

  Future<void> _onSignal() async {
    await _load();
  }

  void _log(String s) => appLog(s);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await apiRequest('GET', kPathGateList, null);
      if (d['code'] == 200 && d['data'] is List) {
        _doors = (d['data'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _log('获取到 ${_doors.length} 台门禁');
        final iosIds = await loadGateIosIds();
        await AutoUnlockBridge.syncGates(_doors, iosIds);
      } else {
        _error = '获取失败: ${d['msg'] ?? d['code']}';
      }
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openDoor(Map<String, dynamic> door) async {
    final id = door['id'];
    final name = door['deviceName'] ?? '门禁';
    HapticFeedback.lightImpact();
    setState(() => _opening.add(id));
    _log('远程开门: $name (id=$id) ...');
    try {
      final r = await apiRequest('POST', kPathGateRemoteOpen, {
        'extCommunityId': door['extCommunityId'],
        'devSn': (door['deviceSn'] ?? '').toString(),
      });
      if (r['code'] == 200) {
        _log('$name 远程开门成功');
        if (mounted) showNsToast(context, '$name 已远程开启');
        HapticFeedback.mediumImpact();
        if (AutoUnlockBridge.shouldLinkThisGate('$id', '$name')) {
          AutoUnlockBridge.startReturningHome(
            fromFirstFloor: true,
            reason: '开启联动门禁($name)',
          );
        }
      } else {
        _log('$name 失败: code=${r['code']} msg=${r['msg']}');
        if (mounted) showNsToast(context, '失败: ${r['msg'] ?? r['code']}');
      }
    } catch (e) {
      _log('$name 异常: $e');
      if (mounted) showNsToast(context, '$e');
    } finally {
      if (mounted) setState(() => _opening.remove(id));
    }
  }

  Future<void> _bleOpen(Map<String, dynamic> door) async {
    final id = door['id'];
    final name = door['deviceName'] ?? '门禁';
    final mac = (door['deviceMac'] ?? '').toString();
    final miniKey = (door['miniKey'] ?? '').toString();
    if (mac.isEmpty || miniKey.isEmpty) {
      showNsToast(context, '该门禁缺少蓝牙开门所需信息');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _opening.add(id));
    if (isDemoMode()) {
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (mounted) {
        HapticFeedback.mediumImpact();
        showNsToast(context, '示例演示：$name 蓝牙已开启');
        setState(() => _opening.remove(id));
      }
      return;
    }
    _log('蓝牙开门: $name ($mac) ...');
    LockLink? link;
    await AutoUnlockBridge.suspendManual(true);
    try {
      await ensureBlePermissions((m) => _log(m));
      final iosIds = await loadGateIosIds();
      final iosId = iosIds[id.toString()];
      link = await connectLock(
        mac: mac,
        iosId: iosId,
        serviceUuid: kDoorServiceUuid,
        onDeviceId: (devId) async {
          if (devId.isNotEmpty && devId != iosId) {
            await saveGateIosId(id.toString(), devId);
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
        if (mounted) showNsToast(context, '$name 已开启');
        HapticFeedback.mediumImpact();
        if (AutoUnlockBridge.shouldLinkThisGate('$id', '$name')) {
          AutoUnlockBridge.startReturningHome(
            fromFirstFloor: true,
            reason: '蓝牙开启联动门禁($name)',
          );
        }
      } else {
        _log('$name 未收到确认($kDoorOk)');
        if (mounted) showNsToast(context, '开门失败：未收到门禁确认');
      }
    } catch (e) {
      _log('$name 蓝牙开门异常: $e');
      if (mounted) showNsToast(context, '$e');
    } finally {
      link?.close();
      await AutoUnlockBridge.suspendManual(false);
      if (mounted) setState(() => _opening.remove(id));
    }
  }

  Widget _buildSegBar(NsPalette p) {
    const labels = ['全部门禁', '远程支持', '仅蓝牙'];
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
                duration: const Duration(milliseconds: 160),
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
    final id = d['id'];
    final idStr = '$id';
    final nameStr = (d['deviceName'] ?? '门禁').toString();
    final addrStr = (d['address'] ?? '').toString();
    final macStr = (d['deviceMac'] ?? '').toString();
    final remote = d['isSupportRemote'] == '1';
    final hasBle =
        (d['miniKey'] ?? '').toString().isNotEmpty && macStr.isNotEmpty;
    final busy = _opening.contains(id);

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
                    nameStr,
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
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      AutoUnlockBridge.setPreferredGateId(idStr);
                    },
                    child: isMainGate
                        ? NsBadge(
                            text: '归家联动默认',
                            fg: p.blueText,
                            bg: p.blueSoft,
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: p.cardElev,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: p.border),
                            ),
                            child: Text(
                              '设为默认',
                              style: TextStyle(
                                color: p.sub,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (addrStr.isNotEmpty) addrStr,
                if (macStr.isNotEmpty) 'MAC ${prettyMac(macStr)}',
                if (!remote) '仅蓝牙',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.sub,
                fontSize: 11,
                fontFamily: 'Menlo',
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
                      label: '远程开门',
                      primary: true,
                      busy: busy,
                      onTap: busy ? null : () => _openDoor(d),
                    ),
                  ),
                  if (hasBle) const SizedBox(width: 9),
                ],
                if (hasBle)
                  Expanded(
                    child: _GateActionBtn(
                      p: p,
                      label: remote ? '蓝牙开门' : '蓝牙近场开门',
                      primary: false,
                      busy: busy && !remote,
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
                      '社区公区门禁',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                NsCircleIconButton(
                  icon: const Icon(CupertinoIcons.refresh, size: 16),
                  tooltip: '刷新门禁',
                  onTap: _load,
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
                  _loading ? '同步中...' : '${_doors.length} 节点在线',
                  style: TextStyle(
                    color: p.sub,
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
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(32),
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.amber, fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        Center(
                          child: TextButton(
                            onPressed: () => pushSettings(context),
                            child: Text(
                              '前往设置绑定房源 ›',
                              style: TextStyle(color: p.blueText),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ValueListenableBuilder<Map<String, dynamic>>(
                    valueListenable: AutoUnlockBridge.status,
                    builder: (_, auState, _) {
                      final linkEn = auState['linkAppGateOpen'] == true;
                      return RefreshIndicator(
                        color: p.blue,
                        backgroundColor: p.card,
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 2, 14, 100),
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
                                          '开启默认门禁后自动启动归家待命',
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
                                        onChanged: (v) => AutoUnlockBridge
                                            .setLinkAppGateOpen(v),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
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
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback? onTap;

  const _GateActionBtn({
    required this.p,
    required this.label,
    required this.primary,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: primary ? p.blueSoft : p.cardElev,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: primary ? p.blue.withValues(alpha: 0.30) : p.border,
          ),
        ),
        alignment: Alignment.center,
        child: busy
            ? CupertinoActivityIndicator(
                radius: 8,
                color: primary ? p.blueText : p.text,
              )
            : Text(
                label,
                style: TextStyle(
                  color: primary ? p.blueText : p.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
