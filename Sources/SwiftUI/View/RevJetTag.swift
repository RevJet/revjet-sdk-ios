//
//  RevJetTag.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 11.02.2025.
//

@_exported import RevJetSDK
import SwiftUI

/// A SwiftUI view that displays a RevJet advertising tag.
/// This wraps a UIKit-based `RevJetTagView` in a SwiftUI-compatible way,
/// while providing event handlers and size management.
public struct RevJetTag: View {
  // MARK: - Properties

  /// The observed `Tag` model that defines the type and content of the tag.
  @ObservedObject public var model: Tag

  /// The underlying UIViewRepresentable that bridges to UIKit.
  private let representable: RevJetTagRepresentable

  // MARK: - Initializer

  /// Initializes a `RevJetTag` with the specified tag and event handlers.
  ///
  /// - Parameters:
  ///   - tag: The `Tag` object that defines the type and content of the tag.
  ///   - onBeforeLoad: A closure that is called before the tag starts loading.
  ///   - onLoad: A closure that is called when the tag has finished loading.
  ///   - onClick: A closure that is called when the tag is clicked, passing the URL associated with the click.
  ///   - onClose: A closure that is called when the tag is closed.
  ///   - onTrackingEvent: A closure that is called when a tracking event occurs on the tag, passing the associated event data.
  ///   - onError: A closure that is called when an error occurs, passing the error object.
  public init(
    tag: Tag,
    onBeforeLoad: (() -> Void)? = nil,
    onLoad: (() -> Void)? = nil,
    onClick: @escaping (URL) -> Void,
    onClose: (() -> Void)? = nil,
    onTrackingEvent: (([String: Any]) -> Void)? = nil,
    onError: ((Error) -> Void)? = nil
  ) {
    self.model = tag
    self.representable = RevJetTagRepresentable(
      tag: tag,
      onBeforeLoad: onBeforeLoad,
      onLoad: onLoad,
      onClick: onClick,
      onClose: onClose,
      onTrackingEvent: onTrackingEvent,
      onError: onError
    )
  }

  // MARK: - View Body

  public var body: some View {
    representable
      .modifier(DefaultSizeModifier(model: model))
  }
}

// MARK: - UIViewRepresentable Implementation

/// A private wrapper that bridges the UIKit-based `RevJetTagView` to SwiftUI.
private struct RevJetTagRepresentable: UIViewRepresentable {
  /// The observed tag model containing configuration and content.
  @ObservedObject var model: Tag

  /// Initializes the representable with a tag and event handlers.
  ///
  /// - Parameters:
  ///   - tag: The tag configuration model.
  ///   - onBeforeLoad: Optional handler called before tag loading begins.
  ///   - onLoad: Optional handler called after tag loads successfully.
  ///   - onClick: Handler called when the tag is clicked.
  ///   - onClose: Optional handler called when the tag is closed.
  ///   - onTrackingEvent: Optional handler for tracking events.
  ///   - onError: Optional handler for error events.
  init(
    tag: Tag,
    onBeforeLoad: (() -> Void)? = nil,
    onLoad: (() -> Void)? = nil,
    onClick: @escaping (URL) -> Void,
    onClose: (() -> Void)? = nil,
    onTrackingEvent: (([String: Any]) -> Void)? = nil,
    onError: ((Error) -> Void)? = nil
  ) {
    self.model = tag

    // Assign event handlers if not already set
    if tag.onBeforeLoad == nil { tag.onBeforeLoad = onBeforeLoad }
    if tag.onLoad == nil { tag.onLoad = onLoad }
    if tag.onClose == nil { tag.onClose = onClose }
    tag.onClick = onClick
    tag.onTrackingEvent = onTrackingEvent
    tag.onError = onError
  }

  /// Creates the underlying UIKit view.
  ///
  /// - Parameter context: The SwiftUI context for the view creation.
  /// - Returns: A configured `RevJetTagView` instance.
  func makeUIView(context: Context) -> RevJetTagView {
    RevJetTagView(tag: model)
  }

  func updateUIView(_ uiView: RevJetTagView, context: Context) {
  }
}

// MARK: - Size Modifier

/// A view modifier that applies default sizing behavior to the tag.
private struct DefaultSizeModifier: ViewModifier {
  /// The tag model containing sizing configuration.
  @ObservedObject var model: Tag

  /// Applies the sizing behavior to the content.
  ///
  /// - Parameter content: The content to modify.
  /// - Returns: The modified content with appropriate sizing.
  func body(content: Content) -> some View {
    content
      .frame(height: model.responsiveHeight)
  }
}
