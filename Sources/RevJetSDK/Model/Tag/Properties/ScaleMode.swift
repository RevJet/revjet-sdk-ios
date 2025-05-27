//
//  ScaleMode.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 06.02.2025.
//

import Foundation

/// Represents the scaling modes available for ad tags.
/// This enum defines how an ad's content is scaled to fit within its container or available space.
public enum ScaleMode: String {
  /// The ad's content is scaled to best fit within the container while maintaining its aspect ratio.
  /// This ensures that the entire content is visible without distortion.
  case bestFit = "best-fit"

  /// The ad's content is scaled to fit the width of the container while maintaining its aspect ratio.
  /// The height is adjusted proportionally.
  case fitToWidth = "fit-to-width"

  /// The ad's content is scaled to fit the height of the container while maintaining its aspect ratio.
  /// The width is adjusted proportionally.
  case fitToHeight = "fit-to-height"
}
