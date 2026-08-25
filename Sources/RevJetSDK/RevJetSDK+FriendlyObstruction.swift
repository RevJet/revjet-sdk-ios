//
//  RevJetSDK+FriendlyObstruction.swift
//  RevJetSDK
//

import UIKit

extension RevJetSDK {
  /// Views that overlay ads on purpose, held weakly
  private static let friendlyObstructions = NSHashTable<UIView>.weakObjects()

  /// Registers a view that is expected to overlay ads, so that it is not counted against
  /// the viewability of an ad underneath it.
  ///
  /// Use it for app chrome that cannot be avoided, such as a floating action button or a
  /// player control bar. Subviews of a registered view are covered as well.
  ///
  /// - Parameter view: The view overlaying the ad. It is not kept alive by the SDK.
  /// - Important: Call from the main thread, before the ad becomes visible.
  public static func registerFriendlyObstruction(_ view: UIView) {
    friendlyObstructions.add(view)
    logDebug("Registered friendly obstruction: \(type(of: view))")
  }

  /// Stops treating a view as a friendly obstruction.
  ///
  /// - Parameter view: A previously registered view.
  public static func unregisterFriendlyObstruction(_ view: UIView) {
    friendlyObstructions.remove(view)
  }

  /// Stops treating any view as a friendly obstruction.
  public static func clearFriendlyObstructions() {
    friendlyObstructions.removeAllObjects()
  }

  /// Whether the view was registered as overlaying ads on purpose
  static func isFriendlyObstruction(_ view: UIView) -> Bool {
    friendlyObstructions.contains(view)
  }
}
