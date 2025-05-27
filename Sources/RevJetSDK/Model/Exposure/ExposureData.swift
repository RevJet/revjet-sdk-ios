//
//  ExposureData.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 19.03.2025.
//

import Foundation
import UIKit

//// A data structure representing the visibility state of a view in the view hierarchy.
///
/// This struct tracks:
/// - What percentage of the view is currently visible on screen
/// - The precise rectangle of the visible portion (in screen coordinates)
/// - Convenience visibility state checks
///
/// # Example Usage:
/// ```
/// let exposure = view.calculateExposure()
/// if exposure.isHalfVisible {
///     print("View is at least 50% visible")
/// }
/// ```
package struct ExposureData: Equatable {

  /// The default zero value representing a completely non-visible view
  static let zero: ExposureData = .init(exposedPercentage: 0)

  /// The percentage of the view that is exposed on screen
  /// - Range: 0.0 (not visible) to 100.0 (fully visible)
  /// - Note: Values are automatically clamped to this range during initialization
  package var exposedPercentage: CGFloat

  /// The frame of the visible portion of the view in screen coordinates
  /// - Returns: `nil` if the view is not visible at all
  /// - Important: This rectangle is in the coordinate space of the screen/window
  package var visibleRectangle: CGRect? = nil

  /// Boolean indicating whether the view meets minimum visibility requirements
  /// - Returns: `true` if at least 1 pixel height of the view is visible
  /// - Note: Useful for basic visibility checks without percentage thresholds
  var isVisible: Bool {
    visibleRectangle?.height ?? 0 >= 1
  }

  /// Boolean indicating whether the view is at least halfway visible
  /// - Returns: `true` if exposedPercentage >= 50
  /// - Note: Useful for triggering actions when content becomes "mostly" visible
  var isHalfVisible: Bool {
    exposedPercentage >= 50
  }

  /// Boolean indicating complete lack of visibility
  /// - Returns: `true` if exposedPercentage == 0
  /// - Note: More explicit than checking `!isVisible` for complete invisibility
  var isInvisible: Bool {
    exposedPercentage == 0
  }

  /// Creates a new ExposureData instance
  /// - Parameters:
  ///   - exposedPercentage: The visible percentage (0-100)
  ///   - visibleRectangle: Optional visible portion frame in screen coordinates
  /// - Note: No automatic clamping is performed - values should be pre-validated
  package init(
    exposedPercentage: CGFloat,
    visibleRectangle: CGRect? = nil
  ) {
    self.exposedPercentage = exposedPercentage
    self.visibleRectangle = visibleRectangle
  }
}
