//
//  ResponsiveDimension.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 06.02.2025.
//

import Foundation

/// Represents the responsive dimension options for ad tags.
/// This enum defines how the dimensions of an ad are determined or adjusted based on the available space or content.
public enum ResponsiveDimension: String {
  /// The ad has fixed dimensions. The width and height are predefined and do not change regardless of the container or screen size.
  case fixed

  /// The ad has dynamic dimensions. The size of the ad adjusts based on the available space or the content of the ad.
  case dynamic

  /// The ad fits its content or container. The dimensions are determined by the content of the ad or the size of its container.
  case fit
}
