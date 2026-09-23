//
//  ExposureData.swift
//  RevJetSDK
//

import Foundation
import UIKit

/// How much of a view is on screen, as MRAID reports it.
package struct ExposureData: Equatable {

  static let zero: ExposureData = .init(exposedPercentage: 0)

  /// From 0 to 100
  package var exposedPercentage: CGFloat

  /// The visible part, from the view's own top-left corner, or `nil` when nothing is visible
  package var visibleRectangle: CGRect? = nil

  var isVisible: Bool {
    visibleRectangle?.height ?? 0 >= 1
  }

  var isHalfVisible: Bool {
    exposedPercentage >= 50
  }

  var isInvisible: Bool {
    exposedPercentage == 0
  }

  /// - Note: Values are not clamped here.
  package init(
    exposedPercentage: CGFloat,
    visibleRectangle: CGRect? = nil
  ) {
    self.exposedPercentage = exposedPercentage
    self.visibleRectangle = visibleRectangle
  }
}
