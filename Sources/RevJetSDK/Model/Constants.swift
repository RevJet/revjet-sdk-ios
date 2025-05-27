//
//  Constants.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//

import Foundation

/// Contains application-wide constant values used throughout the SDK.
struct Constants {
  /// The default domain used for RevJet ad serving.
  /// This is the base domain where ad content will be loaded from unless overridden by custom options.
  static let adsDomain = "ads.revjet.com"
}

/// Contains URL scheme definitions used for building web requests.
struct URLScheme {
  /// The HTTPS protocol scheme identifier.
  static let https = "https"
}
