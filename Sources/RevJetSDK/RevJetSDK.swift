// The Swift Programming Language
// https://docs.swift.org/swift-book

import AdSupport
import AppTrackingTransparency

/// `RevJetSDK` provides access to advertising-related information, including tracking authorization status,
/// advertising identifier, and host application details.
public struct RevJetSDK {

  /// The SDK version.
  public static let version = "2.1.0"

  /// The name the SDK reports to the ad server.
  package static let name = "RevJetSDK"

  /// Controls whether debug messages are printed to the console.
  /// Default is `false` (debug messages are not printed).
  package static var debugEnabled: Bool = false

  /// Returns the device's advertising identifier (IDFA).
  ///
  /// - Note: If the user has restricted tracking, this may return a string of zeros.
  ///   A child-directed app reports no identifier at all.
  static var advertisingIdentifier: String {
    guard !isCOPPACompliant else { return "" }

    return ASIdentifierManager.shared().advertisingIdentifier.uuidString
  }

  /// Indicates whether the app has been authorized to access the advertising identifier.
  ///
  /// - Returns: `true` if tracking authorization has been granted, `false` otherwise.
  static var isIFAAuthorized: Bool {
    ATTrackingManager.trackingAuthorizationStatus == .authorized
  }

  /// Indicates whether the SDK must refrain from tracking the user.
  static var isAdTrackingLimited: Bool {
    isCOPPACompliant || !isIFAAuthorized
  }

  /// Returns the bundle identifier of the host application.
  ///
  /// - Returns: A `String` representing the app's bundle identifier, or an empty string if unavailable.
  static var hostAppBundleID: String {
    return Bundle.main.bundleIdentifier ?? ""
  }

  /// Represents the COPPA (Children's Online Privacy Protection Act) compliance status of the app.
  ///
  /// - Note: Setting this flag to `true` will disable certain data collection and targeting features
  ///   to comply with child protection regulations.
  /// - Important: Must be set before initializing any ad tags to ensure proper compliance.
  package static var isCOPPACompliant: Bool = false

  /// Configures the SDK's COPPA (Children's Online Privacy Protection Act) compliance mode.
  ///
  /// - Parameter enabled: When `true`, enables COPPA compliance which:
  ///   - Disables personalized ad targeting
  ///   - Limits data collection
  ///   - Affects ad content suitability
  /// - Important: Call this method as early as possible in your app lifecycle,
  ///   preferably before any ad requests are made.
  /// - Example:
  ///   ```swift
  ///   // For child-directed apps:
  ///   RevJetSDK.setCOPPACompliance(enabled: true)
  ///   ```
  public static func setCOPPACompliance(enabled: Bool) {
    isCOPPACompliant = enabled
    logDebug(
      enabled
        ? "COPPA compliance enabled - restricted data collection activated"
        : "COPPA compliance disabled"
    )
  }

  /// Enables or disables debug console output.
  ///
  /// - Parameter enabled: A Boolean value indicating whether debug messages should be printed to console.
  public static func setDebugEnabled(_ enabled: Bool) {
    debugEnabled = enabled
  }
}
