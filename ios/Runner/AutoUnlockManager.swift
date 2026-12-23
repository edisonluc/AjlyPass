import Foundation
import CoreBluetooth
import UserNotifications
import UIKit
import Flutter
#if canImport(ActivityKit)
import ActivityKit
#endif

enum PipelineState: String {
  case idle = "idle"                   // 彻底休眠（0蓝牙/0定位/0定时器）
  case returningHome = "returningHome" // 归家感应待命中（远距脉冲 + 近场预握手热备）
  case unlockingRoom = "unlockingRoom" // 已达门前提前量，正在极速写包开锁
}

struct GateConfig: Codable {
  let id: String
  let deviceName: String
  let address: String
  let deviceMac: String
  let miniKey: String
  let extCommunityId: String
  let deviceSn: String
  let isSupportRemote: Bool
}

enum RoomProximityAction: Equatable {
  case unlock, pauseForeground, awaitNextSample
  case trackConnected(interval: TimeInterval)

  static func next(rssi: Int?, threshold: Int, nearThreshold: Int, background: Bool, hotStandby: Bool) -> Self {
    if let rssi, rssi >= threshold { return .unlock }
    let near = rssi.map { $0 >= nearThreshold } ?? false
    if background {
      // Keep the active BLE connection in background/screen-off mode instead of
      // disconnecting and re-queuing with CBConnectPeripheralOptionStartDelayKey,
      // which iOS heavily throttles when the display is off.
      return .trackConnected(interval: (near || rssi == nil) ? 0.25 : 0.45)
    }
    if near { return .trackConnected(interval: 0.20) }
    if hotStandby { return .awaitNextSample }
    return .pauseForeground
  }
}

/// No timer can run while iOS suspends the app. Keep one BLE read pending
/// when time is short, but bound consecutive reads even if callbacks are fast.
struct RoomPolling {
  enum Action: Equatable { case wait, readNow, reconnect }
  private var immediateReads = 0
  private var previousSampleNear = false

  mutating func proximity(rssi: Int?, threshold: Int, nearThreshold: Int, background: Bool) -> RoomProximityAction {
    defer { previousSampleNear = rssi.map { $0 >= nearThreshold } ?? false }
    return RoomProximityAction.next(rssi: rssi, threshold: threshold, nearThreshold: nearThreshold,
                                    background: background, hotStandby: previousSampleNear)
  }

  mutating func next(interval: TimeInterval, backgroundTime: TimeInterval?) -> Action {
    guard let backgroundTime, backgroundTime <= interval + 0.5 else {
      immediateReads = 0
      return .wait
    }
    guard immediateReads < 3 else { return .reconnect }
    immediateReads += 1
    return .readNow
  }
}

struct RoomHandshake {
  enum Phase { case idle, services, characteristics, subscribing, ready, closing }
  enum Recovery { case retry, reconnect, stop }
  var phase: Phase = .idle
  private var retried = false

  mutating func begin() -> Bool {
    guard phase == .idle else { return false }
    phase = .services
    return true
  }

  mutating func failed(sentPacket: Bool) -> Recovery {
    if sentPacket || retried {
      phase = .closing
      return sentPacket ? .stop : .reconnect
    }
    phase = .idle
    retried = true
    return .retry
  }
}

enum RoomCommandResult {
  case packets([[UInt8]]), temporaryFailure, rejected, expired

  static func failure(httpStatus: Int, code: Int) -> Self {
    if httpStatus == 401 || code == 401 || code == 402 { return .expired }
    if httpStatus == 0 || httpStatus == 408 || (500...599).contains(httpStatus) {
      return .temporaryFailure
    }
    return .rejected
  }
}

/// Only enough information to resume the same, explicitly armed room before its deadline.
struct RoomStandbyWindow: Codable {
  let start: Date
  let deadline: Date
  private let tenant: String
  private let company: String
  private let lock: String

  init?(start: Date, deadline: Date, profile: [String: String]) {
    guard let lock = Self.lockIdentity(profile), let token = profile["token"],
          !token.isEmpty, token != "DEMO_MODE_TOKEN", deadline > start else { return nil }
    self.start = start
    self.deadline = deadline
    self.lock = lock
    self.tenant = profile["tenant_id"] ?? ""
    self.company = profile["company_id"] ?? ""
  }

  func canResume(profile: [String: String], now: Date) -> Bool {
    start <= now && now < deadline && matchesRoom(in: profile)
  }

  func matchesRoom(in profile: [String: String]) -> Bool {
    guard let current = RoomStandbyWindow(start: start, deadline: deadline, profile: profile) else { return false }
    return lock == current.lock && tenant == current.tenant && company == current.company
  }

  private static func lockIdentity(_ profile: [String: String]) -> String? {
    let mac = (profile["mac"] ?? "").uppercased().replacingOccurrences(of: ":", with: "")
    if mac.count == 12 && mac.allSatisfy({ $0.isHexDigit }) { return mac }
    return UUID(uuidString: profile["ios_id"] ?? "")?.uuidString
  }
}

final class AutoUnlockManager: NSObject {
  static let shared = AutoUnlockManager()

  private let restoreId = "com.luchong.smartstaykey.autoUnlockCentral"
  private let roomServiceUUID = CBUUID(string: "00000001-0000-1000-8000-00805f9b34fb")
  private let gateServiceUUID = CBUUID(string: "0886b765-9f76-6472-96ef-ab19c539878a")
  private let writeCharUUID = CBUUID(string: "00000002-0000-1000-8000-00805f9b34fb")
  private let notifyCharUUID = CBUUID(string: "00000003-0000-1000-8000-00805f9b34fb")

  private let roomAckHex = "EE08"
  private let gateAckHex = "AC01C8"
  /// 进入 4.5 米内（≥ -78 dBm）自动切入预握手热备态，提前建连+订阅特征+5Hz高频测距
  private let hotStandbyEnterRssi = -78

  private let baseUrl = "https://weapp.szajly.com"
  private let pathOpen = "/api/wechat/smart/lock/open"
  private let pathRecord = "/api/wechat/smart/lock/open/record/result"
  private let pathGateList = "/api/wechat/smart/door/control"
  private let pathGateRemoteOpen = "/api/wechat/smart/door/control/remote/open"
  private let userAgent =
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " +
    "(KHTML, like Gecko) Chrome/144.0.0.0 Safari/537.36 " +
    "MicroMessenger/7.0.20.1781(0x6700143B) NetType/WIFI " +
    "MiniProgramEnv/Windows WindowsWechat/WMPF"

  private var central: CBCentralManager!
  private var channel: FlutterMethodChannel?
  private var pendingIncomingUrl: String?

  private let defaults = UserDefaults.standard

  // MARK: - Runtime State (Default is ALWAYS .idle)
  private(set) var state: PipelineState = .idle {
    didSet { pushStateToFlutter() }
  }
  private var pipelineStartedAt: Date = .distantPast
  private var deadlineAt: Date = .distantPast
  private var manualSuspended = false
  private let savedWindowKey = "hp_active_room_window"
  private var needsStartupCleanup = true
  private var unclaimedRestoredPeripherals: [CBPeripheral] = []
  private var armedWindow: RoomStandbyWindow?
  private var unlockAttemptID: UUID?
  private var sentRoomPacket = false

  // 房门探测、预握手热备与开锁会话
  private var roomPeripheral: CBPeripheral?
  private var roomWriteCh: CBCharacteristic?
  private var roomNotifyCh: CBCharacteristic?
  private var roomNotifyReadyAt: Date?
  private var roomHandshake = RoomHandshake()
  private var roomServicesReady: Bool { roomHandshake.phase == .ready }
  private var handshakeTimer: Timer?
  private var roomPolling = RoomPolling()
  private var isHotStandby = false
  private var isLiveActivityNear = false
  private var hotStandbyStartedAt: Date = .distantPast
  private var rssiRetryCount = 0
  private var roomHasWritten = false
  private var roomUsedPrefetch = false
  private var probeCount = 0
  private var lastRoomRssi: Int = -99

  // 滚动保鲜的房门一次性指令包（单飞队列避免并发双发互踢，保证走到门口 100% 内存直发）
  private var prefetchedPackets: [[UInt8]]?
  private var prefetchedLockId: Any?
  private var prefetchedAt: Date = .distantPast
  private var commandRequestID: UUID?
  private var commandRequest: URLSessionDataTask?
  private var pendingCommandWaiters: [(RoomCommandResult) -> Void] = []

  // 纯内存网络会话（规避锁屏文件保护与 SQLite URLCache 锁阻塞，兼容低电量/省流模式）
  private lazy var httpSession: URLSession = {
    let cfg = URLSessionConfiguration.ephemeral
    cfg.waitsForConnectivity = false
    cfg.allowsCellularAccess = true
    cfg.allowsExpensiveNetworkAccess = true
    cfg.allowsConstrainedNetworkAccess = true
    cfg.timeoutIntervalForRequest = 5.0
    cfg.timeoutIntervalForResource = 8.0
    return URLSession(configuration: cfg)
  }()

  // 内存常驻档案缓存（确保锁屏超过 10s 文件受保护时仍可零磁盘 I/O 读取凭证与门锁 UUID）
  private var cachedActiveProfile: [String: String] = [:]
  private var dartDefinedWxAppId: String = ""
  private var intentionalProbePause = false
  private var dataGeneration: UInt64 = 0

  private var isAppInBackground: Bool {
    return UIApplication.shared.applicationState != .active
  }

  // 快捷指令直接开房门回调（不走 RSSI 门限）
  private var directRoomCompletion: ((Result<String, Error>) -> Void)?
  private var directRoomTimer: Timer?

  // 1楼大门蓝牙兜底开门会话
  private var gateBlePeripheral: CBPeripheral?
  private var gateBleTarget: GateConfig?
  private var gateBleWriteCh: CBCharacteristic?
  private var gateBleNotifyCh: CBCharacteristic?
  private var gateBleSent = false
  private var gateBleCompletion: ((Result<String, Error>) -> Void)?
  private var gateBleTimer: Timer?

