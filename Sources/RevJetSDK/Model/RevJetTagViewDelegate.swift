//
//  RevJetTagViewDelegate.swift
//  RevJetSDK
//

import Foundation
import UIKit

/// Receives the events of a `RevJetTagView`, alongside the handlers set on its `Tag`.
@objc public protocol RevJetTagViewDelegate: AnyObject {
  // MARK: - Required Methods

  /// Called with where the click leads, for the application to open.
  func revJetTagView(
    _ view: RevJetTagView,
    onClick url: URL,
    for tag: Tag
  )

  // MARK: - Optional Methods

  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onBeforeLoad tag: Tag
  )

  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onLoad tag: Tag
  )

  /// Called when the ad fails to load, or a click cannot be followed.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onError error: Error,
    for tag: Tag
  )

  /// Called when the creative closes the ad.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onClose tag: Tag
  )

  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onTrackingEvent: [String: Any],
    for tag: Tag
  )

  /// Returns the view that renders a native ad.
  ///
  /// Required for a native tag: the SDK does not render native ads itself, and shows a
  /// placeholder without it. The view returned fills the tag view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    respondedWith response: NativeTagResponse,
    for tag: Tag
  ) -> UIView
}
