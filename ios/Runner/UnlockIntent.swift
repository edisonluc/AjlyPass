import AppIntents
import Foundation

@available(iOS 16.2, *)
struct HomeReturnComboIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "归家无感通行"
  static var description = IntentDescription("一键开启社区门禁并激活归家感应，灵动岛实时显示倒计时，走近房门自动解锁，进屋即刻休眠。")
  static var openAppWhenRun: Bool = false

  func perform() async throws -> some IntentResult {
    _ = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
      AutoUnlockManager.shared.triggerActionButtonHomeReturn { res in
        cont.resume(with: res)
      }
    }
    return .result()
  }
}

@available(iOS 16.2, *)
struct QuickUnlockDoorIntent: AppIntent {
  static var title: LocalizedStringResource = "解锁房门"
  static var description = IntentDescription("在房门旁无需亮屏，后台通过蓝牙直连立即解锁房门。")
  static var openAppWhenRun: Bool = false

  func perform() async throws -> some IntentResult {
    _ = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
      AutoUnlockManager.shared.performDirectUnlock { res in
        cont.resume(with: res)
      }
    }
    return .result()
  }
}

@available(iOS 16.2, *)
struct AjlyPassShortcutsProvider: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: HomeReturnComboIntent(),
      phrases: [
        "用\(.applicationName)归家通行",
        "用\(.applicationName)回家开门"
      ],
      shortTitle: "归家通行",
      systemImageName: "key.radiowaves.forward.fill"
    )
    AppShortcut(
      intent: QuickUnlockDoorIntent(),
      phrases: [
        "用\(.applicationName)解锁房门",
        "用\(.applicationName)开房门"
      ],
      shortTitle: "解锁房门",
      systemImageName: "lock.open.fill"
    )
  }
}
