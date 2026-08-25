//
//  _CGRect.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 26.03.2025.
//

import Foundation

extension CGRect {
  /// The area covered by the rectangle
  var area: CGFloat {
    isNull || isEmpty ? 0 : width * height
  }

  /// Returns the largest rectangle that remains after removing the given rectangle.
  ///
  /// - Note: What remains of a corner overlap is L-shaped, so the largest remaining rectangle
  ///   is returned instead. That under-reports what is left rather than over-reporting it.
  func subtracting(_ rect: CGRect) -> CGRect {
    let overlap = intersection(rect)

    // Nothing to remove
    if overlap.isNull || overlap.isEmpty {
      return self
    }

    // Completely covered
    if overlap.contains(self) {
      return .null
    }

    let remainders = [
      CGRect(x: minX, y: minY, width: width, height: overlap.minY - minY),
      CGRect(x: minX, y: overlap.maxY, width: width, height: maxY - overlap.maxY),
      CGRect(x: minX, y: minY, width: overlap.minX - minX, height: height),
      CGRect(x: overlap.maxX, y: minY, width: maxX - overlap.maxX, height: height),
    ]

    return remainders.max(by: { $0.area < $1.area }) ?? .null
  }
}
