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
import 'package:ajly_pass/widgets/ns_widgets.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  final Set<int> _visitedTabs = {0};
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
      if (mounted) {
        showNsToast(context, '绑定失败: $e', privateText: '绑定未完成，请检查凭证后再试一次');
      }
    }
  }

  void _selectTab(int index) {
    if (_tab == index) return;
    HapticFeedback.selectionClick();
    final firstVisit = _visitedTabs.add(index);
    setState(() => _tab = index);
    activeTabSignal.value = index;
    if (index == 1 && firstVisit) {
      gateRefreshReq.value++;
    } else if (index == 2 && firstVisit) {
      meterRefreshReq.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = NsPalette.of(context);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final overlay = p.isDark
        ? SystemUiOverlayStyle.light
            .copyWith(statusBarColor: Colors.transparent)
        : SystemUiOverlayStyle.dark
            .copyWith(statusBarColor: Colors.transparent);
    final bottomSafe = math.max(MediaQuery.paddingOf(context).bottom, 10.0);

    final barHeight =
        math.max(58.0, 36 + MediaQuery.textScalerOf(context).scale(11) * 1.5);
    final barBg = highContrast ? p.card : p.tabBar;
    final barBorder = highContrast
        ? (p.isDark ? const Color(0x40FFFFFF) : const Color(0x33000000))
        : p.tabBarBorder;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        backgroundColor: p.bg,
        body: NsAmbientBackdrop(
          child: Stack(
            children: [
            Positioned.fill(
              child: IndexedStack(index: _tab, children: _pages),
            ),
            // 底部边缘柔和渐变，使滚动列表与悬浮玻璃导航自然过渡
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: bottomSafe + barHeight + 14,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        p.bg.withValues(alpha: 0.0),
                        p.bg.withValues(alpha: p.isDark ? 0.72 : 0.65),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: bottomSafe,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(29),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: p.isDark ? 0.42 : 0.09,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(29),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: highContrast ? 0 : 32,
                      sigmaY: highContrast ? 0 : 32,
                    ),
                    child: CustomPaint(
                      foregroundPainter: highContrast
                          ? null
                          : NsGlassRimPainter(
                              radius: 29,
                              isDark: p.isDark,
                              strokeWidth: 0.65,
                            ),
                      child: Container(
                        height: barHeight,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: barBg,
                          borderRadius: BorderRadius.circular(29),
                          border: highContrast
                              ? Border.all(color: barBorder, width: 1)
                              : null,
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
                              icon: CupertinoIcons.bolt_circle,
                              activeIcon: CupertinoIcons.bolt_circle_fill,
                              label: '水电',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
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
      child: Semantics(
        container: true,
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectTab(index),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: double.infinity,
            decoration: BoxDecoration(
              color: active ? p.tabActiveBg : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              border: active
                  ? Border.all(
                      color: p.isDark
                          ? const Color(0x34FFFFFF)
                          : p.blue.withValues(alpha: 0.20),
                      width: 0.65,
                    )
                  : null,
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
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? p.blueText : p.sub,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
