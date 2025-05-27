//
//  TagType.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 24.02.2025.
//

import Foundation

/// Defines the types of advertising tags supported by the RevJet SDK.
///
/// Use these types when initializing tags to specify their behavior and rendering.
@objc public enum TagType: Int {
  /// A native advertising tag that renders using native UI components.
  case native

  /// A web-based advertising tag that renders HTML content in a web view.
  case webBased
}
