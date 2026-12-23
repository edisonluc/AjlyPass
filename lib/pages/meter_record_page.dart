import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/services/api_client.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class DailyMeterRecord {
  final String date; // YYYY-MM-DD
  final double reading;
  final double usage;
  final double publicUsage;

  const DailyMeterRecord({
    required this.date,
    required this.reading,
    required this.usage,
    this.publicUsage = 0.0,
  });

  String get monthKey => date.length >= 7 ? date.substring(0, 7) : '近期记录';
  String get shortDay => date.length >= 10 ? date.substring(5, 10) : date;
  String get tinyDay => date.length >= 10 ? date.substring(8, 10) : date;
}

class ParsedMeterHistory {
  final List<DailyMeterRecord> records;
  final double? unPaidUsed;
  final double? totalUsed;

  const ParsedMeterHistory({
    required this.records,
    this.unPaidUsed,
    this.totalUsed,
  });
}

/// 解析安居乐寓小程序「用电记录」与「用水记录」接口响应：
/// - 用电记录 (`GET /api/wechat/smart/electricity/usage`)：
///   `data` 为 List，字段：`usageTime`, `thisValue` / `instantValue` / `totalUseEle`,
///   `usageElectricity` / `currentUseEle`, `publicUsageElectricity`
/// - 用水记录 (`POST /api/wechat/water/getMoreUseHistory`)：
///   `data` 为 Map（含 `unPaidUsed`, `totalUsed`, `records`），
///   `records` 字段：`readTime`, `totalUseWater` / `totalWater`, `currentUseWater`
ParsedMeterHistory parseMeterHistoryPayload(
  dynamic rawPayload, {
  required bool isElectric,
}) {
  double? toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse('$v'.replaceAll(RegExp(r'[^\d.-]'), ''));
  }

  double? pickDouble(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final val = toDouble(m[k]);
      if (val != null) return val;
    }
    return null;
  }

  String pickDate(Map<String, dynamic> m) {
    const keys = [
      'usageTime',
      'readTime',
      'recordDate',
      'statDate',
      'date',
      'recordTime',
      'collectTime',
    ];
    for (final k in keys) {
      final raw = m[k];
      if (raw == null || raw is num) continue;
      final str = raw.toString().trim();
      if (str.isEmpty) continue;
      final full = RegExp(r'(\d{4}-\d{2}-\d{2})').firstMatch(str);
      if (full != null) return full.group(1)!;
      final slash = RegExp(r'(\d{4})/(\d{1,2})/(\d{1,2})').firstMatch(str);
      if (slash != null) {
        final mm = slash.group(2)!.padLeft(2, '0');
        final dd = slash.group(3)!.padLeft(2, '0');
        return '${slash.group(1)}-$mm-$dd';
      }
      return str.length > 10 ? str.substring(0, 10) : str;
    }
    return '';
  }

  List<dynamic> rawList = const [];
  double? unPaidUsed;
  double? totalUsed;

  if (rawPayload is List) {
    rawList = rawPayload;
  } else if (rawPayload is Map) {
    unPaidUsed = toDouble(rawPayload['unPaidUsed']);
    totalUsed = toDouble(rawPayload['totalUsed']);
    final inner =
        rawPayload['records'] ??
        rawPayload['list'] ??
        rawPayload['rows'] ??
        rawPayload['data'];
    if (inner is List) rawList = inner;
  }

  final out = <DailyMeterRecord>[];
  for (final item in rawList) {
    if (item is! Map) continue;
    final map = Map<String, dynamic>.from(item);
    final date = pickDate(map);
    if (date.isEmpty) continue;

    final reading = isElectric
        ? (pickDouble(map, const [
                'thisValue',
                'instantValue',
                'totalUseEle',
                'reading',
              ]) ??
              0.0)
        : (pickDouble(map, const [
                'totalUseWater',
                'totalWater',
                'instantValue',
                'reading',
              ]) ??
              0.0);

    final usage = isElectric
        ? (pickDouble(map, const [
                'usageElectricity',
                'currentUseEle',
                'totalUsageElectricity',
                'usage',
              ]) ??
              0.0)
        : (pickDouble(map, const [
                'currentUseWater',
                'usedQuantity',
                'usage',
              ]) ??
              0.0);

    final pubUsage = isElectric
        ? (pickDouble(map, const ['publicUsageElectricity']) ?? 0.0)
        : 0.0;

    out.add(
      DailyMeterRecord(
        date: date,
        reading: reading,
        usage: usage,
        publicUsage: pubUsage,
      ),
    );
  }

  out.sort((a, b) => b.date.compareTo(a.date));
  return ParsedMeterHistory(
    records: out,
    unPaidUsed: unPaidUsed,
    totalUsed: totalUsed,
  );
}

