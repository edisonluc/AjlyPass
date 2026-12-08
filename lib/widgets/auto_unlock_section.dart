import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/location_privacy.dart';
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
    this.roomShortNode = '房门',
  });

  @override
  State<NsAutoUnlockSection> createState() => _NsAutoUnlockSectionState();
}

class _NsAutoUnlockSectionState extends State<NsAutoUnlockSection> {
  double? _dragRssi;

  String _fmtClock(int sec) =>
      '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

  Future<void> _pickPreferredGate(BuildContext context) async {
    final p = NsPalette.of(context);
    try {
      final d = await apiRequest('GET', kPathGateList, null);
      if (!context.mounted) return;
      if (d['code'] != 200 || d['data'] is! List) {
        showNsToast(context, '暂时无法读取门禁，请稍后再试');
        return;
      }
      final gates = (d['data'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      if (gates.isEmpty) {
        showNsToast(context, '当前房源还没有可选门禁');
        return;
      }
      await AutoUnlockBridge.syncGates(gates, await loadGateIosIds());
      if (!context.mounted) return;
      final pref = AutoUnlockBridge.status.value['preferredGateId']?.toString();
      final selected = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: p.card,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) {
          final private = LocationPrivacy.of(ctx);
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              shrinkWrap: true,
              children: [
                Text('选择归家门禁',
                    style: TextStyle(
                        color: p.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final (i, gate) in gates.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(private
                        ? LocationPrivacy.gateAlias(i)
                        : (gate['deviceName'] ?? '门禁').toString()),
                    subtitle:
                        private || (gate['address'] ?? '').toString().isEmpty
                            ? null
                            : Text(gate['address'].toString()),
                    trailing: pref == gate['id'].toString()
                        ? Icon(CupertinoIcons.check_mark, color: p.blueText)
                        : null,
                    onTap: () => Navigator.pop(ctx, gate['id'].toString()),
                  ),
              ],
            ),
          );
        },
      );
      if (selected != null) {
        await AutoUnlockBridge.setPreferredGateId(selected);
      }
    } catch (_) {
      if (context.mounted) showNsToast(context, '暂时无法设置归家门禁，请稍后再试');
    }
  }

  Future<void> _toggleStandby(bool isIdle) async {
    HapticFeedback.selectionClick();
    if (isIdle) {
      await AutoUnlockBridge.startReturningHome(
        fromFirstFloor: false,
        reason: '手动启动归家待命',
      );
    } else {
      await AutoUnlockBridge.stopAndSleep();
    }
  }

  Widget _parameterRow(
    NsPalette p,
    IconData icon,
    String label,
    Widget value, {
    required bool stacked,
  }) {
    final title = Text(
      label,
      style: TextStyle(color: p.sub, fontSize: 13, fontWeight: FontWeight.w500),
    );
    final glyph = Icon(icon, size: 16, color: p.blueText);
    if (stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              glyph,
              const SizedBox(width: 10),
              Expanded(child: title)
            ]),
            const SizedBox(height: 4),
            Align(alignment: Alignment.centerRight, child: value),
          ],
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          glyph,
          const SizedBox(width: 10),
          title,
          const SizedBox(width: 8),
          Expanded(
              child: Align(alignment: Alignment.centerRight, child: value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final private = LocationPrivacy.of(context);
    final s = widget.au;
    final state = s['state'];
    final opening = state == 'unlockingRoom';
    final waiting = state == 'returningHome';
    final isIdle = !waiting && !opening;
    final mins = (s['windowMinutes'] as num?)?.toInt() ?? 8;
    final rssi = (s['roomRssiThreshold'] as num?)?.toInt() ?? -66;
    final signal = (s['lastRoomRssi'] as num?)?.toInt();
    final hasSignal = signal != null && signal > -99 && signal < 0;
    final probeCount = (s['probeCount'] as num?)?.toInt() ?? 0;
    final remainingSec = (s['remainingSec'] as num?)?.toInt();
    final totalSec = (s['windowDurationSec'] as num?)?.toInt() ?? mins * 60;
    final remaining =
        remainingSec != null && remainingSec >= 0 ? remainingSec : null;
    final showTimer = !isIdle && remaining != null;
    final gateName =
        private ? '归家门禁' : (s['preferredGateName'] ?? '单元门').toString();
    final linked = s['linkAppGateOpen'] == true;
    // Keep the original slider span while showing any valid threshold set
    // outside it by the native layer or saved by an older build.
    final threshold = rssi.clamp(-82, -52);
    final sliderMin = threshold < -78 ? threshold.toDouble() : -78.0;
    final sliderMax = threshold > -54 ? threshold.toDouble() : -54.0;
    final slider =
        (_dragRssi ?? threshold.toDouble()).clamp(sliderMin, sliderMax);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final largeText = MediaQuery.textScalerOf(context).scale(13) > 17;
    final valueStyle = TextStyle(
      color: p.text,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    final numberStyle = valueStyle.copyWith(
      fontSize: 13.5,
      fontFamily: 'Menlo',
      fontFeatures: kTabular,
    );
    final sectionStyle = TextStyle(
      color: p.sub,
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
    );
    final sectionTitle = Text(
      isIdle ? '归家联动' : '归家联动 · 运行中',
      style: sectionStyle,
    );
    final control = TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: isIdle ? p.blueText : p.amber,
        backgroundColor: isIdle ? p.blueSoft : p.amberSoft,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        minimumSize: const Size(0, 24),
        tapTargetSize: MaterialTapTargetSize.padded,
        textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
      icon: Icon(
        isIdle ? CupertinoIcons.play_fill : CupertinoIcons.stop_fill,
        size: 10,
      ),
      label: Text(isIdle ? '启动归家待命' : '结束待命'),
      onPressed: () => _toggleStandby(isIdle),
    );
    final signalValue = Text('${slider.round()} dBm', style: numberStyle);
    final signalSlider = SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3.5,
        activeTrackColor: p.blue,
        inactiveTrackColor: p.ringTrack,
        thumbColor: Colors.white,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 6.5,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      child: Slider(
        value: slider,
        min: sliderMin,
        max: sliderMax,
        divisions: (sliderMax - sliderMin).round(),
        semanticFormatterCallback: (v) => '${v.round()} dBm',
        onChanged: (v) => setState(() => _dragRssi = v),
        onChangeEnd: (v) {
          setState(() => _dragRssi = null);
          AutoUnlockBridge.setRoomRssiThreshold(v.round());
        },
      ),
    );
    final divider = Divider(height: 1, thickness: 1, color: p.divider);
    final arrow = Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Icon(CupertinoIcons.arrow_right,
          size: 13, color: isIdle ? p.muted : p.blueText),
    );
    Widget reveal(Widget child) => duration == Duration.zero
        ? child
        : AnimatedSize(
            duration: duration,
            alignment: Alignment.topCenter,
            curve: Curves.easeOutCubic,
            child: child,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 1),
          child: largeText
              ? Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [sectionTitle, control],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [sectionTitle, control],
                ),
        ),
        NsCard(
          padding: const EdgeInsets.fromLTRB(12, 15, 12, 14),
          child: reveal(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _RouteNode(
                        p: p,
                        icon: CupertinoIcons.device_phone_portrait,
                        title: '社区门禁',
                        detail: linked ? '快捷触发' : '手动待命',
                        duration: duration,
                      ),
                    ),
                    arrow,
                    Expanded(
                      child: _RouteNode(
                        p: p,
                        icon: CupertinoIcons.wifi,
                        title: '近场热备',
                        detail: isIdle
                            ? '等待 $mins 分钟'
                            : opening
                                ? '已到房门'
                                : hasSignal
                                    ? '已收到信号'
                                    : '正在感应',
                        active: waiting,
                        duration: duration,
                      ),
                    ),
                    arrow,
                    Expanded(
                      child: _RouteNode(
                        p: p,
                        icon: CupertinoIcons.lock_open,
                        title: private ? '房门' : widget.roomShortNode,
                        detail: opening ? '正在开门' : '$rssi dBm',
                        active: opening,
                        duration: duration,
                      ),
                    ),
                  ],
                ),
                if (showTimer) ...[
                  const SizedBox(height: 13),
                  divider,
                  const SizedBox(height: 10),
                  Text(
                    '剩余 ${_fmtClock(remaining)}',
                    semanticsLabel:
                        '剩余 ${remaining ~/ 60} 分 ${remaining % 60} 秒',
                    style:
                        numberStyle.copyWith(fontSize: 18, color: p.blueText),
                  ),
                  if (totalSec > 0) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: (remaining / totalSec).clamp(0.0, 1.0),
                        valueColor: AlwaysStoppedAnimation(p.blue),
                        backgroundColor: p.ringTrack,
                        semanticsLabel: '归家待命进度',
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        if (s['hasRoomIosId'] != true) ...[
          const SizedBox(height: 10),
          NsCard(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            borderColor: p.amber.withValues(alpha: 0.28),
            child: Row(
              children: [
                Icon(CupertinoIcons.info_circle, size: 15, color: p.amber),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '首次使用归家联动前，请在房门旁点一次「开锁」完成蓝牙配对。',
                    style: TextStyle(color: p.amber, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
          child: Text('联动参数', style: sectionStyle),
        ),
        NsCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              _parameterRow(
                p,
                CupertinoIcons.clock,
                '联动待命时长',
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text('$mins 分钟', style: numberStyle)),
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
                stacked: largeText,
              ),
              divider,
              _parameterRow(
                p,
                CupertinoIcons.waveform_path,
                '门前触发信号',
                largeText
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [signalValue, signalSlider],
                      )
                    : Row(
                        children: [Expanded(child: signalSlider), signalValue]),
                stacked: largeText,
              ),
              divider,
              Semantics(
                button: true,
                child: NsPressable(
                  onTap: () => _pickPreferredGate(context),
                  pressedScale: 0.99,
                  child: _parameterRow(
                    p,
                    CupertinoIcons.link,
                    '默认联动门禁',
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            gateName,
                            style: valueStyle,
                            textAlign: TextAlign.end,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(CupertinoIcons.chevron_right,
                            size: 13, color: p.muted),
                      ],
                    ),
                    stacked: largeText,
                  ),
                ),
              ),
              divider,
              _parameterRow(
                p,
                isIdle ? CupertinoIcons.moon : CupertinoIcons.shield,
                '后台状态',
                Text(
                  isIdle
                      ? '已休眠 · 0 扫描'
                      : opening
                          ? '正在开门'
                          : '待命中 · $probeCount 次探测',
                  textAlign: TextAlign.end,
                  style: valueStyle.copyWith(color: isIdle ? p.green : p.amber),
                ),
                stacked: largeText,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RouteNode extends StatelessWidget {
  const _RouteNode({
    required this.p,
    required this.icon,
    required this.title,
    required this.detail,
    required this.duration,
    this.active = false,
  });

  final NsPalette p;
  final IconData icon;
  final String title;
  final String detail;
  final Duration duration;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedContainer(
          duration: duration,
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: active ? p.blue : p.nodeIdle,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child:
              Icon(icon, size: 18, color: active ? Colors.white : p.blueText),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: p.text, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? p.blueText : p.sub,
            fontSize: 10.5,
            fontFeatures: kTabular,
          ),
        ),
      ],
    );
  }
}
