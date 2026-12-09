import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var systemChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    AutoUnlockManager.shared.start()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    AutoUnlockManager.shared.attachFlutter(messenger: messenger)
    attachSystemChannel(messenger: messenger)
  }

  private func attachSystemChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.luchong.smartstaykey/system",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      Self.handleSystemMethodCall(call, result: result)
    }
    systemChannel = channel
  }

  private static func handleSystemMethodCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    switch call.method {
    case "openExternalUrl":
      let rawUrl: String?
      if let direct = call.arguments as? String {
        rawUrl = direct
      } else if let dict = call.arguments as? [String: Any],
                let nested = dict["url"] as? String {
        rawUrl = nested
      } else {
        rawUrl = nil
      }

      guard let trimmed = rawUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
            !trimmed.isEmpty,
            let components = URLComponents(string: trimmed),
            components.scheme?.lowercased() == "https",
            components.user == nil,
            components.password == nil,
            let host = components.host,
            !host.isEmpty,
            let url = components.url else {
        result(false)
        return
      }

      let openBlock = {
        UIApplication.shared.open(url, options: [:]) { opened in
          result(opened)
        }
      }
      if Thread.isMainThread {
        openBlock()
      } else {
        DispatchQueue.main.async(execute: openBlock)
      }

    case "getAppVersion":
      let info = Bundle.main.infoDictionary
      let version = (info?["CFBundleShortVersionString"] as? String)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let build = (info?["CFBundleVersion"] as? String)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      result([
        "version": version,
        "build": build,
      ])

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    AutoUnlockManager.shared.handleIncomingURL(url)
    return super.application(app, open: url, options: options)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound, .list])
  }
}
