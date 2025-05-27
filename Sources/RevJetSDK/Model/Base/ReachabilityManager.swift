//
//  ReachabilityManager.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 23.04.2025.
//

import Combine
import Foundation
import Network
import WebKit

/// Protocol defining the delegate interface for reachability status changes
package protocol ReachabilityManagerDelegate: AnyObject {
  /// Notifies the delegate when network reachability changes
  /// - Parameter isReachable: Boolean indicating whether network is reachable
  func reachabilityDidChange(isReachable: Bool)
}

/// Monitors network reachability status and notifies delegates of changes
package final class ReachabilityManager {
  // MARK: - Properties

  private let monitor: NWPathMonitor
  private let queue: DispatchQueue
  private var isReachable: Bool = false
  private var isFirstUpdate = true

  /// The delegate to notify about reachability changes
  weak var delegate: ReachabilityManagerDelegate?

  // MARK: - Initialization

  /// Initializes a new ReachabilityManager and starts monitoring
  init() {
    monitor = NWPathMonitor()
    queue = DispatchQueue(
      label: "com.revjet.reachability",
      qos: .utility
    )
    setupMonitoring()
  }

  deinit {
    stopMonitoring()
  }

  // MARK: - Public Methods

  /// Starts monitoring network reachability status
  /// - Note: Skips the initial status update to avoid unnecessary notifications
  package func setupMonitoring() {
    isFirstUpdate = true  // Reset flag when starting monitoring

    monitor.pathUpdateHandler = { [weak self] path in
      guard let self = self else { return }

      let newStatus = path.status == .satisfied
      if self.isFirstUpdate {
        self.isFirstUpdate = false
        self.isReachable = newStatus
        return  // Skip the initial update
      }

      if self.isReachable != newStatus {
        self.isReachable = newStatus
        DispatchQueue.main.async { [weak self] in
          self?.delegate?.reachabilityDidChange(isReachable: newStatus)
        }
      }
    }

    monitor.start(queue: queue)
  }

  /// Stops monitoring network reachability status
  package func stopMonitoring() {
    monitor.cancel()
  }
}
