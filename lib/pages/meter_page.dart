import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/location_privacy.dart';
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
  bool _syncing = false;
  int _loadSeq = 0;
  String? _error;
  List<_MeterEntry> _meters = [];

  @override
  void initState() {
    super.initState();
    homeRefresh.addListener(_onSignal);
    meterRefreshReq.addListener(_onSignal);
    activeTabSignal.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    homeRefresh.removeListener(_onSignal);
    meterRefreshReq.removeListener(_onSignal);
    activeTabSignal.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _onSignal() async {
    await _load(silent: _meters.isNotEmpty);
  }

  void _onTabChanged() {
    if (activeTabSignal.value == 2 &&
        !_loading &&
        !_syncing &&
        cfgVal('token').isNotEmpty &&
        (_error != null || _meters.isEmpty)) {
      _load();
    }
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

  Future<void> _load({bool silent = false}) async {
    final seq = ++_loadSeq;
    if (cfgVal('token').isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _syncing = false;
        _error = '绑定住处后，就能在这里查看每天的水电用量';
        _meters = [];
      });
      return;
    }

    final showFullLoading = !silent || _meters.isEmpty;
    setState(() {
      if (showFullLoading) {
        _loading = true;
      } else {
        _syncing = true;
      }
      _error = null;
    });

    try {
      final rs = await Future.wait<List<_MeterEntry>>([
        _fetchElectric().catchError((_) => <_MeterEntry>[]),
        _fetchWater().catchError((_) => <_MeterEntry>[]),
      ]);
      if (seq != _loadSeq || !mounted) return;
      final all = [...rs[0], ...rs[1]];

      setState(() {
        if (all.isNotEmpty) {
          _meters = all;
          _error = null;
        } else if (_meters.isEmpty) {
          _error = '暂时还没有水电读数';
        }
        _loading = false;
        _syncing = false;
      });
    } catch (e) {
      if (seq != _loadSeq || !mounted) return;
      setState(() {
        if (_meters.isEmpty) _error = '$e';
        _loading = false;
        _syncing = false;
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

  double _doubleOf(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  double _dueOf(_MeterEntry m) {
    final unpaidVal = _doubleOf(m.data['unPaidQuantity']);
    final priceVal = _doubleOf(m.data['price']);
    return unpaidVal * priceVal;
  }

  void _openRecords(_MeterEntry m) {
    HapticFeedback.selectionClick();
    pushMeterRecords(context, isElectric: m.isElectric, meterData: m.data);
  }

  Widget _buildMetricCard(NsPalette p, _MeterEntry m) {
    final d = m.data;
    final isElec = m.isElectric;
    final cnUnit = isElec ? '度' : '吨';
    final accentText = isElec ? p.green : p.blueText;
    final accentSoft = isElec ? p.greenSoft : p.blueSoft;
    final online = d['onlineState'] == 1;

    final reading = _num(d['instantValue'] ?? d['instantDeviceValue']);
    final price = _num(d['price']);
    final unpaidVal = _doubleOf(d['unPaidQuantity']);
    final unpaid = unpaidVal.toStringAsFixed(2);
    final usedVal = _doubleOf(d['usedQuantity']);
    final used = usedVal > 0 ? usedVal.toStringAsFixed(2) : null;
    final dueVal = _dueOf(m);
    final dueStr = dueVal.toStringAsFixed(2);
    final meterSn = (d['ammeterSn'] ?? d['deviceNo'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NsCard(
        onTap: () => _openRecords(m),
        padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accentSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    isElec
                        ? CupertinoIcons.bolt_fill
                        : CupertinoIcons.drop_fill,
                    size: 16,
                    color: accentText,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  isElec ? '电表' : '水表',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 7),
                NsBadge(
                  text: online ? '在线' : '离线',
                  fg: online ? p.green : p.sub,
                  bg: online ? p.greenSoft : p.cardElev,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.cardElev,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isElec ? '用电记录' : '用水记录',
                        style: TextStyle(
                          color: accentText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 11,
                        color: accentText,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '当前读数',
                        style: TextStyle(
                          color: p.sub,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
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
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                fontFeatures: kTabular,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            cnUnit,
                            style: TextStyle(
                              color: p.sub,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      dueVal >= 0.01
                          ? (isElec ? '电费待缴' : '水费待缴')
                          : '待缴账单',
                      style: TextStyle(
                        color: p.sub,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '¥$dueStr',
                      style: TextStyle(
                        color: dueVal >= 0.01 ? accentText : p.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: p.divider),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    !LocationPrivacy.of(context) && meterSn.isNotEmpty
                        ? '编号 $meterSn'
                        : '已绑定',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 11.5,
                      fontFeatures: kTabular,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  [
                    '¥$price/$cnUnit',
                    if (unpaidVal > 0.001)
                      '待结算 $unpaid$cnUnit'
                    else if (used != null)
                      '本期 $used$cnUnit'
                    else
                      '已结清',
                  ].join(' · '),
                  style: TextStyle(
                    color: p.sub,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: kTabular,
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
    double totalDue = 0;
    String latestUpdate = '';
    String brandName = '';
    bool anyOnline = false;

    for (final m in _meters) {
      totalDue += _dueOf(m);
      if (m.data['onlineState'] == 1) anyOnline = true;
      final ut = (m.data['updateTime'] ?? '').toString();
      if (ut.isNotEmpty && ut.compareTo(latestUpdate) > 0) {
        latestUpdate = ut;
      }
      final bn = (m.data['brandName'] ?? '').toString().trim();
      if (bn.isNotEmpty && brandName.isEmpty) {
        brandName = bn;
      }
    }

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
                      '家里的水电',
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
                  tooltip: '同步最新抄表',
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
                  '水电',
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
                      : '待缴合计 ¥${totalDue.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: (_loading || _syncing) ? p.blueText : p.sub,
                    fontSize: 12.5,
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
                : _error != null && _meters.isEmpty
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
                              : CupertinoIcons.speedometer,
                          size: 36,
                          color: p.amber,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          LocationPrivacy.of(context) &&
                                  cfgVal('token').isNotEmpty
                              ? '暂时没有可显示的水电数据'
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
                                    '刷新读数',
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
                : RefreshIndicator(
                    color: p.blue,
                    backgroundColor: p.card,
                    onRefresh: () => _load(silent: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 104),
                      children: [
                        ..._meters.map((m) => _buildMetricCard(p, m)),

                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 2, 4, 7),
                          child: Text(
                            '抄表信息',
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
                                      CupertinoIcons.antenna_radiowaves_left_right,
                                      size: 16,
                                      color: p.blueText,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '表具连接',
                                      style: TextStyle(
                                        color: p.sub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (!LocationPrivacy.of(context) &&
                                        brandName.isNotEmpty) ...[
                                      Text(
                                        '$brandName · ',
                                        style: TextStyle(
                                          color: p.sub,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                    Container(
                                      width: 6.5,
                                      height: 6.5,
                                      decoration: BoxDecoration(
                                        color: anyOnline ? p.green : p.muted,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      anyOnline ? '在线' : '离线',
                                      style: TextStyle(
                                        color: anyOnline ? p.green : p.muted,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: p.divider,
                              ),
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
                                      '上次抄表',
                                      style: TextStyle(
                                        color: p.sub,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      latestUpdate.length >= 16
                                          ? latestUpdate.substring(5, 16)
                                          : (latestUpdate.isEmpty
                                                ? '--'
                                                : latestUpdate),
                                      style: TextStyle(
                                        color: p.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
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
