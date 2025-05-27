//
//  LogDebug.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 24.03.2025.
//

import Foundation

/// Prints a debug message to the console if debug mode is enabled.
///
/// - Parameter message: The message to be printed to the console.
package func logDebug(_ message: String) {
  if RevJetSDK.debugEnabled {
    NSLog("[RevJetSDK] %@", message)
  }
}
