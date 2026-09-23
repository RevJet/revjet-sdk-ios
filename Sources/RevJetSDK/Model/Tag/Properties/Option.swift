//
//  Option.swift
//  RevJetSDK
//

import Foundation

/// The value of a custom option, written as a literal: `"on"`, `42`, `3.14` or `true`.
public enum OptionValue: Equatable {
  case string(String)
  case int(Int)
  case double(Double)
  case bool(Bool)
}

extension OptionValue: ExpressibleByStringLiteral,
  ExpressibleByIntegerLiteral,
  ExpressibleByFloatLiteral,
  ExpressibleByBooleanLiteral
{

  public init(stringLiteral value: String) {
    self = .string(value)
  }

  public init(integerLiteral value: Int) {
    self = .int(value)
  }

  public init(floatLiteral value: Double) {
    self = .double(value)
  }

  public init(booleanLiteral value: Bool) {
    self = .bool(value)
  }

  public init(float32Literal value: Float32) {
    self = .double(Double(value))
  }

  public init(float64Literal value: Float64) {
    self = .double(Double(value))
  }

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

/// Options the ad server reads with the request.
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
