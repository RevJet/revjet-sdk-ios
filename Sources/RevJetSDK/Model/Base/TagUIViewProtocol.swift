//
//  TagUIViewProtocol.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 28.03.2025.
//

import Combine
import UIKit

/// Common interface for tag content views (native/web ads)
package protocol TagUIViewProtocol: UIView {
  associatedtype TagModel

  /// The tag's data model
  var model: TagModel { get }

  /// Shows loading state
  var activityIndicator: UIActivityIndicatorView { get }

  /// Tracks view visibility
  var exposureTracker: ExposureTracker? { get set }

  /// Combine subscriptions
  var cancellables: Set<AnyCancellable> { get set }

  /// Creates view with given model
  init(tagModel: TagModel)

  /// Configures view hierarchy
  func setupViews()

  /// Sets up model bindings
  func setupBindings()

  /// Loads ad content
  func loadAd()

  /// Starts visibility tracking
  func setupExposureTracking()
}
