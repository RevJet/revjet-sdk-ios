//
//  TagType.swift
//  RevJetSDK
//

import Foundation

@objc public enum TagType: Int {
  /// The application renders the ad itself, from a `NativeTagResponse`.
  case native

  /// The ad renders itself in a web view, and can use MRAID 3.0.
  case webBased
}
