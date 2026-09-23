//
//  _Encodable.swift
//  RevJetSDK
//

import Foundation

extension Encodable {
  func toDictionary() throws -> [String: Any] {
    let data = try JSONEncoder().encode(self)
    let jsonObject = try JSONSerialization.jsonObject(with: data)

    guard let dictionary = jsonObject as? [String: Any] else {
      throw RevJetError.trackingEventDetailsUnavailable
    }
    return dictionary
  }
}
