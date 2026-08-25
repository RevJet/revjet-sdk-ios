//
//  TagProtocol.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 20.03.2025.
//

import UIKit

package protocol TagProtocol: AnyObject, TagEventful {
  var isLoaded: Bool { get set }
  var isLoading: Bool { get set }
  var isClosedByUser: Bool { get set }

  var type: TagType { get }
  var tag: String { get }
  var key: String { get }
  var plcId: String? { get }
  var debugMode: DebugMode? { get }
  var updateDynamicHeight: Bool { get }
  var reloadsOnReachable: Bool { get }
  var options: [Option] { get }
  var customParameters: [String: String] { get }
  var reachabilityManager: ReachabilityManager { get }

  var onBeforeLoad: (() -> Void)? { get set }
  var onLoad: (() -> Void)? { get set }
  var onClick: ((URL) -> Void)? { get set }
  var onTrackingEvent: (([String: Any]) -> Void)? { get set }
  var onError: ((Error) -> Void)? { get set }
  var onClose: (() -> Void)? { get set }

  @discardableResult
  func load() -> Self

  @discardableResult
  func reload() -> Self

  @discardableResult
  func preload() -> Self

  func fetchRedirectURL(
    from url: URL
  ) async throws -> URL?
}

extension TagProtocol {
  /// Fetches the redirect URL from the specified URL.
  ///
  /// - Parameter url: The URL to fetch the redirect from.
  /// - Returns: The redirect URL, if available.
  /// - Throws: `RevJetError.blockedDestination` when the URL, or a hop of its redirect chain,
  ///   is not publicly routable.
  package func fetchRedirectURL(from url: URL) async throws -> URL? {
    guard RequestDestination.isAllowed(url) else {
      throw RevJetError.blockedDestination(url)
    }

    let validator = RedirectValidator()
    let (_, response) = try await URLSession.shared.data(
      for: URLRequest(url: url),
      delegate: validator
    )

    if let blockedURL = validator.blockedURL {
      throw RevJetError.blockedDestination(blockedURL)
    }

    guard let httpResponse = response as? HTTPURLResponse else {
      throw RevJetError.noClickURL
    }

    return httpResponse.url
  }
}
