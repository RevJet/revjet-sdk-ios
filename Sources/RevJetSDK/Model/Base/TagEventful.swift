//
//  TagEventful.swift
//  RevJetSDK
//

import Foundation

package protocol TagEventful {
  var onBeforeLoad: (() -> Void)? { get set }
  var onLoad: (() -> Void)? { get set }
  var onClick: ((URL) -> Void)? { get set }
  var onTrackingEvent: (([String: Any]) -> Void)? { get set }
  var onError: ((Error) -> Void)? { get set }
  var onClose: (() -> Void)? { get set }
}