  // 严格受控的定时器集合（hardSleep 一键全清）
  private var uiTickTimer: Timer?
  private var probeScheduleTimer: Timer?
  private var hotRssiPollTimer: Timer?
  private var singleProbeGuardTimer: Timer?
  private var unlockSessionTimer: Timer?
  private var bgTask: UIBackgroundTaskIdentifier = .invalid

  // MARK: - User Configurable Settings
  /// 首层开门后的回家待命窗口时长（分钟），默认 8 分钟，支持 1 ~ 30 分钟
  var windowMinutes: Int {
    get {
      let v = defaults.integer(forKey: "hp_window_minutes")
      return v <= 0 ? 8 : min(30, max(1, v))
    }
    set {
      defaults.set(min(30, max(1, newValue)), forKey: "hp_window_minutes")
      pushStateToFlutter()
    }
  }

  /// 房门前触发信号阈值，默认 -66 dBm（手机揣兜距门约 1.5m 提前触发，走到 0.5m 时锁刚好弹开）
  var roomRssiThreshold: Int {
    get {
      let v = defaults.integer(forKey: "hp_room_rssi_v2")
      return v == 0 ? -66 : min(-52, max(-82, v))
    }
    set {
      defaults.set(min(-52, max(-82, newValue)), forKey: "hp_room_rssi_v2")
      pushStateToFlutter()
    }
  }

  var linkAppGateOpen: Bool {
    get {
      if defaults.object(forKey: "hp_link_app_gate") == nil { return true }
      return defaults.bool(forKey: "hp_link_app_gate")
    }
    set {
      defaults.set(newValue, forKey: "hp_link_app_gate")
      pushStateToFlutter()
    }
  }

  var preferredGateId: String {
    get { defaults.string(forKey: "hp_preferred_gate_id") ?? "" }
    set {
      defaults.set(newValue, forKey: "hp_preferred_gate_id")
      pushStateToFlutter()
    }
  }

  var cachedGates: [GateConfig] {
    get {
      guard let data = defaults.data(forKey: "au_gates_cache"),
            let list = try? JSONDecoder().decode([GateConfig].self, from: data) else {
        return []
      }
      return list
    }
    set {
      if let data = try? JSONEncoder().encode(newValue) {
        defaults.set(data, forKey: "au_gates_cache")
      }
    }
  }

  private override init() {
    super.init()
  }

  // MARK: - Startup & Legacy Cleanup
  func start() {
    if dartDefinedWxAppId.isEmpty {
      dartDefinedWxAppId = Self.extractDartDefine("WX_MINI_APP_ID")
    }
    if central == nil {
      central = CBCentralManager(
        delegate: self,
        queue: .main,
        options: [CBCentralManagerOptionRestoreIdentifierKey: restoreId]
      )
    }

    _ = activeProfileDict()
    purgeLegacyState()
    if cachedGates.isEmpty && !isDemoProfile() {
      fetchGatesFromServerIfNeeded(completion: nil)
    }
  }

