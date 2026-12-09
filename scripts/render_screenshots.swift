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

// MARK: - Theme Palette (strictly aligned with lib/core/theme.dart NsPalette)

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
  let ringTrack: Color
  let tabBar: Color
  let tabActive: Color

  static let dark = Theme(
    isDark: true,
    screenBg: Color(hex: 0x000000),
    card: Color(hex: 0x17171A),
    cardElev: Color(hex: 0x222227),
    border: Color.white.opacity(0.075),
    divider: Color.white.opacity(0.065),
    text: Color(hex: 0xF5F5F7),
    sub: Color(hex: 0x98989F),
    muted: Color(hex: 0x636369),
    blue: Color(hex: 0x0A84FF),
    blueText: Color(hex: 0x389BFF),
    blueSoft: Color(hex: 0x0A84FF, alpha: 0.16),
    nodeIdle: Color(hex: 0x132538),
    green: Color(hex: 0x30D158),
    greenSoft: Color(hex: 0x30D158, alpha: 0.15),
    amber: Color(hex: 0xFF9F0A),
    amberSoft: Color(hex: 0xFF9F0A, alpha: 0.16),
    red: Color(hex: 0xFF453A),
    ringTrack: Color.white.opacity(0.09),
    tabBar: Color(hex: 0x1A1A1E, alpha: 0.92),
    tabActive: Color.white.opacity(0.10)
  )

  static let light = Theme(
    isDark: false,
    screenBg: Color(hex: 0xF3F4F7),
    card: Color(hex: 0xFFFFFF),
    cardElev: Color(hex: 0xEFEFF4),
    border: Color.black.opacity(0.065),
    divider: Color(hex: 0x3C3C43, alpha: 0.08),
    text: Color(hex: 0x111114),
    sub: Color(hex: 0x6C6C74),
    muted: Color(hex: 0x9898A0),
    blue: Color(hex: 0x007AFF),
    blueText: Color(hex: 0x0066DC),
    blueSoft: Color(hex: 0x007AFF, alpha: 0.11),
    nodeIdle: Color(hex: 0x007AFF, alpha: 0.10),
    green: Color(hex: 0x248A3D),
    greenSoft: Color(hex: 0x34C759, alpha: 0.14),
    amber: Color(hex: 0xC96A00),
    amberSoft: Color(hex: 0xFF9500, alpha: 0.14),
    red: Color(hex: 0xD70015),
    ringTrack: Color.black.opacity(0.08),
    tabBar: Color.white.opacity(0.92),
    tabActive: Color(hex: 0x007AFF, alpha: 0.10)
  )
}

// MARK: - Shared UI Primitives (matching NsCard, NsBadge, NsRingGauge, NsCompactStepper)

struct AppCard<Content: View>: View {
  let theme: Theme
  var padding: EdgeInsets = EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)
  @ViewBuilder let content: () -> Content

  var body: some View {
    content()
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 18, style: .continuous)
          .fill(theme.card)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 18, style: .continuous)
          .stroke(theme.border, lineWidth: 1)
      )
      .shadow(
        color: theme.isDark ? .clear : Color.black.opacity(0.03),
        radius: 10,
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
      .padding(.vertical, 2.5)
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
        .fill(theme.isDark ? Color(hex: 0x18181C) : Color.white)
        .overlay(Circle().stroke(theme.border, lineWidth: 1))
      Image(systemName: symbol)
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(tint ?? theme.blueText)
    }
    .frame(width: 34, height: 34)
  }
}

struct CompactStepperVisual: View {
  let theme: Theme

  var body: some View {
    HStack(spacing: 0) {
      Image(systemName: "minus")
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(theme.blueText)
        .frame(width: 34, height: 28)
      Rectangle()
        .fill(theme.divider)
        .frame(width: 1, height: 13)
      Image(systemName: "plus")
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(theme.blueText)
        .frame(width: 34, height: 28)
    }
    .background(
      RoundedRectangle(cornerRadius: 8.5, style: .continuous)
        .fill(theme.cardElev)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 8.5, style: .continuous)
        .stroke(theme.border, lineWidth: 1)
    )
  }
}

struct SignalSliderVisual: View {
  let theme: Theme
  var fraction: CGFloat = 0.50 // -66 dBm inside [-78, -54]

