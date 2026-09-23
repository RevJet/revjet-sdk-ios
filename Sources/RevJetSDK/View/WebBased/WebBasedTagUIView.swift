//
//  WebBasedTagUIView.swift
//  RevJetSDK
//

import Combine
import WebKit

/// Hosts a web-based tag's web view, and reports its exposure to the creative
package class WebBasedTagUIView: UIView, TagUIViewProtocol {
  // MARK: - Properties

  package let model: WebBasedTag

  package let activityIndicator: UIActivityIndicatorView = {
    let indicator = UIActivityIndicatorView(style: .medium)
    indicator.hidesWhenStopped = true
    indicator.translatesAutoresizingMaskIntoConstraints = false
    return indicator
  }()

  package var exposureTracker: ExposureTracker?

  package var cancellables = Set<AnyCancellable>()

  private var webView: WKWebView {
    model.webView
  }

  // MARK: - Initialization

  package required init(tagModel: WebBasedTag) {
    self.model = tagModel
    super.init(frame: .zero)

    setupViews()
    setupLoadingIndicator()
    setupBindings()
    loadAd()
    setupExposureTracking()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Setup

  package func setupViews() {
    addSubview(webView)

    webView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      webView.topAnchor.constraint(equalTo: topAnchor),
      webView.bottomAnchor.constraint(equalTo: bottomAnchor),
      webView.leadingAnchor.constraint(equalTo: leadingAnchor),
      webView.trailingAnchor.constraint(equalTo: trailingAnchor),
    ])

    webView.navigationDelegate = model.coordinator
  }

  private func setupLoadingIndicator() {
    addSubview(activityIndicator)
    activityIndicator.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      activityIndicator.centerXAnchor.constraint(equalTo: centerXAnchor),
      activityIndicator.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
  }

  // MARK: - State Observation with Combine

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

  package func loadAd() {
    if !model.isLoaded, !model.isLoading {
      model.load()
    }
  }

  package func setupExposureTracking() {
    exposureTracker = ExposureTracker(
      view: webView
    ) { [weak self] exposureData in
      self?.model.notifyExposureChange(exposureData)
    }
  }
}
