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
    bindEventHandlers()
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

  /// Binds the view's event handlers to its tag.
  private func bindEventHandlers() {
    tagModel.viewHandlers.onBeforeLoad = { [weak self] in
      guard let self else { return }

      delegate?.revJetTagView?(self, onBeforeLoad: tagModel)
    }

    tagModel.viewHandlers.onLoad = { [weak self] in
      guard let self else { return }

      delegate?.revJetTagView?(self, onLoad: tagModel)
    }

    tagModel.viewHandlers.onClick = { [weak self] url in
      guard let self else { return }

      delegate?.revJetTagView(self, onClick: url, for: tagModel)
    }

    tagModel.viewHandlers.onClose = { [weak self] in
      guard let self else { return }

      delegate?.revJetTagView?(self, onClose: tagModel)
    }

    tagModel.viewHandlers.onError = { [weak self] error in
      guard let self else { return }

      delegate?.revJetTagView?(self, onError: error, for: tagModel)
    }

    tagModel.viewHandlers.onTrackingEvent = { [weak self] event in
      guard let self else { return }

      delegate?.revJetTagView?(self, onTrackingEvent: event, for: tagModel)
    }

    if let nativeTagModel = tagModel.model as? NativeTag {
      nativeTagModel.$tagResponse
        .compactMap({ $0 })
        // The response is decoded off the main thread
        .receive(on: DispatchQueue.main)
        .sink { [weak self] response in
          guard let self, let nativeTagView = currentView as? NativeTagUIView else { return }

          // SwiftUI has no delegate, `withNativeTagContent(_:)` renders the response there
          guard let delegate else { return }

          guard let customView = delegate.revJetTagView?(self, respondedWith: response, for: tagModel) else {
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