  var body: some View {
    GeometryReader { geo in
      let w = max(20, geo.size.width)
      let thumbX = w * fraction
      ZStack(alignment: .leading) {
        Capsule()
          .fill(theme.ringTrack)
          .frame(height: 3.5)
        Capsule()
          .fill(theme.blue)
          .frame(width: thumbX, height: 3.5)
        Circle()
          .fill(Color.white)
          .frame(width: 12, height: 12)
          .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
          .offset(x: max(0, thumbX - 6))
      }
      .frame(maxHeight: .infinity)
    }
    .frame(width: 98, height: 18)
  }
}

struct BluetoothGlyph: View {
  let color: Color
  var size: CGFloat = 13

  var body: some View {
    Canvas { ctx, sz in
      let w = sz.width
      let h = sz.height
      let cx = w * 0.5
      var path = Path()
      path.move(to: CGPoint(x: cx - w * 0.24, y: h * 0.27))
      path.addLine(to: CGPoint(x: cx + w * 0.24, y: h * 0.73))
      path.addLine(to: CGPoint(x: cx, y: h * 0.92))
      path.addLine(to: CGPoint(x: cx, y: h * 0.08))
      path.addLine(to: CGPoint(x: cx + w * 0.24, y: h * 0.27))
      path.addLine(to: CGPoint(x: cx - w * 0.24, y: h * 0.73))
      ctx.stroke(
        path,
        with: .color(color),
        style: StrokeStyle(lineWidth: max(1.25, size * 0.11), lineCap: .round, lineJoin: .round)
      )
    }
    .frame(width: size, height: size)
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
        // v1.0.2 LockLiveActivityWidget.swift 三段式紧凑灵动岛：左侧状态图标 + 中间倒计时 + 右侧圆环进度
        HStack(spacing: 10) {
          Image(systemName: "door.left.hand.closed")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(Color(hex: 0x30D158))

          Text("6:42")
            .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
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

// Strictly aligned with lib/pages/main_shell.dart (_buildTabItem icons & labels)
struct BottomFloatingTabBar: View {
  let theme: Theme
  let activeIndex: Int

  private let items: [(idle: String, active: String, label: String)] = [
    ("lock", "lock.fill", "门锁"),
    ("square.grid.2x2", "square.grid.2x2.fill", "公区"),
    ("bolt.circle", "bolt.circle.fill", "水电"),
  ]

  var body: some View {
    HStack(spacing: 4) {
      ForEach(0..<items.count, id: \.self) { idx in
        let active = idx == activeIndex
        VStack(spacing: 2.5) {
          Image(systemName: active ? items[idx].active : items[idx].idle)
            .font(.system(size: 15, weight: active ? .semibold : .regular))
          Text(items[idx].label)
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
    .padding(4)
    .background(
      Capsule(style: .continuous)
        .fill(theme.tabBar)
    )
    .overlay(
      Capsule(style: .continuous)
        .stroke(Color.white.opacity(0.11), lineWidth: 1)
    )
    .padding(.horizontal, 16)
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
  let activeLiveIsland: Bool
  @ViewBuilder let phoneContent: () -> PhoneContent

  var body: some View {
    let theme = isLightPoster ? Theme.light : Theme.dark
    VStack(spacing: 0) {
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

// Strictly aligned with lib/widgets/auto_unlock_section.dart _RouteNode
struct RouteNodeView: View {
  let theme: Theme
  let symbol: String
  let title: String
  let detail: String
  var active: Bool = false

  var body: some View {
    VStack(spacing: 5) {
      ZStack {
        Circle()
          .fill(active ? theme.blue : theme.nodeIdle)
          .frame(width: 39, height: 39)
        Image(systemName: symbol)
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(active ? .white : theme.blueText)
      }
      Text(title)
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(theme.text)
      Text(detail)
        .font(.system(size: 10, weight: .regular, design: .rounded).monospacedDigit())
        .foregroundStyle(active ? theme.blueText : theme.sub)
    }
    .frame(maxWidth: .infinity)
  }
}

// MARK: - 1. Hero Unlock (01_hero_unlock.png)
// Matches HomePage (_success == true, demo == true) + NsAutoUnlockSection (isIdle == true)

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
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        // HomePage Top Bar
        ZStack {
          Text("示例房源 · A栋")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "gearshape")
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)

        // HomePage Title & Caption Row
        HStack(alignment: .firstTextBaseline) {
          Text("门锁")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("示例房源")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(t.sub)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 9)

        VStack(spacing: 13) {
          // HomePage._buildHeroCard (_success == true, demo == true, MAC masked)
          AppCard(theme: t, padding: EdgeInsets(top: 15, leading: 16, bottom: 15, trailing: 16)) {
            HStack(spacing: 12) {
              Circle()
                .fill(t.green)
                .frame(width: 9, height: 9)
                .shadow(color: t.green.opacity(0.55), radius: 6)

              VStack(alignment: .leading, spacing: 6) {
                Text("示例房门锁")
                  .font(.system(size: 18, weight: .bold))
                  .foregroundStyle(t.text)
                HStack(spacing: 7) {
                  PillBadge(text: "门锁已响应", fg: t.green, bg: t.greenSoft)
                  Text("房门已模拟打开")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(t.green)
                }
                Text("电量 86%")
                  .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                  .foregroundStyle(t.sub)
              }

              Spacer(minLength: 4)

              // NsRingGauge: battery progress 86%, blue ring, green checkmark + "已开门"
              RingProgress(
                size: 64,
                strokeWidth: 3.8,
                progress: 0.86,
                color: t.blue,
                trackColor: t.ringTrack
              ) {
                ZStack {
                  Circle()
                    .fill(t.blue.opacity(0.12))
                    .frame(width: 50, height: 50)
                  VStack(spacing: 2) {
                    Image(systemName: "checkmark")
                      .font(.system(size: 15, weight: .bold))
                      .foregroundStyle(t.green)
                    Text("已开门")
                      .font(.system(size: 10.5, weight: .bold))
                      .foregroundStyle(t.green)
                  }
                }
              }
            }
          }

          // NsAutoUnlockSection (isIdle == true)
          VStack(spacing: 6) {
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
              .padding(.horizontal, 10)
              .padding(.vertical, 4)
              .background(Capsule().fill(t.blueSoft))
            }
            .padding(.horizontal, 4)

            AppCard(theme: t, padding: EdgeInsets(top: 14, leading: 12, bottom: 13, trailing: 12)) {
              HStack(alignment: .center, spacing: 4) {
                RouteNodeView(theme: t, symbol: "iphone", title: "社区门禁", detail: "快捷触发")
                Image(systemName: "arrow.right")
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(t.muted)
                  .padding(.bottom, 16)
                RouteNodeView(theme: t, symbol: "wifi", title: "近场热备", detail: "等待 8 分钟")
                Image(systemName: "arrow.right")
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(t.muted)
                  .padding(.bottom, 16)
                RouteNodeView(theme: t, symbol: "lock.open", title: "示例房门", detail: "-66 dBm")
              }
            }
          }

          // 联动参数 (with real NsCompactStepper & Slider!)
          VStack(alignment: .leading, spacing: 6) {
            Text("联动参数")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 4)

            AppCard(theme: t, padding: EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14)) {
              VStack(spacing: 0) {
                HStack(spacing: 9) {
                  Image(systemName: "clock")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("联动待命时长")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("8 分钟")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                  CompactStepperVisual(theme: t)
                }
                .frame(height: 43)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "waveform.path")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("门前触发信号")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  SignalSliderVisual(theme: t, fraction: 0.50)
                  Text("-66 dBm")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                }
                .frame(height: 43)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "link")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("默认联动门禁")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("归家门禁")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.text)
                  Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(t.muted)
                }
                .frame(height: 43)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "moon")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("后台状态")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("已休眠 · 0 扫描")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.green)
                }
                .frame(height: 43)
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
}

// MARK: - 2. Return Home Pipeline (02_return_home_pipeline.png)
// Matches HomePage + NsAutoUnlockSection (state == 'returningHome', remainingSec == 402 -> 6:42)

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
      activeLiveIsland: true
    ) {
      VStack(spacing: 0) {
        // HomePage Top Bar (single gear button on right, matching real HomePage)
        ZStack {
          Text("示例房源 · A栋")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "gearshape")
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)

        // HomePage Title & Caption Row (active ? '归家感应中')
        HStack(alignment: .firstTextBaseline) {
          Text("门锁")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("归家感应中")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(t.amber)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 9)

        VStack(spacing: 12) {
          // HomePage._buildHeroCard (waiting == true, demo == true)
          AppCard(theme: t, padding: EdgeInsets(top: 15, leading: 16, bottom: 15, trailing: 16)) {
            HStack(spacing: 12) {
              Circle()
                .fill(t.amber)
                .frame(width: 9, height: 9)
                .shadow(color: t.amber.opacity(0.55), radius: 6)

              VStack(alignment: .leading, spacing: 6) {
                Text("示例房门锁")
                  .font(.system(size: 18, weight: .bold))
                  .foregroundStyle(t.text)
                HStack(spacing: 7) {
                  PillBadge(text: "演示模式", fg: t.amber, bg: t.amberSoft)
                  Text("走近房门，尝试开锁")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(t.amber)
                }
                Text("电量 86%")
                  .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                  .foregroundStyle(t.sub)
              }

              Spacer(minLength: 4)

              RingProgress(
                size: 64,
                strokeWidth: 3.8,
                progress: 0.86,
                color: t.blue,
                trackColor: t.ringTrack
              ) {
                ZStack {
                  Circle()
                    .fill(t.blue.opacity(0.12))
                    .frame(width: 50, height: 50)
                  VStack(spacing: 2) {
                    Image(systemName: "lock")
                      .font(.system(size: 15, weight: .semibold))
                      .foregroundStyle(t.text)
                    Text("开锁")
                      .font(.system(size: 10.5, weight: .bold))
                      .foregroundStyle(t.blueText)
                  }
                }
              }
            }
          }

          // NsAutoUnlockSection (waiting == true, showTimer == true)
          VStack(spacing: 6) {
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
              .padding(.horizontal, 10)
              .padding(.vertical, 4)
              .background(Capsule().fill(t.amberSoft))
            }
            .padding(.horizontal, 4)

            AppCard(theme: t, padding: EdgeInsets(top: 14, leading: 12, bottom: 13, trailing: 12)) {
              VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 4) {
                  RouteNodeView(
                    theme: t,
                    symbol: "iphone",
                    title: "社区门禁",
                    detail: "快捷触发",
                    active: false
                  )
                  Image(systemName: "arrow.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(t.blueText)
                    .padding(.bottom, 16)
                  RouteNodeView(
                    theme: t,
                    symbol: "wifi",
                    title: "近场热备",
                    detail: "已收到信号",
                    active: true
                  )
                  Image(systemName: "arrow.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(t.blueText)
                    .padding(.bottom, 16)
                  RouteNodeView(
                    theme: t,
                    symbol: "lock.open",
                    title: "示例房门",
                    detail: "-66 dBm",
                    active: false
                  )
                }

                Divider().overlay(t.divider)

                Text("剩余 6:42")
                  .font(.system(size: 17.5, weight: .bold, design: .monospaced))
                  .foregroundStyle(t.blueText)

                GeometryReader { geo in
                  ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(t.ringTrack)
                    RoundedRectangle(cornerRadius: 2)
                      .fill(t.blue)
                      .frame(width: geo.size.width * 0.84)
                  }
                }
                .frame(height: 4)
              }
            }
          }

          // 联动参数 (waiting == true -> '待命中 · 12 次探测')
          VStack(alignment: .leading, spacing: 6) {
            Text("联动参数")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 4)

            AppCard(theme: t, padding: EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14)) {
              VStack(spacing: 0) {
                HStack(spacing: 9) {
                  Image(systemName: "clock")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("联动待命时长")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("8 分钟")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                  CompactStepperVisual(theme: t)
                }
                .frame(height: 41)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "waveform.path")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("门前触发信号")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  SignalSliderVisual(theme: t, fraction: 0.50)
                  Text("-66 dBm")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                }
                .frame(height: 41)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "link")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("默认联动门禁")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("归家门禁")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.text)
                  Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(t.muted)
                }
                .frame(height: 41)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "shield")
                    .font(.system(size: 13.5))
                    .foregroundStyle(t.blueText)
                    .frame(width: 17)
                  Text("后台状态")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("待命中 · 12 次探测")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.amber)
                }
                .frame(height: 41)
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
}

