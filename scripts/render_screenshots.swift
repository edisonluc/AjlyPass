import AppKit
import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Color Helpers

extension Color {
  init(hex: UInt32, alpha: Double = 1.0) {
    let r = Double((hex >> 16) & 0xFF) / 255.0
    let g = Double((hex >> 8) & 0xFF) / 255.0
    let b = Double(hex & 0xFF) / 255.0
    self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
  }
}

// MARK: - Theme Palette

struct Theme {
  let isDark: Bool
  let screenBg: Color
  let card: Color
  let cardElev: Color
  let border: Color
  let divider: Color
  let text: Color
  let sub: Color
  let muted: Color
  let blue: Color
  let blueText: Color
  let blueSoft: Color
  let nodeIdle: Color
  let green: Color
  let greenSoft: Color
  let amber: Color
  let amberSoft: Color
  let red: Color
  let tabBar: Color
  let tabActive: Color

  static let dark = Theme(
    isDark: true,
    screenBg: Color(hex: 0x000000),
    card: Color(hex: 0x17171A),
    cardElev: Color(hex: 0x222227),
    border: Color.white.opacity(0.08),
    divider: Color.white.opacity(0.07),
    text: Color(hex: 0xF5F5F7),
    sub: Color(hex: 0x98989F),
    muted: Color(hex: 0x636369),
    blue: Color(hex: 0x0A84FF),
    blueText: Color(hex: 0x409CFF),
    blueSoft: Color(hex: 0x0A84FF, alpha: 0.17),
    nodeIdle: Color(hex: 0x132538),
    green: Color(hex: 0x30D158),
    greenSoft: Color(hex: 0x30D158, alpha: 0.16),
    amber: Color(hex: 0xFF9F0A),
    amberSoft: Color(hex: 0xFF9F0A, alpha: 0.18),
    red: Color(hex: 0xFF453A),
    tabBar: Color(hex: 0x1A1A1F, alpha: 0.94),
    tabActive: Color.white.opacity(0.11)
  )

  static let light = Theme(
    isDark: false,
    screenBg: Color(hex: 0xF3F4F7),
    card: Color(hex: 0xFFFFFF),
    cardElev: Color(hex: 0xEFEFF4),
    border: Color.black.opacity(0.065),
    divider: Color.black.opacity(0.07),
    text: Color(hex: 0x111114),
    sub: Color(hex: 0x686870),
    muted: Color(hex: 0x94949C),
    blue: Color(hex: 0x007AFF),
    blueText: Color(hex: 0x0066DC),
    blueSoft: Color(hex: 0x007AFF, alpha: 0.12),
    nodeIdle: Color(hex: 0x007AFF, alpha: 0.10),
    green: Color(hex: 0x248A3D),
    greenSoft: Color(hex: 0x34C759, alpha: 0.15),
    amber: Color(hex: 0xC96A00),
    amberSoft: Color(hex: 0xFF9500, alpha: 0.15),
    red: Color(hex: 0xD70015),
    tabBar: Color.white.opacity(0.92),
    tabActive: Color(hex: 0x007AFF, alpha: 0.11)
  )
}

// MARK: - Shared Components

struct AppCard<Content: View>: View {
  let theme: Theme
  var padding: EdgeInsets = EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)
  @ViewBuilder let content: () -> Content

  var body: some View {
    content()
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 17, style: .continuous)
          .fill(theme.card)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 17, style: .continuous)
          .stroke(theme.border, lineWidth: 1)
      )
      .shadow(
        color: theme.isDark ? .clear : Color.black.opacity(0.035),
        radius: 8,
        x: 0,
        y: 3
      )
  }
}

struct PillBadge: View {
  let text: String
  let fg: Color
  let bg: Color

  var body: some View {
    Text(text)
      .font(.system(size: 10.5, weight: .semibold))
      .foregroundStyle(fg)
      .padding(.horizontal, 7)
      .padding(.vertical, 3)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(bg)
      )
  }
}

struct RingProgress<Content: View>: View {
  let size: CGFloat
  let strokeWidth: CGFloat
  let progress: CGFloat
  let color: Color
  let trackColor: Color
  @ViewBuilder let content: () -> Content

  var body: some View {
    ZStack {
      Circle()
        .stroke(trackColor, lineWidth: strokeWidth)
      Circle()
        .trim(from: 0, to: progress)
        .stroke(
          color,
          style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
        )
        .rotationEffect(.degrees(-90))
      content()
    }
    .frame(width: size, height: size)
  }
}

struct CircleTopButton: View {
  let theme: Theme
  let symbol: String
  var tint: Color? = nil

  var body: some View {
    ZStack {
      Circle()
        .fill(theme.isDark ? Color(hex: 0x18181D) : Color.white)
        .overlay(Circle().stroke(theme.border, lineWidth: 1))
      Image(systemName: symbol)
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(tint ?? theme.blueText)
    }
    .frame(width: 32, height: 32)
  }
}

struct PhoneStatusBar: View {
  let theme: Theme
  var activeLiveIsland: Bool = false

