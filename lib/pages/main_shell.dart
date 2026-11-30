import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ajly_pass/core/logger.dart';
import 'package:ajly_pass/core/theme.dart';
import 'package:ajly_pass/pages/gate_page.dart';
import 'package:ajly_pass/pages/home_page.dart';
import 'package:ajly_pass/pages/meter_page.dart';
import 'package:ajly_pass/services/auto_unlock_bridge.dart';
import 'package:ajly_pass/services/profile_store.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  final List<Widget> _pages = const [HomePage(), GatePage(), MeterPage()];

  @override
  void initState() {
    super.initState();
    AutoUnlockBridge.incomingUrl.addListener(_onIncomingUrl);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AutoUnlockBridge.incomingUrl.value.isNotEmpty) {
        _onIncomingUrl();
      }
    });
  }

  @override
  void dispose() {
    AutoUnlockBridge.incomingUrl.removeListener(_onIncomingUrl);
    super.dispose();
  }

  Future<void> _onIncomingUrl() async {
    final raw = AutoUnlockBridge.incomingUrl.value;
    if (raw.isEmpty) return;
    AutoUnlockBridge.incomingUrl.value = '';
    final token = extractTokenFromAnyText(raw);
    if (token == null || token.isEmpty) {
      if (mounted) showNsToast(context, '链接中未识别到有效的通行授权凭证');
      return;
    }
    try {
      if (mounted) showNsToast(context, '正在通过绑定链接同步房源配置...');
      final summary = await autoDiscoverAndSaveFromToken(token);
      if (mounted) {
        HapticFeedback.mediumImpact();
        showNsToast(context, summary);
      }
    } catch (e) {
      if (mounted) showNsToast(context, '绑定失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final overlay = p.isDark
        ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
        : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        backgroundColor: p.bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(index: _tab, children: _pages),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: math.max(MediaQuery.of(context).padding.bottom, 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(29),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: p.tabBar,
                      borderRadius: BorderRadius.circular(29),
                      border: Border.all(color: p.tabBarBorder, width: 1),
                    ),
                    child: Row(
                      children: [
                        _buildTabItem(
                          p,
                          index: 0,
                          icon: CupertinoIcons.lock,
                          activeIcon: CupertinoIcons.lock_fill,
                          label: '门锁',
                        ),
                        _buildTabItem(
                          p,
                          index: 1,
                          icon: CupertinoIcons.square_grid_2x2,
                          activeIcon: CupertinoIcons.square_grid_2x2_fill,
                          label: '公区',
                        ),
                        _buildTabItem(
                          p,
                          index: 2,
                          icon: CupertinoIcons.speedometer,
                          activeIcon: CupertinoIcons.speedometer,
                          label: '水电',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(
    NsPalette p, {
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final active = _tab == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_tab != index) {
            HapticFeedback.selectionClick();
            setState(() => _tab = index);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: double.infinity,
          decoration: BoxDecoration(
            color: active ? p.tabActiveBg : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                active ? activeIcon : icon,
                size: 19,
                color: active ? p.blueText : p.sub,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  color: active ? p.blueText : p.sub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