// MARK: - 3. Community Gates (03_community_gates.png)
// Matches lib/pages/gate_page.dart word-for-word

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
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        ZStack {
          Text("社区门禁")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "arrow.clockwise")
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)

        HStack(alignment: .firstTextBaseline) {
          Text("公区")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("共 3 扇门")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(t.sub)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 9)

        VStack(spacing: 10) {
          // _buildSegBar: ['全部门禁', '可远程开门', '仅蓝牙']
          HStack(spacing: 4) {
            segmentPill("全部门禁", active: true)
            segmentPill("可远程开门", active: false)
            segmentPill("仅蓝牙", active: false)
          }
          .padding(3)
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(t.card)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .stroke(t.border, lineWidth: 1)
          )

          // Auto-link toggle card: '打开归家门禁后，自动等我到房门前'
          AppCard(theme: t, padding: EdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 14)) {
            HStack(spacing: 9) {
              Image(systemName: "bolt.horizontal")
                .font(.system(size: 13))
                .foregroundStyle(t.blueText)
              Text("打开归家门禁后，自动等我到房门前")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(t.text)
              Spacer()
              ZStack(alignment: .trailing) {
                Capsule().fill(t.blue).frame(width: 42, height: 24)
                Circle().fill(Color.white).frame(width: 20, height: 20).padding(.trailing, 2)
              }
            }
          }

          // Gate 1 (fictional residence, zero MAC!)
          gateCard(
            dotColor: t.green,
            name: "首层单元门-大门",
            sub: "示例房源 A栋1层大堂",
            isMainGate: true,
            dualMode: true
          )

          // Gate 2 (fictional residence, zero MAC!)
          gateCard(
            dotColor: t.green,
            name: "园区南门-人行主出入口",
            sub: "示例房源 社区南门",
            isMainGate: false,
            dualMode: true
          )

          // Gate 3 (fictional residence, BLE only -> '请到门前用蓝牙开门' & '靠近开门')
          gateCard(
            dotColor: t.blue,
            name: "负一层车库电梯厅门禁",
            sub: "示例房源 A栋B1层 · 请到门前用蓝牙开门",
            isMainGate: false,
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
          .fill(active ? Color(hex: 0x2B2B30) : .clear)
      )
  }

  private func gateCard(
    dotColor: Color,
    name: String,
    sub: String,
    isMainGate: Bool,
    dualMode: Bool
  ) -> some View {
    AppCard(theme: t, padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)) {
      VStack(alignment: .leading, spacing: 7) {
        HStack {
          Circle()
            .fill(dotColor)
            .frame(width: 8, height: 8)
            .shadow(color: dotColor.opacity(0.5), radius: 4)
          Text(name)
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(t.text)
          Spacer()
          if isMainGate {
            PillBadge(text: "归家门禁", fg: t.blueText, bg: t.blueSoft)
          } else {
            Text("设为归家门禁")
              .font(.system(size: 10.5, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 8)
              .padding(.vertical, 3)
              .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .fill(t.cardElev)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .stroke(t.border, lineWidth: 1)
              )
          }
        }

        Text(sub)
          .font(.system(size: 11))
          .foregroundStyle(t.sub)

        if dualMode {
          HStack(spacing: 9) {
            HStack(spacing: 5) {
              Image(systemName: "wifi")
                .font(.system(size: 11.5, weight: .semibold))
              Text("远程开门")
                .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(t.blueText)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
              RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(t.blueSoft)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(t.blue.opacity(0.30), lineWidth: 1)
            )

            HStack(spacing: 5) {
              BluetoothGlyph(color: t.sub, size: 12)
              Text("蓝牙开门")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(t.text)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
              RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(t.cardElev)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(t.border, lineWidth: 1)
            )
          }
          .padding(.top, 3)
        } else {
          HStack(spacing: 5) {
            BluetoothGlyph(color: t.sub, size: 12)
            Text("靠近开门")
              .font(.system(size: 12.5, weight: .semibold))
              .foregroundStyle(t.text)
          }
          .frame(maxWidth: .infinity)
          .frame(height: 38)
          .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
              .fill(t.cardElev)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
              .stroke(t.border, lineWidth: 1)
          )
          .padding(.top, 3)
        }
      }
    }
  }
}

