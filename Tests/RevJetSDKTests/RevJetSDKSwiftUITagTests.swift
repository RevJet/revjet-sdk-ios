//
//  RevJetSDKSwiftUITagTests.swift
//  RevJetSDK
//

import RevJetSDKSwiftUI
import SwiftUI
import UIKit
import XCTest

@testable import RevJetSDK

/// The handlers of a `RevJetTag` and those the application set on the `Tag` itself, against the
/// live web test tag.
@MainActor
final class RevJetSDKSwiftUITagTests: XCTestCase {

  private let timeout: TimeInterval = 15
  private let link = "tel:+15550100"

  private var window: UIWindow?

  override func tearDown() {
    window?.isHidden = true
    window = nil
    super.tearDown()
  }

  func testHandlersTheApplicationSetOnTheTagKeepWorking() async throws {
    // Given
    let tag = webTag()
    var applicationClicks: [String] = []
    var screenClicks: [String] = []
    tag.onClick = { applicationClicks.append($0.absoluteString) }

    // When
    show(RevJetTag(tag: tag, onClick: { screenClicks.append($0.absoluteString) }))
    try await click(tag)

    // Then
    try await waitForCondition(timeout: timeout) { !applicationClicks.isEmpty && !screenClicks.isEmpty }
    XCTAssertEqual(applicationClicks, [link], "The application's own handler should still be called")
    XCTAssertEqual(screenClicks, [link], "The screen's handler should be called too")
  }

  func testAScreenThatIsGoneIsNotCalledBack() async throws {
    // Given
    let tag = webTag()
    var applicationClicks: [String] = []
    var screenClicks: [String] = []
    tag.onClick = { applicationClicks.append($0.absoluteString) }
    show(RevJetTag(tag: tag, onClick: { screenClicks.append($0.absoluteString) }))
    let webTag = try XCTUnwrap(tag.model as? WebBasedTag)
    try await waitForCondition(timeout: timeout) { webTag.isReady }

    // When the screen goes away, while the tag outlives it
    window?.rootViewController = UIViewController()
    window?.layoutIfNeeded()
    try await click(tag)

    // Then
    try await waitForCondition(timeout: timeout) { !applicationClicks.isEmpty }
    XCTAssertEqual(applicationClicks, [link], "The tag still reports the click to the application")
    XCTAssertEqual(screenClicks, [], "A screen that is gone should not be called back")
  }

  // MARK: - Helpers

  private func webTag() -> Tag {
    Tag(
      type: .webBased,
      tag: "tag390451",
      key: "7c2",
      plcId: "266512461",
      debugMode: .emulate
    )
  }

  private func show(_ view: RevJetTag) {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    window.rootViewController = UIHostingController(rootView: view.frame(height: 300))
    window.makeKeyAndVisible()
    window.layoutIfNeeded()
    self.window = window
  }

  /// Clicks a link that needs no resolving, as a creative would
  private func click(_ tag: Tag) async throws {
    let webTag = try XCTUnwrap(tag.model as? WebBasedTag, "Tag should be web based")
    try await waitForCondition(timeout: timeout) { webTag.isReady }

    _ = try await webTag.webView.evaluateJavaScript("(window.mraid.open('\(link)'), 'opened')")
  }
}
