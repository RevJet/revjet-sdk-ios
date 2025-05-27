//
//  _Encodable.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 26.03.2025.
//

import Foundation

extension Encodable {
  /// Converts the encodable object to a [String: Any] dictionary
  func toDictionary() throws -> [String: Any] {
    let data = try JSONEncoder().encode(self)
    let jsonObject = try JSONSerialization.jsonObject(with: data)

    guard let dictionary = jsonObject as? [String: Any] else {
      throw RevJetError.trackingEventDetailsUnavailable
    }
    return dictionary
  }
}
