import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1000)
  private let profile = ["token": "test", "mac": "00:00:00:00:00:01", "tenant_id": "test-tenant"]

  func testPocketedPhoneStaysConnectedUntilItReachesTheDoor() {
    let readings: [Int?] = [-83, nil, -72, -67, -66]
    let actions = readings.map {
      RoomProximityAction.next(rssi: $0, threshold: -66, nearThreshold: -78, background: true, hotStandby: true)
    }
    XCTAssertEqual(
      actions,
      [.trackConnected(interval: 0.45), .trackConnected(interval: 0.25), .trackConnected(interval: 0.25), .trackConnected(interval: 0.25), .unlock]
    )
  }

  func testForegroundUsesTwoGearPollingWhileBackgroundStaysConnected() {
    XCTAssertEqual(RoomProximityAction.next(rssi: -84, threshold: -66, nearThreshold: -78, background: false, hotStandby: false),
                   .pauseForeground)
    XCTAssertEqual(RoomProximityAction.next(rssi: -72, threshold: -66, nearThreshold: -78, background: false, hotStandby: false),
                   .trackConnected(interval: 0.20))
    XCTAssertEqual(RoomProximityAction.next(rssi: nil, threshold: -66, nearThreshold: -78, background: false, hotStandby: true),
                   .awaitNextSample)
  }

  func testRestoredWindowHonorsOriginalDeadline() throws {
    let deadline = start.addingTimeInterval(240)
    let window = try XCTUnwrap(RoomStandbyWindow(start: start, deadline: deadline, profile: profile))
    let saved = try JSONEncoder().encode(window)
    let restored = try JSONDecoder().decode(RoomStandbyWindow.self, from: saved)
    XCTAssertTrue(restored.canResume(profile: profile, now: deadline.addingTimeInterval(-1)))
    XCTAssertFalse(restored.canResume(profile: profile, now: deadline))
    XCTAssertFalse(restored.canResume(profile: profile, now: start.addingTimeInterval(-1)))
  }

  func testRestorationOnlyResumesMatchingAuthorizedRoom() throws {
    let window = try XCTUnwrap(RoomStandbyWindow(start: start, deadline: start.addingTimeInterval(60), profile: profile))
    for change in [["token": ""], ["token": "DEMO_MODE_TOKEN"], ["mac": "000000000002"], ["tenant_id": "other"]] {
      XCTAssertFalse(window.canResume(profile: profile.merging(change) { _, new in new }, now: start))
    }
    XCTAssertNil(RoomStandbyWindow(start: start, deadline: start.addingTimeInterval(60), profile: ["token": "test"]))
  }
}
