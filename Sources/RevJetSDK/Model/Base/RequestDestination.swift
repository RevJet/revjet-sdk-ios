//
//  RequestDestination.swift
//  RevJetSDK
//

import Foundation

/// Decides whether the SDK may send a request to a URL.
///
/// Creative JavaScript chooses the URL of a click, so the SDK refuses to reach anything that is not
/// publicly routable. Hosts are resolved rather than compared as text, which also covers the
/// alternative numeric forms of an address, such as `127.1` or `2130706433`.
///
/// A click can also lead outside the web — the App Store, a deep link, a phone number — where the
/// SDK requests nothing and hands the URL to the application.
package enum RequestDestination {

  private static let allowedSchemes: Set<String> = ["http", "https"]

  /// Schemes that are never where a click leads
  private static let refusedSchemes: Set<String> = ["javascript", "file", "data", "blob", "about"]

  /// Whether the URL is on the web, where the SDK requests it rather than handing it over
  package static func isWeb(_ url: URL) -> Bool {
    allowedSchemes.contains(url.scheme?.lowercased() ?? "")
  }

  /// Whether a URL outside the web is somewhere a click may lead, and so may be handed over
  package static func isDestination(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(), !scheme.isEmpty else { return false }

    return !refusedSchemes.contains(scheme)
  }

  /// Whether a request may be sent to the URL
  package static func isAllowed(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(), allowedSchemes.contains(scheme) else {
      return false
    }

    guard let host = url.host, !host.isEmpty else { return false }

    let addresses = resolve(host)
    guard !addresses.isEmpty else { return false }

    return addresses.allSatisfy(isPubliclyRoutable)
  }

  // MARK: - Address Classification

  private enum Address {
    /// In host byte order
    case v4(UInt32)
    /// The sixteen bytes of the address
    case v6([UInt8])
  }

  private static func isPubliclyRoutable(_ address: Address) -> Bool {
    switch address {
    case .v4(let value):
      return isPubliclyRoutable(v4: value)
    case .v6(let bytes):
      return isPubliclyRoutable(v6: bytes)
    }
  }

  private static func isPubliclyRoutable(v4 value: UInt32) -> Bool {
    switch value >> 24 {
    case 0, 10, 127:
      return false  // this network, private, loopback
    default:
      break
    }

    switch value >> 28 {
    case 0xE, 0xF:
      return false  // multicast, reserved, broadcast
    default:
      break
    }

    if value & 0xFFC0_0000 == 0x6440_0000 { return false }  // 100.64/10, carrier grade NAT
    if value & 0xFFF0_0000 == 0xAC10_0000 { return false }  // 172.16/12, private
    if value & 0xFFFF_0000 == 0xC0A8_0000 { return false }  // 192.168/16, private
    if value & 0xFFFF_0000 == 0xA9FE_0000 { return false }  // 169.254/16, link local
    if value & 0xFFFE_0000 == 0xC612_0000 { return false }  // 198.18/15, benchmarking

    return true
  }

  private static func isPubliclyRoutable(v6 bytes: [UInt8]) -> Bool {
    guard bytes.count == 16 else { return false }

    // An IPv4 mapped or compatible address carries the address in its last four bytes
    let mappedPrefix: [UInt8] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xFF, 0xFF]
    let prefix = Array(bytes.prefix(12))
    if prefix == mappedPrefix || prefix.allSatisfy({ $0 == 0 }) {
      let value = bytes.suffix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }

      // `::` and `::1` are the unspecified and loopback addresses
      guard value > 1 else { return false }

      return isPubliclyRoutable(v4: value)
    }

    if bytes[0] == 0xFF { return false }  // multicast
    if bytes[0] & 0xFE == 0xFC { return false }  // unique local
    if bytes[0] == 0xFE, bytes[1] & 0xC0 == 0x80 { return false }  // link local

    return true
  }

  // MARK: - Resolution

  private static func resolve(_ host: String) -> [Address] {
    var hints = addrinfo()
    hints.ai_family = AF_UNSPEC
    hints.ai_socktype = SOCK_STREAM

    var result: UnsafeMutablePointer<addrinfo>?
    guard getaddrinfo(host, nil, &hints, &result) == 0, let head = result else { return [] }

    defer { freeaddrinfo(head) }

    var addresses: [Address] = []
    var next: UnsafeMutablePointer<addrinfo>? = head

    while let entry = next {
      if let socketAddress = entry.pointee.ai_addr {
        switch entry.pointee.ai_family {
        case AF_INET:
          socketAddress.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
            addresses.append(.v4(UInt32(bigEndian: $0.pointee.sin_addr.s_addr)))
          }
        case AF_INET6:
          socketAddress.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) {
            addresses.append(.v6(withUnsafeBytes(of: $0.pointee.sin6_addr) { Array($0) }))
          }
        default:
          break
        }
      }

      next = entry.pointee.ai_next
    }

    return addresses
  }
}

/// Stops a redirect chain from reaching a destination the SDK must not request
///
/// - Note: The chain is chosen by whoever answers the request, so every hop is checked. A hop that
///   leaves the web ends the chain there, without being requested.
package final class RedirectValidator: NSObject, URLSessionTaskDelegate {

  private let lock = NSLock()
  private var blocked: URL?
  private var outsideTheWeb: URL?

  /// The destination the chain was stopped at, if any
  package var blockedURL: URL? {
    lock.lock()
    defer { lock.unlock() }

    return blocked
  }

  /// Where the chain left the web, if it did: the click's destination
  package var destinationOutsideTheWeb: URL? {
    lock.lock()
    defer { lock.unlock() }

    return outsideTheWeb
  }

  package func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    if let url = request.url, !RequestDestination.isWeb(url), RequestDestination.isDestination(url) {
      lock.lock()
      outsideTheWeb = url
      lock.unlock()

      logDebug("🟢 A redirect leaves the web for \(url.absoluteString)")
      completionHandler(nil)
      return
    }

    guard let url = request.url, RequestDestination.isAllowed(url) else {
      lock.lock()
      blocked = request.url
      lock.unlock()

      logDebug("❌ Refusing to follow a redirect to \(request.url?.absoluteString ?? "an invalid URL")")
      completionHandler(nil)
      return
    }

    completionHandler(request)
  }
}
