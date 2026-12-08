import 'package:ajly_pass/core/location_privacy.dart';
import 'package:ajly_pass/pages/home_page.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/profile_store.dart';
import 'package:ajly_pass/widgets/auto_unlock_section.dart';
import 'package:ajly_pass/widgets/ns_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('wait duration is in minutes and matches the native setting',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final initial = AutoUnlockBridge.status.value;
    const channel = MethodChannel('com.luchong.smartstaykey/auto_unlock');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      AutoUnlockBridge.status.value = initial;
      messenger.setMockMethodCallHandler(channel, null);
    });
    final status = {...initial, 'hasRoomIosId': true, 'windowMinutes': 4};
    AutoUnlockBridge.status.value = status;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'stopAndSleep') {
        return {...status, 'state': 'idle', 'windowMinutes': 5};
      }
      expect(call.method, 'setWindowMinutes');
      expect(call.arguments, {'minutes': 5});
      return {...status, 'windowMinutes': 5};
    });
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ValueListenableBuilder<Map<String, dynamic>>(
            valueListenable: AutoUnlockBridge.status,
            builder: (_, value, __) => NsAutoUnlockSection(au: value),
          ),
        ),
      ),
    ));
    expect(find.text('等待 4 分钟'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('增加一分钟'));
    await tester.tap(find.byTooltip('增加一分钟'));
    await tester.pumpAndSettle();
    expect(find.text('等待 5 分钟'), findsOneWidget);
    expect(find.text('5 分钟'), findsOneWidget);

    AutoUnlockBridge.status.value = {
      ...status,
      'state': 'returningHome',
      'remainingSec': 83
    };
    await tester.pumpAndSettle();
    expect(find.text('剩余 1:23'), findsOneWidget);
    expect(find.text('结束待命'), findsOneWidget);
    expect(find.text('已开门'), findsNothing);
    await tester.ensureVisible(find.text('结束待命'));
    await tester.tap(find.text('结束待命'));
    await tester.pumpAndSettle();
    expect(calls, ['setWindowMinutes', 'stopAndSleep']);
    expect(find.text('启动归家待命'), findsOneWidget);
    expect(find.text('剩余 1:23'), findsNothing);
  });

  testWidgets(
      'offline demo distinguishes the battery level from opening feedback',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'privacy_consent_accepted_v1': true});
    await LocationPrivacy.load();
    addTearDown(() => LocationPrivacy.save(false));
    await activateDemoProfile();
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => LocationPrivacy(child: child!),
      home: const Scaffold(body: HomePage()),
    ));
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pumpAndSettle();
    expect(find.text('电量 86%'), findsOneWidget);
    expect(tester.widget<NsRingGauge>(find.byType(NsRingGauge)).progress, .86);
    expect(find.textContaining('编号'), findsOneWidget);
    expect(find.textContaining('MAC'), findsOneWidget);
    await LocationPrivacy.save(true);
    await tester.pump();
    expect(find.text('我的家'), findsOneWidget);
    expect(find.text('我的房门'), findsOneWidget);
    expect(find.textContaining('编号'), findsNothing);
    expect(find.textContaining('MAC'), findsNothing);
    await tester.tap(find.text('开锁'));
    await tester.pump();
    expect(find.text('开门中'), findsOneWidget);
    for (final ms in [360, 380, 340]) {
      await tester.pump(Duration(milliseconds: ms));
    }
    expect(find.text('已开门'), findsOneWidget);
    expect(find.text('电量 86%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('开锁'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
