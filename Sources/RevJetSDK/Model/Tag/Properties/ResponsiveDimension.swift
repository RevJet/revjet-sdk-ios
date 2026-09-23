//
//  ResponsiveDimension.swift
//  RevJetSDK
//

import Foundation

/// How an ad's width or height is determined.
public enum ResponsiveDimension: String {
  /// The ad has fixed dimensions. The width and height are predefined and do not change regardless of the container or screen size.
  case fixed

  /// The ad has dynamic dimensions. The size of the ad adjusts based on the available space or the content of the ad.
  case dynamic

  /// The ad fits its content or container. The dimensions are determined by the content of the ad or the size of its container.
  case fit
}
