//
//  TagUIViewProtocol.swift
//  RevJetSDK
//

import Combine
import UIKit

/// A view that shows a tag's ad
package protocol TagUIViewProtocol: UIView {
  associatedtype TagModel

  var model: TagModel { get }

  var activityIndicator: UIActivityIndicatorView { get }

  var exposureTracker: ExposureTracker? { get set }

  var cancellables: Set<AnyCancellable> { get set }

  init(tagModel: TagModel)

  func setupViews()

  func setupBindings()

  func loadAd()

  func setupExposureTracking()
}
