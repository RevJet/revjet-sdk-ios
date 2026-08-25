//
//  NativeTagUIView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 18.03.2025.
//

import Combine
import UIKit

/// Displays native tag ads with image content and click handling
package class NativeTagUIView: UIView, TagUIViewProtocol {
  // MARK: - Properties

  /// The native tag model providing content and behavior
  package let model: NativeTag

  /// Combine subscriptions for reactive bindings
  package var cancellables = Set<AnyCancellable>()

  /// Container for the tag's view content
  private var adContent: UIView?

  /// Loading indicator shown during content fetch
  package let activityIndicator: UIActivityIndicatorView = {
    let indicator = UIActivityIndicatorView(style: .medium)
    indicator.hidesWhenStopped = true
    indicator.translatesAutoresizingMaskIntoConstraints = false
    return indicator
  }()

  /// Tracks view visibility for impression reporting
  package var exposureTracker: ExposureTracker?

  // MARK: - Initialization

  /// Creates a new native tag view
  /// - Parameter tagModel: The content model to display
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

  /// Configures the initial view hierarchy and constraints for the native ad container.
  ///
  /// This method:
  /// - Adds and centers the activity indicator
  /// - Sets up the basic view structure
  /// - Should only be called once during initialization
  package func setupViews() {
    addSubview(activityIndicator)

    NSLayoutConstraint.activate([
      activityIndicator.centerXAnchor.constraint(equalTo: centerXAnchor),
      activityIndicator.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  /// Inserts a custom view into the native ad container and sets up proper constraints.
  ///
  /// - Parameter view: The view to be inserted as the ad content
  ///
  /// This method:
  /// 1. Stops any active loading indicator
  /// 2. Removes any existing ad content
  /// 3. Adds the new view with full-size constraints
  /// 4. Sets up exposure tracking for the new content
  ///
  /// - Note: The inserted view will be constrained to match the container's bounds
  /// - Important: This replaces any previously displayed content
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

  /// Sets up reactive model bindings
  package func setupBindings() {

    // Loading state updates
    model.$isLoading
      .receive(on: DispatchQueue.main)
      .sink { [weak self] in
        $0 ? self?.activityIndicator.startAnimating() : self?.activityIndicator.stopAnimating()
      }
      .store(in: &cancellables)

    // Start tracking when loaded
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

  /// Handles user taps on the ad content
  @objc private func handleClick(_ gesture: UITapGestureRecognizer) {
    let location = gesture.location(in: self)
    model.handleClick(
      in: location,
      viewSize: self.bounds.size
    )
  }

  /// Initiates ad content loading if needed
  package func loadAd() {
    if !model.isLoaded, !model.isLoading {
      model.load()
    }
  }

  /// Sets up tap gesture for user interaction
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

  /// Configures view visibility tracking
  ///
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
