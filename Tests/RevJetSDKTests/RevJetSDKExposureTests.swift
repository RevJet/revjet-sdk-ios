//
//  RevJetSDKExposureTests.swift
//  RevJetSDK
//

import UIKit
import XCTest

@testable import RevJetSDK

/// Covers when a tracked view is reported as exposed.
@MainActor
final class RevJetSDKExposureTests: XCTestCase {

  private let timeout: TimeInterval = 3

  private var window: UIWindow?

  override func setUp() {
    super.setUp()

    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    window.makeKeyAndVisible()
    self.window = window
  }

  override func tearDown() {
    RevJetSDK.clearFriendlyObstructions()
    window?.isHidden = true
    window = nil
    super.tearDown()
  }

  // MARK: - Tests

  func testExposureIsReportedForAVisibleView() throws {
    // Given
    let reported = expectation(description: "Exposure is reported")
    reported.assertForOverFulfill = false
    var lastExposure: ExposureData?

    let view = try addTrackedView()
    let tracker = ExposureTracker(view: view) { exposure in
      lastExposure = exposure
      if exposure.exposedPercentage > 0 { reported.fulfill() }
    }

    // When
    tracker.startTracking()

    // Then
    wait(for: [reported], timeout: timeout)
    let exposedPercentage = try XCTUnwrap(lastExposure?.exposedPercentage)
    XCTAssertEqual(exposedPercentage, 100, accuracy: 1)
  }

  func testExposureDropsToZeroWhenTheApplicationResignsActive() throws {
    // Given
    let backgrounded = expectation(description: "Exposure drops to zero")
    backgrounded.assertForOverFulfill = false

    let view = try addTrackedView()
    let tracker = ExposureTracker(view: view) { exposure in
      if exposure.exposedPercentage == 0 { backgrounded.fulfill() }
    }
    tracker.startTracking()

    // When
    NotificationCenter.default.post(
      name: UIApplication.willResignActiveNotification,
      object: nil
    )

    // Then
    wait(for: [backgrounded], timeout: timeout)
  }

  func testExposureIsRecheckedWhenNothingReportsAChange() throws {
    // Given
    let visible = expectation(description: "View is reported as visible")
    let hidden = expectation(description: "Hiding the view is noticed")
    [visible, hidden].forEach { $0.assertForOverFulfill = false }

    let view = try addTrackedView()
    var isViewHidden = false
    let tracker = ExposureTracker(view: view) { exposure in
      if exposure.exposedPercentage > 0 { visible.fulfill() }
      if isViewHidden, exposure.exposedPercentage == 0 { hidden.fulfill() }
    }
    tracker.startTracking()

    // Only once the view has been reported as visible
    wait(for: [visible], timeout: timeout)

    // When it stops being visible without its own bounds changing
    isViewHidden = true
    view.isHidden = true

    // Then
    wait(for: [hidden], timeout: timeout)
  }

  // MARK: - Geometry

  func testHalfCoveredViewIsHalfExposed() throws {
    // Given
    let view = try addTrackedView()
    try addCover(covering: .bottomHalf, of: view)

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(exposure.exposedPercentage, 50, accuracy: 1)
    XCTAssertEqual(
      exposure.visibleRectangle?.height,
      view.bounds.height / 2,
      "The reported rectangle should cover the visible half only"
    )
  }

  func testOverlappingCoversAreNotCountedTwice() throws {
    // Given
    let view = try addTrackedView()
    try addCover(covering: .bottomHalf, of: view)
    try addCover(covering: .bottomHalf, of: view)

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(
      exposure.exposedPercentage,
      50,
      accuracy: 1,
      "The same covered area should only count once"
    )
  }

  func testFullyCoveredViewIsNotExposed() throws {
    // Given
    let view = try addTrackedView()
    try addCover(covering: .all, of: view)

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(exposure.exposedPercentage, 0)
    XCTAssertNil(exposure.visibleRectangle)
  }

  func testViewReachingBelowTheScreenIsPartlyExposed() throws {
    // Given
    let window = try XCTUnwrap(window, "Window should be created")
    let height: CGFloat = 200
    let visibleBottom = window.bounds.maxY - window.safeAreaInsets.bottom
    let view = UIView(
      frame: CGRect(x: 0, y: visibleBottom - height / 2, width: 390, height: height)
    )
    window.addSubview(view)
    window.layoutIfNeeded()

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(exposure.exposedPercentage, 50, accuracy: 1)
  }

  func testSubtractingKeepsTheLargestRemainingRectangle() {
    // Given
    let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

    // Then
    XCTAssertEqual(
      rect.subtracting(CGRect(x: 0, y: 50, width: 100, height: 50)),
      CGRect(x: 0, y: 0, width: 100, height: 50),
      "A cut across the full width should leave the slab above it"
    )
    XCTAssertEqual(
      rect.subtracting(CGRect(x: 0, y: 0, width: 30, height: 100)),
      CGRect(x: 30, y: 0, width: 70, height: 100),
      "A cut across the full height should leave the slab beside it"
    )
    XCTAssertEqual(
      rect.subtracting(CGRect(x: 200, y: 200, width: 10, height: 10)),
      rect,
      "A rectangle that does not overlap should remove nothing"
    )
    XCTAssertTrue(
      rect.subtracting(CGRect(x: -10, y: -10, width: 200, height: 200)).isNull,
      "A rectangle that covers everything should leave nothing"
    )
  }

