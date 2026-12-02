//
//  RevJetSDKSecurityTests.swift
//  RevJetSDK
//

import Network
import UIKit
import WebKit
import XCTest

@testable import RevJetSDK

/// Covers the boundary between creative content and the SDK's own networking.
@MainActor
final class RevJetSDKSecurityTests: XCTestCase {

  // MARK: - Properties

  private let timeout: TimeInterval = 20

  private var tag: Tag?
  private var window: UIWindow?
  private var tagView: RevJetTagView?
  private var listener: LoopbackListener!

  private var webBasedTag: WebBasedTag? {
    tag?.model as? WebBasedTag
  }

  // MARK: - Setup & Teardown

  override func setUp() async throws {
    try await super.setUp()

    listener = try LoopbackListener()
    listener.waitUntilReady()

    let tag = Tag(type: .webBased, tag: "tag390451", key: "7c2", plcId: "266512461", debugMode: .emulate)
    self.tag = tag

    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let tagView = RevJetTagView(tag: tag)
    tagView.mountAdView(in: window, preset: .fillSuperview())
    window.makeKeyAndVisible()
    window.layoutIfNeeded()

    self.window = window
    self.tagView = tagView
  }

  override func tearDown() {
    listener.stop()
    window?.isHidden = true
    window = nil
    tagView = nil
    tag = nil
    super.tearDown()
  }

  // MARK: - Tests

  func testAdWebViewIsNotInspectableByDefault() throws {
    guard #available(iOS 16.4, *) else { throw XCTSkip("isInspectable is iOS 16.4+") }

    let tag = Tag(type: .webBased, tag: "tag390451", key: "7c2")
    XCTAssertFalse(try XCTUnwrap(tag.model as? WebBasedTag).webView.isInspectable)
  }

  func testAdWebViewIsInspectableWhileDebugging() throws {
    guard #available(iOS 16.4, *) else { throw XCTSkip("isInspectable is iOS 16.4+") }

    RevJetSDK.setDebugEnabled(true)
    defer { RevJetSDK.setDebugEnabled(false) }

    let tag = Tag(type: .webBased, tag: "tag390451", key: "7c2")
    XCTAssertTrue(try XCTUnwrap(tag.model as? WebBasedTag).webView.isInspectable)
  }


  func testCreativeCannotReachTheLoopbackInterface() async throws {
    // Given
    let webView = try await readyWebView()
    let refused = expectation(description: "The click is refused")
    refused.assertForOverFulfill = false
    var reportedError: Error?
    tag?.onError = {
      reportedError = $0
      refused.fulfill()
    }

    // When a creative asks the SDK to open a URL inside the device
    _ = try? await webView.evaluateJavaScript(
      "(window.mraid.open('http://127.0.0.1:\(listener.port)/admin'), 'called')"
    )

    // Then
    await fulfillment(of: [refused], timeout: timeout)
    XCTAssertTrue(listener.requests.isEmpty, "No request should reach the loopback interface")
    XCTAssertTrue(
      "\(reportedError.map { "\($0)" } ?? "")".contains("blockedDestination"),
      "The publisher should be told the destination was refused"
    )
  }

  func testALinkThatIsNotADestinationIsRefused() async throws {
    // Given
    let webView = try await readyWebView()
    let refused = expectation(description: "The link is refused")
    refused.assertForOverFulfill = false
    var reportedError: Error?
    var clicked: URL?
    tag?.onError = {
      reportedError = $0
      refused.fulfill()
    }
    tag?.onClick = { clicked = $0 }

    // When a creative asks the SDK to open something that is never where a click leads
    _ = try? await webView.evaluateJavaScript("(window.mraid.open('javascript:alert(1)'), 'called')")

    // Then
    await fulfillment(of: [refused], timeout: timeout)
    XCTAssertNil(clicked, "The application should not be handed a script to run")
    XCTAssertTrue(
      "\(reportedError.map { "\($0)" } ?? "")".contains("blockedDestination"),
      "The publisher should be told the destination was refused"
    )
  }

  func testTrackingPixelsCannotReachTheLoopbackInterface() async throws {
    // Given a campaign whose pixel points inside the device
    let json = #"{"id": 1, "type": "ad_loaded", "pixels": ["http://127.0.0.1:\#(listener.port)/pixel"]}"#
    let tracking = try JSONDecoder().decode(AdTracking.self, from: Data(json.utf8))

    // When
    tracking.sendPixelRequests()
    try await Task.sleep(nanoseconds: 1_000_000_000)

    // Then
    XCTAssertTrue(listener.requests.isEmpty, "No pixel should reach the loopback interface")
  }