  var body: some View {
    HStack(spacing: 0) {
      Text("09:41")
        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
        .foregroundStyle(theme.text)
        .frame(width: 68, alignment: .leading)

      Spacer()

      if activeLiveIsland {
        // v1.0.2 三段式紧凑灵动岛：左侧状态图标 + 中间倒计时 + 右侧圆环进度
        HStack(spacing: 10) {
          Image(systemName: "door.left.hand.closed")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(Color(hex: 0x30D158))

          Text("06:42")
            .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(Color(hex: 0x30D158))

          RingProgress(
            size: 14,
            strokeWidth: 2.2,
            progress: 0.84,
            color: Color(hex: 0x30D158),
            trackColor: Color.white.opacity(0.18)
          ) {
            EmptyView()
          }
        }
        .padding(.horizontal, 12)
        .frame(height: 27)
        .background(
          Capsule(style: .continuous)
            .fill(Color(hex: 0x060807))
        )
        .overlay(
          Capsule(style: .continuous)
            .stroke(Color(hex: 0x30D158).opacity(0.55), lineWidth: 1)
        )
      } else {
        Capsule(style: .continuous)
          .fill(Color(hex: 0x09090B))
          .frame(width: 92, height: 25)
          .overlay(
            Capsule(style: .continuous)
              .stroke(Color.white.opacity(theme.isDark ? 0.07 : 0.0), lineWidth: 0.8)
          )
      }

      Spacer()

      Text("5G · 100%")
        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
        .foregroundStyle(theme.text)
        .frame(width: 68, alignment: .trailing)
    }
    .padding(.horizontal, 20)
    .padding(.top, 11)
    .padding(.bottom, 4)
  }
}

struct BottomFloatingTabBar: View {
  let theme: Theme
  let activeIndex: Int

  private let items: [(String, String)] = [
    ("lock", "门锁"),
    ("square.grid.2x2", "公区"),
    ("gauge.with.dots.needle.33percent", "水电"),
  ]

  var body: some View {
    HStack(spacing: 6) {
      ForEach(0..<items.count, id: \.self) { idx in
        let active = idx == activeIndex
        VStack(spacing: 3) {
          Image(systemName: items[idx].0)
            .font(.system(size: 14, weight: active ? .semibold : .regular))
          Text(items[idx].1)
            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
        }
        .foregroundStyle(active ? theme.blueText : theme.sub)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(
          Capsule(style: .continuous)
            .fill(active ? theme.tabActive : .clear)
        )
      }
    }
    .padding(5)
    .background(
      Capsule(style: .continuous)
        .fill(theme.tabBar)
    )
    .overlay(
      Capsule(style: .continuous)
        .stroke(Color.white.opacity(0.12), lineWidth: 1)
    )
    .padding(.horizontal, 18)
    .padding(.bottom, 14)
  }
}

struct MarketingPosterShell<PhoneContent: View>: View {
  let iconImage: NSImage
  let badgeText: String
  let badgeTint: Color
  let badgeBg: Color
  let badgeBorder: Color
  let headline: String
  let subtitle: String
  let isLightPoster: Bool
  let bgTop: Color
  let bgMid: Color
  let bgBottom: Color
  let glowColor: Color
  let activeLiveIsland: Bool
  @ViewBuilder let phoneContent: () -> PhoneContent

  var body: some View {
    let theme = isLightPoster ? Theme.light : Theme.dark
    VStack(spacing: 0) {
      // Top Marketing Header
      VStack(spacing: 0) {
        HStack(spacing: 7) {
          Image(nsImage: iconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: 17, height: 17)
            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
          Text(badgeText)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(badgeTint)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 5.5)
        .background(Capsule(style: .continuous).fill(badgeBg))
        .overlay(Capsule(style: .continuous).stroke(badgeBorder, lineWidth: 1))
        .padding(.top, 36)

        Text(headline)
          .font(.system(size: 28, weight: .bold))
          .tracking(-0.3)
          .foregroundStyle(isLightPoster ? Color(hex: 0x0D1117) : Color.white)
          .multilineTextAlignment(.center)
          .lineLimit(1)
          .minimumScaleFactor(0.85)
          .padding(.top, 14)
          .padding(.horizontal, 16)

        Text(subtitle)
          .font(.system(size: 12.8, weight: .medium))
          .foregroundStyle(
            isLightPoster
              ? Color(hex: 0x424A57)
              : Color.white.opacity(0.76)
          )
          .multilineTextAlignment(.center)
          .lineLimit(2)
          .padding(.top, 8)
          .padding(.horizontal, 18)
      }

      Spacer(minLength: 20)

      // iPhone Bezel Frame docked cleanly at bottom
      ZStack(alignment: .top) {
        UnevenRoundedRectangle(
          topLeadingRadius: 46,
          bottomLeadingRadius: 0,
          bottomTrailingRadius: 0,
          topTrailingRadius: 46,
          style: .continuous
        )
        .fill(
          isLightPoster
            ? Color(hex: 0xD2D8E3)
            : Color(hex: 0x2B2F3A)
        )
        .overlay(
          UnevenRoundedRectangle(
            topLeadingRadius: 46,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 46,
            style: .continuous
          )
          .stroke(
            isLightPoster
              ? Color.white.opacity(0.85)
              : Color.white.opacity(0.16),
            lineWidth: 1.5
          )
        )
        .shadow(
          color: Color.black.opacity(isLightPoster ? 0.12 : 0.50),
          radius: 26,
          x: 0,
          y: -4
        )

        // Inner Screen
        VStack(spacing: 0) {
          PhoneStatusBar(theme: theme, activeLiveIsland: activeLiveIsland)
          phoneContent()
        }
        .frame(width: 374, height: 742, alignment: .top)
        .background(theme.screenBg)
        .clipShape(
          UnevenRoundedRectangle(
            topLeadingRadius: 37,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 37,
            style: .continuous
          )
        )
        .padding(.top, 10)
      }
      .frame(width: 394, height: 752)
    }
    .frame(width: 440, height: 956, alignment: .bottom)
  }
}

// MARK: - Route Node for Screen 01 & 02

struct RouteNodeView: View {
  let theme: Theme
  let symbol: String
  let title: String
  let detail: String
  var mode: NodeMode = .idle

  enum NodeMode { case idle, activeBlue, doneGreen }

  var circleBg: Color {
    switch mode {
    case .idle: return theme.nodeIdle
    case .activeBlue: return theme.blue
    case .doneGreen: return theme.green
    }
  }

  var iconFg: Color {
    switch mode {
    case .idle: return theme.blueText
    case .activeBlue, .doneGreen: return .white
    }
  }

