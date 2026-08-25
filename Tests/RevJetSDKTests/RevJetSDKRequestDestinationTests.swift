//
//  RevJetSDKRequestDestinationTests.swift
//  RevJetSDK
//

import XCTest

@testable import RevJetSDK

/// Covers which destinations the SDK is willing to request.
final class RevJetSDKRequestDestinationTests: XCTestCase {

  // MARK: - Tests

  func testDestinationsInsideTheDeviceOrItsNetworkAreRefused() {
    let refused = [
      "http://127.0.0.1:8080/admin",
      "http://localhost:8080/admin",
      "http://[::1]:8080/admin",
      "http://[::ffff:127.0.0.1]/admin",
      "http://10.0.0.5/",
      "http://172.16.0.5/",
      "http://192.168.1.1/",
      "http://169.254.169.254/latest/meta-data/",
      "http://100.64.0.1/",
      "http://224.0.0.1/",
      "http://255.255.255.255/",
      "http://0.0.0.0/",
    ]

    for destination in refused {
      let url = try? XCTUnwrap(URL(string: destination))
      XCTAssertFalse(
        RequestDestination.isAllowed(try! XCTUnwrap(url)),
        "\(destination) should be refused"
      )
    }
  }

  func testAlternativeNumericFormsOfLoopbackAreRefused() {
    // The same address, written the ways a URL parser still accepts
    let refused = [
      "http://127.1/",
      "http://2130706433/",
      "http://0x7f.0.0.1/",
      "http://127.0.0.1.nip.io/",
    ]

    for destination in refused {
      guard let url = URL(string: destination) else { continue }

      XCTAssertFalse(RequestDestination.isAllowed(url), "\(destination) should be refused")
    }
  }

  func testSchemesOtherThanHTTPAreRefused() {
    let refused = ["file:///etc/passwd", "ftp://example.com/", "tel:+15550100", "about:blank"]

    for destination in refused {
      guard let url = URL(string: destination) else { continue }

      XCTAssertFalse(RequestDestination.isAllowed(url), "\(destination) should be refused")
    }
  }

  func testPubliclyRoutableDestinationsAreAllowed() throws {
    let allowed = ["https://ads.revjet.com/click/tag355022/1", "https://example.com/", "http://93.184.215.14/"]

    for destination in allowed {
      let url = try XCTUnwrap(URL(string: destination))

      XCTAssertTrue(RequestDestination.isAllowed(url), "\(destination) should be allowed")
    }
  }

  func testRedirectsIntoAPrivateNetworkAreNotFollowed() throws {
    // Given
    let validator = RedirectValidator()
    let response = try XCTUnwrap(
      HTTPURLResponse(
        url: try XCTUnwrap(URL(string: "https://ads.revjet.com/click/1")),
        statusCode: 302,
        httpVersion: nil,
        headerFields: nil
      )
    )
    let redirected = expectation(description: "The redirect is answered")
    var followed: URLRequest?

    // When
    validator.urlSession(
      URLSession.shared,
      task: URLSession.shared.dataTask(with: try XCTUnwrap(URL(string: "https://ads.revjet.com/click/1"))),
      willPerformHTTPRedirection: response,
      newRequest: URLRequest(url: try XCTUnwrap(URL(string: "http://169.254.169.254/latest/meta-data/")))
    ) { request in
      followed = request
      redirected.fulfill()
    }

    // Then
    wait(for: [redirected], timeout: 5)
    XCTAssertNil(followed, "The chain should stop rather than reach a private address")
    XCTAssertEqual(validator.blockedURL?.host, "169.254.169.254")
  }

  func testRedirectsToAPublicDestinationAreFollowed() throws {
    // Given
    let validator = RedirectValidator()
    let url = try XCTUnwrap(URL(string: "https://ads.revjet.com/click/1"))
    let response = try XCTUnwrap(
      HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: nil)
    )
    let redirected = expectation(description: "The redirect is answered")
    var followed: URLRequest?

    // When
    validator.urlSession(
      URLSession.shared,
      task: URLSession.shared.dataTask(with: url),
      willPerformHTTPRedirection: response,
      newRequest: URLRequest(url: try XCTUnwrap(URL(string: "https://example.com/product")))
    ) { request in
      followed = request
      redirected.fulfill()
    }

    // Then
    wait(for: [redirected], timeout: 5)
    XCTAssertEqual(followed?.url?.absoluteString, "https://example.com/product")
    XCTAssertNil(validator.blockedURL)
  }
}