  func testMessagesFromASubframeAreIgnored() async throws {
    // Given a public destination, so that only the frame decides the outcome
    let webView = try await readyWebView()
    let clicked = expectation(description: "The click is reported")
    clicked.isInverted = true
    tag?.onClick = { _ in clicked.fulfill() }

    // When creative content in a subframe posts to the SDK's message handler
    let posted = try await webView.evaluateJavaScript(
      """
      String((function() {
        var frame = document.createElement('iframe');
        document.body.appendChild(frame);
        try {
          frame.contentWindow.webkit.messageHandlers.onClick.postMessage('https://example.com/');
          return 'posted';
        } catch (error) {
          return 'threw';
        }
      })())
      """
    )

    // Then
    XCTAssertEqual(posted as? String, "posted", "The frame can still reach the handler")
    await fulfillment(of: [clicked], timeout: 5)
  }

  func testMessagesFromASrcdocFrameAreIgnored() async throws {
    // Given
    let webView = try await readyWebView()
    let clicked = expectation(description: "The click is reported")
    clicked.isInverted = true
    tag?.onClick = { _ in clicked.fulfill() }

    // When
    _ = try? await webView.evaluateJavaScript(
      """
      (function() {
        var frame = document.createElement('iframe');
        frame.srcdoc = "<script>window.webkit.messageHandlers.onClick.postMessage('https://example.com/')<\\/script>";
        document.body.appendChild(frame);
        return 'appended';
      })()
      """
    )

    // Then
    await fulfillment(of: [clicked], timeout: 5)
  }

  func testClickFromTheAdDocumentStillResolves() async throws {
    // Given
    let webView = try await readyWebView()
    let clicked = expectation(description: "The click is reported")
    clicked.assertForOverFulfill = false
    var clickedURL: URL?
    tag?.onClick = {
      clickedURL = $0
      clicked.fulfill()
    }

    // When
    _ = try? await webView.evaluateJavaScript(
      "(window.mraid.open('https://example.com/'), 'called')"
    )

    // Then
    await fulfillment(of: [clicked], timeout: timeout)
    XCTAssertEqual(clickedURL?.host, "example.com", "A public destination is still resolved")
  }

  func testCreativeCannotNavigateTheAdDocumentAway() async throws {
    // Given
    let webView = try await readyWebView()

    // When a creative navigates instead of asking the SDK to open a URL
    _ = try? await webView.evaluateJavaScript(
      "(location.href = 'http://127.0.0.1:\(listener.port)/navigation', 'navigating')"
    )
    try await Task.sleep(nanoseconds: 3_000_000_000)

    // Then
    XCTAssertTrue(listener.requests.isEmpty, "No request should reach the loopback interface")

    let stillLoaded = try await webView.evaluateJavaScript("String(typeof window.mraid)")
    XCTAssertEqual(stillLoaded as? String, "object", "The ad document should still be in place")
  }

  func testCreativeFramesCanStillNavigate() async throws {
    // Given
    let webView = try await readyWebView()

    // When creative content loads inside a subframe
    _ = try? await webView.evaluateJavaScript(
      """
      (function() {
        window.__frameLoaded = false;
        var frame = document.createElement('iframe');
        frame.srcdoc = "<script>parent.__frameLoaded = true<\\/script>";
        document.body.appendChild(frame);
        return 'appended';
      })()
      """
    )
    try await Task.sleep(nanoseconds: 2_000_000_000)

    // Then
    let loaded = try await webView.evaluateJavaScript("String(window.__frameLoaded)")
    XCTAssertEqual(loaded as? String, "true", "A creative's own frames must keep loading")
  }

  // MARK: - Helper Methods

  private func readyWebView() async throws -> WKWebView {
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")
    try await waitForCondition(timeout: timeout) { webTag.isReady }

    return webTag.webView
  }

  /// An HTTP listener on the loopback interface, to observe requests that should never arrive
  final class LoopbackListener {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "revjet.tests.loopback")
    private let lock = NSLock()
    private var received: [String] = []

    var requests: [String] {
      lock.lock()
      defer { lock.unlock() }

      return received
    }

    var port: UInt16 { listener.port?.rawValue ?? 0 }

    init() throws {
      listener = try NWListener(using: .tcp, on: .any)
      listener.newConnectionHandler = { [weak self] connection in
        connection.start(queue: self?.queue ?? .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, _, _ in
          if let data, let text = String(data: data, encoding: .utf8),
            let line = text.split(separator: "\r\n").first
          {
            self?.lock.lock()
            self?.received.append(String(line))
            self?.lock.unlock()
          }

          let response = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
          connection.send(
            content: response.data(using: .utf8),
            completion: .contentProcessed { _ in connection.cancel() }
          )
        }
      }
      listener.start(queue: queue)
    }

    func waitUntilReady() {
      while port == 0 { usleep(20_000) }
    }

    func stop() { listener.cancel() }
  }
}
