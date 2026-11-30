import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/pages/nav_helpers.dart';
import 'package:ajly_pass/services/api_client.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class MeterPage extends StatefulWidget {
  const MeterPage({super.key});

  @override
  State<MeterPage> createState() => _MeterPageState();
}

class _MeterEntry {
  final bool isElectric;
  final Map<String, dynamic> data;
  const _MeterEntry(this.isElectric, this.data);
}

class _MeterPageState extends State<MeterPage> {
  bool _loading = true;
  String? _error;
  List<_MeterEntry> _meters = [];

  @override
  void initState() {
    super.initState();
    homeRefresh.addListener(_onSignal);
    meterRefreshReq.addListener(_onSignal);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    homeRefresh.removeListener(_onSignal);
    meterRefreshReq.removeListener(_onSignal);
    super.dispose();
  }

  Future<void> _onSignal() async {
    await _load();
  }

  Future<List<_MeterEntry>> _fetchElectric() async {
    final d = await apiRequest('GET', '$kPathMeterList?deviceType=2', null);
    if (d['code'] != 200) throw '电表: ${d['msg'] ?? d['code']}';
    return (d['data'] as List? ?? [])
        .map((e) => _MeterEntry(true, Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<_MeterEntry>> _fetchWater() async {
    final d = await apiRequest('POST', kPathWaterInfo, {'deviceType': 3});
    if (d['code'] != 200) throw '水表: ${d['msg'] ?? d['code']}';
    return (d['data'] as List? ?? [])
        .map((e) => _MeterEntry(false, Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _load() async {
    if (cfgVal('token').isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '尚未绑定房源凭证，绑定后可实时查看水电读数与账单';
        _meters = [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rs = await Future.wait<List<_MeterEntry>>([
        _fetchElectric().catchError((_) => <_MeterEntry>[]),
        _fetchWater().catchError((_) => <_MeterEntry>[]),
      ]);
      final all = [...rs[0], ...rs[1]];
      if (!mounted) return;
      setState(() {
        _meters = all;
        _loading = false;
        if (all.isEmpty) _error = '未查询到水电表数据';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  String _num(dynamic v, {String def = '0.00'}) {
    if (v == null) return def;
    if (v is num) return v.toStringAsFixed(2);
    final parsed = double.tryParse('$v');
    if (parsed != null) return parsed.toStringAsFixed(2);
    return '$v';
  }

  double _dueOf(_MeterEntry m) {
    final unpaidVal = double.tryParse('${m.data['unPaidQuantity']}') ?? 0;
    final priceVal = double.tryParse('${m.data['price']}') ?? 0;
    return unpaidVal * priceVal;
  }

  Widget _buildMetricCard(NsPalette p, _MeterEntry m, double totalDue) {
    final d = m.data;
    final isElec = m.isElectric;
    final unit = isElec ? 'kWh' : 't';
    final cnUnit = isElec ? '度' : '吨';
    final accent = isElec ? p.amber : p.blue;
    final accentText = isElec ? p.amber : p.blueText;
    final reading = _num(d['instantValue'] ?? d['instantDeviceValue']);
    final price = _num(d['price']);
    final unpaid = _num(d['unPaidQuantity']);
    final used = isElec ? null : _num(d['usedQuantity']);
    final dueVal = _dueOf(m);
    final dueStr = dueVal.toStringAsFixed(2);

    final ratio = totalDue > 0.01
        ? (dueVal / totalDue).clamp(0.0, 1.0)
        : (d['onlineState'] == 1 ? 1.0 : 0.0);
    final pctText = totalDue > 0.01
        ? '${(ratio * 100).round()}%'
        : (d['onlineState'] == 1 ? '在线' : '离线');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NsCard(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isElec ? CupertinoIcons.bolt_fill : CupertinoIcons.drop_fill,
                      size: 15,
                      color: accentText,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      isElec ? '智能电表' : '智能水表',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Text(
                  '¥$price / $unit',
                  style: TextStyle(
                    color: p.sub,
                    fontSize: 11.5,
                    fontFamily: 'Menlo',
                    fontFeatures: kTabular,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: p.divider),
            const SizedBox(height: 12),
            Row(
              children: [
                NsRingGauge(
                  size: 56,
                  strokeWidth: 3.6,
                  progress: ratio,
                  color: accent,
                  trackColor: p.ringTrack,
                  child: Text(
                    pctText,
                    style: TextStyle(
                      color: accentText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Menlo',
                      fontFeatures: kTabular,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              reading,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.text,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Menlo',
                                fontFeatures: kTabular,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            unit,
                            style: TextStyle(
                              color: p.sub,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isElec
                            ? '待结算 $unpaid $cnUnit'
                            : '待结算 $unpaid $cnUnit${used != null ? ' · 累计 $used' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.sub,
                          fontSize: 11.5,
                          fontFeatures: kTabular,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '¥$dueStr',
                      style: TextStyle(
                        color: accentText,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Menlo',
                        fontFeatures: kTabular,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isElec ? '电费待缴' : '水费待缴',
                      style: TextStyle(color: p.sub, fontSize: 11),
                    ),
                  ],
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
    double elecDue = 0;
    double waterDue = 0;
    String latestUpdate = '';
    bool anyOnline = false;

    for (final m in _meters) {
      final d = _dueOf(m);
      if (m.isElectric) {
        elecDue += d;
      } else {
        waterDue += d;
      }
      if (m.data['onlineState'] == 1) anyOnline = true;
      final ut = (m.data['updateTime'] ?? '').toString();
      if (ut.isNotEmpty && ut.compareTo(latestUpdate) > 0) {
        latestUpdate = ut;
      }
    }
    final totalDue = elecDue + waterDue;
    final elecPct = totalDue > 0.01 ? (elecDue / totalDue * 100).round() : 0;
    final waterPct = totalDue > 0.01 ? (100 - elecPct) : 0;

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
                      '智能表计监控',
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
                  tooltip: '同步最新抄表',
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
                  '水电',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  _loading ? '同步中...' : '合计 ¥${totalDue.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: p.sub,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Menlo',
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
                : _error != null && _meters.isEmpty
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
                : RefreshIndicator(
                    color: p.blue,
                    backgroundColor: p.card,
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 100),
                      children: [
                        ..._meters.map((m) => _buildMetricCard(p, m, totalDue)),

                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 2, 4, 7),
                          child: Text(
                            '账单汇总',
                            style: TextStyle(
                              color: p.sub,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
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
                                      CupertinoIcons.creditcard,
                                      size: 16,
                                      color: p.blueText,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '本期电水费占比',
                                      style: TextStyle(
                                        color: p.sub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '$elecPct%',
                                      style: TextStyle(
                                        color: p.amber,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'Menlo',
                                        fontFeatures: kTabular,
                                      ),
                                    ),
                                    Text(
                                      ' : ',
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '$waterPct%',
                                      style: TextStyle(
                                        color: p.blueText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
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
                                      CupertinoIcons.clock,
                                      size: 16,
                                      color: p.blueText,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '最近网关抄表',
                                      style: TextStyle(
                                        color: p.sub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      anyOnline ? '● 在线  ' : '● 离线  ',
                                      style: TextStyle(
                                        color: anyOnline ? p.green : p.muted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      latestUpdate.length >= 16
                                          ? latestUpdate.substring(5, 16)
                                          : (latestUpdate.isEmpty
                                                ? '--'
                                                : latestUpdate),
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
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