  private static func extractDartDefine(_ key: String) -> String {
    guard let raw = Bundle.main.object(forInfoDictionaryKey: "DartDefines") as? String,
          !raw.isEmpty else { return "" }
    let prefix = "\(key)="
    for item in raw.split(separator: ",") {
      let part = String(item).trimmingCharacters(in: .whitespacesAndNewlines)
      if let data = Data(base64Encoded: part),
         let decoded = String(data: data, encoding: .utf8),
         decoded.hasPrefix(prefix) {
        return String(decoded.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
      }
    }
    return ""
  }

  private func isDemoProfile() -> Bool {
    return (activeProfileDict()["token"] ?? "") == "DEMO_MODE_TOKEN"
  }

  private func purgeLegacyState() {
    if !defaults.bool(forKey: "hp_migrated_v2") {
      defaults.set(true, forKey: "hp_migrated_v2")
      for k in ["au_enabled", "au_state", "au_gate_master_enabled", "au_approaching_until", "au_cooldown_until"] {
        defaults.removeObject(forKey: k)
      }
    }
  }

  // MARK: - Flutter MethodChannel Bridge
  func attachFlutter(messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "com.luchong.smartstaykey/auto_unlock", binaryMessenger: messenger)
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "AutoUnlockManager unavailable",
            details: nil
          )
        )
        return
      }
      self.handleMethodCall(call, result: result)
    }
    self.channel = ch
    flushBufferedLogsToFlutter()
    flushPendingIncomingUrl()
    pushStateToFlutter()
  }

  func handleIncomingURL(_ url: URL) {
    let raw = url.absoluteString
    let lower = raw.lowercased()
    guard lower.hasPrefix("smartkey://") || lower.hasPrefix("ajlypass://") || lower.hasPrefix("ajly://") || lower.hasPrefix("leyulock://") else { return }
    if url.host?.lowercased() == "stop" {
      hardSleep(reason: "已从锁屏/灵动岛结束待命，进入零检测休眠", notify: false)
      return
    }
    if url.host?.lowercased() == "home" {
      return
    }
    pendingIncomingUrl = raw
    flushPendingIncomingUrl()
  }

  private func flushPendingIncomingUrl() {
    guard let ch = channel, let raw = pendingIncomingUrl else { return }
    pendingIncomingUrl = nil
    DispatchQueue.main.async {
      ch.invokeMethod("onIncomingUrl", arguments: raw)
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "getStatus":
      flushBufferedLogsToFlutter()
      flushPendingIncomingUrl()
      result(statusPayload())

    case "setWindowMinutes":
      if let m = args?["minutes"] as? Int {
        windowMinutes = m
        if state == .returningHome {
          if let window = armedWindow, !window.canResume(profile: activeProfileDict(), now: Date()) {
            hardSleep(reason: "归家待命已结束", notify: false)
            result(statusPayload())
            return
          }
          pipelineStartedAt = Date()
          deadlineAt = pipelineStartedAt.addingTimeInterval(Double(windowMinutes) * 60.0)
          armedWindow = RoomStandbyWindow(start: pipelineStartedAt, deadline: deadlineAt, profile: activeProfileDict())
          saveActiveWindow()
          updateLiveActivity(
            phase: isLiveActivityNear ? "hotStandby" : "sensing",
            subtitle: isLiveActivityNear ? "再走近一点，钥匙会尝试开门" : "走到房门前，钥匙会尝试开门"
          )
          pushStateToFlutter()
        }
        log("联动待命时长已设为 \(windowMinutes) 分钟")
      }
      result(statusPayload())

    case "setRoomRssiThreshold":
      if let rssi = args?["rssi"] as? Int {
        roomRssiThreshold = rssi
        log("房门前触发阈值已设为 \(roomRssiThreshold) dBm")
      }
      result(statusPayload())

    case "setLinkAppGateOpen":
      if let en = args?["enabled"] as? Bool {
        linkAppGateOpen = en
      }
      result(statusPayload())

    case "setPreferredGateId":
      if let gid = args?["gateId"] as? String {
        preferredGateId = gid
      }
      result(statusPayload())

    case "startReturningHome":
      let fromFirstFloor = args?["fromFirstFloor"] as? Bool ?? false
      let reason = args?["reason"] as? String ?? "手动启动"
      let customMins = args?["minutes"] as? Int
      requestNotificationPermissionIfNeeded()
      startReturningHomePipeline(
        minutes: customMins ?? windowMinutes,
        fromFirstFloor: fromFirstFloor,
        reason: reason
      )
      result(statusPayload())

    case "stopAndSleep":
      hardSleep(reason: "手动点击结束，已进入彻底休眠", notify: false)
      result(statusPayload())

    case "requestKeepAlivePermission":
      requestNotificationPermissionIfNeeded()
      result(statusPayload())

    case "openSystemSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(true)

    case "suspendManual":
      let s = args?["suspend"] as? Bool ?? false
      manualSuspended = s
      if s {
        defaults.removeObject(forKey: savedWindowKey)
        if state == .unlockingRoom {
          hardSleep(reason: "已切换为手动开门", notify: false)
        } else {
          intentionalProbePause = true
          cancelRoomBleOnly()
        }
      } else if state == .returningHome && Date() < deadlineAt {
        if let window = armedWindow, !window.canResume(profile: activeProfileDict(), now: Date()) {
          hardSleep(reason: "房源已更换，本次归家待命已结束", notify: false)
        } else {
          saveActiveWindow()
          intentionalProbePause = false
          fireSingleRoomProbe()
        }
      }
      result(true)

    case "syncProfile":
      if let pJson = args?["profiles_v2"] as? String {
        defaults.set(pJson, forKey: "au_profiles_backup")
      }
      if let active = args?["active_profile"] as? String {
        defaults.set(active, forKey: "au_active_backup")
      }
      cachedActiveProfile = loadProfileFromDefaults()
      if state != .idle, let window = armedWindow,
         !window.canResume(profile: cachedActiveProfile, now: Date()) {
        hardSleep(reason: "归家待命已结束", notify: false)
      }
      if state == .returningHome && roomPeripheral == nil && !manualSuspended {
        fireSingleRoomProbe()
      }
      if cachedGates.isEmpty && !(cachedActiveProfile["token"] ?? "").isEmpty && !isDemoProfile() {
        fetchGatesFromServerIfNeeded(completion: nil)
      }
      result(statusPayload())

    case "syncGates":
      if let list = args?["gates"] as? [[String: Any]] {
        let parsed = Self.parseGateList(list)
        if !parsed.isEmpty {
          cachedGates = parsed
          ensureDefaultMainGateSelected(from: parsed)
        }
      }
      if let iosMap = args?["gateIosIds"] as? [String: String], !iosMap.isEmpty {
        var cur = loadGateIosIds()
        for (k, v) in iosMap where !v.isEmpty { cur[k] = v }
        saveGateIosIds(cur)
      }
      result(statusPayload())

    case "clearAllNativeData":
      clearAllNativeData(result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func statusPayload() -> [String: Any] {
    let prof = activeProfileDict()
    let remSec = state == .idle ? 0 : max(0, Int(deadlineAt.timeIntervalSinceNow.rounded()))
    let mainGate = resolveMainGate()

    return [
      "state": state.rawValue,
      "remainingSec": remSec,
      "windowMinutes": windowMinutes,
      "windowDurationSec": state == .idle ? 0 : max(0, Int(deadlineAt.timeIntervalSince(pipelineStartedAt).rounded())),
      "roomRssiThreshold": roomRssiThreshold,
      "lastRoomRssi": lastRoomRssi,
      "probeCount": probeCount,
      "hasRoomIosId": !(prof["ios_id"] ?? "").isEmpty || isDemoProfile(),
      "locationAuth": "always",
      "linkAppGateOpen": linkAppGateOpen,
      "preferredGateId": mainGate?.id ?? preferredGateId,
      "preferredGateName": mainGate?.deviceName ?? "单元门-大门",
    ]
  }

  private func pushStateToFlutter() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.channel?.invokeMethod("onStateChanged", arguments: self.statusPayload())
    }
  }

  // MARK: - Logging & Notifications
  private func log(_ msg: String) {
    let line = "[回家联动] \(msg)"
    if let ch = channel {
      DispatchQueue.main.async {
        ch.invokeMethod("onLog", arguments: line)
      }
    } else {
      var buf = defaults.stringArray(forKey: "au_pending_logs") ?? []
      let f = DateFormatter()
      f.dateFormat = "HH:mm:ss"
      buf.append("\(f.string(from: Date()))  \(line)")
      if buf.count > 100 { buf.removeFirst(buf.count - 100) }
      defaults.set(buf, forKey: "au_pending_logs")
    }
  }

  private func flushBufferedLogsToFlutter() {
    guard let ch = channel else { return }
    let buf = defaults.stringArray(forKey: "au_pending_logs") ?? []
    guard !buf.isEmpty else { return }
    defaults.removeObject(forKey: "au_pending_logs")
    for item in buf {
      ch.invokeMethod("onRawLog", arguments: item)
    }
  }

  private func notifyUser(title: String, body: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    let req = UNNotificationRequest(
      identifier: UUID().uuidString,
      content: content,
      trigger: nil
    )
    UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
  }

  private func requestNotificationPermissionIfNeeded() {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
  }

  // MARK: - Core Pipeline 1: Action Button ("开启社区门禁 + 启动归家感应窗口")
  func triggerActionButtonHomeReturn(completion: @escaping (Result<String, Error>) -> Void) {
    DispatchQueue.main.async {
      self.start()
      let prof = self.activeProfileDict()
      guard !(prof["token"] ?? "").isEmpty else {
        completion(.failure(NSError(domain: "com.luchong.smartstaykey", code: -1, userInfo: [NSLocalizedDescriptionKey: "尚未绑定房源凭证，请先打开乐寓钥匙完成配置"])))
        return
      }
      if self.isDemoProfile() {
        let mins = self.windowMinutes
        self.startReturningHomePipeline(minutes: mins, fromFirstFloor: true, reason: "演示模式联动")
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        completion(.success("演示模式：门禁已开启 · 归家感应 \(mins) 分钟"))
        return
      }
      self.renewBgTask()

      if self.cachedGates.isEmpty {
        self.fetchGatesFromServerIfNeeded { [weak self] in
          self?.executeMainGateAndArmHomeReturn(completion: completion)
        }
      } else {
        self.executeMainGateAndArmHomeReturn(completion: completion)
      }
    }
  }

  private func executeMainGateAndArmHomeReturn(completion: @escaping (Result<String, Error>) -> Void) {
    let mins = windowMinutes
    startReturningHomePipeline(minutes: mins, fromFirstFloor: true, reason: "快捷指令归家通行")

    guard let gate = resolveMainGate() else {
      completion(.success("归家感应已就绪（\(mins) 分钟）"))
      return
    }

    if gate.isSupportRemote, let url = URL(string: baseUrl + pathGateRemoteOpen) {
      let prof = activeProfileDict()
      var req = URLRequest(url: url, timeoutInterval: 3.0)
      req.httpMethod = "POST"
      req.allHTTPHeaderFields = apiHeaders(from: prof)
      let extId: Any = Int(gate.extCommunityId) ?? gate.extCommunityId
      let body: [String: Any] = ["extCommunityId": extId, "devSn": gate.deviceSn]
      req.httpBody = try? JSONSerialization.data(withJSONObject: body)

      log("正在远程开启归家门禁...")
      httpSession.dataTask(with: req) { [weak self] data, _, err in
        DispatchQueue.main.async {
          guard let self = self else { return }
          if err == nil,
             let data = data,
             let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
             (json["code"] as? Int) == 200 {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            self.log("归家门禁远程开启成功，归家联动待命 \(mins) 分钟运行中")
            completion(.success("门禁已开启 · 归家感应 \(mins) 分钟"))
            return
          }
          self.log("远程接口超时，自动切换蓝牙直连开启归家门禁...")
          self.fallbackBleOpenGate(gate: gate, mins: mins, completion: completion)
        }
      }.resume()
    } else {
      fallbackBleOpenGate(gate: gate, mins: mins, completion: completion)
    }
  }

  private func fallbackBleOpenGate(
    gate: GateConfig,
    mins: Int,
    completion: @escaping (Result<String, Error>) -> Void
  ) {
    guard !gate.miniKey.isEmpty, !gate.deviceMac.isEmpty else {
      completion(.failure(NSError(domain: "com.luchong.smartstaykey", code: -6, userInfo: [NSLocalizedDescriptionKey: "门禁远程开启失败（归家感应已启动）"])))
      return
    }
    gateBleTarget = gate
    gateBleWriteCh = nil
    gateBleNotifyCh = nil
    gateBleSent = false
    gateBleCompletion = completion

    gateBleTimer?.invalidate()
    gateBleTimer = Timer.scheduledTimer(withTimeInterval: 6.5, repeats: false) { [weak self] _ in
      guard let self = self, let cb = self.gateBleCompletion else { return }
      self.gateBleCompletion = nil
      self.cleanupGateBleOnly()
      cb(.failure(NSError(domain: "com.luchong.smartstaykey", code: -8, userInfo: [NSLocalizedDescriptionKey: "未搜索到门禁蓝牙（归家感应已启动）"])))
    }

    let iosMap = loadGateIosIds()
    if let iosId = iosMap[gate.id],
       let u = UUID(uuidString: iosId),
       let p = central.retrievePeripherals(withIdentifiers: [u]).first {
      gateBlePeripheral = p
      p.delegate = self
      central.connect(p, options: nil)
    } else if central.state == .poweredOn {
      central.scanForPeripherals(withServices: [gateServiceUUID, roomServiceUUID], options: nil)
    }
  }

  private func cleanupGateBleOnly() {
    gateBleTimer?.invalidate()
    gateBleTimer = nil
    if let p = gateBlePeripheral {
      if p.state == .connecting || p.state == .connected {
        central.cancelPeripheralConnection(p)
      }
      gateBlePeripheral = nil
    }
    gateBleTarget = nil
    if central != nil, central.state == .poweredOn, directRoomCompletion == nil {
      if central.isScanning { central.stopScan() }
      if state == .returningHome && roomPeripheral == nil {
        fireSingleRoomProbe()
      }
    }
  }

  // MARK: - Core Pipeline 2: Bounded Home-Return Window + Hot-Standby Pre-Handshake + Hard Sleep
  func startReturningHomePipeline(minutes: Int, fromFirstFloor: Bool, reason: String) {
    if directRoomCompletion != nil {
      hardSleep(reason: "已切换为归家待命", notify: false)
    }
    probeScheduleTimer?.invalidate()
    hotRssiPollTimer?.invalidate()
    singleProbeGuardTimer?.invalidate()
    unlockSessionTimer?.invalidate()
    intentionalProbePause = true
    cancelRoomBleOnly()
    intentionalProbePause = false

    let safeMins = min(30, max(1, minutes))
    pipelineStartedAt = Date()
    deadlineAt = pipelineStartedAt.addingTimeInterval(Double(safeMins) * 60.0)
    probeCount = 0
    lastRoomRssi = -99
    isLiveActivityNear = false
    cachedActiveProfile = loadProfileFromDefaults()
    discardRoomCommands()
    armedWindow = RoomStandbyWindow(start: pipelineStartedAt, deadline: deadlineAt, profile: activeProfileDict())
    state = .returningHome
    saveActiveWindow()

    startOrUpdateLiveActivity(minutes: safeMins, fromGate: fromFirstFloor)
    renewBgTask()

    if !isDemoProfile() {
      // 1. 立即预取第一份新鲜指令
      ensureRoomCommand(maxAge: 0, completion: nil)
    }

    startWindowClock()

    log("已启动 \(safeMins) 分钟归家感应待命（来源：\(reason)）")
    if !isDemoProfile() {
      fireSingleRoomProbe()
    }
  }

  private var savedWindow: RoomStandbyWindow? {
    guard let data = defaults.data(forKey: savedWindowKey) else { return nil }
    return try? JSONDecoder().decode(RoomStandbyWindow.self, from: data)
  }

  private func saveActiveWindow() {
    guard !manualSuspended, let window = armedWindow, let data = try? JSONEncoder().encode(window) else {
      defaults.removeObject(forKey: savedWindowKey)
      return
    }
    defaults.set(data, forKey: savedWindowKey)
  }

  private func startWindowClock() {
    // This timer refreshes the foreground UI. BLE callbacks also enforce the deadline.
    uiTickTimer?.invalidate()
    let tick = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      if self.state == .idle {
        self.uiTickTimer?.invalidate()
        return
      }
      let rem = self.deadlineAt.timeIntervalSinceNow
      if rem <= 0 {
        if self.state == .unlockingRoom && rem > -6.0 { return }
        self.hardSleep(reason: "待命时长已到，系统已自动进入彻底休眠", notify: true)
        return
      }
      if !self.isDemoProfile() && self.state == .returningHome && Date().timeIntervalSince(self.prefetchedAt) > 55.0 {
        self.ensureRoomCommand(maxAge: 55.0, completion: nil)
      }
      self.pushStateToFlutter()
    }
    RunLoop.main.add(tick, forMode: .common)
    uiTickTimer = tick
  }

  // MARK: - Live Activity (Dynamic Island + Lock Screen Countdown)
  private func startOrUpdateLiveActivity(minutes: Int, fromGate: Bool) {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      guard ActivityAuthorizationInfo().areActivitiesEnabled else {
        log("系统实时活动未授权，跳过灵动岛倒计时")
        return
      }
      let sub = fromGate ? "从门禁走到房门前，钥匙会尝试开门" : "走到房门前，钥匙会尝试开门"
      let stateObj = HomeReturnActivityAttributes.ContentState(
        phase: "sensing",
        startDate: pipelineStartedAt,
        deadlineDate: deadlineAt,
        subtitle: sub
      )
      let content = ActivityContent(state: stateObj, staleDate: deadlineAt)
      let existing = Activity<HomeReturnActivityAttributes>.activities

      if let active = existing.first {
        Task {
          await active.update(content)
          for extra in existing.dropFirst() {
            await extra.end(nil, dismissalPolicy: .immediate)
          }
        }
        log("灵动岛倒计时已重置为 \(minutes) 分钟")
      } else {
        do {
          let attrs = HomeReturnActivityAttributes(windowMinutes: minutes)
          _ = try Activity.request(attributes: attrs, content: content, pushType: nil)
          log("灵动岛倒计时已开启（\(minutes) 分钟）")
        } catch {
          log("灵动岛启动提示: \(error.localizedDescription)")
        }
      }
    }
    #endif
  }

  private func updateLiveActivity(phase: String, subtitle: String) {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      let stateObj = HomeReturnActivityAttributes.ContentState(
        phase: phase,
        startDate: pipelineStartedAt,
        deadlineDate: deadlineAt,
        subtitle: subtitle
      )
      let content = ActivityContent(state: stateObj, staleDate: deadlineAt)
      Task {
        for act in Activity<HomeReturnActivityAttributes>.activities {
          await act.update(content)
        }
      }
    }
    #endif
  }

  private func finishLiveActivityOnUnlock() {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      let now = Date()
      let finalState = HomeReturnActivityAttributes.ContentState(
        phase: "unlocked",
        startDate: now,
        deadlineDate: now,
        subtitle: "欢迎回家"
      )
      let content = ActivityContent(state: finalState, staleDate: nil)
      Task {
        for act in Activity<HomeReturnActivityAttributes>.activities {
          await act.end(content, dismissalPolicy: .after(Date().addingTimeInterval(2.2)))
        }
      }
    }
    #endif
  }

  private func endAllLiveActivitiesImmediately() {
    #if canImport(ActivityKit)
    if #available(iOS 16.2, *) {
      let list = Activity<HomeReturnActivityAttributes>.activities
      guard !list.isEmpty else { return }
      Task {
        for act in list {
          await act.end(nil, dismissalPolicy: .immediate)
        }
      }
    }
    #endif
  }

  /// 绝对硬休眠：销毁所有扫描、所有外设连接、所有后台任务与所有定时器，回归 0 耗电死寂态
  func hardSleep(reason: String, notify: Bool, endLiveActivityImmediately: Bool = true) {
    let interrupted = directRoomCompletion
    directRoomCompletion = nil
    state = .idle
    defaults.removeObject(forKey: savedWindowKey)
    uiTickTimer?.invalidate()
    uiTickTimer = nil
    probeScheduleTimer?.invalidate()
    probeScheduleTimer = nil
    hotRssiPollTimer?.invalidate()
    hotRssiPollTimer = nil
    singleProbeGuardTimer?.invalidate()
    singleProbeGuardTimer = nil
    unlockSessionTimer?.invalidate()
    unlockSessionTimer = nil
    directRoomTimer?.invalidate()
    directRoomTimer = nil

    intentionalProbePause = true
    cancelRoomBleOnly()
    cleanupGateBleOnly()
    intentionalProbePause = false

    discardRoomCommands()
    armedWindow = nil
    isLiveActivityNear = false
    pipelineStartedAt = .distantPast
    deadlineAt = .distantPast

    if endLiveActivityImmediately {
      endAllLiveActivitiesImmediately()
    }

    log(reason)
    if notify {
      notifyUser(title: "这次等待已结束", body: "等待时间到了。还在路上的话，可以再次开始待命。")
    }
    endBgTask()
    interrupted?(.failure(NSError(domain: "com.luchong.smartstaykey", code: -4,
                                  userInfo: [NSLocalizedDescriptionKey: reason])))
  }

  /// A foreground timer may be the only pending probe when the screen locks.
  func didEnterBackground() {
    guard state == .returningHome, !manualSuspended, !isDemoProfile() else { return }
    renewBgTask()
    probeScheduleTimer?.invalidate()
    probeScheduleTimer = nil
    hotRssiPollTimer?.invalidate()
    hotRssiPollTimer = nil
    fireSingleRoomProbe()
  }

  private func handleBackgroundTaskExpiring() {
    probeScheduleTimer?.invalidate()
    probeScheduleTimer = nil
    hotRssiPollTimer?.invalidate()
    hotRssiPollTimer = nil
    if state == .returningHome && Date() < deadlineAt && !manualSuspended && !isDemoProfile() {
      // Preserve a warm link. A pending read can still deliver a doorstep sample.
      if singleProbeGuardTimer == nil {
        fireSingleRoomProbe()
      }
    } else if state != .idle && state != .unlockingRoom {
      hardSleep(reason: "后台待命窗口已结束，自动恢复休眠", notify: false)
    }
    endBgTask()
  }

  private func renewBgTask() {
    let oldTask = bgTask
    let newTask = UIApplication.shared.beginBackgroundTask(withName: "HomeReturnPipeline") { [weak self] in
      self?.handleBackgroundTaskExpiring()
    }
    if newTask != .invalid {
      bgTask = newTask
      if oldTask != .invalid && oldTask != newTask {
        UIApplication.shared.endBackgroundTask(oldTask)
      }
    }
  }

  private func endBgTask() {
    if bgTask != .invalid {
      UIApplication.shared.endBackgroundTask(bgTask)
      bgTask = .invalid
    }
  }

  // MARK: - Room proximity sampling
  private func scheduleNextRoomProbe(after delay: TimeInterval) {
    probeScheduleTimer?.invalidate()
    hotRssiPollTimer?.invalidate()
    guard state == .returningHome else { return }
    if isAppInBackground {
      fireSingleRoomProbe()
      return
    }
    let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
      self?.fireSingleRoomProbe()
    }
    RunLoop.main.add(t, forMode: .common)
    probeScheduleTimer = t
  }

  private func fireSingleRoomProbe() {
    guard state == .returningHome, !manualSuspended, !isDemoProfile() else { return }
    guard Date() < deadlineAt, armedWindow?.matchesRoom(in: activeProfileDict()) == true else {
      hardSleep(reason: "归家待命已结束", notify: false)
      return
    }
    intentionalProbePause = false
    guard central != nil, central.state == .poweredOn else {
      if !isAppInBackground {
        scheduleNextRoomProbe(after: 1.2)
      }
      return
    }
    let knownID = UUID(uuidString: activeProfileDict()["ios_id"] ?? "")
    if let p = roomPeripheral ?? knownID.flatMap({ central.retrievePeripherals(withIdentifiers: [$0]).first }) {
      roomPeripheral = p
      p.delegate = self
      switch p.state {
      case .connected:
        requestRoomRssi(on: p)
      case .disconnected:
        central.connect(p, options: nil)
      default:
        break // Already pending, or waiting for didDisconnect before reconnecting.
      }
    } else if !central.isScanning {
      let services = gateBleTarget == nil ? [roomServiceUUID] : [gateServiceUUID, roomServiceUUID]
      central.scanForPeripherals(withServices: services, options: nil)
    }
  }

  private func discoverRoomServicesIfNeeded(_ peripheral: CBPeripheral) {
    guard peripheral === roomPeripheral, peripheral.state == .connected,
          state != .idle, !sentRoomPacket, roomHandshake.begin() else { return }
    let timer = Timer(timeInterval: 2.0, repeats: false) { [weak self, weak peripheral] timer in
      guard let self, let peripheral, self.handshakeTimer === timer else { return }
      self.roomHandshakeFailed(peripheral, reason: "握手超时")
    }
    handshakeTimer = timer
    RunLoop.main.add(timer, forMode: .common)
    peripheral.discoverServices([roomServiceUUID])
  }

  private func clearRoomCharacteristics() {
    handshakeTimer?.invalidate()
    handshakeTimer = nil
    roomWriteCh = nil
    roomNotifyCh = nil
    roomNotifyReadyAt = nil
  }

  private func roomHandshakeFailed(_ peripheral: CBPeripheral, reason: String) {
    guard peripheral === roomPeripheral, peripheral.state == .connected,
          state != .idle, !manualSuspended else { return }
    let recovery = roomHandshake.failed(sentPacket: sentRoomPacket)
    clearRoomCharacteristics()
    switch recovery {
    case .retry:
      log("房门\(reason)，重新发现服务")
      roomHasWritten = false
      discoverRoomServicesIfNeeded(peripheral)
    case .reconnect, .stop:
      // didDisconnect resumes sensing only if nothing has been transmitted.
      log("房门\(reason)，断开本次连接")
      intentionalProbePause = false
      central.cancelPeripheralConnection(peripheral)
    }
  }

  private func requestRoomRssi(on peripheral: CBPeripheral) {
    guard state == .returningHome, peripheral === roomPeripheral, peripheral.state == .connected else { return }
    singleProbeGuardTimer?.invalidate()
    let gt = Timer(timeInterval: 3.0, repeats: false) { [weak self] _ in
      guard let self = self, self.state == .returningHome,
            let p = self.roomPeripheral, p.state == .connected else { return }
      if self.rssiRetryCount == 0 {
        self.rssiRetryCount = 1
        self.requestRoomRssi(on: p)
      } else if self.isAppInBackground {
        self.log("后台测距响应超时，立即重挂蓝牙直连")
        self.intentionalProbePause = false
        self.cancelRoomBleOnly(clearPeripheralRef: false)
      } else {
        self.intentionalProbePause = true
        self.cancelRoomBleOnly()
        self.scheduleNextRoomProbe(after: 1.5)
      }
    }
    RunLoop.main.add(gt, forMode: .common)
    singleProbeGuardTimer = gt
    peripheral.readRSSI()
  }

  private func continueConnectedTracking(
    for peripheral: CBPeripheral,
    interval: TimeInterval,
    near: Bool,
    currentRssi: Int?
  ) {
    let inBg = isAppInBackground
    if !isHotStandby {
      isHotStandby = true
      hotStandbyStartedAt = Date()
      if let rssi = currentRssi {
        log(inBg
          ? "熄屏后台连上门锁（\(rssi) dBm），保持蓝牙直连与预握手持续测距"
          : "靠近房门（\(rssi) dBm），开始持续测距")
      }
    }

    if near != isLiveActivityNear {
      isLiveActivityNear = near
      updateLiveActivity(
        phase: near ? "hotStandby" : "sensing",
        subtitle: near ? "再走近一点，钥匙会尝试开门" : "走到房门前，钥匙会尝试开门"
      )
    }

    discoverRoomServicesIfNeeded(peripheral)
    if Date().timeIntervalSince(prefetchedAt) > 45.0 {
      ensureRoomCommand(maxAge: 45.0, completion: nil)
    }

    let maxHold: TimeInterval = inBg ? 25.0 : 12.0
    if Date().timeIntervalSince(hotStandbyStartedAt) > maxHold {
      if inBg {
        log("后台连续测距满 \(Int(maxHold)) 秒未达门前，无缝重挂蓝牙监听")
        intentionalProbePause = false
        cancelRoomBleOnly(clearPeripheralRef: false)
      } else {
        intentionalProbePause = true
        isLiveActivityNear = false
        cancelRoomBleOnly()
        updateLiveActivity(phase: "sensing", subtitle: "走到房门前，钥匙会尝试开门")
        scheduleNextRoomProbe(after: 2.0)
      }
      return
    }

    hotRssiPollTimer?.invalidate()
    let remaining = inBg ? (bgTask == .invalid ? 0 : UIApplication.shared.backgroundTimeRemaining) : nil
    switch roomPolling.next(interval: interval, backgroundTime: remaining) {
    case .readNow:
      requestRoomRssi(on: peripheral)
      return
    case .reconnect:
      intentionalProbePause = false
      cancelRoomBleOnly(clearPeripheralRef: false)
      return
    case .wait:
      break
    }
    let poll = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
      guard let self, self.state == .returningHome, self.isHotStandby,
            let p = self.roomPeripheral, p.state == .connected else { return }
      self.requestRoomRssi(on: p)
    }
    RunLoop.main.add(poll, forMode: .common)
    hotRssiPollTimer = poll
  }

  private func cancelRoomBleOnly(clearPeripheralRef: Bool = true) {
    unlockAttemptID = nil
    sentRoomPacket = false
    rssiRetryCount = 0
    singleProbeGuardTimer?.invalidate()
    singleProbeGuardTimer = nil
    hotRssiPollTimer?.invalidate()
    hotRssiPollTimer = nil
    isHotStandby = false
    if central != nil, central.state == .poweredOn, central.isScanning, gateBleTarget == nil {
      central.stopScan()
    }
    if let p = roomPeripheral {
      if p.state == .connecting || p.state == .connected {
        central.cancelPeripheralConnection(p)
      }
      if clearPeripheralRef {
        roomPeripheral = nil
      }
    }
    clearRoomCharacteristics()
    roomHandshake = RoomHandshake()
    roomPolling = RoomPolling()
    roomHasWritten = false
  }

  // MARK: - Shortcut: Direct Room Unlock (走廊丢垃圾回屋一键直开)
  func performDirectUnlock(completion: @escaping (Result<String, Error>) -> Void) {
    DispatchQueue.main.async {
      self.start()
      let prof = self.activeProfileDict()
      guard !(prof["token"] ?? "").isEmpty else {
        completion(.failure(NSError(domain: "com.luchong.smartstaykey", code: -2, userInfo: [NSLocalizedDescriptionKey: "尚未绑定房源凭证，请先打开乐寓钥匙完成配置"])))
        return
      }
      if self.isDemoProfile() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        completion(.success("演示模式：房门已模拟开启"))
        return
      }
      self.renewBgTask()
      self.armedWindow = nil
      self.directRoomCompletion = completion
      self.defaults.removeObject(forKey: self.savedWindowKey)
      self.state = .unlockingRoom
      self.ensureRoomCommand(maxAge: 0, completion: nil)

      self.directRoomTimer?.invalidate()
      let dt = Timer(timeInterval: 9.0, repeats: false) { [weak self] _ in
        guard let self = self, let cb = self.directRoomCompletion else { return }
        self.directRoomCompletion = nil
        self.hardSleep(reason: "快捷指令直开房门超时，已恢复休眠", notify: false)
        cb(.failure(NSError(domain: "com.luchong.smartstaykey", code: -3, userInfo: [NSLocalizedDescriptionKey: "未连上房门锁蓝牙，请站在房门边重试"])))
      }
      RunLoop.main.add(dt, forMode: .common)
      self.directRoomTimer = dt

      if let iosId = prof["ios_id"],
         let u = UUID(uuidString: iosId),
         let p = self.central.retrievePeripherals(withIdentifiers: [u]).first {
        self.roomPeripheral = p
        p.delegate = self
        self.central.connect(p, options: nil)
      } else if self.central.state == .poweredOn {
        self.central.scanForPeripherals(withServices: [self.roomServiceUUID], options: nil)
      }
    }
  }

  // MARK: - Zero-Wait Doorstep Unlock Execution
  private func executeInstantRoomUnlock(_ peripheral: CBPeripheral) {
    renewBgTask()
    singleProbeGuardTimer?.invalidate()
    probeScheduleTimer?.invalidate()
    hotRssiPollTimer?.invalidate()
    isHotStandby = false
    let attempt = UUID()
    unlockAttemptID = attempt
    sentRoomPacket = false
    defaults.removeObject(forKey: savedWindowKey)
    state = .unlockingRoom
    roomHasWritten = false
    roomUsedPrefetch = false

    unlockSessionTimer?.invalidate()
    let ut = Timer(timeInterval: 8.5, repeats: false) { [weak self] _ in
      guard let self = self, self.state == .unlockingRoom, self.unlockAttemptID == attempt else { return }
      if let cb = self.directRoomCompletion {
        self.directRoomCompletion = nil
        self.hardSleep(reason: "直开房门响应超时，已休眠", notify: false)
        cb(.failure(NSError(domain: "com.luchong.smartstaykey", code: -4, userInfo: [NSLocalizedDescriptionKey: "门锁未确认，请再按一次"])))
      } else if Date() < self.deadlineAt {
        self.log("门前写指令未确认，0.8 秒后快速重试...")
        self.resumeRoomStandby(retryAfter: 0.8)
      } else {
        self.hardSleep(reason: "开锁超时且待命窗口结束，已休眠", notify: true)
      }
    }
    RunLoop.main.add(ut, forMode: .common)
    unlockSessionTimer = ut

    discoverRoomServicesIfNeeded(peripheral)

    // 单飞取包：若内存已有 80s 内新鲜包则 0ms 直发；若在途请求则挂载回调，绝不双发互踢！
    if let pkts = prefetchedPackets, !pkts.isEmpty, Date().timeIntervalSince(prefetchedAt) <= 80.0 {
      if roomServicesReady {
        tryWriteRoomPackets(packets: pkts, isFromPrefetch: true)
      }
    } else {
      fetchDoorstepCommand(attempt, on: peripheral, retry: true)
    }
  }

  private func fetchDoorstepCommand(_ attempt: UUID, on peripheral: CBPeripheral, retry: Bool) {
    ensureRoomCommand(maxAge: 0) { [weak self] result in
      guard let self, self.canWriteRoom(attempt, on: peripheral),
            !self.roomHasWritten, !self.sentRoomPacket else { return }
      switch result {
      case .packets(let packets):
        self.tryWriteRoomPackets(packets: packets, isFromPrefetch: false)
      case .temporaryFailure where retry:
        self.log("门前未取到指令，重试一次")
        self.fetchDoorstepCommand(attempt, on: peripheral, retry: false)
      default:
        // Keep the session timeout as backoff for a sustained outage.
        self.log("未取得有效开门指令")
      }
    }
  }

  private func resumeRoomStandby(retryAfter delay: TimeInterval) {
    unlockSessionTimer?.invalidate()
    intentionalProbePause = !isAppInBackground
    cancelRoomBleOnly(clearPeripheralRef: !isAppInBackground)
    prefetchedPackets = nil
    state = .returningHome
    saveActiveWindow()
    scheduleNextRoomProbe(after: delay)
  }

  private func canWriteRoom(_ attempt: UUID, on peripheral: CBPeripheral) -> Bool {
    guard state == .unlockingRoom, unlockAttemptID == attempt,
          roomPeripheral === peripheral, peripheral.state == .connected else { return false }
    if directRoomCompletion == nil &&
        (Date() >= deadlineAt.addingTimeInterval(6) || armedWindow?.matchesRoom(in: activeProfileDict()) != true) {
      hardSleep(reason: "归家待命已结束", notify: false)
      return false
    }
    return true
  }

  private func tryWriteRoomPackets(packets: [[UInt8]], isFromPrefetch: Bool) {
    guard !roomHasWritten, roomServicesReady, let readyAt = roomNotifyReadyAt, let attempt = unlockAttemptID,
          let p = roomPeripheral, let wCh = roomWriteCh, canWriteRoom(attempt, on: p) else { return }

    renewBgTask()
    roomHasWritten = true
    roomUsedPrefetch = isFromPrefetch

    // 核心提速：若预握手阶段早已完成 Notify 订阅满 0.40s，直接同步发首包，零等待触发！
    let elapsedNotify = Date().timeIntervalSince(readyAt)
    let settleDelay = max(0.0, 0.40 - elapsedNotify)

    let sendAllPackets = { [weak self] in
      guard let self = self, self.canWriteRoom(attempt, on: p), self.roomServicesReady,
            self.roomWriteCh === wCh, self.roomNotifyReadyAt == readyAt else { return }
      let writeType: CBCharacteristicWriteType = wCh.properties.contains(.write) ? .withResponse : .withoutResponse
      for (idx, pkt) in packets.enumerated() {
        let sendOne = { [weak self] in
          guard let self = self, self.canWriteRoom(attempt, on: p) else { return }
          self.sentRoomPacket = true
          p.writeValue(Data(pkt), for: wCh, type: writeType)
          self.log("极速下发开锁包 \(idx + 1)/\(packets.count)")
        }
        if idx == 0 {
          sendOne()
        } else {
          DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.18, execute: sendOne)
        }
      }

      // 2.2 秒快速兜底检测：若预取包未触发 EE08，立即强制拉取全新实时指令补发
      if isFromPrefetch {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
          guard let self = self, self.canWriteRoom(attempt, on: p), self.roomUsedPrefetch else { return }
          self.log("预取包未响应，立即拉取实时新指令补发...")
          self.prefetchedPackets = nil
          self.prefetchedAt = .distantPast
          self.roomHasWritten = false
          self.roomUsedPrefetch = false
          self.ensureRoomCommand(maxAge: 0) { [weak self] fresh in
            guard let self = self, self.canWriteRoom(attempt, on: p), case .packets(let fresh) = fresh else { return }
            self.tryWriteRoomPackets(packets: fresh, isFromPrefetch: false)
          }
        }
      }
    }

    if settleDelay <= 0.005 {
      sendAllPackets()
    } else {
      DispatchQueue.main.asyncAfter(deadline: .now() + settleDelay, execute: sendAllPackets)
    }
  }

  private func onRoomUnlockSucceeded() {
    unlockSessionTimer?.invalidate()
    directRoomTimer?.invalidate()
    let lockId = prefetchedLockId
    let rssiSnap = lastRoomRssi

    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    log("收到 EE08 确认，房门已秒开！（信号 \(rssiSnap) dBm）")

    if let cb = directRoomCompletion {
      directRoomCompletion = nil
      hardSleep(reason: "快捷指令解锁房门完成，已进入彻底休眠", notify: false)
      cb(.success("房门已解锁"))
    } else {
      finishLiveActivityOnUnlock()
      notifyUser(
        title: "房门已开，欢迎回家",
        body: "这次归家待命已结束。"
      )
      hardSleep(
        reason: "已进家门，所有蓝牙与后台检测已彻底休眠",
        notify: false,
        endLiveActivityImmediately: false
      )
    }

    reportRoomUnlockRecord(lockId: lockId)
  }

  // MARK: - HTTP Helpers (3-Tier wxMiniAppId Fallback + Single-Flight Command Coalescing)
  private func resolveWxMiniAppId(from prof: [String: String]) -> String {
    if let appId = prof["wx_app_id"], !appId.isEmpty {
      return appId
    }
    if let cached = defaults.string(forKey: "flutter.cached_wx_app_id") ?? defaults.string(forKey: "cached_wx_app_id"),
       !cached.isEmpty {
      return cached
    }
    if dartDefinedWxAppId.isEmpty {
      dartDefinedWxAppId = Self.extractDartDefine("WX_MINI_APP_ID")
    }
    return dartDefinedWxAppId
  }

  private func apiHeaders(from prof: [String: String]) -> [String: String] {
    var headers: [String: String] = [
      "applet-token": prof["token"] ?? "",
      "tenantId": prof["tenant_id"] ?? "",
      "companyId": prof["company_id"] ?? "",
      "customerId": prof["customer_id"] ?? "",
      "businessType": "1",
      "cohabitId": "0",
      "sessionId": "",
      "platform": "MiniApp",
      "version": "1",
      "Content-Type": "application/json; charset=UTF-8",
      "model": "microsoft",
      "system": "Windows 11 x64",
      "appVersion": "4.1.15.13",
      "User-Agent": userAgent,
    ]
    let appId = resolveWxMiniAppId(from: prof)
    if !appId.isEmpty {
      headers["wxMiniAppId"] = appId
    }
    return headers
  }

  /// 单飞获取/保鲜房门一次性指令包：杜绝并发请求导致旧包被服务端作废
  private func discardRoomCommands() {
    commandRequestID = nil
    commandRequest?.cancel()
    commandRequest = nil
    prefetchedPackets = nil
    prefetchedLockId = nil
    prefetchedAt = .distantPast
    let waiters = pendingCommandWaiters
    pendingCommandWaiters.removeAll()
    for waiter in waiters { waiter(.rejected) }
  }

  private func ensureRoomCommand(maxAge: TimeInterval, completion: ((RoomCommandResult) -> Void)?) {
    if maxAge > 0,
       let pkts = prefetchedPackets,
       !pkts.isEmpty,
       Date().timeIntervalSince(prefetchedAt) <= maxAge {
      completion?(.packets(pkts))
      return
    }
    if let completion = completion {
      pendingCommandWaiters.append(completion)
    }
    if commandRequestID != nil { return }

    let prof = activeProfileDict()
    guard !(prof["token"] ?? "").isEmpty,
          let url = URL(string: baseUrl + pathOpen) else {
      let waiters = pendingCommandWaiters
      pendingCommandWaiters.removeAll()
      for w in waiters { w(.rejected) }
      return
    }

    let requestID = UUID()
    commandRequestID = requestID
    var req = URLRequest(url: url, timeoutInterval: 4.8)
    req.httpMethod = "POST"
    req.allHTTPHeaderFields = apiHeaders(from: prof)
    req.httpBody = Data("{}".utf8)

    commandRequest = httpSession.dataTask(with: req) { [weak self] data, resp, _ in
      DispatchQueue.main.async {
        guard let self = self, self.commandRequestID == requestID else { return }
        self.commandRequestID = nil
        self.commandRequest = nil
        let waiters = self.pendingCommandWaiters
        self.pendingCommandWaiters.removeAll()

        guard self.state != .idle else {
          for w in waiters { w(.rejected) }
          return
        }

        let httpCode = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let code = json?["code"] as? Int ?? 0
        guard (200...299).contains(httpCode), code == 200,
              let d = json?["data"] as? [String: Any],
              let cmdStr = d["command"] as? String else {
          let failure = RoomCommandResult.failure(httpStatus: httpCode, code: code)
          if case .expired = failure {
            self.notifyUser(title: "通行凭证已过期", body: "凭证已失效，请打开乐寓钥匙更新绑定")
            self.hardSleep(reason: "通行凭证已过期，已中止待命并休眠", notify: false)
          }
          for w in waiters { w(failure) }
          return
        }
        let pkts = Self.parseCommandPackets(cmdStr)
        guard !pkts.isEmpty else {
          for w in waiters { w(.rejected) }
          return
        }
        self.prefetchedLockId = d["id"]
        self.prefetchedPackets = pkts
        self.prefetchedAt = Date()
        self.log("已刷新预备开门指令包（共 \(pkts.count) 包）")
        for w in waiters { w(.packets(pkts)) }
        if self.state == .unlockingRoom && !self.roomHasWritten && self.roomServicesReady {
          self.tryWriteRoomPackets(packets: pkts, isFromPrefetch: false)
        }
      }
    }
    commandRequest?.resume()
  }

  private func reportRoomUnlockRecord(lockId: Any?) {
    guard let lockId = lockId, let url = URL(string: baseUrl + pathRecord) else { return }
    let prof = activeProfileDict()
    var req = URLRequest(url: url, timeoutInterval: 10.0)
    req.httpMethod = "POST"
    req.allHTTPHeaderFields = apiHeaders(from: prof)
    let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date())
    let openTime = String(
      format: "%d-%d-%d %d:%02d:%02d",
      c.year ?? 2026, c.month ?? 1, c.day ?? 1, c.hour ?? 0, c.minute ?? 0, c.second ?? 0
    )
    req.httpBody = try? JSONSerialization.data(withJSONObject: [
      "id": lockId, "openResult": "", "openTime": openTime
    ])
    httpSession.dataTask(with: req) { _, _, _ in }.resume()
  }

  // MARK: - Gate List & Profile Persistence
  private func resolveMainGate() -> GateConfig? {
    let gates = cachedGates
    if !preferredGateId.isEmpty, let g = gates.first(where: { $0.id == preferredGateId }) {
      return g
    }
    return gates.first(where: { $0.deviceName.contains("大门") || $0.deviceName.contains("单元门") })
      ?? gates.first
  }

  private func ensureDefaultMainGateSelected(from gates: [GateConfig]) {
    guard preferredGateId.isEmpty else { return }
    if let main = gates.first(where: { $0.deviceName.contains("大门") || $0.deviceName.contains("单元门") }) ?? gates.first {
      preferredGateId = main.id
    }
  }

  private func clearAllNativeData(result: @escaping FlutterResult) {
    dataGeneration &+= 1
    manualSuspended = false
    pendingIncomingUrl = nil

    // 1. 立即停止归家待命、蓝牙外设连接、定时器与 Live Activity
    hardSleep(
      reason: "已执行清除全部本地数据，恢复休眠",
      notify: false,
      endLiveActivityImmediately: true
    )
    endAllLiveActivitiesImmediately()

    for p in unclaimedRestoredPeripherals where p.state == .connected || p.state == .connecting {
      central?.cancelPeripheralConnection(p)
    }
    unclaimedRestoredPeripherals.removeAll()

    // 2. 取消所有在途网络请求并清空内存缓存
    discardRoomCommands()
    cachedActiveProfile = [:]
    probeCount = 0
    lastRoomRssi = -99

    let purgeKeysAndReply = { [weak self] in
      guard let self = self else {
        result(true)
        return
      }
      let explicitKeys = [
        "au_gates_cache",
        "au_profiles_backup",
        "au_active_backup",
        "au_pending_logs",
        "au_enabled",
        "au_state",
        "au_gate_master_enabled",
        "au_approaching_until",
        "au_cooldown_until",
        "hp_active_room_window",
        "hp_window_minutes",
        "hp_room_rssi_v2",
        "hp_link_app_gate",
        "hp_preferred_gate_id",
        "profiles_v2",
        "active_profile",
        "gate_ios_ids_v1",
        "cached_wx_app_id",
        "custom_token",
        "hide_location_details",
        "ns_theme_mode",
        "flutter.profiles_v2",
        "flutter.active_profile",
        "flutter.gate_ios_ids_v1",
        "flutter.cached_wx_app_id",
        "flutter.custom_token",
        "flutter.hide_location_details",
        "flutter.ns_theme_mode",
      ]
      for key in explicitKeys {
        self.defaults.removeObject(forKey: key)
      }
      for key in self.defaults.dictionaryRepresentation().keys {
        if key.hasPrefix("au_")
          || (key.hasPrefix("hp_") && key != "hp_migrated_v2")
          || key.hasPrefix("cfg_")
          || key.hasPrefix("flutter.cfg_")
          || key.hasPrefix("meter_daily_snapshots_v1")
          || key.hasPrefix("flutter.meter_daily_snapshots_v1") {
          self.defaults.removeObject(forKey: key)
        }
      }
      self.defaults.set(true, forKey: "hp_migrated_v2")
      self.pushStateToFlutter()
      result(true)
    }

    httpSession.getAllTasks { tasks in
      for task in tasks {
        task.cancel()
      }
      DispatchQueue.main.async(execute: purgeKeysAndReply)
    }
  }

  private func fetchGatesFromServerIfNeeded(completion: (() -> Void)?) {
    let prof = activeProfileDict()
    guard !(prof["token"] ?? "").isEmpty,
          let url = URL(string: baseUrl + pathGateList) else {
      completion?()
      return
    }
    let reqGen = dataGeneration
    var req = URLRequest(url: url, timeoutInterval: 6.0)
    req.httpMethod = "GET"
    req.allHTTPHeaderFields = apiHeaders(from: prof)
    httpSession.dataTask(with: req) { [weak self] data, _, _ in
      DispatchQueue.main.async {
        if let self = self,
           self.dataGeneration == reqGen,
           !(self.activeProfileDict()["token"] ?? "").isEmpty,
           let data = data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           (json["code"] as? Int) == 200,
           let list = json["data"] as? [[String: Any]] {
          let parsed = Self.parseGateList(list)
          if !parsed.isEmpty {
            self.cachedGates = parsed
            self.ensureDefaultMainGateSelected(from: parsed)
            self.pushStateToFlutter()
          }
        }
        completion?()
      }
    }.resume()
  }

  private static func parseGateList(_ list: [[String: Any]]) -> [GateConfig] {
    return list.compactMap { d in
      let id = "\(d["id"] ?? "")"
      guard !id.isEmpty else { return nil }
      return GateConfig(
        id: id,
        deviceName: "\(d["deviceName"] ?? "门禁")",
        address: "\(d["address"] ?? "")",
        deviceMac: "\(d["deviceMac"] ?? "")",
        miniKey: "\(d["miniKey"] ?? "")",
        extCommunityId: "\(d["extCommunityId"] ?? "")",
        deviceSn: "\(d["deviceSn"] ?? "")",
        isSupportRemote: "\(d["isSupportRemote"] ?? "0")" == "1"
      )
    }
  }

  private func loadProfileFromDefaults() -> [String: String] {
    let active = defaults.string(forKey: "flutter.active_profile")
      ?? defaults.string(forKey: "active_profile")
      ?? defaults.string(forKey: "au_active_backup")
      ?? ""
    let rawJson = defaults.string(forKey: "flutter.profiles_v2")
      ?? defaults.string(forKey: "profiles_v2")
      ?? defaults.string(forKey: "au_profiles_backup")
      ?? ""
    guard !rawJson.isEmpty,
          let data = rawJson.data(using: .utf8),
          let map = try? JSONSerialization.jsonObject(with: data) as? [String: [String: String]] else {
      return [:]
    }
    return map[active] ?? map.values.first ?? [:]
  }

  private func activeProfileDict() -> [String: String] {
    let fresh = loadProfileFromDefaults()
    if !fresh.isEmpty {
      cachedActiveProfile = fresh
      return fresh
    }
    return cachedActiveProfile
  }

  private func saveRoomIosId(_ iosId: String) {
    guard !iosId.isEmpty else { return }
    cachedActiveProfile["ios_id"] = iosId
    let active = defaults.string(forKey: "flutter.active_profile")
      ?? defaults.string(forKey: "active_profile")
      ?? defaults.string(forKey: "au_active_backup")
      ?? ""
    let rawJson = defaults.string(forKey: "flutter.profiles_v2")
      ?? defaults.string(forKey: "profiles_v2")
      ?? defaults.string(forKey: "au_profiles_backup")
      ?? ""
    guard !active.isEmpty, !rawJson.isEmpty,
          let data = rawJson.data(using: .utf8),
          var map = try? JSONSerialization.jsonObject(with: data) as? [String: [String: String]] else {
      return
    }
    var prof = map[active] ?? [:]
    guard prof["ios_id"] != iosId else { return }
    prof["ios_id"] = iosId
    map[active] = prof
    if let encoded = try? JSONSerialization.data(withJSONObject: map),
       let str = String(data: encoded, encoding: .utf8) {
      defaults.set(str, forKey: "flutter.profiles_v2")
      defaults.set(str, forKey: "au_profiles_backup")
    }
    pushStateToFlutter()
  }

  private func loadGateIosIds() -> [String: String] {
    let raw = defaults.string(forKey: "flutter.gate_ios_ids_v1")
      ?? defaults.string(forKey: "gate_ios_ids_v1")
      ?? ""
    guard !raw.isEmpty,
          let data = raw.data(using: .utf8),
          let map = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
      return [:]
    }
    return map
  }

  private func saveGateIosIds(_ map: [String: String]) {
    if let encoded = try? JSONSerialization.data(withJSONObject: map),
       let str = String(data: encoded, encoding: .utf8) {
      defaults.set(str, forKey: "flutter.gate_ios_ids_v1")
      defaults.set(str, forKey: "gate_ios_ids_v1")
    }
  }

  private static func parseCommandPackets(_ cmdStr: String) -> [[UInt8]] {
    return cmdStr
      .split(separator: ",")
      .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
      .map { hexToBytes($0) }
      .filter { !$0.isEmpty }
  }

  private static func hexToBytes(_ hex: String) -> [UInt8] {
    let clean = hex.replacingOccurrences(of: " ", with: "")
    var out: [UInt8] = []
    var idx = clean.startIndex
    while idx < clean.endIndex {
      let next = clean.index(idx, offsetBy: 2, limitedBy: clean.endIndex) ?? clean.endIndex
      if next > idx, let b = UInt8(clean[idx..<next], radix: 16) {
        out.append(b)
      }
      idx = next
    }
    return out
  }

  private static func advContainsMac(_ advertisementData: [String: Any], macHex: String) -> Bool {
    let clean = macHex.uppercased().replacingOccurrences(of: ":", with: "")
    let bytes = hexToBytes(clean)
    guard bytes.count == 6 else { return false }
    if let mfg = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
       bytesContain(mfg, bytes) {
      return true
    }
    if let svcMap = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
      for d in svcMap.values where bytesContain(d, bytes) {
        return true
      }
    }
    return false
  }

  private static func bytesContain(_ hay: Data, _ needle: [UInt8]) -> Bool {
    guard !needle.isEmpty, hay.count >= needle.count else { return false }
    let arr = [UInt8](hay)
    for i in 0...(arr.count - needle.count) {
      var match = true
      for j in 0..<needle.count where arr[i + j] != needle[j] {
        match = false
        break
      }
      if match { return true }
    }
    return false
  }
}