// MARK: - 4. Utility Meters (04_utility_meters.png)
// Matches lib/pages/meter_page.dart word-for-word

struct Screen04UtilityMeters: View {
  let icon: NSImage
  private let t = Theme.dark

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
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        ZStack {
          Text("家里的水电")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(t.sub)
          HStack {
            Spacer()
            CircleTopButton(theme: t, symbol: "arrow.clockwise")
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)

        HStack(alignment: .firstTextBaseline) {
          Text("水电")
            .font(.system(size: 25, weight: .bold))
            .foregroundStyle(t.text)
          Spacer()
          Text("待缴合计 ¥19.29")
            .font(.system(size: 12.5, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(t.sub)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 10)

        VStack(spacing: 12) {
          // 电表 Card (_buildMetricCard isElec == true, LocationPrivacy serial masked -> '已绑定')
          metricCard(
            isElec: true,
            symbol: "bolt.fill",
            accentText: t.green,
            accentSoft: t.greenSoft,
            title: "电表",
            recordBtn: "用电记录",
            reading: "2258.13",
            unit: "度",
            dueTitle: "电费待缴",
            dueAmount: "¥12.88",
            rateSummary: "¥0.70/度 · 待结算 18.40度"
          )

          // 水表 Card (_buildMetricCard isElec == false, LocationPrivacy serial masked -> '已绑定')
          metricCard(
            isElec: false,
            symbol: "drop.fill",
            accentText: t.blueText,
            accentSoft: t.blueSoft,
            title: "水表",
            recordBtn: "用水记录",
            reading: "46.01",
            unit: "吨",
            dueTitle: "水费待缴",
            dueAmount: "¥6.41",
            rateSummary: "¥5.34/吨 · 待结算 1.20吨"
          )

          // 抄表信息 Card
          VStack(alignment: .leading, spacing: 6) {
            Text("抄表信息")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(t.sub)
              .padding(.horizontal, 4)

            AppCard(theme: t, padding: EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14)) {
              VStack(spacing: 0) {
                HStack(spacing: 9) {
                  Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 14))
                    .foregroundStyle(t.blueText)
                    .frame(width: 18)
                  Text("表具连接")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Circle()
                    .fill(t.green)
                    .frame(width: 6.5, height: 6.5)
                  Text("在线")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(t.green)
                }
                .frame(height: 44)

                Divider().overlay(t.divider)

                HStack(spacing: 9) {
                  Image(systemName: "clock")
                    .font(.system(size: 14))
                    .foregroundStyle(t.blueText)
                    .frame(width: 18)
                  Text("上次抄表")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(t.sub)
                  Spacer()
                  Text("11-30 12:00")
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(t.text)
                }
                .frame(height: 44)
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

  private func metricCard(
    isElec: Bool,
    symbol: String,
    accentText: Color,
    accentSoft: Color,
    title: String,
    recordBtn: String,
    reading: String,
    unit: String,
    dueTitle: String,
    dueAmount: String,
    rateSummary: String
  ) -> some View {
    AppCard(theme: t, padding: EdgeInsets(top: 14, leading: 15, bottom: 13, trailing: 15)) {
      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 8) {
          ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
              .fill(accentSoft)
              .frame(width: 31, height: 31)
            Image(systemName: symbol)
              .font(.system(size: 14, weight: .semibold))
              .foregroundStyle(accentText)
          }

          Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(t.text)

          PillBadge(text: "在线", fg: t.green, bg: t.greenSoft)

          Spacer()

          HStack(spacing: 3) {
            Text(recordBtn)
              .font(.system(size: 11.5, weight: .semibold))
            Image(systemName: "chevron.right")
              .font(.system(size: 9.5, weight: .bold))
          }
          .foregroundStyle(accentText)
          .padding(.horizontal, 9)
          .padding(.vertical, 4)
          .background(Capsule().fill(t.cardElev))
          .overlay(Capsule().stroke(t.border, lineWidth: 1))
        }

        HStack(alignment: .bottom) {
          VStack(alignment: .leading, spacing: 3) {
            Text("当前读数")
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(t.sub)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
              Text(reading)
                .font(.system(size: 23.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(t.text)
              Text(unit)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(t.sub)
            }
          }

          Spacer()

          VStack(alignment: .trailing, spacing: 3) {
            Text(dueTitle)
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(t.sub)
            Text(dueAmount)
              .font(.system(size: 19.5, weight: .bold, design: .rounded).monospacedDigit())
              .foregroundStyle(accentText)
          }
        }

        Divider().overlay(t.divider)

        HStack {
          Text("已绑定")
            .font(.system(size: 11.5))
            .foregroundStyle(t.muted)
          Spacer()
          Text(rateSummary)
            .font(.system(size: 11.5, weight: .medium, design: .rounded).monospacedDigit())
            .foregroundStyle(t.sub)
        }
      }
    }
  }
}

// MARK: - 5. Light Theme & Local Data Management (05_light_theme_privacy.png)
// Matches lib/pages/settings_page.dart (Light theme, hideLocation == true, demoActive == true)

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
      activeLiveIsland: false
    ) {
      VStack(spacing: 0) {
        ZStack {
          Text("设置与通行凭证")
            .font(.system(size: 15.5, weight: .semibold))
            .foregroundStyle(t.text)
          HStack {
            CircleTopButton(theme: t, symbol: "chevron.left")
            Spacer()
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)

        VStack(alignment: .leading, spacing: 10) {
          sectionHeader("界面外观")

          HStack(spacing: 3) {
            lightSegment("深色", active: false)
            lightSegment("浅色", active: true)
            lightSegment("跟随系统", active: false)
          }
          .padding(3)
          .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .fill(Color(hex: 0xE6E7EC))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
              .stroke(t.border, lineWidth: 1)
          )

          // SwitchListTile: '隐藏地点' / '把住址、房号和门禁名称换成通用称呼。'
          AppCard(theme: t, padding: EdgeInsets(top: 11, leading: 14, bottom: 11, trailing: 14)) {
            HStack(spacing: 10) {
              VStack(alignment: .leading, spacing: 3) {
                Text("隐藏地点")
                  .font(.system(size: 14.5, weight: .semibold))
                  .foregroundStyle(t.text)
                Text("把住址、房号和门禁名称换成通用称呼。")
                  .font(.system(size: 12))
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

          // 当前已绑定房源 + 示例演示模式 (hideLocation == true -> '我的家' / '已隐藏' / '模拟设备' + '已隐藏')
          HStack(spacing: 7) {
            sectionHeader("当前已绑定房源")
            PillBadge(text: "示例演示模式", fg: t.amber, bg: t.amberSoft)
          }
          .padding(.top, 2)

          AppCard(theme: t, padding: EdgeInsets(top: 2, leading: 14, bottom: 2, trailing: 14)) {
            VStack(spacing: 0) {
              HStack {
                Image(systemName: "house")
                  .font(.system(size: 14))
                  .foregroundStyle(t.blueText)
                  .frame(width: 18)
                Text("当前房源")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                Text("我的家")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
                Image(systemName: "trash")
                  .font(.system(size: 13))
                  .foregroundStyle(t.muted)
                  .padding(.leading, 8)
              }
              .frame(height: 41)

              Divider().overlay(t.divider)

              HStack {
                Image(systemName: "doc.text")
                  .font(.system(size: 14))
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
                BluetoothGlyph(color: t.blueText, size: 13.5)
                  .frame(width: 18)
                Text("门锁硬件")
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(t.sub)
                Spacer()
                PillBadge(text: "模拟设备", fg: t.green, bg: t.greenSoft)
                Text("已隐藏")
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(t.text)
                  .padding(.leading, 6)
              }
              .frame(height: 41)
            }
          }

          // 帮助与隐私 (word-for-word from settings_page.dart)
          sectionHeader("帮助与隐私")
            .padding(.top, 2)

          AppCard(theme: t, padding: EdgeInsets(top: 2, leading: 14, bottom: 2, trailing: 14)) {
            VStack(spacing: 0) {
              supportRow(symbol: "waveform.path.ecg", title: "连接与诊断日志", external: false, tint: nil)
              Divider().overlay(t.divider)
              supportRow(symbol: "questionmark.circle", title: "技术支持与常见问题", external: true, tint: nil)
              Divider().overlay(t.divider)
              supportRow(symbol: "hand.raised", title: "隐私政策", external: false, tint: nil)
              Divider().overlay(t.divider)
              supportRow(symbol: "doc.plaintext", title: "用户协议", external: false, tint: nil)
              Divider().overlay(t.divider)
              supportRow(symbol: "trash.circle", title: "清除全部本地数据", external: false, tint: t.red)
            }
          }

          Text("乐寓钥匙（LeYu Key） v1.0.2 (4)")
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
      .padding(.horizontal, 4)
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
      )
  }

  private func supportRow(
    symbol: String,
    title: String,
    external: Bool,
    tint: Color?
  ) -> some View {
    HStack(spacing: 10) {
      Image(systemName: symbol)
        .font(.system(size: 14.5))
        .foregroundStyle(tint ?? t.blueText)
        .frame(width: 18)
      Text(title)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(tint ?? t.text)
      Spacer()
      Image(systemName: external ? "arrow.up.right" : "chevron.right")
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(t.muted)
    }
    .frame(height: 40)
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
