//
//  Option.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 24.02.2025.
//

import Foundation

/// A type-safe enum that represents common literal values such as `String`, `Int`, `Double`, `Bool`.
///
/// `OptionValue` is useful when you need to store heterogeneous value types while preserving type safety,
/// such as when defining dynamic configurations or dictionary-based key-value pairs.
public enum OptionValue: Equatable {

  /// A string value.
  case string(String)

  /// An integer value.
  case int(Int)

  /// A floating-point (double) value.
  case double(Double)

  /// A boolean value.
  case bool(Bool)
}

extension OptionValue: ExpressibleByStringLiteral,
  ExpressibleByIntegerLiteral,
  ExpressibleByFloatLiteral,
  ExpressibleByBooleanLiteral
{

  /// Creates an `OptionValue` from a string literal.
  ///
  /// - Parameter value: A string literal.
  ///
  /// Example:
  /// ```swift
  /// let option: OptionValue = "hello"
  /// ```
  public init(stringLiteral value: String) {
    self = .string(value)
  }

  /// Creates an `OptionValue` from an integer literal.
  ///
  /// - Parameter value: An integer literal.
  ///
  /// Example:
  /// ```swift
  /// let option: OptionValue = 42
  /// ```
  public init(integerLiteral value: Int) {
    self = .int(value)
  }

  /// Creates an `OptionValue` from a floating-point literal.
  ///
  /// - Parameter value: A floating-point (double) literal.
  ///
  /// Example:
  /// ```swift
  /// let option: OptionValue = 3.14
  /// ```
  public init(floatLiteral value: Double) {
    self = .double(value)
  }

  /// Creates an `OptionValue` from a boolean literal.
  ///
  /// - Parameter value: A boolean literal.
  ///
  /// Example:
  /// ```swift
  /// let option: OptionValue = true
  /// ```
  public init(booleanLiteral value: Bool) {
    self = .bool(value)
  }

  /// Creates an `OptionValue` from a `Float32` literal by converting it to `Double`.
  ///
  /// - Parameter value: A `Float32` literal.
  public init(float32Literal value: Float32) {
    self = .double(Double(value))
  }

  /// Creates an `OptionValue` from a `Float64` literal by converting it to `Double`.
  ///
  /// - Parameter value: A `Float64` literal.
  public init(float64Literal value: Float64) {
    self = .double(Double(value))
  }

  /// Creates an `OptionValue` from a `UInt` literal by converting it to `Int`.
  ///
  /// - Parameter value: An unsigned integer literal.
  public init(uintLiteral value: UInt) {
    self = .int(Int(value))
  }
}

extension OptionValue {
  /// The value as a plain string, for URL query parameters.
  var stringValue: String {
    switch self {
    case .string(let value):
      return value
    case .int(let value):
      return "\(value)"
    case .double(let value):
      return "\(value)"
    case .bool(let value):
      return "\(value)"
    }
  }

  /// The value as a JavaScript literal.
  var jsLiteral: String {
    switch self {
    case .string(let value):
      return value.jsStringLiteral
    case .int(let value):
      return "\(value)"
    case .double(let value):
      return "\(value)"
    case .bool(let value):
      return "\(value)"
    }
  }
}

public enum Option {
  case impBannerSize((width: Int, height: Int))
  case autohide(Bool)
  case autoscale(Bool, mode: ScaleMode = .fitToWidth)
  case customDomain(String)
  case deliveryMethod(DeliveryMethod)
  case responsive(Bool)
  case responsiveHeight(ResponsiveDimension)
  case responsiveWidth(ResponsiveDimension)
  case adaptiveSizes([String])
  case inApp(String)
  case noSession(Bool)
  case content(String)
  case custom([String: OptionValue])

  var queryItem: [(String, OptionValue)] {
    switch self {
    case .impBannerSize(let size):
      return [("_imp_banner_size", .string("\(size.width)x\(size.height)"))]
    case .autohide(let bool):
      return [("autohide", .bool(bool))]
    case .autoscale(let bool, let scaleMode):
      return [("autoscale", .bool(bool)), ("autoscale_mode", .string(scaleMode.rawValue))]
    case .customDomain(let string):
      return [("custom_domain", .string(string))]
    case .deliveryMethod(let deliveryMethod):
      return [("delivery_method", .string(deliveryMethod.rawValue))]
    case .responsive(let bool):
      return [("responsive", .bool(bool))]
    case .responsiveHeight(let responsiveDimension):
      return [("responsive_height", .string(responsiveDimension.rawValue))]
    case .responsiveWidth(let responsiveDimension):
      return [("responsive_width", .string(responsiveDimension.rawValue))]
    case .adaptiveSizes(let array):
      return [("adaptive_sizes", .string(array.joined(separator: ",")))]
    case .inApp(let string):
      return [("in_app", .string(string))]
    case .noSession(let bool):
      return [("no_session", .bool(bool))]
    case .content(let string):
      return [("content", .string(string))]
    case let .custom(dict):
      return dict.map({ ($0.key, $0.value) })
    }
  }
}
