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
  func preload(
    onBeforeLoad: (() -> Void)?,
    onLoad: (() -> Void)?
  ) -> Self

  func fetchRedirectURL(
    from url: URL
  ) async throws -> URL?
}

extension TagProtocol {
  /// Fetches the redirect URL from the specified URL.
  ///
  /// - Parameter url: The URL to fetch the redirect from.
  /// - Returns: The redirect URL, if available.
  package func fetchRedirectURL(from url: URL) async throws -> URL? {
    let (_, response) = try await URLSession.shared.data(from: url)
    guard let httpResponse = response as? HTTPURLResponse else {
      throw RevJetError.noClickURL
    }

    return httpResponse.url
  }
}