// MARK: - CBCentralManagerDelegate & CBPeripheralDelegate
extension AutoUnlockManager: CBCentralManagerDelegate, CBPeripheralDelegate {
  func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
    let peripherals = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] ?? []
    unclaimedRestoredPeripherals = peripherals
    let profile = activeProfileDict()
    guard state == .idle, let window = savedWindow,
          window.canResume(profile: profile, now: Date()) else { return }

    if let id = UUID(uuidString: profile["ios_id"] ?? ""),
       let room = peripherals.first(where: { $0.identifier == id }) {
      roomPeripheral = room
      room.delegate = self
      unclaimedRestoredPeripherals.removeAll { $0.identifier == id }
    }
    armedWindow = window
    pipelineStartedAt = window.start
    deadlineAt = window.deadline
    state = .returningHome
    startWindowClock()
    log("已恢复本次归家待命，将继续等待房门")
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    if needsStartupCleanup {
      // Core Bluetooth delivers willRestoreState before its first state update.
      needsStartupCleanup = false
      if state == .idle {
        defaults.removeObject(forKey: savedWindowKey)
        endAllLiveActivitiesImmediately()
      }
    }
    guard central.state == .poweredOn else { return }
    for p in unclaimedRestoredPeripherals where p.state == .connected || p.state == .connecting {
      central.cancelPeripheralConnection(p)
    }
    unclaimedRestoredPeripherals.removeAll()
    if state == .returningHome {
      fireSingleRoomProbe()
    } else if state == .idle && central.isScanning {
      central.stopScan()
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    if let gate = gateBleTarget, Self.advContainsMac(advertisementData, macHex: gate.deviceMac) {
      var map = loadGateIosIds()
      map[gate.id] = peripheral.identifier.uuidString
      saveGateIosIds(map)
      gateBlePeripheral = peripheral
      peripheral.delegate = self
      central.stopScan()
      central.connect(peripheral, options: nil)
      return
    }

    if state != .idle {
      if state == .returningHome && Date() >= deadlineAt {
        hardSleep(reason: "待命窗口已到期，自动恢复休眠", notify: false)
        return
      }
      renewBgTask()
      let prof = activeProfileDict()
      let matchedMac = Self.advContainsMac(advertisementData, macHex: prof["mac"] ?? "")
      let knownID = UUID(uuidString: prof["ios_id"] ?? "")
      if !manualSuspended, roomPeripheral == nil || roomPeripheral === peripheral,
         matchedMac || knownID == peripheral.identifier {
        if matchedMac {
          saveRoomIosId(peripheral.identifier.uuidString)
        }
        roomPeripheral = peripheral
        peripheral.delegate = self
        if gateBleTarget == nil { central.stopScan() }
        central.connect(peripheral, options: nil)
      }
    }
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    if peripheral.identifier == gateBlePeripheral?.identifier {
      peripheral.discoverServices([gateServiceUUID])
      return
    }

    if directRoomCompletion != nil && peripheral.identifier == roomPeripheral?.identifier {
      executeInstantRoomUnlock(peripheral)
      return
    }

    guard state == .returningHome, peripheral.identifier == roomPeripheral?.identifier else {
      central.cancelPeripheralConnection(peripheral)
      return
    }

    if Date() >= deadlineAt {
      hardSleep(reason: "待命窗口已到期，自动恢复休眠", notify: false)
      return
    }

    // 无论前台还是熄屏后台：连上门锁第一时间续期后台保活、预发现特征并预刷新指令，绝不中途断连！
    renewBgTask()
    discoverRoomServicesIfNeeded(peripheral)
    ensureRoomCommand(maxAge: 45.0, completion: nil)
    rssiRetryCount = 0
    requestRoomRssi(on: peripheral)
  }

  func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    if state == .returningHome && peripheral.identifier == roomPeripheral?.identifier && !manualSuspended {
      isHotStandby = false
      roomHandshake = RoomHandshake()
      if isAppInBackground {
        fireSingleRoomProbe()
      } else {
        scheduleNextRoomProbe(after: 1.0)
      }
    }
  }

  func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
    guard peripheral === roomPeripheral else { return }
    if state == .unlockingRoom {
      let message = sentRoomPacket ? "连接已断开，请确认房门是否已开" : "房门连接已断开"
      if let completion = directRoomCompletion {
        directRoomCompletion = nil
        hardSleep(reason: message, notify: false)
        completion(.failure(NSError(domain: "com.luchong.smartstaykey", code: -4,
                                    userInfo: [NSLocalizedDescriptionKey: message])))
      } else if !sentRoomPacket && Date() < deadlineAt && !manualSuspended {
        resumeRoomStandby(retryAfter: 0.8)
      } else {
        let needsConfirmation = sentRoomPacket
        hardSleep(reason: message, notify: false)
        if needsConfirmation { notifyUser(title: "请确认房门状态", body: message) }
      }
      return
    }
    clearRoomCharacteristics()
    roomHandshake = RoomHandshake()
    roomPolling = RoomPolling()
    rssiRetryCount = 0
    singleProbeGuardTimer?.invalidate()
    singleProbeGuardTimer = nil
    hotRssiPollTimer?.invalidate()
    hotRssiPollTimer = nil
    isHotStandby = false

    if state == .returningHome && !manualSuspended && !intentionalProbePause {
      if isAppInBackground {
        fireSingleRoomProbe()
      } else {
        scheduleNextRoomProbe(after: 0.6)
      }
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
    guard peripheral === roomPeripheral, peripheral.state == .connected,
          state == .returningHome else { return }
    singleProbeGuardTimer?.invalidate()
    singleProbeGuardTimer = nil
    rssiRetryCount = 0

    guard !manualSuspended else { return }
    guard Date() < deadlineAt, armedWindow?.matchesRoom(in: activeProfileDict()) == true else {
      hardSleep(reason: "归家待命已结束", notify: false)
      return
    }

    let val = RSSI.intValue
    let rssi = error == nil && (-119 ..< 0).contains(val) ? val : nil
    let nearThreshold = min(hotStandbyEnterRssi, roomRssiThreshold - 8)
    let near = rssi.map { $0 >= nearThreshold } ?? isLiveActivityNear
    if let rssi {
      probeCount += 1
      lastRoomRssi = rssi
      pushStateToFlutter()
    }
    switch roomPolling.proximity(
      rssi: rssi, threshold: roomRssiThreshold, nearThreshold: nearThreshold,
      background: isAppInBackground
    ) {
    case .unlock:
      log("已达到门前信号强度（\(val) dBm），准备开门")
      executeInstantRoomUnlock(peripheral)
    case .trackConnected(let interval):
      continueConnectedTracking(for: peripheral, interval: interval, near: near, currentRssi: rssi)
    case .pauseForeground:
      intentionalProbePause = true
      isLiveActivityNear = false
      cancelRoomBleOnly()
      scheduleNextRoomProbe(after: 1.5)
    case .awaitNextSample:
      // Keep the warm link and its UI through a single missed sample.
      continueConnectedTracking(for: peripheral, interval: 0.20, near: true, currentRssi: rssi)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    if peripheral.identifier == gateBlePeripheral?.identifier {
      guard let services = peripheral.services else { return }
      for s in services where s.uuid == gateServiceUUID {
        peripheral.discoverCharacteristics(nil, for: s)
        return
      }
      for s in services { peripheral.discoverCharacteristics(nil, for: s) }
      return
    }

    guard state != .idle, peripheral === roomPeripheral,
          peripheral.state == .connected, roomHandshake.phase == .services else { return }
    guard error == nil,
          let service = peripheral.services?.first(where: { $0.uuid == roomServiceUUID }) else {
      roomHandshakeFailed(peripheral, reason: "服务发现失败")
      return
    }
    roomHandshake.phase = .characteristics
    peripheral.discoverCharacteristics(nil, for: service)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    if peripheral.identifier == gateBlePeripheral?.identifier, let gate = gateBleTarget {
      guard let chars = service.characteristics else { return }
      for c in chars {
        if gateBleNotifyCh == nil && (c.properties.contains(.notify) || c.properties.contains(.indicate)) {
          gateBleNotifyCh = c
        }
        if gateBleWriteCh == nil && (c.properties.contains(.write) || c.properties.contains(.writeWithoutResponse)) {
          gateBleWriteCh = c
        }
      }
      if let nCh = gateBleNotifyCh, let wCh = gateBleWriteCh, !gateBleSent {
        gateBleSent = true
        peripheral.setNotifyValue(true, for: nCh)
        let pkt = Self.hexToBytes(gate.miniKey)
        let wType: CBCharacteristicWriteType = wCh.properties.contains(.write) ? .withResponse : .withoutResponse
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
          peripheral.writeValue(Data(pkt), for: wCh, type: wType)
        }
      }
      return
    }

    guard state != .idle, peripheral === roomPeripheral, peripheral.state == .connected,
          roomHandshake.phase == .characteristics, service.uuid == roomServiceUUID,
          peripheral.services?.contains(where: { $0 === service }) == true else { return }
    guard error == nil, let chars = service.characteristics else {
      roomHandshakeFailed(peripheral, reason: "特征发现失败")
      return
    }
    for c in chars {
      if roomNotifyCh == nil && (c.properties.contains(.notify) || c.properties.contains(.indicate) || c.uuid == notifyCharUUID) {
        roomNotifyCh = c
      }
      if roomWriteCh == nil && (c.properties.contains(.write) || c.properties.contains(.writeWithoutResponse) || c.uuid == writeCharUUID) {
        roomWriteCh = c
      }
    }
    if let nCh = roomNotifyCh, roomWriteCh != nil {
      roomHandshake.phase = .subscribing
      if nCh.isNotifying {
        roomSubscriptionReady()
      } else {
        peripheral.setNotifyValue(true, for: nCh)
      }
    } else {
      roomHandshakeFailed(peripheral, reason: "缺少读写特征")
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
    guard peripheral === roomPeripheral, peripheral.state == .connected,
          characteristic === roomNotifyCh else { return }
    guard error == nil, characteristic.isNotifying else {
      roomHandshakeFailed(peripheral, reason: "通知订阅失败")
      return
    }
    roomSubscriptionReady()
  }

  private func roomSubscriptionReady() {
    guard state != .idle, !roomServicesReady, roomWriteCh != nil else { return }
    roomNotifyReadyAt = Date()
    handshakeTimer?.invalidate()
    handshakeTimer = nil
    roomHandshake.phase = .ready
    if state == .unlockingRoom, !roomHasWritten, let pkts = prefetchedPackets,
       !pkts.isEmpty, Date().timeIntervalSince(prefetchedAt) <= 80.0 {
      tryWriteRoomPackets(packets: pkts, isFromPrefetch: true)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
    guard let data = characteristic.value else { return }
    let hex = data.map { String(format: "%02X", $0) }.joined()

    if peripheral.identifier == gateBlePeripheral?.identifier, hex.contains(gateAckHex) {
      let mins = windowMinutes
      let cb = gateBleCompletion
      gateBleCompletion = nil
      cleanupGateBleOnly()
      UIImpactFeedbackGenerator(style: .medium).impactOccurred()
      cb?(.success("门禁已开启 · 归家感应 \(mins) 分钟"))
      return
    }

    if state == .unlockingRoom, sentRoomPacket, peripheral === roomPeripheral, characteristic === roomNotifyCh {
      log("锁回包: \(hex)")
      if hex.contains(roomAckHex) {
        onRoomUnlockSucceeded()
      }
    }
  }
}
