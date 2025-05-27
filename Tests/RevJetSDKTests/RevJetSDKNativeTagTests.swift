//
//  RevJetSDKNativeTagTests.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 17.04.2025.
//

import XCTest

@testable import RevJetSDK

final class RevJetSDKNativeTagTests: XCTestCase {

  // MARK: - Properties
  private var tag: Tag?
  private let timeout: TimeInterval = 5

  private var nativeTagModel: NativeTag? {
    tag?.model as? NativeTag
  }

  // MARK: - Setup & Teardown
  override func setUp() async throws {
    try await super.setUp()

    // Initialize tag with test configuration
    tag = Tag(
      type: .native,
      tag: "tag355022",
      key: "b37",
      reloadsOnReachable: true,
      debugMode: .emulate,
      options: [:]
    )

    // Pre-fetch tag data to prepare for tests
    await nativeTagModel?.fetchTagData()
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

  func testAdRequestURLConstruction() async throws {
    // Given
    // Tag is initialized in setUp()

    // When
    let adRequestURL = try XCTUnwrapAsync(
      nativeTagModel?.adRequestURL,
      "Ad request URL should be constructable"
    )

    // Then
    XCTAssertEqual(adRequestURL.host, "ads.revjet.com", "Host should match custom domain")

    let absoluteString = adRequestURL.absoluteString
    XCTAssertTrue(absoluteString.contains("tag355022"), "URL should contain tag ID")
    XCTAssertTrue(absoluteString.contains("plc_id=&"), "URL should contain empty plc_id")
    XCTAssertTrue(absoluteString.contains("adkey=b37"), "URL should contain ad key")
    XCTAssertTrue(absoluteString.contains("debug=emulate"), "URL should contain debug mode")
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

  func testNativeTagDataDecoding() async throws {
    // Given
    let nativeTagModel = try XCTUnwrapAsync(
      nativeTagModel,
      "Tag model should be NativeTag"
    )

    let loadExpectation = expectation(description: "Tag data loaded")
    let cancellable = nativeTagModel.$tagResponse
      .compactMap { $0 }
      .first()
      .sink { _ in loadExpectation.fulfill() }

    await fulfillment(of: [loadExpectation], timeout: timeout)
    cancellable.cancel()

    // When
    let data = try XCTUnwrapAsync(
      nativeTagModel.tagResponse?.data,
      "Tag response should contain data"
    )

    // Then
    await assertCanDecodePersonalizationData(from: data)
  }

  @MainActor
  func testOnBeforeLoadCallbackIsSent() async throws {
    // Given
    let expectation = expectation(description: "onBeforeLoad callback is sent")

    // When
    nativeTagModel?.load()

    nativeTagModel?.onBeforeLoad = {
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
    nativeTagModel?.onLoad = {
      expectation.fulfill()
    }

    await nativeTagModel?.fetchTagData()

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  func testClickURLIsPresent() async throws {
    // Given
    let nativeTagModel = try XCTUnwrapAsync(
      nativeTagModel,
      "Tag model should be NativeTag"
    )

    // When
    let clickURL = nativeTagModel.clickURL

    // Then
    XCTAssertNotNil(clickURL, "Native Tag should have a clickURL")
  }

  @MainActor
  func testTrackingEventsAreSent() async throws {
    // Given
    let expectation = expectation(description: "Tracking event sent")
    var fulfilled = false

    // When
    nativeTagModel?.onTrackingEvent = { _ in
      if !fulfilled {
        expectation.fulfill()
        fulfilled = true
      }
    }

    nativeTagModel?.load()

    // Then
    await fulfillment(of: [expectation], timeout: timeout)
  }

  // MARK: - Helper Methods

  /// Asserts that the provided data can be decoded into PersonalizationData structure
  private func assertCanDecodePersonalizationData(from data: Data) async {
    struct PersonalizationData: Decodable {
      let personalization: [PersonalizationItem]
    }

    struct PersonalizationItem: Decodable {
      let id: String
      let type: String
      let value: String
      let elpID: String
      let persType: String

      enum CodingKeys: String, CodingKey {
        case id, type, value
        case elpID = "elp_id"
        case persType = "pers_type"
      }
    }

    do {
      _ = try JSONDecoder().decode(PersonalizationData.self, from: data)
    } catch {
      XCTFail("Failed to decode personalization data: \(error.localizedDescription)")
    }
  }
}
