//
//  NativeTagUIView.swift
//  RevJetSDK
//

import Combine
import UIKit

/// Hosts the view the application renders a native ad with, and reports its taps and exposure
package class NativeTagUIView: UIView, TagUIViewProtocol {
  // MARK: - Properties

  package let model: NativeTag

  package var cancellables = Set<AnyCancellable>()

  /// The view the application rendered the ad with
  private var adContent: UIView?

  package let activityIndicator: UIActivityIndicatorView = {
    let indicator = UIActivityIndicatorView(style: .medium)
    indicator.hidesWhenStopped = true
    indicator.translatesAutoresizingMaskIntoConstraints = false
    return indicator
  }()

  package var exposureTracker: ExposureTracker?

  // MARK: - Initialization

  required package init(tagModel: NativeTag) {
    self.model = tagModel
    super.init(frame: .zero)
    setupViews()
    setupBindings()
    setupExposureTracking()
    loadAd()
  }

  @available(*, unavailable)
  package required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Setup

  package func setupViews() {
    addSubview(activityIndicator)

    NSLayoutConstraint.activate([
      activityIndicator.centerXAnchor.constraint(equalTo: centerXAnchor),
      activityIndicator.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  /// Shows the view in place of any before it, filling this one
  package func insertToContainer(_ view: UIView) {
    activityIndicator.stopAnimating()
    adContent?.removeFromSuperview()
    adContent = view
    addSubview(view)

    view.translatesAutoresizingMaskIntoConstraints = false

    NSLayoutConstraint.activate([
      view.leadingAnchor.constraint(equalTo: leadingAnchor),
      view.trailingAnchor.constraint(equalTo: trailingAnchor),
      view.topAnchor.constraint(equalTo: topAnchor),
      view.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])

    setupExposureTracking()
    setupTapGesture(onView: view)
  }

  // MARK: - State Observation with Combine

  package func setupBindings() {

    model.$isLoading
      .receive(on: DispatchQueue.main)
      .sink { [weak self] in
        $0 ? self?.activityIndicator.startAnimating() : self?.activityIndicator.stopAnimating()
      }
      .store(in: &cancellables)

    model.$isLoaded
      .receive(on: DispatchQueue.main)
      .filter { $0 }
      .sink { [weak self] _ in
        self?.startExposureTrackingIfPossible()
      }
      .store(in: &cancellables)
  }

  package override func didMoveToWindow() {
    super.didMoveToWindow()

    startExposureTrackingIfPossible()
  }

  /// Starts visibility tracking once the ad is loaded and the view has a window
  ///
  /// - Note: The tracker needs a window to find the enclosing scroll view.
  private func startExposureTrackingIfPossible() {
    guard model.isLoaded, window != nil else { return }

    exposureTracker?.startTracking()
  }

  @objc private func handleClick(_ gesture: UITapGestureRecognizer) {
    let location = gesture.location(in: self)
    model.handleClick(
      in: location,
      viewSize: self.bounds.size
    )
  }

  package func loadAd() {
    if !model.isLoaded, !model.isLoading {
      model.load()
    }
  }

  private func setupTapGesture(onView targetView: UIView) {
    let tapGesture = UITapGestureRecognizer(
      target: self,
      action: #selector(handleClick(_:))
    )
    tapGesture.delegate = self
    // The ad's own controls keep receiving the touch
    tapGesture.cancelsTouchesInView = false
    targetView.addGestureRecognizer(tapGesture)
  }

  /// Tracks the delegate's ad content, or the view itself when the ad is rendered
  /// elsewhere, as SwiftUI's `withNativeTagContent(_:)` does.
  package func setupExposureTracking() {
    let tracker = ExposureTracker(
      view: adContent ?? self,
      period: 1
    ) { [weak self] exposureData in
      self?.model.updateExposure(exposureData)
    }

    exposureTracker = tracker

    // The ad may already be loaded when the content view replaces this tracker
    startExposureTrackingIfPossible()
  }
}

extension NativeTagUIView: UIGestureRecognizerDelegate {
  /// Leaves the ad's own gestures, and the enclosing scroll view, working
  package func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool {
    return true
  }
}
