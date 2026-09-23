//
//  ExposureTracker.swift
//  RevJetSDK
//

import Combine
import UIKit

/// Reports a view's exposure whenever it may have changed.
///
/// - Note: The same exposure can be reported again, it is for the receiver to compare.
package final class ExposureTracker: NSObject {

  // MARK: - Properties

  private weak var trackedView: UIView?

  private weak var scrollView: UIScrollView?

  private var onChange: (ExposureData) -> Void

  private var cancellables = Set<AnyCancellable>()

  /// Minimum time between the checks a layout or scroll change triggers
  private let updatePeriod: TimeInterval

  private var scrollViewObservation: NSKeyValueObservation?

  private var lastContentOffset: CGPoint = .zero

  private let scrollViewOffsetSubject = PassthroughSubject<CGPoint, Never>()

  /// Whether the observers are already installed
  private var isTracking = false

  /// How often exposure is re-checked, to catch changes that nothing reports
  ///
  /// - Note: MRAID 3.0 §4.1.1 asks for a change to reach the creative within 200 ms, and for a poll
  ///   at least five times a second. A change can wait a whole period and then travel to the
  ///   creative, so the period is half the allowance rather than all of it.
  private let pollInterval: TimeInterval = 0.1

  private var pollTimer: Timer?

  // MARK: - Initialization

  init(
    view: UIView,
    period: TimeInterval = 0.1,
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

  /// - Note: Repeated calls are ignored.
  func startTracking() {
    guard !isTracking else { return }
    isTracking = true

    setupObservers()
    detectScrollView()
    startPolling()
  }

  // MARK: - Private Methods

  private func setupObservers() {
    guard let view = trackedView else { return }

    view.publisher(for: \.bounds)
      .map { _ in () }
      .throttle(for: .seconds(updatePeriod), scheduler: DispatchQueue.main, latest: true)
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

  private func resume() {
    guard isTracking else { return }

    startPolling()
    checkExposure()
  }

  private func detectScrollView() {
    guard let view = trackedView else { return }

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

  private func setupScrollViewObservation(_ scrollView: UIScrollView) {
    // Throttled rather than debounced, so that a scroll is reported while it lasts
    scrollViewOffsetSubject
      .throttle(for: .seconds(updatePeriod), scheduler: DispatchQueue.main, latest: true)
      .sink { [weak self] _ in
        self?.checkExposure()
      }
      .store(in: &cancellables)

    scrollViewObservation = scrollView.observe(\.contentOffset, options: [.new]) {
      [weak self] _, change in
      guard
        let self = self,
        let newOffset = change.newValue
      else { return }

      if abs(newOffset.x - self.lastContentOffset.x) > 1 || abs(newOffset.y - self.lastContentOffset.y) > 1 {
        self.lastContentOffset = newOffset
        self.scrollViewOffsetSubject.send(newOffset)
      }
    }
  }

  private func checkExposure() {
    guard let view = trackedView else { return }
    onChange(view.calculateExposure())
  }
}
