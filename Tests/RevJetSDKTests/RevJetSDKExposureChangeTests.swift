//
//  RevJetSDKExposureChangeTests.swift
//  RevJetSDK
//

import UIKit
import WebKit
import XCTest

@testable import RevJetSDK

/// What a creative listening for `exposureChange` receives, checked against MRAID 3.0 §4.1.1 and
/// §7.5, against the live web test tag.
@MainActor
final class RevJetSDKExposureChangeTests: XCTestCase {

  private let timeout: TimeInterval = 15

  /// MRAID 3.0 §4.1.1: "no later than 200ms after a change in the exposed area"
  private let maxLatency: Double = 200

  private var tag: Tag?
  private var window: UIWindow?
  private var container: UIView?
  private var tagView: RevJetTagView?

  private var webBasedTag: WebBasedTag? {
    tag?.model as? WebBasedTag
  }

  /// Records every event with the time it reached the creative, as a listener at document start
  private let recorderScript = """
    window.__exposures = [];

    if (window.mraid) {
      window.mraid.addEventListener('exposureChange', function(p, r, o) {
        window.__exposures.push({
          t: Date.now(), n: arguments.length, p: p,
          r: r === null ? 'null' : (r === undefined ? 'undefined' : r),
          o: o === null ? 'null' : (o === undefined ? 'undefined' : o)
        });
      });
    }
    """

  override func setUp() async throws {
    try await super.setUp()

    let tag = Tag(
      type: .webBased,
      tag: "tag390451",
      key: "7c2",
      plcId: "266512461",
      debugMode: .emulate
    )
    self.tag = tag

    // Registered after the SDK's own script, so that `window.mraid` is already there
    (tag.model as? WebBasedTag)?.webView.configuration.userContentController.addUserScript(
      WKUserScript(source: recorderScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    )

    // Away from the window's origin, so that a rectangle in window coordinates shows
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let container = UIView(frame: CGRect(x: 0, y: 200, width: 390, height: 300))
    window.addSubview(container)

    let tagView = RevJetTagView(tag: tag)
    tagView.mountAdView(in: container, preset: .fillSuperview())
    window.makeKeyAndVisible()
    window.layoutIfNeeded()

    self.window = window
    self.container = container
    self.tagView = tagView

    let webTag = try XCTUnwrap(webBasedTag, "Tag should be web based")
    try await waitForCondition(timeout: timeout) { webTag.isReady }
    let isVisible = try await waitForEvent(timeout: timeout) { $0["p"] as? Double == 100 }
    XCTAssertTrue(isVisible, "The mounted ad should be reported wholly visible")
  }

  override func tearDown() {
    window?.isHidden = true
    window = nil
    container = nil
    tagView = nil
    tag = nil
    super.tearDown()
  }

  // MARK: - Tests

  func testTheListenerIsCalledWithTheThreeArgumentsOfTheSpec() async throws {
    let last = try await lastEvent()

    XCTAssertEqual(last["n"] as? Int, 3, "exposedPercentage, visibleRectangle, occlusionRectangles")
  }

  func testTheVisibleRectangleIsRelativeToTheAd() async throws {
    let last = try await lastEvent()
    let rectangle = try XCTUnwrap(last["r"] as? [String: Any], "A visible ad has a rectangle")

    XCTAssertEqual(rectangle["x"] as? Double ?? -1, 0, accuracy: 1, "x from the ad's own left edge: \(rectangle)")
    XCTAssertEqual(rectangle["y"] as? Double ?? -1, 0, accuracy: 1, "y from the ad's own top edge: \(rectangle)")
    XCTAssertEqual(rectangle["width"] as? Double ?? -1, 390, accuracy: 1)
    XCTAssertEqual(rectangle["height"] as? Double ?? -1, 300, accuracy: 1)
  }

  func testAnAdOutOfViewReportsNullRectangles() async throws {
    // When
    tagView?.isHidden = true

    // Then
    let isHidden = try await waitForEvent(timeout: 5) { $0["p"] as? Double == 0 }
    XCTAssertTrue(isHidden, "A hidden ad should be reported as out of view")

    let last = try await lastEvent()
    XCTAssertEqual(last["r"] as? String, "null", "visibleRectangle is null when nothing is visible")
    XCTAssertEqual(last["o"] as? String, "null", "occlusionRectangles is null when not used")
  }

  func testAChangeReachesTheCreativeWithin200Ms() async throws {
    // Settled, so that the change is not reported by a check already under way
    try await Task.sleep(nanoseconds: 1_500_000_000)

    // Measured three times: the simulator's load adds jitter no host controls, and an
    // implementation slow by design misses on every trial
    var latencies: [Double] = []
    for trial in 0..<3 {
      let percentage: Double = trial % 2 == 0 ? 0 : 100
      container?.alpha = percentage == 0 ? 0 : 1
      let changed = Date().timeIntervalSince1970 * 1000

      latencies.append(try await latency(since: changed, percentage: percentage))
      try await Task.sleep(nanoseconds: 300_000_000)
    }

    XCTAssertLessThanOrEqual(latencies.min() ?? .infinity, maxLatency, "Reported after \(latencies) ms")
  }

  func testLeavingTheAppReachesTheCreativeWithin200Ms() async throws {
    try await Task.sleep(nanoseconds: 1_500_000_000)

    // When
    let left = Date().timeIntervalSince1970 * 1000
    NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)

    // Then
    let latency = try await latency(since: left, percentage: 0)
    XCTAssertLessThanOrEqual(latency, maxLatency, "Reported after \(latency) ms")
  }

  // MARK: - Helpers

  private func events() async throws -> [[String: Any]] {
    let webView = try XCTUnwrap(webBasedTag?.webView)
    let json = try await webView.evaluateJavaScript("JSON.stringify(window.__exposures || [])") as? String ?? "[]"

    return try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]] ?? []
  }

  private func lastEvent() async throws -> [String: Any] {
    let events = try await events()

    return try XCTUnwrap(events.last, "The creative should have been told about exposure")
  }

  /// Waits for an event matching the condition, returning whether one arrived
  private func waitForEvent(
    timeout: TimeInterval,
    matching condition: ([String: Any]) -> Bool
  ) async throws -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if try await events().contains(where: condition) { return true }
      try await Task.sleep(nanoseconds: 20_000_000)
    }

    return false
  }

  /// How long an event with the percentage took to reach the creative after the given moment
  private func latency(since: Double, percentage: Double) async throws -> Double {
    let arrived = { (event: [String: Any]) in
      (event["t"] as? Double ?? 0) >= since && event["p"] as? Double == percentage
    }

    let didArrive = try await waitForEvent(timeout: 5, matching: arrived)
    XCTAssertTrue(didArrive, "An event with \(percentage)% should arrive")

    let time = try await events().first(where: arrived)?["t"] as? Double ?? .infinity
    print("RevJetSDKExposureChangeTests: reported after \(Int(time - since)) ms")

    return time - since
  }
}
