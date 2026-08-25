//
//  _String.swift
//  RevJetSDK
//

import Foundation

extension String {
  /// The string as a single-quoted JavaScript literal, escaped for an inline `<script>`.
  var jsStringLiteral: String {
    let escaped =
      self
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "'", with: "\\'")
      .replacingOccurrences(of: "\r", with: "\\r")
      .replacingOccurrences(of: "\n", with: "\\n")
      .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
      .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
      .replacingOccurrences(of: "<", with: "\\x3C")

    return "'\(escaped)'"
  }
}
