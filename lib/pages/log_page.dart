import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/constants.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';

class LogPage extends StatelessWidget {
  const LogPage({super.key});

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
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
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
                        '运行日志',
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
                    tooltip: '复制日志',
                    onTap: () {
                      final text = gLogs.value.join('\n');
                      Clipboard.setData(ClipboardData(text: text));
                      showNsToast(context, '已复制全部日志');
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
                          final line = logs[logs.length - 1 - i];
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
    );
  }
}
