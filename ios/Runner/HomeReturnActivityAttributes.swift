import ActivityKit
import AppIntents
import Foundation

@available(iOS 16.2, *)
struct HomeReturnActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// "sensing" | "hotStandby" | "unlocked"
    var phase: String
    var startDate: Date
    var deadlineDate: Date
    var subtitle: String
  }

  var windowMinutes: Int
}

@available(iOS 16.2, *)
struct StopHomeReturnIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "结束归家待命"
  static var description = IntentDescription("立即停止归家感应待命并关闭灵动岛倒计时，恢复零耗电休眠状态。")
  static var openAppWhenRun: Bool = false

  func perform() async throws -> some IntentResult {
    #if !LIVE_ACTIVITY_EXTENSION
    await MainActor.run {
      AutoUnlockManager.shared.hardSleep(
        reason: "已从灵动岛手动结束待命，进入零检测休眠",
        notify: false
      )
    }
    #endif
    return .result()
  }
}
