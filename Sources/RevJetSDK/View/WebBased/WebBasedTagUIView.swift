//
//  WebBasedTagUIView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 17.03.2025.
//

import Combine
import WebKit

/// A `UIView` subclass that manages the display and interaction of a web-based tag.
/// This view encapsulates a `WKWebView` and handles loading states, exposure tracking, and UI updates.
package class WebBasedTagUIView: UIView, TagUIViewProtocol {
  // MARK: - Properties

  /// The `WebBasedTag` instance that this view is associated with.
  package let model: WebBasedTag

  /// A loading indicator that is displayed while the web content is being loaded.
  package let activityIndicator: UIActivityIndicatorView = {
    let indicator = UIActivityIndicatorView(style: .medium)
    indicator.hidesWhenStopped = true
    indicator.translatesAutoresizingMaskIntoConstraints = false
    return indicator
  }()

  /// An optional `ExposureTracker` instance used to track the visibility of the view.
  package var exposureTracker: ExposureTracker?

  /// A set of Combine cancellables to manage subscriptions.
  package var cancellables = Set<AnyCancellable>()

  /// A computed property to access the `WKWebView` from the associated `WebBasedTag`.
  private var webView: WKWebView {
    model.webView
  }

  // MARK: - Initialization

  /// Initializes a new `WebBasedTagUIView` with the specified `WebBasedTag`.
  ///
  /// - Parameter tagModel: The `WebBasedTag` instance to associate with this view.
  package required init(tagModel: WebBasedTag) {
    self.model = tagModel
    super.init(frame: .zero)

    setupViews()
    setupLoadingIndicator()
    setupBindings()
    loadAd()
    setupExposureTracking()
  }

  /// Required initializer that is not implemented. This view should not be instantiated from a storyboard or nib.
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Setup

  /// Sets up the view hierarchy and constraints for the `WKWebView`.
  package func setupViews() {
    addSubview(webView)

    webView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      webView.topAnchor.constraint(equalTo: topAnchor),
      webView.bottomAnchor.constraint(equalTo: bottomAnchor),
      webView.leadingAnchor.constraint(equalTo: leadingAnchor),
      webView.trailingAnchor.constraint(equalTo: trailingAnchor),
    ])

    // Set the web view's navigation delegate to the coordinator provided by the `WebBasedTag`.
    webView.navigationDelegate = model.coordinator
  }

  /// Sets up the loading indicator and adds it to the view hierarchy.
  private func setupLoadingIndicator() {
    addSubview(activityIndicator)
    activityIndicator.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      activityIndicator.centerXAnchor.constraint(equalTo: centerXAnchor),
      activityIndicator.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  // MARK: - State Observation with Combine

  /// Observes the loading state of the `WebBasedTag` and updates the UI accordingly.
  package func setupBindings() {
    model.$isLoading
      .receive(on: DispatchQueue.main)
      .sink { [weak self] isLoading in
        isLoading ? self?.activityIndicator.startAnimating() : self?.activityIndicator.stopAnimating()
      }
      .store(in: &cancellables)

    model.$isLoaded
      .receive(on: DispatchQueue.main)
      .sink { [weak self] isLoaded in
        if isLoaded {
          self?.exposureTracker?.startTracking()
        }
      }
      .store(in: &cancellables)
  }

  /// Loads the ad content if it hasn't already been loaded.
  package func loadAd() {
    if !model.isLoaded, !model.isLoading {
      model.load()
    }
  }

  /// Sets up exposure tracking for the view.
  /// The `ExposureTracker` notifies the `WebBasedTag` of changes in the view's visibility.
  package func setupExposureTracking() {
    exposureTracker = ExposureTracker(
      view: webView
    ) { [weak self] exposureData in
      self?.model.notifyExposureChange(exposureData)
    }
  }
}
