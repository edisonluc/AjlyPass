import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct LockLiveActivityBundle: WidgetBundle {
  var body: some Widget {
    if #available(iOS 16.2, *) {
      HomeReturnLiveActivityWidget()
    }
  }
}

@available(iOS 16.2, *)
struct HomeReturnLiveActivityWidget: Widget {
  private let nsBlue = Color(red: 0.04, green: 0.52, blue: 1.0)
  private let nsBlueText = Color(red: 0.22, green: 0.61, blue: 1.0)
  private let nsGreen = Color(red: 0.19, green: 0.82, blue: 0.35)
  private let nsAmber = Color(red: 1.0, green: 0.62, blue: 0.04)
  private let nsSub = Color(red: 0.60, green: 0.60, blue: 0.63)

  private func accent(for phase: String) -> Color {
    switch phase {
    case "hotStandby", "unlocked":
      return nsGreen
    default:
      return nsBlueText
    }
  }

  private func iconName(for phase: String) -> String {
    switch phase {
    case "unlocked":
      return "checkmark.circle.fill"
    case "hotStandby":
      return "lock.open.fill"
    default:
      return "key.radiowaves.forward.fill"
    }
  }

  private func phaseTitle(for phase: String) -> String {
    switch phase {
    case "unlocked":
      return "房门已解锁"
    case "hotStandby":
      return "近场热备就绪"
    default:
      return "归家感应中"
    }
  }

  @ViewBuilder
  private var stopActionView: some View {
    let pill = HStack(spacing: 4) {
      Image(systemName: "stop.fill")
        .font(.system(size: 8.5, weight: .bold))
      Text("结束待命")
        .font(.system(size: 11.5, weight: .bold))
    }
    .foregroundStyle(nsAmber)
    .padding(.horizontal, 10)
    .padding(.vertical, 5)
    .background(nsAmber.opacity(0.18), in: Capsule())

    if #available(iOS 17.0, *) {
      Button(intent: StopHomeReturnIntent()) {
        pill
      }
      .buttonStyle(.plain)
    } else {
      Link(destination: URL(string: "smartkey://stop")!) {
        pill
      }
    }
  }

  var body: some WidgetConfiguration {
    ActivityConfiguration(for: HomeReturnActivityAttributes.self) { context in
      // 锁屏与通知横幅视图（隐私保护：隐去楼栋与门牌号）
      let phase = context.state.phase
      let tint = accent(for: phase)

      VStack(alignment: .leading, spacing: 10) {
        HStack {
          HStack(spacing: 5) {
            Image(systemName: "key.radiowaves.forward.fill")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(tint)
            Text("智寓钥匙 · 归家联动")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(Color.white.opacity(0.78))
          }
          Spacer()
          if phase != "unlocked" {
            stopActionView
          }
        }

        HStack(alignment: .firstTextBaseline) {
          VStack(alignment: .leading, spacing: 2) {
            Text(phaseTitle(for: phase))
              .font(.system(size: 15, weight: .bold))
              .foregroundStyle(.white)
            Text(context.state.subtitle)
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(nsSub)
              .lineLimit(1)
          }
          Spacer(minLength: 8)
          if phase == "unlocked" {
            Text("欢迎回家")
              .font(.system(size: 16, weight: .bold))
              .foregroundStyle(nsGreen)
          } else {
            Text(
              timerInterval: context.state.startDate...context.state.deadlineDate,
              countsDown: true
            )
            .monospacedDigit()
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .foregroundStyle(tint)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 78, alignment: .trailing)
          }
        }

        if phase != "unlocked" {
          ProgressView(
            timerInterval: context.state.startDate...context.state.deadlineDate,
            countsDown: true,
            label: { EmptyView() },
            currentValueLabel: { EmptyView() }
          )
          .tint(tint)
        }
      }
      .padding(14)
      .activityBackgroundTint(Color(red: 0.09, green: 0.09, blue: 0.11).opacity(0.92))
      .activitySystemActionForegroundColor(.white)
      .widgetURL(URL(string: "smartkey://home"))

    } dynamicIsland: { context in
      let phase = context.state.phase
      let tint = accent(for: phase)

      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 8) {
            ZStack {
              Circle()
                .fill(tint.opacity(0.20))
                .frame(width: 32, height: 32)
              Image(systemName: iconName(for: phase))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 1) {
              Text(phaseTitle(for: phase))
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
              Text(context.state.subtitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(nsSub)
                .lineLimit(1)
            }
          }
          .padding(.leading, 2)
        }

        DynamicIslandExpandedRegion(.trailing) {
          if phase == "unlocked" {
            Text("已开启")
              .font(.system(size: 15, weight: .bold))
              .foregroundStyle(nsGreen)
              .padding(.trailing, 4)
          } else {
            Text(
              timerInterval: context.state.startDate...context.state.deadlineDate,
              countsDown: true
            )
            .monospacedDigit()
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 74, alignment: .trailing)
            .padding(.trailing, 2)
          }
        }

        DynamicIslandExpandedRegion(.bottom) {
          VStack(spacing: 8) {
            if phase != "unlocked" {
              ProgressView(
                timerInterval: context.state.startDate...context.state.deadlineDate,
                countsDown: true,
                label: { EmptyView() },
                currentValueLabel: { EmptyView() }
              )
              .tint(tint)
            }

            HStack {
              HStack(spacing: 5) {
                Text("✓ 门禁已开")
                  .foregroundStyle(nsGreen)
                  .fontWeight(.semibold)
                Text("›")
                  .foregroundStyle(nsSub)
                Text(phase == "hotStandby" ? "✓ 近场热备" : "● 近场感应")
                  .foregroundStyle(phase == "hotStandby" ? nsGreen : nsBlueText)
                  .fontWeight(.semibold)
                Text("›")
                  .foregroundStyle(nsSub)
                Text(phase == "unlocked" ? "✓ 已解锁" : "走近解锁")
                  .foregroundStyle(phase == "unlocked" ? nsGreen : nsSub)
              }
              .font(.system(size: 11))

              Spacer()

              if phase != "unlocked" {
                stopActionView
              }
            }
          }
          .padding(.top, 2)
        }
      } compactLeading: {
        Image(systemName: iconName(for: phase))
          .font(.system(size: 13.5, weight: .semibold))
          .foregroundStyle(tint)
          .padding(.leading, 2)
      } compactTrailing: {
        if phase == "unlocked" {
          Text("已开")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(nsGreen)
        } else {
          Text(
            timerInterval: context.state.startDate...context.state.deadlineDate,
            countsDown: true
          )
          .monospacedDigit()
          .font(.system(size: 13, weight: .bold, design: .rounded))
          .foregroundStyle(tint)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 46)
        }
      } minimal: {
        ProgressView(
          timerInterval: context.state.startDate...context.state.deadlineDate,
          countsDown: true,
          label: { EmptyView() },
          currentValueLabel: {
            Image(systemName: iconName(for: phase))
              .font(.system(size: 10, weight: .semibold))
              .foregroundStyle(tint)
          }
        )
        .progressViewStyle(.circular)
        .tint(tint)
      }
      .keylineTint(tint)
      .widgetURL(URL(string: "smartkey://home"))
    }
  }
}
