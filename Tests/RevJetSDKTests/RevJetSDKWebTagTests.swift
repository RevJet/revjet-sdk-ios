//
//  RevJetSDKWebTagTests.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//

import UIKit
import XCTest

@testable import RevJetSDK

final class RevJetSDKWebTagTests: XCTestCase {

  // MARK: - Properties
  private var tag: Tag?
  private let timeout: TimeInterval = 10

  private var webBasedTag: WebBasedTag? {
    tag?.model as? WebBasedTag
  }

  // MARK: - Setup & Teardown
  override func setUp() {
    super.setUp()

    // Initialize tag with web-based configuration
    tag = Tag(
      type: .webBased,
      tag: "tag390451",
      key: "7c2",
      plcId: "266512461",
      isScrollEnabled: false,
      updateDynamicHeight: true,
      debugMode: .emulate,
      options: [
        .responsive(true),
        .responsiveHeight(.dynamic),
        .customDomain("ads.revjet.com"),
      ],
      customParameters: ["_bp_connector_url": "ted-baker-london"]
    )

    // Pre-load the tag to prepare for tests
    webBasedTag?.load()
  }

  override func tearDown() async throws {
    // Clean up test environment
    tag = nil
    try await super.tearDown()
  }

  // MARK: - Tests

  func testDebugModeIsSetCorrectly() async {
    // Given
    // Tag is initialized in setUp() with debugMode: .emulate

    // When
    let debugMode = tag?.debugMode

    // Then
    XCTAssertEqual(debugMode, .emulate, "Debug mode should be set to emulate")
  }

  @MainActor
  func testScrollBehaviorMatchesConfiguration() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")

    // When
    let isScrollEnabled = tag.isScrollEnabled
    let webViewScrollEnabled = webTag.webView.scrollView.isScrollEnabled

    // Then
    XCTAssertEqual(
      webViewScrollEnabled,
      isScrollEnabled,
      "WebView scroll behavior should match tag configuration"
    )
    XCTAssertFalse(
      webViewScrollEnabled,
      "Scroll should be disabled as configured in setUp()"
    )
  }

  @MainActor
  func testDynamicHeightUpdatesProperly() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")

    // The tag only reports a height once it is laid out on screen
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let view = RevJetTagView(tag: tag)
    view.mountAdView(in: window, preset: .top())
    window.makeKeyAndVisible()
    window.layoutIfNeeded()

    let expectation = expectation(description: "Waiting for responsiveHeight to be set")

    // When
    let cancellable = webTag.$responsiveHeight
      .compactMap { $0 }
      .first()
      .sink { _ in expectation.fulfill() }

    await fulfillment(of: [expectation], timeout: timeout)
    cancellable.cancel()
    withExtendedLifetime(view) {}

    // Then
    let responsiveHeight = webTag.responsiveHeight
    XCTAssertNotNil(
      responsiveHeight,
      "Responsive height should be set for dynamic height updates"
    )
  }

  func testTagLoadingCompletesSuccessfully() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let expectation = expectation(description: "Tag loading completes")

    // When
    let cancellable = tag.$isLoaded
      .filter { $0 }
      .sink { _ in expectation.fulfill() }

    await fulfillment(of: [expectation], timeout: timeout)
    cancellable.cancel()

    // Then
    let isLoaded = tag.isLoaded
    XCTAssertTrue(isLoaded, "Tag should be loaded after timeout")
  }

  @MainActor
  func testOnBeforeLoadCallbackIsSent() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let expectation = expectation(description: "onBeforeLoad callback is sent")
    expectation.assertForOverFulfill = false

    // When
    tag.onBeforeLoad = { expectation.fulfill() }
    tag.reload()

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  @MainActor
  func testOnLoadCallbackIsSent() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let expectation = expectation(description: "OnLoad callback is sent")
    expectation.assertForOverFulfill = false

    // When
    tag.onLoad = { expectation.fulfill() }
    tag.reload()

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  @MainActor
  func testTrackingEventsAreSent() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let expectation = expectation(description: "Tracking event sent")
    expectation.assertForOverFulfill = false

    // When
    tag.onTrackingEvent = { _ in expectation.fulfill() }
    tag.reload()

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  @MainActor
  func testDisplayingAPreloadedTagDoesNotLoadItAgain() async throws {
    // Given a tag that has finished preloading
    let tag = Tag(type: .webBased, tag: "tag390451", key: "7c2", plcId: "266512461", debugMode: .emulate)
    let webTag = try XCTUnwrap(tag.model as? WebBasedTag, "Tag should be web based")
    tag.preload()
    try await waitForCondition(timeout: timeout) { webTag.isLoaded }

    var loadsAfterPreload = 0
    tag.onBeforeLoad = { loadsAfterPreload += 1 }

    // When it is displayed
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let view = RevJetTagView(tag: tag)
    view.mountAdView(in: window, preset: .fillSuperview())
    window.makeKeyAndVisible()
    window.layoutIfNeeded()
    try await Task.sleep(nanoseconds: 2_000_000_000)

    // Then
    XCTAssertEqual(loadsAfterPreload, 0, "The preloaded ad should be displayed, not requested again")
    XCTAssertTrue(webTag.isLoaded)
    withExtendedLifetime((window, view)) {}
  }

  func testCustomParametersAreIncluded() async throws {
    // Given
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")

    // Then
    XCTAssertTrue(
      webTag.script.contains("'_bp_connector_url': 'ted-baker-london'"),
      "Custom parameters should be passed to the tag script"
    )
  }

  func testScriptWithoutOptionsHasNoEmptyEntry() throws {
    // Given
    let tag = Tag(type: .webBased, tag: "tag390451", key: "7c2")
    let webTag = try XCTUnwrap(tag.model as? WebBasedTag, "Tag should be web based")

    // Then
    XCTAssertNil(
      webTag.script.range(of: ",\\s*,", options: .regularExpression),
      "An empty set of options must not leave a dangling comma behind"
    )
  }

  func testScriptRendersOptionValuesAsJavaScriptLiterals() throws {
    // Given
    let tag = Tag(
      type: .webBased,
      tag: "tag390451",
      key: "7c2",
      options: [
        .autoscale(true, mode: .bestFit),
        .custom(["persona": "it's me", "score": 7]),
      ]
    )
    let webTag = try XCTUnwrap(tag.model as? WebBasedTag, "Tag should be web based")
    let script = webTag.script

    // Then
    XCTAssertTrue(script.contains("'autoscale': true,"), "Booleans should stay unquoted")
    XCTAssertTrue(script.contains("'autoscale_mode': 'best-fit',"), "Strings should be quoted")
    XCTAssertTrue(script.contains("'score': 7,"), "Numbers should stay unquoted")
    XCTAssertTrue(
      script.contains(#"'persona': 'it\'s me',"#),
      "Quotes inside a value should be escaped"
    )
  }

  @MainActor
  func testReloadingClearsTheReadyState() async throws {
    // Given
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")
    try await waitForCondition(timeout: timeout) { webTag.isReady }

    // When
    webTag.load()
    await Task.yield()

    // Then
    XCTAssertFalse(webTag.isReady, "A reloaded document has not initialized MRAID yet")
  }

  @MainActor
  func testTagBecomesReadyForInteraction() async throws {
    // Given
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")
    XCTAssertFalse(webTag.isReady, "Tag should not be ready initially")

    // When/Then
    try await waitForCondition(timeout: timeout) {
      webTag.isReady
    }

    XCTAssertTrue(webTag.isReady, "Tag should be ready for interaction")
  }
}
