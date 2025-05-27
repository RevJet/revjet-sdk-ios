//
//  NativeTagResponse.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 13.02.2025.
//

import Foundation

/// A response model representing an image tag advertisement, containing the ad content and tracking information.
///
/// This struct decodes the JSON response from an ad server, including the image URL, click-through URL,
/// dimensions, contextual information, and tracking pixels for various visibility events.
@objc public class NativeTagResponse: NSObject, Decodable {
  /// The version of the ad response format
  public let version: String

  /// Tag personalization data
  public let data: Data

  /// URL to navigate to when the ad is clicked
  public let link: URL

  /// Width of the advertisement in pixels (as string to support various formats)
  public let width: String

  /// Height of the advertisement in pixels (as string to support various formats)
  public let height: String

  /// Contextual information about the advertisement
  public let context: AdContext

  /// Array of tracking events to be fired for this advertisement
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

  /// Initializes a new response by decoding from the given decoder
  /// - Parameter decoder: The decoder to read data from
  /// - Throws: An error if decoding fails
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

    // Extract raw JSON data
    let rawData = try container.decode(RawJSON.self, forKey: .data)
    self.data = rawData.data
  }
}

/// A helper struct to extract raw JSON as Data
private struct RawJSON: Decodable {
  /// The raw JSON data
  let data: Data

  /// Creates a new instance by decoding from the given decoder
  /// - Parameter decoder: The decoder to read data from
  /// - Throws: An error if decoding fails
  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let jsonData = try JSONEncoder().encode(container.decode(JSONValue.self))
    self.data = jsonData
  }
}

/// Recursive enum to handle JSON values of any type
private enum JSONValue: Codable {
  case string(String)
  case number(Double)
  case object([String: JSONValue])
  case array([JSONValue])
  case bool(Bool)
  case null

  /// Creates a new instance by decoding from the given decoder
  /// - Parameter decoder: The decoder to read data from
  /// - Throws: An error if decoding fails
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

  /// Encodes this value into the given encoder
  /// - Parameter encoder: The encoder to write data to
  /// - Throws: An error if encoding fails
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

/// Contextual metadata about an advertisement
public class AdContext: Codable {
  /// Campaign reference value
  public let crv: String

  /// Engagement group identifier
  public let eg: String

  /// Tag or category for the advertisement
  public let tag: String

  /// Advertisement type (e.g., "banner", "interstitial")
  public let adt: String
}

/// Represents a tracking event to be fired for an advertisement
public class AdTracking: Codable {
  /// Unique identifier for this tracking event
  package let id: Int

  /// The type of visibility event that triggers this tracking
  package let type: VisibilityEvent

  /// Array of pixel URLs to be called when this event occurs
  package let pixels: [URL]

  /// Sends HTTP requests to all tracking pixel URLs with optional query parameters
  /// - Parameter parameters: Additional query parameters to append to each pixel URL
  ///
  /// This method fires all tracking pixels asynchronously in parallel. Each pixel URL
  /// might have the provided parameters appended to its query string.
  package func sendPixelRequests(parameters: [URLQueryItem] = []) {
    Task {
      await withThrowingTaskGroup(of: Void.self) { group in
        self.pixels.forEach { url in
          group.addTask {
            let urlWithParams = self.appendQueryItems(to: url, parameters: parameters)
            let (_, _) = try await URLSession.shared.data(from: urlWithParams)
            logDebug("🟢 Pixel request was sent: \(self.type), parameters: \(parameters)")
          }
        }
      }
    }
  }

  /// Appends query items to a URL in a version-compatible way
  /// - Parameters:
  ///   - url: The base URL to modify
  ///   - parameters: Query items to append
  /// - Returns: A new URL with the query items appended
  ///
  /// On iOS 16+, this uses the native `appending(queryItems:)` method.
  /// For earlier versions, it falls back to URLComponents.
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
