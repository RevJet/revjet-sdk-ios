//
//  RevJetTagView.swift
//  RevJetSDK
//

import Combine
import UIKit

/// Shows a tag's ad, and reports its events to a delegate.
///
/// - Note: Creating the view loads the tag, unless it has an ad already or one is on its way.
public class RevJetTagView: UIView {
  // MARK: - Properties

  private let currentView: any TagUIViewProtocol

  package let tagModel: Tag

  public weak var delegate: RevJetTagViewDelegate?

  package var cancellables = Set<AnyCancellable>()

  // MARK: - Initializers

  public init(
    tag: Tag,
    delegate: RevJetTagViewDelegate? = nil
  ) {
    self.tagModel = tag
    self.delegate = delegate

    if let nativeTag = tag.model as? NativeTag {
      currentView = NativeTagUIView(tagModel: nativeTag)
    } else if let webViewTag = tag.model as? WebBasedTag {
      currentView = WebBasedTagUIView(tagModel: webViewTag)
    } else {
      fatalError("Unsupported tag type. Expected `NativeTag` or `WebBasedTag`.")
    }

    super.init(frame: .zero)

    setupView()

    bindEventHandlers()
  }

  @available(
    *,
    unavailable,
    message: "Use `init(tag:delegate:)` instead."
  )
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Private Methods

  private func setupView() {
    addSubview(currentView)

    currentView.translatesAutoresizingMaskIntoConstraints = false

    NSLayoutConstraint.activate([
      currentView.topAnchor.constraint(equalTo: topAnchor),
      currentView.leadingAnchor.constraint(equalTo: leadingAnchor),
      currentView.trailingAnchor.constraint(equalTo: trailingAnchor),
      currentView.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
  }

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
