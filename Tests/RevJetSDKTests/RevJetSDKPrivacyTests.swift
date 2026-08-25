//
//  RevJetSDKPrivacyTests.swift
//  RevJetSDK
//

import XCTest

@testable import RevJetSDK

/// Covers what the SDK reports about the device and the user.
final class RevJetSDKPrivacyTests: XCTestCase {

  override func tearDown() {
    RevJetSDK.setCOPPACompliance(enabled: false)
    super.tearDown()
  }

  // MARK: - Tests

  func testNoAdvertisingIdentifierIsReportedUnderCOPPA() {
    // When
    RevJetSDK.setCOPPACompliance(enabled: true)

    // Then
    XCTAssertTrue(RevJetSDK.advertisingIdentifier.isEmpty)
    XCTAssertTrue(RevJetSDK.isAdTrackingLimited, "A child-directed app never tracks")
    XCTAssertTrue(
      MRAID.script.contains("ifa: ''"),
      "The tag script should carry no identifier for the ad to forward"
    )
  }

  func testNativeRequestCarriesTheIdentityTheWebTagReports() throws {
    // Given
    let model = try XCTUnwrap(makeTag().model as? NativeTag, "Tag model should be NativeTag")

    // When
    let url = try model.adRequestURL

    // Then
    XCTAssertEqual(queryValue("_js_sdk", in: url), "RevJetSDK")
    XCTAssertEqual(queryValue("_js_app_id", in: url), RevJetSDK.hostAppBundleID)
    XCTAssertEqual(queryValue("_js_ifa", in: url), RevJetSDK.advertisingIdentifier)
  }

  func testNativeRequestOmitsTheAdvertisingIdentifierUnderCOPPA() throws {
    // Given
    RevJetSDK.setCOPPACompliance(enabled: true)
    let model = try XCTUnwrap(makeTag().model as? NativeTag, "Tag model should be NativeTag")

    // When
    let url = try model.adRequestURL

    // Then
    XCTAssertNil(queryValue("_js_ifa", in: url), "No identifier should be sent at all")
    XCTAssertEqual(queryValue("_js_app_id", in: url), RevJetSDK.hostAppBundleID, "The app is still identified")
  }

  // MARK: - Helper Methods

  private func makeTag() -> Tag {
    Tag(type: .native, tag: "tag355022", key: "b37")
  }

  private func queryValue(_ name: String, in url: URL) -> String? {
    URLComponents(url: url, resolvingAgainstBaseURL: false)?
      .queryItems?
      .first(where: { $0.name == name })?
      .value
  }
}
