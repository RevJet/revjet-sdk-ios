//
//  RevJetTagViewDelegate.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 12.03.2025.
//

import Foundation
import UIKit

/// A delegate protocol for handling events from a `RevJetTagView`.
///
/// Implement this protocol to respond to events such as clicks, loading, errors, and tracking
/// that occur within the `RevJetTagView`.
@objc public protocol RevJetTagViewDelegate: AnyObject {
  // MARK: - Required Methods

  /// Notifies the delegate when a click event occurs on the tag.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - url: The URL associated with the click event.
  ///   - tag: The `Tag` object associated with the view.
  func revJetTagView(
    _ view: RevJetTagView,
    onClick url: URL,
    for tag: Tag
  )

  // MARK: - Optional Methods

  /// Notifies the delegate before the tag starts loading.
  ///
  /// This method is optional. If implemented, it will be called before the tag begins loading its content.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - tag: The `Tag` object associated with the view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onBeforeLoad tag: Tag
  )

  /// Notifies the delegate when the tag has finished loading.
  ///
  /// This method is optional. If implemented, it will be called after the tag has successfully loaded its content.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - tag: The `Tag` object associated with the view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onLoad tag: Tag
  )

  /// Notifies the delegate when an error occurs while loading or rendering the tag.
  ///
  /// This method is optional. If implemented, it will be called when an error occurs.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - error: The error that occurred.
  ///   - tag: The `Tag` object associated with the view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onError error: Error,
    for tag: Tag
  )

  /// Notifies the delegate when the tag is closed, either by the user or programmatically.
  ///
  /// This method is optional. If implemented, it will be called when the tag is closed.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - tag: The `Tag` object associated with the view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onClose tag: Tag
  )

  /// Notifies the delegate when a tracking event occurs.
  ///
  /// This method is optional. If implemented, it will be called when a tracking event is triggered.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that triggered the event.
  ///   - onTrackingEvent: A dictionary containing tracking event data.
  ///   - tag: The `Tag` object associated with the view.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    onTrackingEvent: [String: Any],
    for tag: Tag
  )

  /// Notifies the delegate when the tag receives a native ad response, allowing for custom view rendering.
  ///
  /// This method is optional. If implemented, it will be called when the SDK receives a native ad response,
  /// giving the delegate an opportunity to create and return a custom view to display the native ad.
  /// If not implemented, the SDK will use its default native ad rendering.
  ///
  /// - Parameters:
  ///   - view: The `RevJetTagView` that received the response.
  ///   - response: The `NativeTagResponse` object containing the native ad data.
  ///   - tag: The `Tag` object associated with the view.
  /// - Returns: A `UIView` that will be used to display the native ad.
  ///
  /// - Note: The returned view should be properly configured to display all required native ad elements
  ///         (title, body, call-to-action, etc.) as specified in the `NativeTagResponse`.
  ///         The view will be added to the tag view's hierarchy and managed by the SDK.
  @objc optional func revJetTagView(
    _ view: RevJetTagView,
    respondedWith response: NativeTagResponse,
    for tag: Tag
  ) -> UIView
}