  var detailFg: Color {
    switch mode {
    case .idle: return theme.sub
    case .activeBlue: return theme.blueText
    case .doneGreen: return theme.green
    }
  }

  var body: some View {
    VStack(spacing: 5) {
      ZStack {
        Circle()
          .fill(circleBg)
          .frame(width: 38, height: 38)
          .shadow(
            color: mode == .activeBlue
              ? theme.blue.opacity(0.45)
              : (mode == .doneGreen ? theme.green.opacity(0.35) : .clear),
            radius: 7
          )
        Image(systemName: symbol)
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(iconFg)
      }
      Text(title)
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(theme.text)
      Text(detail)
        .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
        .foregroundStyle(detailFg)
    }
    .frame(maxWidth: .infinity)
  }
}

// MARK: - 1. Hero Unlock (01_hero_unlock.png)

struct Screen01HeroUnlock: View {
  let icon: NSImage
  private let t = Theme.dark

  var body: some View {
    MarketingPosterShell(
      iconImage: icon,
      badgeText: "乐寓钥匙 · LeYu Key",
      badgeTint: Color(hex: 0x7CC0FF),
      badgeBg: Color(hex: 0x0D2442, alpha: 0.85),
      badgeBorder: Color(hex: 0x389BFF, alpha: 0.35),
      headline: "靠近房门，轻点开锁",
      subtitle: "蓝牙连接已授权房门锁 · 实时查看连接进度与开门结果",
      isLightPoster: false,
      bgTop: Color(hex: 0x071933),
      bgMid: Color(hex: 0x050E1D),
      bgBottom: Color(hex: 0x02050B),
      glowColor: Color(hex: 0x0A84FF, alpha: 0.25),
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        // Nav Row
        ZStack {
          Text("示例房源 · A栋")
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "gearshape")
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)

        // Title Row
        HStack(alignment: .firstTextBaseline) {
          Text("门锁")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          PillBadge(text: "电量 86% · 示例演示", fg: t.green, bg: t.greenSoft)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)

        VStack(spacing: 13) {
          // Hero Lock Card (zero MAC address, zero real room number)
          AppCard(theme: t, padding: EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)) {
            HStack(spacing: 12) {
              Circle()
                .fill(t.green)
                .frame(width: 8.5, height: 8.5)
                .shadow(color: t.green.opacity(0.65), radius: 5)

              VStack(alignment: .leading, spacing: 6) {
                Text("示例房门锁")
                  .font(.system(size: 18, weight: .bold))
                  .foregroundStyle(t.text)
                HStack(spacing: 7) {
                  PillBadge(text: "门锁已响应", fg: t.green, bg: t.greenSoft)
                  Text("房门已开启")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(t.green)
                }
                Text("蓝牙外设已配对 · 开门结果已确认")
                  .font(.system(size: 11, weight: .regular))
                  .foregroundStyle(t.muted)
              }

              Spacer(minLength: 4)

              RingProgress(
                size: 66,
                strokeWidth: 4.2,
                progress: 1.0,
                color: t.green,
                trackColor: Color.white.opacity(0.1)
              ) {
                VStack(spacing: 2) {
                  Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                  Text("已开启")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(t.green)
                }
              }
            }
          }

          // Return-home section
          VStack(spacing: 7) {
            HStack {
              Text("归家联动")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(t.sub)
              Spacer()
              HStack(spacing: 4) {
                Image(systemName: "play.fill")
                  .font(.system(size: 9))
                Text("启动归家待命")
                  .font(.system(size: 11, weight: .semibold))
              }
              .foregroundStyle(t.blueText)
              .padding(.horizontal, 9)
              .padding(.vertical, 4)
              .background(Capsule().fill(t.blueSoft))
            }
            .padding(.horizontal, 3)

            AppCard(theme: t) {
              HStack(alignment: .center, spacing: 4) {
                RouteNodeView(theme: t, symbol: "iphone", title: "社区门禁", detail: "快捷触发")
                Image(systemName: "arrow.right")
                  .font(.system(size: 11, weight: .semibold))
                  .foregroundStyle(t.muted)
                  .padding(.bottom, 16)
                RouteNodeView(theme: t, symbol: "wifi", title: "近场热备", detail: "等待 8 分钟")
                Image(systemName: "arrow.right")
                  .font(.system(size: 11, weight: .semibold))
                  .foregroundStyle(t.muted)
                  .padding(.bottom, 16)
                RouteNodeView(theme: t, symbol: "lock.open", title: "示例房门", detail: "-66 dBm")
              }
            }
          }

          // Parameters section
          VStack(alignment: .leading, spacing: 7) {
            Text("联动参数")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 3)

            AppCard(theme: t, padding: EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14)) {
              VStack(spacing: 0) {
                paramRow(icon: "clock", label: "联动待命时长", value: "8 分钟", valueColor: t.text)
                Divider().overlay(t.divider)
                paramRow(icon: "waveform.path", label: "门前触发信号", value: "-66 dBm", valueColor: t.blueText)
                Divider().overlay(t.divider)
                paramRow(icon: "link", label: "默认联动门禁", value: "示例单元门 - 大门 ›", valueColor: t.text)
                Divider().overlay(t.divider)
                paramRow(icon: "moon", label: "后台状态", value: "已休眠 · 0 扫描", valueColor: t.green)
              }
            }
          }
        }
        .padding(.horizontal, 14)

        Spacer()

        BottomFloatingTabBar(theme: t, activeIndex: 0)
      }
    }
  }

  private func paramRow(icon: String, label: String, value: String, valueColor: Color) -> some View {
    HStack {
      Image(systemName: icon)
        .font(.system(size: 13))
        .foregroundStyle(t.blueText)
        .frame(width: 18)
      Text(label)
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(t.sub)
      Spacer()
      Text(value)
        .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundStyle(valueColor)
    }
    .frame(height: 40)
  }
}