  func testViewCoveredByAnAncestorsSiblingIsHalfExposed() throws {
    // Given the ad sits inside a container, and the cover is a sibling of that container
    let window = try XCTUnwrap(self.window, "Window should be created")
    let container = UIView(frame: CGRect(x: 0, y: 100, width: 390, height: 400))
    window.addSubview(container)

    let view = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 250))
    container.addSubview(view)
    window.layoutIfNeeded()

    try addCover(covering: .bottomHalf, of: view)

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(exposure.exposedPercentage, 50, accuracy: 1)
  }

  func testViewInsideAHiddenContainerIsNotExposed() throws {
    // Given
    let (container, view) = try addTrackedViewInAContainer()

    // When
    container.isHidden = true

    // Then
    XCTAssertEqual(view.calculateExposure().exposedPercentage, 0, "A hidden parent hides the ad with it")
  }

  func testViewInsideAFadedOutContainerIsNotExposed() throws {
    // Given
    let (container, view) = try addTrackedViewInAContainer()

    // When
    container.alpha = 0

    // Then
    XCTAssertEqual(view.calculateExposure().exposedPercentage, 0, "A faded out parent hides the ad with it")
  }

  func testTransparentContainersDoNotCountAsObstructions() throws {
    // Given
    let window = try XCTUnwrap(self.window, "Window should be created")
    let view = try addTrackedView()

    // A grouping view over the ad, painting nothing itself
    let container = UIView(frame: view.frame)
    window.addSubview(container)
    window.layoutIfNeeded()

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertEqual(exposure.exposedPercentage, 100, accuracy: 1)
  }

  func testLabelsCountAsObstructionsEvenWhenNotInteractive() throws {
    // Given
    let window = try XCTUnwrap(self.window, "Window should be created")
    let view = try addTrackedView()

    let label = UILabel(frame: CGRect(x: 0, y: view.frame.midY, width: 390, height: 125))
    label.text = "Over the ad"
    window.addSubview(label)
    window.layoutIfNeeded()

    // When
    let exposure = view.calculateExposure()

    // Then
    XCTAssertFalse(label.isUserInteractionEnabled, "A label does not take touches, but it does cover")
    XCTAssertEqual(exposure.exposedPercentage, 50, accuracy: 1)
  }

  func testRegisteredFriendlyObstructionsAreNotCounted() throws {
    // Given
    let view = try addTrackedView()
    let cover = try addCover(covering: .bottomHalf, of: view)

    // When
    RevJetSDK.registerFriendlyObstruction(cover)

    // Then
    XCTAssertEqual(view.calculateExposure().exposedPercentage, 100, accuracy: 1)

    RevJetSDK.unregisterFriendlyObstruction(cover)
    XCTAssertEqual(view.calculateExposure().exposedPercentage, 50, accuracy: 1)
  }

  func testSubviewsOfAFriendlyObstructionAreNotCounted() throws {
    // Given
    let window = try XCTUnwrap(self.window, "Window should be created")
    let view = try addTrackedView()

    let chrome = UIView(frame: view.frame)
    let button = UIView(frame: view.frame)
    button.backgroundColor = .black
    chrome.addSubview(button)
    window.addSubview(chrome)
    window.layoutIfNeeded()

    // When
    RevJetSDK.registerFriendlyObstruction(chrome)

    // Then
    XCTAssertEqual(view.calculateExposure().exposedPercentage, 100, accuracy: 1)
  }

  // MARK: - Helper Methods

  private enum Cover {
    case all
    case bottomHalf
  }

  /// Adds a view on top of the given one, covering the requested part of it
  @discardableResult
  private func addCover(covering cover: Cover, of view: UIView) throws -> UIView {
    let window = try XCTUnwrap(window, "Window should be created")
    let frame = view.convert(view.bounds, to: window)

    let covered: CGRect
    switch cover {
    case .all:
      covered = frame
    case .bottomHalf:
      covered = CGRect(
        x: frame.minX,
        y: frame.midY,
        width: frame.width,
        height: frame.height / 2
      )
    }

    let coveringView = UIView(frame: covered)
    coveringView.backgroundColor = .black
    window.addSubview(coveringView)
    window.layoutIfNeeded()

    return coveringView
  }

  private func addTrackedViewInAContainer() throws -> (container: UIView, view: UIView) {
    let window = try XCTUnwrap(window, "Window should be created")
    let container = UIView(frame: CGRect(x: 0, y: 100, width: 390, height: 400))
    window.addSubview(container)

    let view = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 250))
    container.addSubview(view)
    window.layoutIfNeeded()

    return (container, view)
  }

  private func addTrackedView() throws -> UIView {
    let window = try XCTUnwrap(window, "Window should be created")
    let view = UIView(frame: CGRect(x: 0, y: 100, width: 390, height: 250))
    window.addSubview(view)
    window.layoutIfNeeded()

    return view
  }
}
