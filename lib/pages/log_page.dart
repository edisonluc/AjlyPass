import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class LogPage extends StatelessWidget {
  const LogPage({super.key});

  // Messages can contain server text and names from previously removed homes.
  // A fixed event description also protects logs written before privacy mode.
  String _summary(String line) {
    final time = RegExp(r'^\d{2}:\d{2}:\d{2}').stringMatch(line);
    final String event;
    if (line.contains('失败') || line.contains('异常') || line.contains('超时')) {
      event = '操作遇到问题';
    } else if (line.contains('门禁')) {
      event = '门禁记录';
    } else if (line.contains('休眠') || line.contains('待命')) {
      event = '归家待命记录';
    } else if (line.contains('开锁') || line.contains('房门')) {
      event = '房门记录';
    } else if (line.contains('蓝牙') || line.contains('直连')) {
      event = '蓝牙连接记录';
    } else {
      event = '运行记录';
    }
    return time == null ? event : '$time  $event';
  }

  Color _lineColor(NsPalette p, String line) {
    if (line.contains('成功') ||
        line.contains(kRoomOk) ||
        line.contains(kDoorOk)) {
      return p.green;
    }
    if (line.contains('失败') || line.contains('异常') || line.contains('未收到')) {
      return p.amber;
    }
    if (line.contains('热备') ||
        line.contains('预握手') ||
        line.contains('待命') ||
        line.contains('直连')) {
      return p.blueText;
    }
    return p.sub;
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final hideLocation = LocationPrivacy.of(context);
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
                        hideLocation ? '运行日志摘要' : '运行日志',
                        style: TextStyle(
                          color: p.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  NsCircleIconButton(
                    icon: const Icon(CupertinoIcons.doc_on_doc, size: 15),
                    tooltip: hideLocation ? '复制日志摘要' : '复制日志',
                    onTap: () {
                      final logs = gLogs.value;
                      final text =
                          (LocationPrivacy.enabled ? logs.map(_summary) : logs)
                              .join('\n');
                      Clipboard.setData(ClipboardData(text: text));
                      showNsToast(
                        context,
                        hideLocation ? '已复制隐藏地点的日志摘要' : '已复制全部日志',
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                  NsCircleIconButton(
                    icon: const Icon(CupertinoIcons.trash, size: 15),
                    tint: p.amber,
                    tooltip: '清空日志',
                    onTap: () => gLogs.value = [],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<List<String>>(
                valueListenable: gLogs,
                builder: (context, logs, child) {
                  if (logs.isEmpty) {
                    return Center(
                      child: Text(
                        '暂无运行日志',
                        style: TextStyle(color: p.sub, fontSize: 13),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    child: NsCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: ListView.builder(
                        itemCount: logs.length,
                        itemBuilder: (_, i) {
                          final raw = logs[logs.length - 1 - i];
                          final line = hideLocation ? _summary(raw) : raw;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              line,
                              style: TextStyle(
                                color: _lineColor(p, line),
                                fontSize: 11.5,
                                height: 1.45,
                                fontFamily: 'Menlo',
                                fontFeatures: kTabular,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