// MARK: - 2. Return Home Pipeline (02_return_home_pipeline.png)

struct Screen02ReturnHome: View {
  let icon: NSImage
  private let t = Theme.dark

  var body: some View {
    MarketingPosterShell(
      iconImage: icon,
      badgeText: "适配操作按钮 & 实时活动",
      badgeTint: Color(hex: 0x67E8A5),
      badgeBg: Color(hex: 0x0B2922, alpha: 0.88),
      badgeBorder: Color(hex: 0x30D158, alpha: 0.35),
      headline: "主动启动归家待命",
      subtitle: "锁屏与灵动岛查看剩余时间 · 靠近感应开锁或随时结束待命",
      isLightPoster: false,
      bgTop: Color(hex: 0x092622),
      bgMid: Color(hex: 0x061318),
      bgBottom: Color(hex: 0x020508),
      glowColor: Color(hex: 0x30D158, alpha: 0.22),
      activeLiveIsland: true
    ) {
      VStack(spacing: 0) {
        // Nav Row
        ZStack {
          Text("示例房源 · A栋")
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(t.sub)
          HStack(spacing: 8) {
            Spacer()
            CircleTopButton(theme: t, symbol: "stop.fill", tint: t.amber)
            CircleTopButton(theme: t, symbol: "gearshape")
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)

        // Title Row
        HStack(alignment: .firstTextBaseline) {
          Text("门锁")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("归家感应待命中")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(t.amber)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)

        VStack(spacing: 12) {
          // Lock Standby Card
          AppCard(theme: t, padding: EdgeInsets(top: 15, leading: 16, bottom: 15, trailing: 16)) {
            HStack(spacing: 12) {
              Circle()
                .fill(t.amber)
                .frame(width: 8.5, height: 8.5)
                .shadow(color: t.amber.opacity(0.65), radius: 5)

              VStack(alignment: .leading, spacing: 6) {
                Text("示例房门锁")
                  .font(.system(size: 18, weight: .bold))
                  .foregroundStyle(t.text)
                HStack(spacing: 7) {
                  PillBadge(text: "-68 dBm", fg: t.amber, bg: t.amberSoft)
                  Text("靠近自动尝试开锁")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(t.amber)
                }
                Text("已识别绑定门锁 · 也可点击右侧直接开锁")
                  .font(.system(size: 11))
                  .foregroundStyle(t.muted)
              }

              Spacer(minLength: 4)

              RingProgress(
                size: 64,
                strokeWidth: 4.0,
                progress: 0.78,
                color: t.amber,
                trackColor: Color.white.opacity(0.1)
              ) {
                VStack(spacing: 2) {
                  Image(systemName: "lock.open")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                  Text("直接开")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(t.amber)
                }
              }
            }
          }

          // Active Return Home Pipeline
          VStack(spacing: 7) {
            HStack {
              Text("归家联动 · 运行中")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(t.sub)
              Spacer()
              HStack(spacing: 4) {
                Image(systemName: "stop.fill")
                  .font(.system(size: 8.5))
                Text("结束待命")
                  .font(.system(size: 11, weight: .semibold))
              }
              .foregroundStyle(t.amber)
              .padding(.horizontal, 9)
              .padding(.vertical, 4)
              .background(Capsule().fill(t.amberSoft))
            }
            .padding(.horizontal, 3)

            AppCard(theme: t) {
              VStack(spacing: 12) {
                HStack(alignment: .center, spacing: 4) {
                  RouteNodeView(
                    theme: t,
                    symbol: "checkmark",
                    title: "门禁已开",
                    detail: "联动触发",
                    mode: .doneGreen
                  )
                  Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(t.blueText)
                    .padding(.bottom, 16)
                  RouteNodeView(
                    theme: t,
                    symbol: "wifi",
                    title: "近场热备",
                    detail: "-68 dBm",
                    mode: .activeBlue
                  )
                  Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(t.blueText)
                    .padding(.bottom, 16)
                  RouteNodeView(
                    theme: t,
                    symbol: "lock.open",
                    title: "示例房门",
                    detail: "≥ -66 开锁",
                    mode: .idle
                  )
                }

                Divider().overlay(t.divider)

                HStack(alignment: .center) {
                  VStack(alignment: .leading, spacing: 3) {
                    Text("归家待命倒计时（超时自动休眠）")
                      .font(.system(size: 10.5))
                      .foregroundStyle(t.sub)
                      .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                      Text("06:42")
                        .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                      Text("/ 08:00")
                        .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(t.muted)
                    }
                  }
                  Spacer()
                  HStack(spacing: 5) {
                    Image(systemName: "stop.fill")
                      .font(.system(size: 9.5))
                    Text("结束待命 / 立即休眠")
                      .font(.system(size: 11, weight: .semibold))
                  }
                  .foregroundStyle(t.amber)
                  .padding(.horizontal, 11)
                  .padding(.vertical, 7)
                  .background(
                    Capsule(style: .continuous)
                      .fill(t.amberSoft)
                  )
                  .overlay(
                    Capsule(style: .continuous)
                      .stroke(t.amber.opacity(0.35), lineWidth: 1)
                  )
                }

                GeometryReader { geo in
                  ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule()
                      .fill(
                        LinearGradient(
                          colors: [t.blue, t.green],
                          startPoint: .leading,
                          endPoint: .trailing
                        )
                      )
                      .frame(width: geo.size.width * 0.84)
                  }
                }
                .frame(height: 4.5)
              }
            }
          }

          // Lock Screen Live Activity Sync & Threshold Summary
          AppCard(theme: t, padding: EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14)) {
            VStack(spacing: 0) {
              HStack {
                Image(systemName: "platter.filled.top.iphone")
                  .font(.system(size: 13))
                  .foregroundStyle(t.green)
                  .frame(width: 18)
                Text("锁屏与灵动岛实时活动")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("同步倒计时 · 可随时结束")
                  .font(.system(size: 12, weight: .semibold))
                  .foregroundStyle(t.green)
              }
              .frame(height: 40)

              Divider().overlay(t.divider)

              HStack {
                Image(systemName: "link")
                  .font(.system(size: 13))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("默认联动门禁")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("示例单元门 - 大门 ›")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
              }
              .frame(height: 40)

              Divider().overlay(t.divider)

              HStack {
                Image(systemName: "shield")
                  .font(.system(size: 13))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("当前信号 / 触发阈值")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("-68 / -66 dBm")
                  .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                  .foregroundStyle(t.amber)
              }
              .frame(height: 40)
            }
          }
        }
        .padding(.horizontal, 14)

        Spacer()

        BottomFloatingTabBar(theme: t, activeIndex: 0)
      }
    }
  }
}

