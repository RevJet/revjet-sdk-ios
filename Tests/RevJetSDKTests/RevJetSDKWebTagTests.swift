//
//  RevJetSDKWebTagTests.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//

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
      customParameters: [:]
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

  func testDynamicHeightUpdatesProperly() async throws {
    // Given
    let webTag = try XCTUnwrapAsync(webBasedTag, "Tag should be web based")
    let expectation = expectation(description: "Waiting for responsiveHeight to be set")

    // When
    let cancellable = webTag.$responsiveHeight
      .compactMap { $0 }
      .first()
      .sink { _ in expectation.fulfill() }

    await fulfillment(of: [expectation], timeout: timeout)
    cancellable.cancel()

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
    let expectation = expectation(description: "onBeforeLoad callback is sent")

    // When
    webBasedTag?.onBeforeLoad = {
      expectation.fulfill()
    }

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  @MainActor
  func testOnLoadCallbackIsSent() async throws {
    // Given
    let expectation = expectation(description: "OnLoad callback is sent")

    // When
    webBasedTag?.onLoad = {
      expectation.fulfill()
    }

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  @MainActor
  func testTrackingEventsAreSent() async throws {
    // Given
    let expectation = expectation(description: "Tracking event sent")

    // When
    webBasedTag?.onTrackingEvent = { _ in
      expectation.fulfill()
    }

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  func testCustomParametersAreIncluded() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")

    // When
    let customParameters = tag.customParameters

    // Then
    XCTAssertEqual(
      customParameters["_bp_connector_url"],
      "ted-baker-london",
      "Custom parameters should include the connector URL"
    )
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