class MeterRecordPage extends StatefulWidget {
  final bool isElectric;
  final Map<String, dynamic> meterData;

  const MeterRecordPage({
    super.key,
    required this.isElectric,
    required this.meterData,
  });

  @override
  State<MeterRecordPage> createState() => _MeterRecordPageState();
}

class _MeterRecordPageState extends State<MeterRecordPage> {
  bool _loading = true;
  bool _syncing = false;
  int _loadSeq = 0;
  String? _error;
  List<DailyMeterRecord> _records = [];
  double? _serverUnpaidUsed;
  int _selectedChartIdx = 0; // 0 表示趋势图最右侧（最新日期）

  String get _cnUnit => widget.isElectric ? '度' : '吨';
  String get _meterSn =>
      (widget.meterData['deviceNo'] ?? widget.meterData['ammeterSn'] ?? '')
          .toString()
          .trim();

  double _doubleOf(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  String _fmtQty(double v) => v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool silent = false}) async {
    final seq = ++_loadSeq;
    final showFullLoading = !silent || _records.isEmpty;
    setState(() {
      if (showFullLoading) {
        _loading = true;
      } else {
        _syncing = true;
      }
      _error = null;
    });

    try {
      Map<String, dynamic> resp;
      if (widget.isElectric) {
        final devId =
            widget.meterData['deviceId'] ?? widget.meterData['houseDeviceId'];
        if (devId == null || '$devId'.isEmpty) {
          throw '当前电表缺少设备标识(deviceId)';
        }
        final saleType = widget.meterData['saleType'] ?? 1;
        final queryPath =
            '$kPathElectricRecord?deviceId=$devId&saleType=$saleType';
        resp = await apiRequest('GET', queryPath, null);
      } else {
        if (_meterSn.isEmpty) {
          throw '当前水表缺少设备编号(deviceNo)';
        }
        resp = await apiRequest('POST', kPathWaterRecord, {
          'deviceNo': _meterSn,
        });
      }

      if (seq != _loadSeq || !mounted) return;
      if (resp['code'] == 200) {
        final parsed = parseMeterHistoryPayload(
          resp['data'],
          isElectric: widget.isElectric,
        );
        setState(() {
          _records = parsed.records;
          if (parsed.unPaidUsed != null) {
            _serverUnpaidUsed = parsed.unPaidUsed;
          }
          _selectedChartIdx = 0;
          _error = null;
          _loading = false;
          _syncing = false;
        });
      } else {
        final msg = '获取失败: ${resp['msg'] ?? resp['code']}';
        if (_records.isEmpty) {
          setState(() {
            _error = msg;
            _loading = false;
            _syncing = false;
          });
        } else {
          setState(() {
            _loading = false;
            _syncing = false;
          });
          showNsToast(context, msg, privateText: '抄表记录未能更新');
        }
      }
    } catch (e) {
      if (seq != _loadSeq || !mounted) return;
      if (_records.isEmpty) {
        setState(() {
          _error = '$e';
          _loading = false;
          _syncing = false;
        });
      } else {
        setState(() {
          _loading = false;
          _syncing = false;
        });
        showNsToast(context, '$e', privateText: '抄表记录未能更新');
      }
    }
  }

  Widget _buildHeaderSummaryCard(NsPalette p) {
    final accentText = widget.isElectric ? p.green : p.blueText;
    final accentSoft = widget.isElectric ? p.greenSoft : p.blueSoft;
    final fallbackReading = _doubleOf(
      widget.meterData['instantValue'] ?? widget.meterData['instantDeviceValue'],
    );
    final reading = _records.isNotEmpty
        ? math.max(fallbackReading, _records.first.reading)
        : fallbackReading;
    final unpaid =
        _serverUnpaidUsed ?? _doubleOf(widget.meterData['unPaidQuantity']);
    final recent7 = _records.take(7).toList();
    final avg7 = recent7.isEmpty
        ? 0.0
        : recent7.fold<double>(0, (s, r) => s + r.usage) / recent7.length;

    return NsCard(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accentSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.isElectric
                      ? CupertinoIcons.bolt_fill
                      : CupertinoIcons.drop_fill,
                  size: 15,
                  color: accentText,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  !LocationPrivacy.of(context) && _meterSn.isNotEmpty
                      ? '${widget.isElectric ? '电表编号' : '水表编号'}：$_meterSn'
                      : (widget.isElectric ? '房间智能电表' : '房间智能水表'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: kTabular,
                  ),
                ),
              ),
              if (!LocationPrivacy.of(context) && _meterSn.isNotEmpty)
                Tooltip(
                  message: '复制编号',
                  child: NsPressable(
                    pressedScale: 0.90,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: _meterSn));
                      HapticFeedback.selectionClick();
                      showNsToast(context, '已复制表计编号');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Icon(
                        CupertinoIcons.doc_on_doc,
                        size: 14,
                        color: p.sub,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: p.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatColumn(
                  p: p,
                  label: '最新读数',
                  value: _fmtQty(reading),
                  unit: _cnUnit,
                ),
              ),
              Container(width: 1, height: 28, color: p.divider),
              Expanded(
                child: _StatColumn(
                  p: p,
                  label: widget.isElectric ? '待结算电量' : '待结算水量',
                  value: _fmtQty(unpaid),
                  unit: _cnUnit,
                  valueColor: unpaid > 0.009 ? accentText : null,
                ),
              ),
              Container(width: 1, height: 28, color: p.divider),
              Expanded(
                child: _StatColumn(
                  p: p,
                  label: '近7日日均',
                  value: recent7.isEmpty ? '--' : _fmtQty(avg7),
                  unit: recent7.isEmpty ? '' : _cnUnit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrendChartCard(NsPalette p) {
    // 取最近最多 10 天，按时间从旧到新排列绘制柱状趋势图
    final chronological = _records.take(10).toList().reversed.toList();
    if (chronological.length < 2) return const SizedBox.shrink();

    final safeIdx = (chronological.length - 1 - _selectedChartIdx).clamp(
      0,
      chronological.length - 1,
    );
    final selected = chronological[safeIdx];
    final maxUsage = chronological
        .map((e) => e.usage)
        .fold<double>(0.01, math.max);
    final accent = widget.isElectric ? p.green : p.blue;
    final accentText = widget.isElectric ? p.green : p.blueText;

    void selectByLocalX(double dx, double width) {
      if (width <= 0) return;
      final slot = (dx / width * chronological.length).floor().clamp(
        0,
        chronological.length - 1,
      );
      final revIdx = chronological.length - 1 - slot;
      if (revIdx != _selectedChartIdx) {
        HapticFeedback.selectionClick();
        setState(() => _selectedChartIdx = revIdx);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        label:
            '近期每日${widget.isElectric ? '用电' : '用水'}趋势图，选中日期 ${selected.date}，用量 ${_fmtQty(selected.usage)} $_cnUnit',
        child: NsCard(
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    selected.date,
                    style: TextStyle(
                      color: p.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: kTabular,
                    ),
                  ),
                  const Spacer(),
                  Text('当日 ', style: TextStyle(color: p.sub, fontSize: 11.5)),
                  Text(
                    '${_fmtQty(selected.usage)} $_cnUnit',
                    style: TextStyle(
                      color: accentText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: kTabular,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '读数 ${_fmtQty(selected.reading)}',
                    style: TextStyle(
                      color: p.sub,
                      fontSize: 11.5,
                      fontFeatures: kTabular,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (ctx, constraints) {
                  final w = constraints.maxWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => selectByLocalX(d.localPosition.dx, w),
                    onHorizontalDragUpdate: (d) =>
                        selectByLocalX(d.localPosition.dx, w),
                    child: SizedBox(
                      height: 90,
                      child: Column(
                        children: [
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: List.generate(chronological.length, (
                                i,
                              ) {
                                final item = chronological[i];
                                final isSel = i == safeIdx;
                                final ratio = (item.usage / maxUsage).clamp(
                                  0.06,
                                  1.0,
                                );
                                return Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      width: chronological.length <= 7
                                          ? 7.0
                                          : 5.5,
                                      height: 62 * ratio,
                                      decoration: BoxDecoration(
                                        color: isSel
                                            ? accent
                                            : accent.withValues(
                                                alpha: p.isDark ? 0.28 : 0.22,
                                              ),
                                        borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(99),
                                          bottom: Radius.circular(2),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          Divider(height: 1, thickness: 1, color: p.divider),
                          const SizedBox(height: 6),
                          Row(
                            children: List.generate(chronological.length, (i) {
                              final item = chronological[i];
                              final isSel = i == safeIdx;
                              return Expanded(
                                child: Text(
                                  item.tinyDay,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isSel ? p.text : p.muted,
                                    fontSize: 11,
                                    fontWeight: isSel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontFeatures: kTabular,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMonthlySections(NsPalette p) {
    if (_records.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Text(
              '暂无每日${widget.isElectric ? '用电' : '用水'}记录',
              style: TextStyle(color: p.sub, fontSize: 13),
            ),
          ),
        ),
      ];
    }

    final grouped = <String, List<DailyMeterRecord>>{};
    for (final r in _records) {
      (grouped[r.monthKey] ??= <DailyMeterRecord>[]).add(r);
    }

    final accentText = widget.isElectric ? p.green : p.blueText;
    final readingTitle = widget.isElectric ? '电表读数' : '本次读数';
    final usageTitle = widget.isElectric ? '房间用电量' : '房间用水';

    final widgets = <Widget>[];
    grouped.forEach((month, items) {
      final monthTotal = items.fold<double>(0, (s, r) => s + r.usage);
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                month,
                style: TextStyle(
                  color: p.sub,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabular,
                ),
              ),
              Text(
                '月度合计 ${_fmtQty(monthTotal)} $_cnUnit',
                style: TextStyle(
                  color: p.sub,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: kTabular,
                ),
              ),
            ],
          ),
        ),
      );

      widgets.add(
        NsCard(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
          child: Column(
            children: [
              SizedBox(
                height: 36,
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        '时间',
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        readingTitle,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        usageTitle,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...List.generate(items.length, (idx) {
                final item = items[idx];
                final globalIdx = _records.indexOf(item);
                final canSelectInChart = globalIdx >= 0 && globalIdx < 10;
                return Column(
                  children: [
                    Divider(height: 1, thickness: 1, color: p.divider),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: canSelectInChart
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedChartIdx = globalIdx);
                            }
                          : null,
                      child: SizedBox(
                        height: 46,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                item.shortDay,
                                style: TextStyle(
                                  color: p.text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: kTabular,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                '${_fmtQty(item.reading)}$_cnUnit',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: p.sub,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: kTabular,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${_fmtQty(item.usage)}$_cnUnit',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: item.usage > 0.001
                                          ? accentText
                                          : p.text,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: kTabular,
                                    ),
                                  ),
                                  if (item.publicUsage > 0.001)
                                    Text(
                                      '公摊 ${_fmtQty(item.publicUsage)}$_cnUnit',
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 10,
                                        fontFeatures: kTabular,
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
                );
              }),
            ],
          ),
        ),
      );
    });

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final title = widget.isElectric ? '用电记录' : '用水记录';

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
                        title,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  NsCircleIconButton(
                    icon: _syncing
                        ? CupertinoActivityIndicator(
                            radius: 8,
                            color: p.blueText,
                          )
                        : const Icon(CupertinoIcons.refresh, size: 16),
                    onTap: (_loading || _syncing) ? null : () => _load(),
                    tooltip: '刷新记录',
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
                  : _error != null && _records.isEmpty
                  ? RefreshIndicator(
                      color: p.blue,
                      backgroundColor: p.card,
                      onRefresh: () => _load(),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 56, 24, 60),
                        children: [
                          Icon(
                            CupertinoIcons.wifi_exclamationmark,
                            size: 36,
                            color: p.amber,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            LocationPrivacy.of(context)
                                ? '暂时无法读取抄表记录，请再试一次'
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
                            child: TextButton.icon(
                              onPressed: () => _load(),
                              icon: Icon(
                                CupertinoIcons.refresh,
                                size: 15,
                                color: p.blueText,
                              ),
                              label: Text(
                                '重新加载',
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
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 36),
                        children: [
                          _buildHeaderSummaryCard(p),
                          _buildTrendChartCard(p),
                          ..._buildMonthlySections(p),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final NsPalette p;
  final String label;
  final String value;
  final String unit;
  final Color? valueColor;

  const _StatColumn({
    required this.p,
    required this.label,
    required this.value,
    required this.unit,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: p.sub,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: valueColor ?? p.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: kTabular,
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 2),
              Text(
                unit,
                style: TextStyle(
                  color: p.sub,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
