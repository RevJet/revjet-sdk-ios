//
//  LogDebug.swift
//  RevJetSDK
//

import Foundation

/// Prints to the console, when `RevJetSDK.setDebugEnabled(_:)` is on
package func logDebug(_ message: String) {
  if RevJetSDK.debugEnabled {
    NSLog("[RevJetSDK] %@", message)
  }
}
