//
//  RevJetSDKTagEventTests.swift
//  RevJetSDK
//

import UIKit
import XCTest

@testable import RevJetSDK

/// Covers how a tag's event handlers are wired to the application, the presenting view and its delegate.
@MainActor
final class RevJetSDKTagEventTests: XCTestCase {

  private let timeout: TimeInterval = 1

  private func makeTag() -> Tag {
    Tag(type: .native, tag: "tag355022", key: "b37", debugMode: .emulate)
  }

  // MARK: - Tests

  func testTagViewKeepsApplicationHandlers() throws {
    // Given
    let applicationHandler = expectation(description: "Application handler is called")
    let delegateHandler = expectation(description: "Delegate is notified")
    [applicationHandler, delegateHandler].forEach { $0.assertForOverFulfill = false }

    let tag = makeTag()
    tag.onLoad = { applicationHandler.fulfill() }

    let delegate = TagViewDelegateSpy()
    delegate.onLoad = { delegateHandler.fulfill() }
    let view = RevJetTagView(tag: tag, delegate: delegate)

    // When the model reports a load, as it does once the ad arrives
    tag.model.onLoad?()

    // Then
    wait(for: [applicationHandler, delegateHandler], timeout: timeout)
    withExtendedLifetime(view) {}
  }

  func testPreloadHandlersSurviveTagViewCreation() throws {
    // Given
    let onBeforeLoad = expectation(description: "preload onBeforeLoad is called")
    let onLoad = expectation(description: "preload onLoad is called")
    [onBeforeLoad, onLoad].forEach { $0.assertForOverFulfill = false }

    let tag = makeTag()
      .preload(
        onBeforeLoad: { onBeforeLoad.fulfill() },
        onLoad: { onLoad.fulfill() }
      )

    // When the view is created after the preload
    let view = RevJetTagView(tag: tag)
    tag.model.onBeforeLoad?()
    tag.model.onLoad?()

    // Then
    wait(for: [onBeforeLoad, onLoad], timeout: timeout)
    withExtendedLifetime(view) {}
  }

  func testPreloadAfterTagViewCreationKeepsDelegateNotified() throws {
    // Given
    let delegateHandler = expectation(description: "Delegate is notified")
    let onLoad = expectation(description: "preload onLoad is called")
    [delegateHandler, onLoad].forEach { $0.assertForOverFulfill = false }

    let tag = makeTag()
    let delegate = TagViewDelegateSpy()
    delegate.onLoad = { delegateHandler.fulfill() }
    let view = RevJetTagView(tag: tag, delegate: delegate)

    // When the preload happens after the view exists
    tag.preload(onLoad: { onLoad.fulfill() })
    tag.model.onLoad?()

    // Then
    wait(for: [delegateHandler, onLoad], timeout: timeout)
    withExtendedLifetime(view) {}
  }

  func testTagViewIsReleasedWhileItsTagIsAlive() throws {
    // Given
    let tag = makeTag()
    var view: RevJetTagView? = RevJetTagView(tag: tag)
    weak var weakView = view

    // When
    view = nil

    // Then
    XCTAssertNil(weakView, "The handlers stored on the tag must not retain the view")
  }

  func testWebBasedTagIsReleasedAfterItsWebViewIsCreated() throws {
    // Given
    var tag: Tag? = Tag(type: .webBased, tag: "tag390451", key: "7c2", debugMode: .emulate)
    weak var weakModel = tag?.model as? WebBasedTag

    // The web view registers the coordinator as a script message handler
    _ = (tag?.model as? WebBasedTag)?.webView

    // When
    tag = nil

    // Then
    XCTAssertNil(weakModel, "The web view and its coordinator must not retain the tag")
  }
}

// MARK: - Helpers

private final class TagViewDelegateSpy: NSObject, RevJetTagViewDelegate {
  var onClick: ((URL) -> Void)?
  var onLoad: (() -> Void)?

  func revJetTagView(_ view: RevJetTagView, onClick url: URL, for tag: Tag) {
    onClick?(url)
  }

  @objc func revJetTagView(_ view: RevJetTagView, onLoad tag: Tag) {
    onLoad?()
  }
}