// MARK: - 3. Community Gates (03_community_gates.png)

struct Screen03CommunityGates: View {
  let icon: NSImage
  private let t = Theme.dark

  var body: some View {
    MarketingPosterShell(
      iconImage: icon,
      badgeText: "远程与蓝牙双方式门禁",
      badgeTint: Color(hex: 0x82C4FF),
      badgeBg: Color(hex: 0x0E2240, alpha: 0.88),
      badgeBorder: Color(hex: 0x389BFF, alpha: 0.35),
      headline: "社区公区门禁 一屏管理",
      subtitle: "查看已授权出入口与开门方式 · 支持指定默认联动门禁",
      isLightPoster: false,
      bgTop: Color(hex: 0x091B38),
      bgMid: Color(hex: 0x050E20),
      bgBottom: Color(hex: 0x020409),
      glowColor: Color(hex: 0x0A84FF, alpha: 0.22),
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        ZStack {
          Text("社区公区门禁")
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "arrow.clockwise")
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)

        HStack(alignment: .firstTextBaseline) {
          Text("公区")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("3 处示例门禁")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(t.sub)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)

        VStack(spacing: 10) {
          // Segmented Filter
          HStack(spacing: 4) {
            segmentPill("全部门禁", active: true)
            segmentPill("远程支持", active: false)
            segmentPill("仅蓝牙", active: false)
          }
          .padding(3.5)
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(t.card)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .stroke(t.border, lineWidth: 1)
          )

          // Auto-link toggle card
          AppCard(theme: t, padding: EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)) {
            HStack {
              Image(systemName: "bolt.fill")
                .font(.system(size: 12.5))
                .foregroundStyle(t.blueText)
              Text("开启默认门禁后联动启动归家待命")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(t.text)
              Spacer()
              ZStack(alignment: .trailing) {
                Capsule().fill(t.blue).frame(width: 40, height: 23)
                Circle().fill(Color.white).frame(width: 19, height: 19).padding(.trailing, 2)
              }
            }
          }

          // Gate 1 (zero MAC address!)
          gateCard(
            dotColor: t.green,
            name: "示例单元门 - 1层大堂",
            sub: "示例房源 · A栋首层出入口 · 远程与蓝牙双方式",
            badgeText: "默认联动门禁",
            badgePrimary: true,
            dualMode: true
          )

          // Gate 2 (zero MAC address!)
          gateCard(
            dotColor: t.green,
            name: "示例社区南门 - 人行通道",
            sub: "示例房源 · 园区南侧出入口 · 远程与蓝牙双方式",
            badgeText: "设为默认",
            badgePrimary: false,
            dualMode: true
          )

          // Gate 3 (zero MAC address!)
          gateCard(
            dotColor: t.blue,
            name: "示例地下车库电梯厅门禁",
            sub: "示例房源 · A栋B1层 · 仅蓝牙近场开门",
            badgeText: nil,
            badgePrimary: false,
            dualMode: false
          )
        }
        .padding(.horizontal, 14)

        Spacer()

        BottomFloatingTabBar(theme: t, activeIndex: 1)
      }
    }
  }

  private func segmentPill(_ title: String, active: Bool) -> some View {
    Text(title)
      .font(.system(size: 11.5, weight: .semibold))
      .foregroundStyle(active ? t.text : t.sub)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 6.5)
      .background(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .fill(active ? Color(hex: 0x2B2B31) : .clear)
      )
  }

  private func gateCard(
    dotColor: Color,
    name: String,
    sub: String,
    badgeText: String?,
    badgePrimary: Bool,
    dualMode: Bool
  ) -> some View {
    AppCard(theme: t, padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)) {
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Circle()
            .fill(dotColor)
            .frame(width: 7.5, height: 7.5)
          Text(name)
            .font(.system(size: 14.5, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          if let badgeText {
            PillBadge(
              text: badgeText,
              fg: badgePrimary ? t.blueText : t.sub,
              bg: badgePrimary ? t.blueSoft : t.cardElev
            )
          }
        }

        Text(sub)
          .font(.system(size: 11))
          .foregroundStyle(t.sub)

        if dualMode {
          HStack(spacing: 9) {
            Text("远程开门")
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(t.blueText)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
              .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .fill(t.blueSoft)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .stroke(t.blue.opacity(0.28), lineWidth: 1)
              )

            Text("蓝牙开门")
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(t.text)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 8)
              .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .fill(t.cardElev)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .stroke(t.border, lineWidth: 1)
              )
          }
        } else {
          Text("蓝牙近场开门")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(t.text)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(t.cardElev)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(t.border, lineWidth: 1)
            )
        }
      }
    }
  }
}

// MARK: - 4. Utility Meters (04_utility_meters.png)

struct Screen04UtilityMeters: View {
  let icon: NSImage
  private let t = Theme.dark

  private let dailyBars: [(String, CGFloat)] = [
    ("12/02", 0.52),
    ("12/03", 0.68),
    ("12/04", 0.46),
    ("12/05", 0.75),
    ("12/06", 0.88),
    ("12/07", 0.64),
    ("12/08", 0.72),
  ]

