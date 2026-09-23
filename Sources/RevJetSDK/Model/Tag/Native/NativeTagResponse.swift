//
//  NativeTagResponse.swift
//  RevJetSDK
//

import Foundation

/// The ad a native tag received, for the application to render.
@objc public class NativeTagResponse: NSObject, Decodable {
  /// The version of the response format
  public let version: String

  /// The campaign's own fields, as the JSON the ad server sent: their shape belongs to the creative
  public let data: Data

  /// Where a click leads, before the ad server resolves its redirects. Open it with `Tag.goToLP`,
  /// which reports the resolved destination to `onClick`
  public let link: URL

  /// The creative's width, as sent, which may carry a unit such as `300px`
  public let width: String

  /// The creative's height, as sent, which may carry a unit such as `250px`
  public let height: String

  /// Identifiers of the ad that was served
  public let context: AdContext

  /// The pixels to fire for each tracking event
  public let tracking: [AdTracking]

  enum CodingKeys: String, CodingKey {
    case version
    case data
    case link
    case width
    case height
    case context
    case tracking
  }

  required public init(from decoder: any Decoder) throws {
    let container: KeyedDecodingContainer<NativeTagResponse.CodingKeys> = try decoder.container(
      keyedBy: NativeTagResponse.CodingKeys.self
    )

    self.version = try container.decode(String.self, forKey: NativeTagResponse.CodingKeys.version)
    self.link = try container.decode(URL.self, forKey: NativeTagResponse.CodingKeys.link)
    self.width = try container.decode(String.self, forKey: NativeTagResponse.CodingKeys.width)
    self.height = try container.decode(String.self, forKey: NativeTagResponse.CodingKeys.height)
    self.context = try container.decode(AdContext.self, forKey: NativeTagResponse.CodingKeys.context)
    self.tracking = try container.decode([AdTracking].self, forKey: NativeTagResponse.CodingKeys.tracking)

    // Kept as JSON: the SDK does not know the campaign's fields
    let rawData = try container.decode(RawJSON.self, forKey: .data)
    self.data = rawData.data
  }
}

/// Any JSON value, re-encoded as data
private struct RawJSON: Decodable {
  let data: Data

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let jsonData = try JSONEncoder().encode(container.decode(JSONValue.self))
    self.data = jsonData
  }
}

private enum JSONValue: Codable {
  case string(String)
  case number(Double)
  case object([String: JSONValue])
  case array([JSONValue])
  case bool(Bool)
  case null

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    if let value = try? container.decode(String.self) {
      self = .string(value)
    } else if let value = try? container.decode(Double.self) {
      self = .number(value)
    } else if let value = try? container.decode([String: JSONValue].self) {
      self = .object(value)
    } else if let value = try? container.decode([JSONValue].self) {
      self = .array(value)
    } else if let value = try? container.decode(Bool.self) {
      self = .bool(value)
    } else {
      self = .null
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case .string(let value):
      try container.encode(value)
    case .number(let value):
      try container.encode(value)
    case .object(let value):
      try container.encode(value)
    case .array(let value):
      try container.encode(value)
    case .bool(let value):
      try container.encode(value)
    case .null:
      try container.encodeNil()
    }
  }
}

/// Identifiers of the ad that was served, as the ad server reports them
public class AdContext: Codable {
  /// The creative, such as `crv249751`
  public let crv: String

  /// Such as `eg77841`
  public let eg: String

  /// The tag the ad was served for, such as `tag355022`
  public let tag: String

  /// A numeric identifier, such as `8558528537942188017`
  public let adt: String
}

/// The pixels to fire for one tracking event
public class AdTracking: Codable {
  package let id: Int

  package let type: VisibilityEvent

  package let pixels: [URL]

  /// Fires the pixels in parallel, with the parameters appended to each
  package func sendPixelRequests(parameters: [URLQueryItem] = []) {
    Task {
      await withThrowingTaskGroup(of: Void.self) { group in
        self.pixels.forEach { url in
          group.addTask {
            let urlWithParams = self.appendQueryItems(to: url, parameters: parameters)

            // A campaign chooses its pixels, and wherever they redirect: held to a click's destinations
            guard RequestDestination.isAllowed(urlWithParams) else {
              logDebug("❌ Refusing a pixel request to \(urlWithParams.absoluteString)")
              return
            }

            let validator = RedirectValidator()
            _ = try await URLSession.shared.data(for: URLRequest(url: urlWithParams), delegate: validator)
            logDebug("🟢 Pixel request was sent: \(self.type), parameters: \(parameters)")
          }
        }
      }
    }
  }

  /// `appending(queryItems:)` where it exists, from iOS 16, and `URLComponents` before
  private func appendQueryItems(to url: URL, parameters: [URLQueryItem]) -> URL {
    if #available(iOS 16.0, *) {
      return url.appending(queryItems: parameters)
    } else {
      guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
        return url
      }
      let existingItems = components.queryItems ?? []
      components.queryItems = existingItems + parameters
      return components.url ?? url
    }
  }
}
