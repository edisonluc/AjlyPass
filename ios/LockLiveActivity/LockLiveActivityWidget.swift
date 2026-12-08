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
private struct HomeReturnPresentation {
  let context: ActivityViewContext<HomeReturnActivityAttributes>

  var unlocked: Bool { context.state.phase == "unlocked" }
  var waiting: Bool { !unlocked && !context.isStale }

  var title: String {
    if unlocked { return "房门已开" }
    if !waiting { return "等待已结束" }
    return context.state.phase == "hotStandby" ? "已找到房门" : "正在等你到家"
  }

  var symbol: String {
    if unlocked { return "checkmark" }
    if !waiting { return "moon.fill" }
    return context.state.phase == "hotStandby" ? "door.left.hand.closed" : "house.fill"
  }

  var tint: Color {
    if unlocked || (waiting && context.state.phase == "hotStandby") {
      return Color(red: 0.19, green: 0.82, blue: 0.35)
    }
    return waiting ? Color(red: 0.22, green: 0.61, blue: 1.0) : .secondary
  }

  var detail: String {
    if unlocked { return "欢迎回家" }
    if !waiting { return "需要时可以手动开门" }
    return context.state.subtitle
  }

  var interval: ClosedRange<Date> {
    context.state.startDate...max(context.state.startDate, context.state.deadlineDate)
  }

  func timer(size: CGFloat) -> some View {
    // SwiftUI's timer normally takes all the width offered by its container.
    // Size it to the digits this session needs, including a possible tenth minute.
    let sample = interval.upperBound.timeIntervalSince(interval.lowerBound) >= 600 ? "00:00" : "0:00"
    return Text(verbatim: sample)
      .hidden()
      .overlay(alignment: .trailing) {
        Text(timerInterval: interval, countsDown: true, showsHours: false)
          .multilineTextAlignment(.trailing)
          .accessibilityLabel("剩余等待时间")
      }
      .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
      .lineLimit(1)
      .foregroundStyle(tint)
  }

  var statusIcon: some View {
    Image(systemName: symbol)
      .foregroundStyle(tint)
      .accessibilityLabel(Text(title))
  }

  @ViewBuilder
  var compactRing: some View {
    ProgressView(timerInterval: interval, countsDown: true) {
      EmptyView()
    } currentValueLabel: {
      EmptyView()
    }
    .progressViewStyle(.circular)
    .tint(tint)
    .frame(width: 15, height: 15)
    .accessibilityLabel("归家等待剩余时间")
    .accessibilityValue(Text(timerInterval: interval, countsDown: true, showsHours: false))
  }

  @ViewBuilder
  var minimalIndicator: some View {
    if waiting {
      ProgressView(timerInterval: interval, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        Image(systemName: symbol)
          .font(.system(size: 9, weight: .semibold))
          .foregroundStyle(tint)
      }
      .progressViewStyle(.circular)
      .tint(tint)
      .accessibilityLabel("归家等待剩余时间")
      .accessibilityValue(Text(timerInterval: interval, countsDown: true, showsHours: false))
    } else {
      statusIcon.font(.caption.weight(.bold))
    }
  }
}

@available(iOS 16.2, *)
struct HomeReturnLiveActivityWidget: Widget {
  @ViewBuilder
  private var stopAction: some View {
    if #available(iOS 17.0, *) {
      Button(intent: StopHomeReturnIntent()) { Text("结束等待") }
        .buttonStyle(.bordered)
    } else {
      Link("结束等待", destination: URL(string: "smartkey://stop")!)
    }
  }

  var body: some WidgetConfiguration {
    ActivityConfiguration(for: HomeReturnActivityAttributes.self) { context in
      let item = HomeReturnPresentation(context: context)

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Label("乐寓钥匙", systemImage: item.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(item.tint)
          Spacer()
          if item.waiting {
            stopAction.font(.subheadline)
          }
        }
        HStack {
          VStack(alignment: .leading, spacing: 3) {
            Text(item.title).font(.headline)
            Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
          }
          Spacer(minLength: 8)
          if item.waiting { item.timer(size: 24) }
        }
      }
      .foregroundStyle(.white)
      .padding()
      .environment(\.colorScheme, .dark)
      .activityBackgroundTint(Color(red: 0.09, green: 0.09, blue: 0.11))
      .activitySystemActionForegroundColor(.white)
      .widgetURL(URL(string: "smartkey://home"))

    } dynamicIsland: { context in
      let item = HomeReturnPresentation(context: context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(item.title, systemImage: item.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(item.tint)
        }
        DynamicIslandExpandedRegion(.trailing) {
          if item.waiting { item.timer(size: 18) }
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(item.detail)
              .font(.subheadline)
              .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            if item.waiting { stopAction.font(.subheadline) }
          }
        }
      } compactLeading: {
        item.statusIcon
          .font(.system(size: 13.5, weight: .semibold))
          .padding(.leading, 2)
      } compactTrailing: {
        if item.waiting {
          HStack(spacing: 4) {
            item.timer(size: 12.5)
              .fixedSize()
            item.compactRing
          }
          .padding(.trailing, 1)
        } else if item.unlocked {
          Text("已开")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(item.tint)
            .padding(.trailing, 2)
        } else {
          Text("已结束")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.trailing, 2)
        }
      } minimal: {
        item.minimalIndicator
      }
      .keylineTint(item.tint)
      .widgetURL(URL(string: "smartkey://home"))
    }
  }
}