  var body: some View {
    MarketingPosterShell(
      iconImage: icon,
      badgeText: "水电抄表读数与每日明细",
      badgeTint: Color(hex: 0xFFC86B),
      badgeBg: Color(hex: 0x2B2010, alpha: 0.88),
      badgeBorder: Color(hex: 0xFF9F0A, alpha: 0.35),
      headline: "水电读数与每日用量",
      subtitle: "查看已接入房源最近一次抄表读数与每日用量记录",
      isLightPoster: false,
      bgTop: Color(hex: 0x261B0D),
      bgMid: Color(hex: 0x101016),
      bgBottom: Color(hex: 0x020408),
      glowColor: Color(hex: 0xFF9F0A, alpha: 0.20),
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        ZStack {
          Text("表计读数与用量明细")
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "arrow.clockwise")
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)

        HStack(alignment: .firstTextBaseline) {
          Text("水电")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          PillBadge(text: "示例房源 · 已接入表计", fg: t.sub, bg: t.cardElev)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)

        VStack(spacing: 12) {
          // Smart Electric Meter Card
          meterCard(
            symbol: "bolt.fill",
            tint: t.amber,
            title: "房间智能电表",
            unitRate: "¥0.70 / kWh · 每日明细 ›",
            progress: 0.65,
            pctText: "电表",
            reading: "1260.40",
            unit: "kWh",
            subText: "本期累计 38.20 度（示例数据）",
            rightValue: "4.82 度",
            rightLabel: "最近一日用电"
          )

          // Smart Water Meter Card
          meterCard(
            symbol: "drop.fill",
            tint: t.blueText,
            title: "房间智能水表",
            unitRate: "¥4.85 / 吨 · 每日明细 ›",
            progress: 0.35,
            pctText: "水表",
            reading: "82.50",
            unit: "吨",
            subText: "本期累计 3.10 吨（示例数据）",
            rightValue: "0.36 吨",
            rightLabel: "最近一日用水"
          )

          // Daily Usage Trend & Latest Sync Card
          VStack(alignment: .leading, spacing: 7) {
            Text("近期每日用量与抄表时间")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 3)

            AppCard(theme: t, padding: EdgeInsets(top: 13, leading: 14, bottom: 11, trailing: 14)) {
              VStack(spacing: 11) {
                HStack {
                  Text("近 7 日每日用电明细")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.text)
                  Spacer()
                  Text("日均 5.46 kWh")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.amber)
                }

                HStack(alignment: .bottom, spacing: 10) {
                  ForEach(0..<dailyBars.count, id: \.self) { i in
                    let item = dailyBars[i]
                    let highlight = i == dailyBars.count - 1
                    VStack(spacing: 5) {
                      ZStack(alignment: .bottom) {
                        Capsule()
                          .fill(Color.white.opacity(0.06))
                          .frame(width: 16, height: 52)
                        Capsule()
                          .fill(highlight ? t.amber : t.amber.opacity(0.55))
                          .frame(width: 16, height: 52 * item.1)
                      }
                      Text(item.0)
                        .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(highlight ? t.text : t.muted)
                    }
                    .frame(maxWidth: .infinity)
                  }
                }

                Divider().overlay(t.divider)

                HStack {
                  Image(systemName: "clock")
                    .font(.system(size: 12.5))
                    .foregroundStyle(t.blueText)
                  Text("最近一次网关抄表")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Circle()
                    .fill(t.green)
                    .frame(width: 6.5, height: 6.5)
                  Text("示例表计在线 · 12-08 12:00")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                }
              }
            }
          }
        }
        .padding(.horizontal, 14)

        Spacer()

        BottomFloatingTabBar(theme: t, activeIndex: 2)
      }
    }
  }

  private func meterCard(
    symbol: String,
    tint: Color,
    title: String,
    unitRate: String,
    progress: CGFloat,
    pctText: String,
    reading: String,
    unit: String,
    subText: String,
    rightValue: String,
    rightLabel: String
  ) -> some View {
    AppCard(theme: t, padding: EdgeInsets(top: 13, leading: 15, bottom: 14, trailing: 15)) {
      VStack(spacing: 11) {
        HStack {
          Image(systemName: symbol)
            .font(.system(size: 13))
            .foregroundStyle(tint)
          Text(title)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text(unitRate)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(t.sub)
        }

        Divider().overlay(t.divider)

        HStack(spacing: 13) {
          RingProgress(
            size: 52,
            strokeWidth: 4.0,
            progress: progress,
            color: tint,
            trackColor: Color.white.opacity(0.1)
          ) {
            Text(pctText)
              .font(.system(size: 10.5, weight: .bold))
              .foregroundStyle(tint)
          }

          VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
              Text(reading)
                .font(.system(size: 21, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
              Text(unit)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(t.sub)
            }
            Text(subText)
              .font(.system(size: 11))
              .foregroundStyle(t.sub)
          }

          Spacer(minLength: 4)

          VStack(alignment: .trailing, spacing: 4) {
            Text(rightValue)
              .font(.system(size: 15.5, weight: .bold, design: .rounded).monospacedDigit())
              .foregroundStyle(tint)
            Text(rightLabel)
              .font(.system(size: 10.5))
              .foregroundStyle(t.sub)
          }
        }
      }
    }
  }
}

// MARK: - 5. Light Theme & Local Data Management (05_light_theme_privacy.png)

struct Screen05LightPrivacy: View {
  let icon: NSImage
  private let t = Theme.light

