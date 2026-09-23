//
//  RevJetSDKNativeTagTests.swift
//  RevJetSDK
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

    tag = Tag(
      type: .native,
      tag: "tag355022",
      key: "b37",
      reloadsOnReachable: true,
      debugMode: .emulate,
      options: []
    )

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

  func testAdRequestURLConstruction() throws {
    // Given
    let model = try XCTUnwrap(nativeTagModel, "Tag model should be NativeTag")

    // When
    let url = try model.adRequestURL

    // Then
    XCTAssertEqual(url.host, "ads.revjet.com", "Host should match the default domain")
    XCTAssertEqual(url.path, "/tag355022", "Path should be the tag ID")
    XCTAssertEqual(queryValue("_plc_id", in: url), "", "URL should contain empty plc_id")
    XCTAssertEqual(queryValue("adkey", in: url), "b37", "URL should contain ad key")
    XCTAssertEqual(queryValue("debug", in: url), "emulate", "URL should contain debug mode")
  }

  func testAdRequestURLCarriesOptionsAndCustomParameters() throws {
    // Given
    let tag = Tag(
      type: .native,
      tag: "tag355022",
      key: "b37",
      plcId: "181905075",
      options: [
        .deliveryMethod(.banner),
        .impBannerSize((width: 300, height: 250)),
        .noSession(true),
        .custom(["persona": "vip"]),
      ],
      customParameters: ["_bp_connector_url": "ted-baker-london"]
    )
    let model = try XCTUnwrap(tag.model as? NativeTag, "Tag model should be NativeTag")

    // When
    let url = try model.adRequestURL

    // Then
    XCTAssertEqual(queryValue("_plc_id", in: url), "181905075")
    XCTAssertEqual(
      queryValue("delivery_method", in: url),
      "banner",
      "Option values should not be quoted for a URL"
    )
    XCTAssertEqual(queryValue("_imp_banner_size", in: url), "300x250")
    XCTAssertEqual(queryValue("no_session", in: url), "true")
    XCTAssertEqual(queryValue("persona", in: url), "vip", "Custom options should be sent")
    XCTAssertEqual(
      queryValue("_bp_connector_url", in: url),
      "ted-baker-london",
      "Custom parameters should be sent"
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

  func testTagResponseCarriesClickLink() async throws {
    // Given
    let nativeTagModel = try XCTUnwrapAsync(
      nativeTagModel,
      "Tag model should be NativeTag"
    )

    // When
    let response = try XCTUnwrapAsync(nativeTagModel.tagResponse, "Tag response should be decoded")

    // Then
    XCTAssertFalse(
      response.link.absoluteString.isEmpty,
      "Native Tag response should carry a link to follow on click"
    )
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
  func testASecondAdReportsItsOwnViewability() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let model = try XCTUnwrapAsync(nativeTagModel, "Tag model should be NativeTag")
    var seen: [String] = []
    tag.onTrackingEvent = { event in
      if let type = event["type"] as? String { seen.append(type) }
    }

    // When the first ad has been on screen long enough to be viewable
    model.updateExposure(ExposureData(exposedPercentage: 100))
    try await waitForCondition(timeout: timeout) { seen.contains("ad_viewable") }

    // and another replaces it while it is still on screen
    seen.removeAll()
    tag.reload()
    try await waitForCondition(timeout: timeout) { seen.contains("ad_loaded") }
    model.updateExposure(ExposureData(exposedPercentage: 100))

    // Then
    try await waitForCondition(timeout: timeout) { seen.contains("ad_viewable") }
    XCTAssertTrue(seen.contains("ad_viewable"), "The ad shown after a reload should be viewable too: \(seen)")
  }

  @MainActor
  func testTheLoadHasSettledWhenTheApplicationHearsOfIt() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let loaded = expectation(description: "onLoad")
    var stateDuringOnLoad: (isLoaded: Bool, isLoading: Bool)?
    tag.onLoad = {
      stateDuringOnLoad = (tag.isLoaded, tag.isLoading)
      loaded.fulfill()
    }

    // When
    tag.reload()

    // Then
    await fulfillment(of: [loaded], timeout: timeout)
    XCTAssertEqual(
      stateDuringOnLoad?.isLoaded,
      true,
      "An application reading the state from onLoad should see it settled"
    )
    XCTAssertEqual(
      stateDuringOnLoad?.isLoading,
      false,
      "An application reading the state from onLoad should see it settled"
    )
  }

  @MainActor
  func testTheNetworkComingBackLeavesALoadUnderWayAlone() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let model = try XCTUnwrapAsync(nativeTagModel, "Tag model should be NativeTag")
    var requests = 0
    var loads = 0
    tag.onBeforeLoad = {
      requests += 1
      // When the network comes back while the request is on its way
      if requests == 1 { model.reachabilityDidChange(isReachable: true) }
    }
    tag.onLoad = { loads += 1 }

    tag.reload()

    // Then
    try await waitForCondition(timeout: timeout) { loads == 1 }
    try await Task.sleep(nanoseconds: 1_000_000_000)
    XCTAssertEqual(requests, 1, "The ad on its way should not be requested again")
  }

  @MainActor
  func testTagStateIsPublishedOnTheMainThread() async throws {
    // Given
    let tag = try XCTUnwrapAsync(tag, "Tag should be initialized")
    let onMainThread = expectation(description: "Load is reported on the main thread")
    onMainThread.assertForOverFulfill = false

    // When
    tag.onLoad = {
      if Thread.isMainThread { onMainThread.fulfill() }
    }
    tag.reload()

    // Then
    await fulfillment(of: [onMainThread], timeout: timeout)
    XCTAssertNotNil(
      nativeTagModel?.tagResponse,
      "The response must survive the state reset that starts a load"
    )
  }

  // MARK: - Helper Methods

  private func queryValue(_ name: String, in url: URL) -> String? {
    URLComponents(url: url, resolvingAgainstBaseURL: false)?
      .queryItems?
      .first(where: { $0.name == name })?
      .value
  }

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
