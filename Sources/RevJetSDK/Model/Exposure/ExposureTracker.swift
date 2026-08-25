//
//  ExposureTracker.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 17.03.2025.
//

import Combine
import UIKit

/// Tracks a view's visibility/exposure on screen and reports changes.
package final class ExposureTracker: NSObject {

  // MARK: - Properties

  /// The view whose exposure is being tracked
  private weak var trackedView: UIView?

  /// The nearest scroll view ancestor of the tracked view (if any)
  private weak var scrollView: UIScrollView?

  /// Callback invoked when exposure data is updated
  private var onChange: (ExposureData) -> Void

  /// Combine subscriptions storage
  private var cancellables = Set<AnyCancellable>()

  /// Minimum time interval between exposure updates
  private let updatePeriod: TimeInterval

  /// Tracks scroll view content offset changes
  private var scrollViewObservation: NSKeyValueObservation?

  /// Last recorded content offset (used to detect significant changes)
  private var lastContentOffset: CGPoint = .zero

  /// Subject for debouncing scroll view offset changes
  private let scrollViewOffsetSubject = PassthroughSubject<CGPoint, Never>()

  /// Whether the observers are already installed
  private var isTracking = false

  /// How often exposure is re-checked, to catch changes that nothing reports
  private let pollInterval: TimeInterval = 1

  /// Timer driving the periodic re-check
  private var pollTimer: Timer?

  // MARK: - Initialization

  /// Creates an exposure tracker for the specified view
  /// - Parameters:
  ///   - view: The view to track exposure for
  ///   - period: Minimum time interval between updates driven by a change
  ///   - onChange: Closure called with updated exposure data
  init(
    view: UIView,
    period: TimeInterval = 0.2,
    onChange: @escaping (ExposureData) -> Void
  ) {
    self.trackedView = view
    self.updatePeriod = period
    self.onChange = onChange
    super.init()
  }

  deinit {
    scrollViewObservation?.invalidate()
    pollTimer?.invalidate()
    cancellables.removeAll()
  }

  // MARK: - Public Interface

  /// Starts tracking the view's exposure
  ///
  /// - Note: Repeated calls are ignored.
  func startTracking() {
    guard !isTracking else { return }
    isTracking = true

    setupObservers()
    detectScrollView()
    startPolling()
  }

  // MARK: - Private Methods

  /// Sets up observers for view bounds changes and app state changes
  private func setupObservers() {
    guard let view = trackedView else { return }

    view.publisher(for: \.bounds)
      .map { _ in () }
      .debounce(for: .seconds(updatePeriod), scheduler: RunLoop.main)
      .sink { [weak self] _ in
        self?.checkExposure()
      }
      .store(in: &cancellables)

    NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
      .sink { [weak self] _ in
        self?.resume()
      }
      .store(in: &cancellables)

    NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
      .sink { [weak self] _ in
        self?.suspend()
      }
      .store(in: &cancellables)
  }

  /// Re-checks exposure on a timer
  ///
  /// - Note: A view can stop being visible without changing its own bounds or offset, by being
  ///   covered or by an ancestor moving, and neither is observable from here.
  private func startPolling() {
    guard pollTimer == nil else { return }

    let timer = Timer.scheduledTimer(
      withTimeInterval: pollInterval,
      repeats: true
    ) { [weak self] _ in
      self?.checkExposure()
    }
    RunLoop.main.add(timer, forMode: .common)
    pollTimer = timer
  }

  /// Reports the view as no longer exposed while the app is not active
  private func suspend() {
    pollTimer?.invalidate()
    pollTimer = nil

    onChange(.zero)
  }

  /// Resumes tracking after the app becomes active again
  private func resume() {
    guard isTracking else { return }

    startPolling()
    checkExposure()
  }

  /// Detects if the tracked view is inside a scroll view hierarchy
  private func detectScrollView() {
    guard let view = trackedView else { return }

    // Walk up the view hierarchy to find the first scrollable UIScrollView
    var superview = view.superview
    while let candidate = superview {
      if let scrollView = candidate as? UIScrollView, scrollView.isScrollEnabled {
        self.scrollView = scrollView
        setupScrollViewObservation(scrollView)
        break
      }
      superview = candidate.superview
    }
  }

  /// Configures observation of scroll view content offset changes
  /// - Parameter scrollView: The scroll view to observe
  private func setupScrollViewObservation(_ scrollView: UIScrollView) {
    // Debounce scroll events to prevent excessive updates
    scrollViewOffsetSubject
      .debounce(for: .seconds(updatePeriod), scheduler: RunLoop.main)
      .sink { [weak self] _ in
        self?.checkExposure()
      }
      .store(in: &cancellables)

    // Observe content offset with minimum change threshold
    scrollViewObservation = scrollView.observe(\.contentOffset, options: [.new]) {
      [weak self] _, change in
      guard
        let self = self,
        let newOffset = change.newValue
      else { return }

      // Only trigger for significant changes (>1 point)
      if abs(newOffset.x - self.lastContentOffset.x) > 1 || abs(newOffset.y - self.lastContentOffset.y) > 1 {
        self.lastContentOffset = newOffset
        self.scrollViewOffsetSubject.send(newOffset)
      }
    }
  }

  /// Checks the current exposure of the tracked view and reports changes
  private func checkExposure() {
    guard let view = trackedView else { return }
    onChange(view.calculateExposure())
  }
}