  var body: some View {
    MarketingPosterShell(
      iconImage: icon,
      badgeText: "深浅双色外观 · 本机沙盒存储",
      badgeTint: Color(hex: 0x005EC4),
      badgeBg: Color(hex: 0xDCEBFF),
      badgeBorder: Color(hex: 0x007AFF, alpha: 0.24),
      headline: "深浅外观切换 本机数据管理",
      subtitle: "凭证保存在本机沙盒 · 支持地点隐私隐藏与一键清除本地数据",
      isLightPoster: true,
      bgTop: Color(hex: 0xEAF2FF),
      bgMid: Color(hex: 0xF5F7FB),
      bgBottom: Color(hex: 0xE7ECF5),
      glowColor: Color(hex: 0x007AFF, alpha: 0.10),
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        // Navigation Header
        ZStack {
          Text("设置与通行凭证")
            .font(.system(size: 15.5, weight: .bold))
            .foregroundStyle(t.text)
          HStack {
            CircleTopButton(theme: t, symbol: "chevron.left")
            Spacer()
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)

        VStack(alignment: .leading, spacing: 11) {
          // Appearance Section
          sectionHeader("界面外观")

          HStack(spacing: 4) {
            lightSegment("深色", active: false)
            lightSegment("浅色", active: true)
            lightSegment("跟随系统", active: false)
          }
          .padding(3.5)
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(Color(hex: 0xE5E7EE))
          )

          // Location Privacy Toggle Card (ON state!)
          AppCard(theme: t, padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)) {
            HStack(spacing: 10) {
              VStack(alignment: .leading, spacing: 3) {
                Text("隐藏敏感位置信息")
                  .font(.system(size: 14, weight: .bold))
                  .foregroundStyle(t.text)
                Text("把住址、房号和门禁名称替换为通用称呼。")
                  .font(.system(size: 11.5))
                  .foregroundStyle(t.sub)
              }
              Spacer()
              ZStack(alignment: .trailing) {
                Capsule().fill(t.blue).frame(width: 44, height: 25)
                Circle()
                  .fill(Color.white)
                  .frame(width: 21, height: 21)
                  .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                  .padding(.trailing, 2)
              }
            }
          }

          // Bound Demo Residence Section (zero MAC address!)
          HStack(spacing: 7) {
            sectionHeader("当前已绑定房源")
            PillBadge(text: "示例演示模式", fg: t.amber, bg: t.amberSoft)
          }
          .padding(.top, 2)

          AppCard(theme: t, padding: EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14)) {
            VStack(spacing: 0) {
              HStack {
                Image(systemName: "house")
                  .font(.system(size: 13.5))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("当前房源")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("示例房源（已隐藏具体位置）")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
              }
              .frame(height: 41)

              Divider().overlay(t.divider)

              HStack {
                Image(systemName: "doc.text")
                  .font(.system(size: 13.5))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("房间标识")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("已隐藏")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
              }
              .frame(height: 41)

              Divider().overlay(t.divider)

              HStack {
                Image(systemName: "checkmark.circle")
                  .font(.system(size: 13.5))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("门锁状态")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                PillBadge(text: "示例设备", fg: t.green, bg: t.greenSoft)
                Text("配对缓存就绪")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
                  .padding(.leading, 5)
              }
              .frame(height: 41)
            }
          }

          // Help & Privacy Compliance Card
          sectionHeader("帮助与隐私")
            .padding(.top, 2)

          AppCard(theme: t, padding: EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14)) {
            VStack(spacing: 0) {
              supportRow(
                symbol: "questionmark.circle",
                title: "技术支持与常见问题",
                trailing: "适用房源与FAQ",
                external: true,
                tint: nil
              )
              Divider().overlay(t.divider)
              supportRow(
                symbol: "hand.raised",
                title: "隐私政策",
                trailing: "本机沙盒 · 直连说明",
                external: false,
                tint: nil
              )
              Divider().overlay(t.divider)
              supportRow(
                symbol: "doc.plaintext",
                title: "用户协议",
                trailing: "独立工具声明",
                external: false,
                tint: nil
              )
              Divider().overlay(t.divider)
              supportRow(
                symbol: "trash.circle",
                title: "清除全部本地数据",
                trailing: nil,
                external: false,
                tint: t.red
              )
            }
          }

          Text("乐寓钥匙（LeYu Key） v1.0.2")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(t.muted)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
        }
        .padding(.horizontal, 14)

        Spacer()
      }
    }
  }

  private func sectionHeader(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(t.sub)
      .padding(.horizontal, 3)
  }

  private func lightSegment(_ title: String, active: Bool) -> some View {
    Text(title)
      .font(.system(size: 12, weight: .semibold))
      .foregroundStyle(active ? t.text : t.sub)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 6.5)
      .background(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .fill(active ? Color.white : .clear)
          .shadow(color: active ? .black.opacity(0.06) : .clear, radius: 3, y: 1)
      )
  }

  private func supportRow(
    symbol: String,
    title: String,
    trailing: String?,
    external: Bool,
    tint: Color?
  ) -> some View {
    HStack(spacing: 9) {
      Image(systemName: symbol)
        .font(.system(size: 14))
        .foregroundStyle(tint ?? t.blueText)
        .frame(width: 18)
      Text(title)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(tint ?? t.text)
      Spacer()
      if let trailing {
        Text(trailing)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(t.muted)
      }
      Image(systemName: external ? "arrow.up.right" : "chevron.right")
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(t.muted)
    }
    .frame(height: 41)
  }
}

// MARK: - Full-Bleed Canvas Wrapper for Any Target Resolution

struct ScaledPosterCanvas<Content: View>: View {
  let targetWidth: Int
  let targetHeight: Int
  let bgTop: Color
  let bgMid: Color
  let bgBottom: Color
  let glowColor: Color
  @ViewBuilder let content: () -> Content

