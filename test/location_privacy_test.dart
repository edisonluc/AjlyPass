import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/pages/gate_page.dart';
import 'package:ajly_pass/pages/log_page.dart';
import 'package:ajly_pass/pages/meter_record_page.dart';
import 'package:ajly_pass/pages/settings_page.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget screen(Widget page) => MaterialApp(
    builder: (_, child) => LocationPrivacy(child: child!),
    home: page,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocationPrivacy.load();
    profiles.clear();
    activeProfile = '';
    applyActiveProfile();
    gLogs.value = [];
  });

  testWidgets('地点隐私即时遮住已绑定房源，重启保留且关闭后可恢复', (tester) async {
    const address = '虚构花园6-15栋704室';
    profiles['704室'] = {'address': address, 'tenant_id': 'T704'};
    activeProfile = '704室';
    applyActiveProfile();
    await tester.pumpWidget(screen(const SettingsPage()));
    expect(find.text(address), findsOneWidget);
    await tester.tap(find.text('隐藏地点'));
    await tester.pumpAndSettle();
    expect(find.text(address), findsNothing);
    expect(find.text('我的家'), findsOneWidget);
    expect(find.textContaining('T704'), findsNothing);
    expect(cfgVal('address'), address);
    await LocationPrivacy.load();
    expect(LocationPrivacy.enabled, isTrue);
    await tester.ensureVisible(find.byTooltip('移除当前房源配置'));
    await tester.tap(find.byTooltip('移除当前房源配置'));
    await tester.pumpAndSettle();
    expect(find.textContaining('704室'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('隐藏地点'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('隐藏地点'));
    await tester.pumpAndSettle();
    expect(find.text(address), findsOneWidget);
  });

  testWidgets('旧日志在隐私开启后仅显示和复制无地点摘要', (tester) async {
    gLogs.value = ['12:00:00 私人小区7栋门禁'];
    await tester.pumpWidget(screen(const LogPage()));
    expect(find.textContaining('私人小区'), findsOneWidget);
    await LocationPrivacy.save(true);
    await tester.pump();
    expect(find.textContaining('私人小区'), findsNothing);
    expect(find.text('12:00:00  门禁记录'), findsOneWidget);
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.byTooltip('复制日志摘要'));
    await tester.pump();
    expect(copied, '12:00:00  门禁记录');
  });

  testWidgets('已加载的门禁列表跟随隐私开关，门禁仍可区分', (tester) async {
    await activateDemoProfile();
    await tester.pumpWidget(screen(const GatePage()));
    await tester.pumpAndSettle();
    expect(find.text('首层单元门-大门'), findsOneWidget);
    await LocationPrivacy.save(true);
    await tester.pump();
    expect(find.textContaining('云栖'), findsNothing);
    expect(find.text('首层单元门-大门'), findsNothing);
    expect(find.text('门禁 1'), findsOneWidget);
    expect(find.text('门禁 2'), findsOneWidget);
    expect(find.textContaining('D8:A0'), findsNothing);
  });

  testWidgets('查看抄表记录时同时隐藏表计编号和复制入口', (tester) async {
    await activateDemoProfile();
    const meter = {'deviceNo': 'TEST704', 'deviceId': 123};
    await tester.pumpWidget(
      screen(const MeterRecordPage(isElectric: true, meterData: meter)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('TEST704'), findsOneWidget);
    expect(find.byTooltip('复制编号'), findsOneWidget);
    await LocationPrivacy.save(true);
    await tester.pump();
    expect(find.textContaining('TEST704'), findsNothing);
    expect(find.byTooltip('复制编号'), findsNothing);
    expect(find.text('房间智能电表'), findsOneWidget);
  });
}
