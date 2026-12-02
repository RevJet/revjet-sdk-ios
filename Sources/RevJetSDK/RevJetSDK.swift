import AdSupport
import AppTrackingTransparency

/// Settings that apply to every tag.
public struct RevJetSDK {

  /// The SDK version.
  public static let version = "2.1.1"

  /// The name the SDK reports to the ad server.
  package static let name = "RevJetSDK"

  package static var debugEnabled: Bool = false

  /// The advertising identifier (IDFA)
  ///
  /// - Note: All zeros unless the user allowed tracking, and empty for a child-directed app.
  static var advertisingIdentifier: String {
    guard !isCOPPACompliant else { return "" }

    return ASIdentifierManager.shared().advertisingIdentifier.uuidString
  }

  static var isIFAAuthorized: Bool {
    ATTrackingManager.trackingAuthorizationStatus == .authorized
  }

  static var isAdTrackingLimited: Bool {
    isCOPPACompliant || !isIFAAuthorized
  }

  static var hostAppBundleID: String {
    return Bundle.main.bundleIdentifier ?? ""
  }

  package static var isCOPPACompliant: Bool = false

  /// Marks the app as directed to children, under COPPA.
  ///
  /// When enabled, the SDK withholds the advertising identifier, reports ad tracking as limited,
  /// and tells the ad it is shown in a child-directed app.
  ///
  /// - Important: Call it before creating any tag.
  public static func setCOPPACompliance(enabled: Bool) {
    isCOPPACompliant = enabled
    logDebug(
      enabled
        ? "COPPA compliance enabled - restricted data collection activated"
        : "COPPA compliance disabled"
    )
  }

  /// Prints what the SDK does to the console, and lets Safari's Web Inspector attach to web-based
  /// ads created afterwards, for development.
  public static func setDebugEnabled(_ enabled: Bool) {
    debugEnabled = enabled
  }
}
