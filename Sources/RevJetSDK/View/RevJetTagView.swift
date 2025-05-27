//
//  RevJetTagView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 18.03.2025.
//

import Combine
import UIKit

/// A custom `UIView` subclass that displays a RevJet tag, either native or web-based.
///
/// This view is responsible for rendering the appropriate tag type (`native` or `web-based`)
/// and forwarding events to its delegate or provided closures.
public class RevJetTagView: UIView {
  // MARK: - Properties

  /// The underlying view that represents the tag content.
  private let currentView: any TagUIViewProtocol

  /// The model representing the tag's data and lifecycle callbacks.
  ///
  /// This object drives the rendering and event logic of the current view.
  package let tagModel: Tag

  /// The delegate object that handles events from the `RevJetTagView`.
  ///
  /// Set this property to an object conforming to the `RevJetTagViewDelegate` protocol
  /// to receive event callbacks such as `onClick`, `onBeforeLoad`, `onLoad`, and `onError`.
  public weak var delegate: RevJetTagViewDelegate?

  /// A set of Combine cancellables used to manage subscriptions.
  ///
  /// These are retained for the lifetime of the view to support reactive height and event updates.
  package var cancellables = Set<AnyCancellable>()

  /// Optional height constraint used when layout presets involve dynamic sizing.
  private var heightConstraint: NSLayoutConstraint?

  /// Optional bottom constraint used to align the view within its superview.
  private var bottomConstraint: NSLayoutConstraint?

  /// Optional top constraint used to align the view within its superview.
  private var topConstraint: NSLayoutConstraint?

  // MARK: - Initializers

  /// Initializes a `RevJetTagView` with the specified tag and delegate.
  ///
  /// - Parameters:
  ///   - tag: The `Tag` object that defines the type and content of the tag.
  ///   - delegate: The delegate object that will receive event callbacks.
  public init(
    tag: Tag,
    delegate: RevJetTagViewDelegate? = nil
  ) {
    self.tagModel = tag
    self.delegate = delegate

    // Initialize the appropriate view based on the tag type
    if let nativeTag = tag.model as? NativeTag {
      currentView = NativeTagUIView(tagModel: nativeTag)
    } else if let webViewTag = tag.model as? WebBasedTag {
      currentView = WebBasedTagUIView(tagModel: webViewTag)
    } else {
      fatalError("Unsupported tag type. Expected `NativeTag` or `WebBasedTag`.")
    }

    super.init(frame: .zero)

    // Set up the view hierarchy
    setupView()

    // Assign event handlers to the tag
    bindEventHandlers(for: tag)
  }

  /// Initializer required for compatibility with Interface Builder.
  /// This class does not support initialization from a storyboard or XIB.
  @available(
    *,
    unavailable,
    message: "Use `init(tag:delegate:)` instead."
  )
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Private Methods

  /// Sets up the view hierarchy and constraints.
  private func setupView() {
    addSubview(currentView)

    // Enable Auto Layout for the currentView
    currentView.translatesAutoresizingMaskIntoConstraints = false

    // Constrain the currentView to fill the entire bounds of the RevJetTagView
    NSLayoutConstraint.activate([
      currentView.topAnchor.constraint(equalTo: topAnchor),
      currentView.leadingAnchor.constraint(equalTo: leadingAnchor),
      currentView.trailingAnchor.constraint(equalTo: trailingAnchor),
      currentView.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
  }

  /// Binds event handlers for the given tag.
  ///
  /// - Parameter tag: The `Tag` object whose events will be handled.
  private func bindEventHandlers(for tag: Tag) {
    tag.model.onBeforeLoad = { [weak self] in
      guard let self else { return }

      tag.onBeforeLoad?()
      self.delegate?.revJetTagView?(self, onBeforeLoad: tag)
    }

    tag.model.onLoad = { [weak self] in
      guard let self else { return }

      tag.onLoad?()
      self.delegate?.revJetTagView?(self, onLoad: tag)
    }

    tag.model.onClick = { [weak self] url in
      guard let self else { return }

      tag.onClick?(url)
      self.delegate?.revJetTagView(self, onClick: url, for: tag)
    }

    tag.model.onClose = { [weak self] in
      guard let self else { return }

      tag.onClose?()
      self.delegate?.revJetTagView?(self, onClose: tag)
    }

    tag.model.onError = { [weak self] error in
      guard let self else { return }

      tag.onError?(error)
      self.delegate?.revJetTagView?(self, onError: error, for: tag)
    }

    tag.model.onTrackingEvent = { [weak self] event in
      guard let self else { return }

      tag.onTrackingEvent?(event)
      self.delegate?.revJetTagView?(self, onTrackingEvent: event, for: tag)
    }

    if let nativeTagModel = tag.model as? NativeTag {
      nativeTagModel.$tagResponse
        .compactMap({ $0 })
        .sink { [weak self] response in
          guard let self, let nativeTagView = currentView as? NativeTagUIView else { return }
          guard let delegate else { return }

          guard let customView = delegate.revJetTagView?(self, respondedWith: response, for: tag) else {
            let label = UILabel()
            label.text =
              "Native ad view is not specified. Please check your delegate implementation. Implementing method `RevJetTagViewDelegate.revJetTagView(_:respondedWith:for:)` is required for native tags."
            label.numberOfLines = 0
            nativeTagView.insertToContainer(label)

            return
          }

          nativeTagView.insertToContainer(customView)
        }
        .store(in: &cancellables)
    }
  }
}