  var body: some View {
    let w = CGFloat(targetWidth)
    let h = CGFloat(targetHeight)
    let s = min(w / 440.0, h / 956.0)

    ZStack(alignment: .bottom) {
      LinearGradient(
        colors: [bgTop, bgMid, bgBottom],
        startPoint: .top,
        endPoint: .bottom
      )

      RadialGradient(
        colors: [glowColor, .clear],
        center: UnitPoint(x: 0.5, y: 0.16),
        startRadius: 10,
        endRadius: w * 0.65
      )

      content()
        .frame(width: 440, height: 956)
        .scaleEffect(s, anchor: .bottom)
    }
    .frame(width: w, height: h)
    .clipped()
  }
}

// MARK: - Main Renderer Entry

struct PosterSpec {
  let filename: String
  let bgTop: Color
  let bgMid: Color
  let bgBottom: Color
  let glowColor: Color
  let makeView: (NSImage) -> AnyView
}

@MainActor
func renderOpaquePNG<V: View>(
  view: V,
  width: Int,
  height: Int,
  outputURL: URL
) throws {
  let renderer = ImageRenderer(content: view)
  renderer.scale = 1.0
  renderer.isOpaque = true

  guard let cgImage = renderer.cgImage else {
    throw NSError(domain: "ScreenshotRenderer", code: 1, userInfo: [
      NSLocalizedDescriptionKey: "Failed to render CGImage for \(outputURL.path)"
    ])
  }

  guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
        let ctx = CGContext(
          data: nil,
          width: width,
          height: height,
          bitsPerComponent: 8,
          bytesPerRow: width * 4,
          space: colorSpace,
          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
    throw NSError(domain: "ScreenshotRenderer", code: 2, userInfo: [
      NSLocalizedDescriptionKey: "Failed to create RGB CGContext"
    ])
  }

  ctx.interpolationQuality = .high
  ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

  guard let rgbImage = ctx.makeImage() else {
    throw NSError(domain: "ScreenshotRenderer", code: 3, userInfo: [
      NSLocalizedDescriptionKey: "Failed to extract RGB CGImage"
    ])
  }

  let bitmapRep = NSBitmapImageRep(cgImage: rgbImage)
  bitmapRep.size = NSSize(width: width, height: height)
  guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
    throw NSError(domain: "ScreenshotRenderer", code: 4, userInfo: [
      NSLocalizedDescriptionKey: "Failed to encode PNG"
    ])
  }

  try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
  )
  try pngData.write(to: outputURL)
}

@MainActor
func run() throws {
  let args = CommandLine.arguments
  guard args.count >= 3 else {
    fputs("Usage: swift render_screenshots.swift <icon_path> <repo_root>\n", stderr)
    exit(1)
  }

  let iconPath = args[1]
  let repoRoot = URL(fileURLWithPath: args[2], isDirectory: true)

  guard let iconImage = NSImage(contentsOfFile: iconPath) else {
    fputs("Failed to load AppIcon at \(iconPath)\n", stderr)
    exit(1)
  }

  let specs: [PosterSpec] = [
    PosterSpec(
      filename: "01_hero_unlock.png",
      bgTop: Color(hex: 0x071933),
      bgMid: Color(hex: 0x050E1D),
      bgBottom: Color(hex: 0x02050B),
      glowColor: Color(hex: 0x0A84FF, alpha: 0.25),
      makeView: { AnyView(Screen01HeroUnlock(icon: $0)) }
    ),
    PosterSpec(
      filename: "02_return_home_pipeline.png",
      bgTop: Color(hex: 0x092622),
      bgMid: Color(hex: 0x061318),
      bgBottom: Color(hex: 0x020508),
      glowColor: Color(hex: 0x30D158, alpha: 0.22),
      makeView: { AnyView(Screen02ReturnHome(icon: $0)) }
    ),
    PosterSpec(
      filename: "03_community_gates.png",
      bgTop: Color(hex: 0x091B38),
      bgMid: Color(hex: 0x050E20),
      bgBottom: Color(hex: 0x020409),
      glowColor: Color(hex: 0x0A84FF, alpha: 0.22),
      makeView: { AnyView(Screen03CommunityGates(icon: $0)) }
    ),
    PosterSpec(
      filename: "04_utility_meters.png",
      bgTop: Color(hex: 0x261B0D),
      bgMid: Color(hex: 0x101016),
      bgBottom: Color(hex: 0x020408),
      glowColor: Color(hex: 0xFF9F0A, alpha: 0.20),
      makeView: { AnyView(Screen04UtilityMeters(icon: $0)) }
    ),
    PosterSpec(
      filename: "05_light_theme_privacy.png",
      bgTop: Color(hex: 0xEAF2FF),
      bgMid: Color(hex: 0xF5F7FB),
      bgBottom: Color(hex: 0xE7ECF5),
      glowColor: Color(hex: 0x007AFF, alpha: 0.10),
      makeView: { AnyView(Screen05LightPrivacy(icon: $0)) }
    ),
  ]

  let targets: [(String, Int, Int)] = [
    ("store_assets/appstore/iphone_6.9_1320x2868", 1320, 2868),
    ("store_assets/appstore/iphone_6.5_1242x2688", 1242, 2688),
    ("store_assets/appstore/iphone_6.3_1206x2622", 1206, 2622),
    ("screenshots", 660, 1434),
  ]

  for (relDir, w, h) in targets {
    let dirURL = repoRoot.appendingPathComponent(relDir, isDirectory: true)
    for spec in specs {
      let canvas = ScaledPosterCanvas(
        targetWidth: w,
        targetHeight: h,
        bgTop: spec.bgTop,
        bgMid: spec.bgMid,
        bgBottom: spec.bgBottom,
        glowColor: spec.glowColor
      ) {
        spec.makeView(iconImage)
      }
      let outURL = dirURL.appendingPathComponent(spec.filename)
      try renderOpaquePNG(view: canvas, width: w, height: h, outputURL: outURL)
      print("Rendered \(relDir)/\(spec.filename) (\(w)x\(h))")
    }
  }
}

try MainActor.assumeIsolated {
  try run()
}
