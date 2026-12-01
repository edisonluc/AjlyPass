import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/services/api_client.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/ble_locker.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class NsAutoUnlockSection extends StatefulWidget {
  final Map<String, dynamic> au;
  final String roomShortNode;

  const NsAutoUnlockSection({
    super.key,
    required this.au,
    required this.roomShortNode,
  });

  @override
  State<NsAutoUnlockSection> createState() => _NsAutoUnlockSectionState();
}

class _NsAutoUnlockSectionState extends State<NsAutoUnlockSection> {
  double? _dragRssi;

  String _fmtClock(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _distShort(int rssi) {
    if (rssi >= -61) return '~0.6m';
    if (rssi >= -67) return '~1.5m';
    if (rssi >= -72) return '~2.5m';
    return '~4.0m';
  }

  Future<void> _pickPreferredGate(BuildContext context, NsPalette p) async {
    try {
      final d = await apiRequest('GET', kPathGateList, null);
      if (!context.mounted) return;
      if (d['code'] != 200 || d['data'] is! List) {
        showNsToast(context, '获取门禁列表失败');
        return;
      }
      final gates = (d['data'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final iosIds = await loadGateIosIds();
      await AutoUnlockBridge.syncGates(gates, iosIds);
      if (!context.mounted) return;

      final currentPref = (widget.au['preferredGateId'] ?? '').toString();
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: p.card,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (ctx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.muted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '选择默认联动门禁',
                    style: TextStyle(
                      color: p.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...gates.map((g) {
                    final idStr = '${g['id']}';
                    final name = (g['deviceName'] ?? '门禁').toString();
                    final sel = currentPref.isNotEmpty
                        ? currentPref == idStr
                        : (name.contains('大门') || name.contains('单元门'));
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        sel
                            ? CupertinoIcons.checkmark_circle_fill
                            : CupertinoIcons.circle,
                        color: sel ? p.blue : p.muted,
                        size: 20,
                      ),
                      title: Text(
                        name,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 14,
                          fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                      subtitle: Text(
                        (g['address'] ?? '').toString(),
                        style: TextStyle(color: p.sub, fontSize: 11.5),
                      ),
                      onTap: () {
                        AutoUnlockBridge.setPreferredGateId(idStr);
                        Navigator.pop(ctx);
                      },
                    );
                  }),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (context.mounted) showNsToast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final s = widget.au;
    final st = (s['state'] ?? 'idle').toString();
    final isIdle = st == 'idle';
    final isUnlockingRoom = st == 'unlockingRoom';
    final remSec = (s['remainingSec'] as num?)?.toInt() ?? 0;
    final mins = (s['windowMinutes'] as num?)?.toInt() ?? 8;
    final totalSec = math.max(1, mins * 60);
    final rssi = (s['roomRssiThreshold'] as num?)?.toInt() ?? -66;
    final sliderVal = (_dragRssi ?? rssi.toDouble()).clamp(-78.0, -54.0);
    final lastRssi = (s['lastRoomRssi'] as num?)?.toInt() ?? -99;
    final probeCount = (s['probeCount'] as num?)?.toInt() ?? 0;
    final hasIosId = s['hasRoomIosId'] == true;
    final gateName = (s['preferredGateName'] ?? '单元门-大门').toString();
    final shortGate = gateName.length > 8
        ? '${gateName.substring(0, 7)}…'
        : gateName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section 1: 归家联动三节点拓扑流
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isIdle ? '归家联动' : '归家联动 · 运行中',
                style: TextStyle(
                  color: p.sub,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (isIdle)
                NsPressable(
                  pressedScale: 0.95,
                  onTap: () async {
                    HapticFeedback.lightImpact();
                    await AutoUnlockBridge.startReturningHome(
                      fromFirstFloor: false,
                      reason: '手动启动归家待命',
                    );
                    if (context.mounted) {
                      showNsToast(
                        context,
                        '已启动 $mins 分钟归家待命，灵动岛已开启倒计时',
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.blueSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.play_fill,
                          size: 10,
                          color: p.blueText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '启动归家待命',
                          style: TextStyle(
                            color: p.blueText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Text(
                  lastRssi >= -78 && lastRssi < 0
                      ? '5Hz 极速测距'
                      : '探测 #$probeCount',
                  style: TextStyle(
                    color: p.green,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: kTabular,
                  ),
                ),
            ],
          ),
        ),

        NsCard(
          padding: const EdgeInsets.fromLTRB(12, 15, 12, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _RouteNode(
                      p: p,
                      icon: isIdle
                          ? CupertinoIcons.device_phone_portrait
                          : CupertinoIcons.checkmark_alt,
                      state: isIdle ? _NodeState.idle : _NodeState.done,
                      title: isIdle ? '社区门禁' : '门禁已开',
                      sub: isIdle ? '快捷触发' : '联动唤醒',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Icon(
                      CupertinoIcons.arrow_right,
                      size: 13,
                      color: isIdle ? p.muted : p.blueText,
                    ),
                  ),
                  Expanded(
                    child: _RouteNode(
                      p: p,
                      icon: CupertinoIcons.wifi,
                      state: isIdle
                          ? _NodeState.idle
                          : (isUnlockingRoom
                                ? _NodeState.done
                                : _NodeState.active),
                      title: isIdle ? '近场热备' : '热备就绪',
                      sub: isIdle
                          ? '${mins}m 窗口'
                          : (lastRssi > -99 && lastRssi < 0
                                ? '$lastRssi dBm'
                                : '扫描中'),
                      highlightSub: !isIdle,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Icon(
                      CupertinoIcons.arrow_right,
                      size: 13,
                      color: isIdle ? p.muted : p.blueText,
                    ),
                  ),
                  Expanded(
                    child: _RouteNode(
                      p: p,
                      icon: CupertinoIcons.lock_open,
                      state: isUnlockingRoom
                          ? _NodeState.done
                          : _NodeState.idle,
                      title: widget.roomShortNode,
                      sub: isIdle ? '$rssi dBm' : '≥ $rssi 开锁',
                    ),
                  ),
                ],
              ),

              if (!isIdle) ...[
                const SizedBox(height: 13),
                Divider(height: 1, thickness: 1, color: p.divider),
                const SizedBox(height: 11),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '联动待命倒计时（开锁或超时自动休眠）',
                          style: TextStyle(color: p.sub, fontSize: 11),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _fmtClock(remSec),
                              style: TextStyle(
                                color: p.text,
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Menlo',
                                fontFeatures: kTabular,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '/ ${_fmtClock(totalSec)}',
                              style: TextStyle(
                                color: p.sub,
                                fontSize: 11.5,
                                fontFamily: 'Menlo',
                                fontFeatures: kTabular,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    NsPressable(
                      pressedScale: 0.95,
                      onTap: () async {
                        HapticFeedback.mediumImpact();
                        await AutoUnlockBridge.stopAndSleep();
                        if (context.mounted) {
                          showNsToast(context, '已停止待命，进入零检测休眠');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: p.amberSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.stop_fill,
                              size: 11,
                              color: p.amber,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '立即休眠',
                              style: TextStyle(
                                color: p.amber,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 4,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Container(color: p.ringTrack),
                        FractionallySizedBox(
                          widthFactor: (remSec / totalSec).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [p.blue, p.green],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        if (!hasIosId) ...[
          const SizedBox(height: 10),
          NsCard(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            borderColor: p.amber.withValues(alpha: 0.28),
            child: Row(
              children: [
                Icon(
                  CupertinoIcons.info_circle,
                  size: 15,
                  color: p.amber,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '首次使用归家联动前，请先在房门旁点击一次上方「开锁」完成蓝牙配对',
                    style: TextStyle(color: p.amber, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Section 2: 联动参数键值卡
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
          child: Text(
            '联动参数',
            style: TextStyle(
              color: p.sub,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        NsCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Icon(CupertinoIcons.clock, size: 16, color: p.blueText),
                    const SizedBox(width: 10),
                    Text(
                      '联动待命时长',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$mins min',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Menlo',
                        fontFeatures: kTabular,
                      ),
                    ),
                    const SizedBox(width: 10),
                    NsCompactStepper(
                      p: p,
                      onMinus: mins > 1
                          ? () {
                              HapticFeedback.selectionClick();
                              AutoUnlockBridge.setWindowMinutes(mins - 1);
                            }
                          : null,
                      onPlus: mins < 30
                          ? () {
                              HapticFeedback.selectionClick();
                              AutoUnlockBridge.setWindowMinutes(mins + 1);
                            }
                          : null,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: p.divider),

              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Icon(
                      CupertinoIcons.waveform_path,
                      size: 16,
                      color: p.blueText,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '门前触发信号',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3.5,
                          activeTrackColor: p.blue,
                          inactiveTrackColor: p.ringTrack,
                          thumbColor: Colors.white,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6.5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                        ),
                        child: Slider(
                          value: sliderVal,
                          min: -78,
                          max: -54,
                          divisions: 24,
                          onChanged: (v) => setState(() => _dragRssi = v),
                          onChangeEnd: (v) {
                            final target = v.round();
                            setState(() => _dragRssi = null);
                            AutoUnlockBridge.setRoomRssiThreshold(target);
                          },
                        ),
                      ),
                    ),
                    Text(
                      _dragRssi != null
                          ? '${sliderVal.round()} (${_distShort(sliderVal.round())})'
                          : '${sliderVal.round()} dBm',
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

              NsPressable(
                pressedScale: 0.99,
                onTap: () => _pickPreferredGate(context, p),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.link, size: 16, color: p.blueText),
                      const SizedBox(width: 10),
                      Text(
                        '默认联动门禁',
                        style: TextStyle(
                          color: p.sub,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        shortGate,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 13,
                        color: p.muted,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: p.divider),

              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Icon(
                      isIdle ? CupertinoIcons.moon : CupertinoIcons.shield,
                      size: 16,
                      color: p.blueText,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isIdle ? '后台状态' : '当前信号 / 阈值',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    if (isIdle)
                      Text(
                        '已休眠 · 0 扫描',
                        style: TextStyle(
                          color: p.green,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      Text(
                        '${lastRssi > -99 && lastRssi < 0 ? '$lastRssi' : '--'} / $rssi dBm',
                        style: TextStyle(
                          color: p.amber,
                          fontSize: 13,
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
      ],
    );
  }
}

enum _NodeState { idle, active, done }

class _RouteNode extends StatelessWidget {
  final NsPalette p;
  final IconData icon;
  final _NodeState state;
  final String title;
  final String sub;
  final bool highlightSub;

  const _RouteNode({
    required this.p,
    required this.icon,
    required this.state,
    required this.title,
    required this.sub,
    this.highlightSub = false,
  });

  @override
  Widget build(BuildContext context) {
    Color circleBg = p.nodeIdle;
    Color iconColor = p.blueText;
    List<BoxShadow>? shadow;
    if (state == _NodeState.active) {
      circleBg = p.blue;
      iconColor = Colors.white;
      shadow = [
        BoxShadow(
          color: p.blue.withValues(alpha: 0.36),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ];
    } else if (state == _NodeState.done) {
      circleBg = p.green;
      iconColor = Colors.white;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: circleBg,
            shape: BoxShape.circle,
            boxShadow: shadow,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.text,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: highlightSub ? p.blueText : p.sub,
            fontSize: 10.5,
            fontFamily: 'Menlo',
            fontFeatures: kTabular,
          ),
        ),
      ],
    );
  }
}
