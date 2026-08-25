//
//  RevJetSDKMRAIDTests.swift
//  RevJetSDK
//

import UIKit
import WebKit
import XCTest

@testable import RevJetSDK

/// Covers the MRAID surface the SDK exposes to a creative.
@MainActor
final class RevJetSDKMRAIDTests: XCTestCase {

  // MARK: - Properties
  private let timeout: TimeInterval = 15

  private var tag: Tag?
  private var window: UIWindow?
  private var tagView: RevJetTagView?

  private var webBasedTag: WebBasedTag? {
    tag?.model as? WebBasedTag
  }

  /// Records what an ad registering at document start observes
  private let recorderScript = """
    window.__revjetReadyState = 'not fired';
    window.__revjetViewableEvents = [];

    if (window.mraid) {
      window.mraid.addEventListener('ready', function() {
        window.__revjetReadyState = window.mraid.getState();
      });
      window.mraid.addEventListener('viewableChange', function(viewable) {
        window.__revjetViewableEvents.push(viewable);
      });
    }
    """

  // MARK: - Setup & Teardown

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

    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let tagView = RevJetTagView(tag: tag)
    tagView.mountAdView(in: window, preset: .fillSuperview())
    window.makeKeyAndVisible()
    window.layoutIfNeeded()

    self.window = window
    self.tagView = tagView
  }

  override func tearDown() {
    window?.isHidden = true
    window = nil
    tagView = nil
    tag = nil
    super.tearDown()
  }

  // MARK: - Tests

  func testReadyIsFiredOnceTheTagHasLeftTheLoadingState() async throws {
    // Given
    let webView = try await readyWebView()

    // When
    let readyState = try await evaluate("window.__revjetReadyState", in: webView)

    // Then
    XCTAssertEqual(
      readyState,
      "default",
      "An ad that registers for `ready` before the host fires it must not see `loading`"
    )
  }

  func testMraidProvidesTheMethodsOurAdsCall() async throws {
    // Given
    let webView = try await readyWebView()
    let methods = [
      "getVersion", "getState", "getPlacementType", "isViewable",
      "open", "close", "useCustomClose", "setSupports", "setScreenSize",
      "addEventListener", "removeEventListener", "getCurrentAppOrientation",
      "getExpandProperties", "setExpandProperties",
      "getOrientationProperties", "setOrientationProperties",
    ]

    // When
    let missing = try await evaluate(
      "\(methods).filter(function(m) { return typeof window.mraid[m] !== 'function' }).join(',')",
      in: webView
    )

    // Then
    XCTAssertEqual(missing, "", "Every method our ads call should be implemented")
  }

  func testPlacementTypeIsInline() async throws {
    // Given
    let webView = try await readyWebView()

    // Then
    let placementType = try await evaluate("window.mraid.getPlacementType()", in: webView)
    XCTAssertEqual(placementType, "inline")
  }

  func testAppOrientationIsReported() async throws {
    // Given
    let webView = try await readyWebView()

    // When
    let orientation = try await evaluate(
      "JSON.stringify(window.mraid.getCurrentAppOrientation())",
      in: webView
    )

    // Then
    XCTAssertEqual(orientation, #"{"orientation":"portrait","locked":true}"#)
  }

  func testExpandPropertiesDefaultToTheScreenSize() async throws {
    // Given
    let webView = try await readyWebView()

    // When
    let width = try await evaluate("window.mraid.getExpandProperties().width", in: webView)
    let isModal = try await evaluate("window.mraid.getExpandProperties().isModal", in: webView)

    // Then
    XCTAssertEqual(
      try XCTUnwrap(Double(width)),
      Double(UIScreen.main.bounds.width),
      accuracy: 0.5,
      "Unset sizes report the screen size"
    )
    XCTAssertEqual(isModal, "true", "`isModal` is read only and always reported")
  }

  func testExpandPropertiesAreStored() async throws {
    // Given
    let webView = try await readyWebView()

    // When
    let stored = try await evaluate(
      """
      (function() {
        window.mraid.setExpandProperties({ width: 100, height: 200, useCustomClose: true, isModal: false });
        var properties = window.mraid.getExpandProperties();
        return [properties.width, properties.height, properties.useCustomClose, properties.isModal].join(',');
      })()
      """,
      in: webView
    )

    // Then
    XCTAssertEqual(stored, "100,200,true,true", "`isModal` should stay read only")
  }

  func testOrientationPropertiesAreStored() async throws {
    // Given
    let webView = try await readyWebView()

    // When
    let stored = try await evaluate(
      """
      (function() {
        window.mraid.setOrientationProperties({ allowOrientationChange: false, forceOrientation: 'landscape' });
        return JSON.stringify(window.mraid.getOrientationProperties());
      })()
      """,
      in: webView
    )

    // Then
    XCTAssertEqual(stored, #"{"allowOrientationChange":false,"forceOrientation":"landscape"}"#)
  }

  func testViewableChangeIsReportedWhenTheAdLeavesTheScreen() async throws {
    // Given
    let webView = try await readyWebView()
    let becameViewable = try await evaluate(
      "window.mraid.isViewable()",
      in: webView,
      until: "true"
    )
    XCTAssertTrue(becameViewable, "A mounted ad should be reported as viewable")

    // When the application is no longer active
    NotificationCenter.default.post(
      name: UIApplication.willResignActiveNotification,
      object: nil
    )

    // Then
    let stoppedBeingViewable = try await evaluate(
      "window.mraid.isViewable()",
      in: webView,
      until: "false"
    )
    XCTAssertTrue(stoppedBeingViewable, "The ad is not viewable while the app is inactive")
    let events = try await evaluate("window.__revjetViewableEvents.join(',')", in: webView)
    XCTAssertEqual(events, "true,false", "The ad should be told when viewability changes")
  }

  func testSupportsReportsWhatTheContainerImplements() async throws {
    // Given
    let webView = try await readyWebView()

    // Then
    let unsupported = try await evaluate(
      """
      ['calendar', 'storePicture', 'vpaid', 'location', 'notAFeature']
        .filter(function(feature) { return window.mraid.supports(feature) })
        .join(',')
      """,
      in: webView
    )
    XCTAssertEqual(unsupported, "", "Features this container does not implement report false")

    let inlineVideo = try await evaluate("window.mraid.supports('inlineVideo')", in: webView)
    XCTAssertEqual(inlineVideo, "true", "The web view is configured to play video in place")

    let sms = try await evaluate("window.mraid.supports('sms')", in: webView)
    XCTAssertEqual(
      sms,
      "\(UIApplication.shared.canOpenURL(URL(string: "sms://")!))",
      "Protocol support should follow the device"
    )
  }

  func testLinksWithoutARedirectAreHandedOverAsTheyAre() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let webView = try await readyWebView()

    let clicked = expectation(description: "The link is reported")
    clicked.assertForOverFulfill = false
    var clickedURL: URL?
    tag.onClick = {
      clickedURL = $0
      clicked.fulfill()
    }

    // When
    _ = try await evaluate("(window.mraid.open('tel:+15550100'), 'opened')", in: webView)

    // Then
    await fulfillment(of: [clicked], timeout: timeout)
    XCTAssertEqual(clickedURL?.absoluteString, "tel:+15550100")
  }

  func testUnsupportedMethodsReportAnErrorInsteadOfBeingAbsent() async throws {
    // Given
    let webView = try await readyWebView()
    let unsupported = [
      "expand", "resize", "unload", "playVideo", "storePicture",
      "createCalendarEvent", "setResizeProperties", "getResizeProperties", "getLocation",
    ]

    // When every one of them is called
    let reported = try await evaluate(
      """
      (function() {
        var actions = [];
        window.mraid.addEventListener('error', function(message, action) { actions.push(action) });
        \(unsupported).forEach(function(name) { window.mraid[name]() });
        return actions.join(',');
      })()
      """,
      in: webView
    )

    // Then
    XCTAssertEqual(
      reported,
      unsupported.joined(separator: ","),
      "Calling an unsupported method should raise an MRAID error, not a TypeError"
    )
    let location = try await evaluate("window.mraid.getLocation()", in: webView)
    XCTAssertEqual(location, "-1", "An unavailable location is reported as -1")
  }

  func testContainerGeometryIsReported() async throws {
    // Given
    let window = try XCTUnwrap(self.window, "Window should be created")
    let webView = try await readyWebView()

    let size = "\(Int(window.bounds.width)),\(Int(window.bounds.height))"

    // Then
    let position = try await evaluate(
      "(function() { var p = window.mraid.getCurrentPosition(); return [p.x, p.y, p.width, p.height].join(',') })()",
      in: webView,
      until: "0,0,\(size)"
    )
    XCTAssertTrue(position, "The ad fills the window it was mounted in")

    let maxSize = try await evaluate(
      "(function() { var s = window.mraid.getMaxSize(); return [s.width, s.height].join(',') })()",
      in: webView
    )
    XCTAssertEqual(maxSize, size)

    let screenSize = try await evaluate("window.mraid.getScreenSize().width", in: webView)
    XCTAssertEqual(try XCTUnwrap(Double(screenSize)), Double(UIScreen.main.bounds.width), accuracy: 0.5)
  }

  // MARK: - Helper Methods

  /// The tag's web view, once MRAID has been initialized in it
  private func readyWebView() async throws -> WKWebView {
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")
    try await waitForCondition(timeout: timeout) { webTag.isReady }

    return webTag.webView
  }

  private func evaluate(_ script: String, in webView: WKWebView) async throws -> String {
    let result = try await webView.evaluateJavaScript("String(\(script))")

    return result as? String ?? ""
  }

  /// Evaluates the script until it returns the expected value, or the timeout elapses
  private func evaluate(_ script: String, in webView: WKWebView, until expected: String) async throws -> Bool {
    for _ in 0..<Int(timeout * 10) {
      if try await evaluate(script, in: webView) == expected {
        return true
      }

      try await Task.sleep(nanoseconds: 100_000_000)
    }

    return false
  }
}
