//
//  _CGRect.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 26.03.2025.
//

import Foundation

extension CGRect {
  /// Returns a new rectangle by subtracting the intersection with another rectangle.
  func subtracting(_ rect: CGRect) -> CGRect {
    // Return original if no intersection
    if self.intersection(rect).isNull {
      return self
    }

    let intersection = self.intersection(rect)
    // Return null if completely contained
    if intersection == self { return .null }

    // Return original for partial intersection
    return self
  }
}
