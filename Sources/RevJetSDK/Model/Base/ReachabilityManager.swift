//
//  ReachabilityManager.swift
//  RevJetSDK
//

import Combine
import Foundation
import Network
import WebKit

package protocol ReachabilityManagerDelegate: AnyObject {
  /// Called on the main thread
  func reachabilityDidChange(isReachable: Bool)
}

package final class ReachabilityManager {
  // MARK: - Properties

  private let monitor: NWPathMonitor
  private let queue: DispatchQueue
  private var isReachable: Bool = false
  private var isFirstUpdate = true

  weak var delegate: ReachabilityManagerDelegate?

  // MARK: - Initialization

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

  /// - Note: The status at the start is not a change, and is not reported.
  package func setupMonitoring() {
    isFirstUpdate = true

    monitor.pathUpdateHandler = { [weak self] path in
      guard let self = self else { return }

      let newStatus = path.status == .satisfied
      if self.isFirstUpdate {
        self.isFirstUpdate = false
        self.isReachable = newStatus
        return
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

  package func stopMonitoring() {
    monitor.cancel()
  }
}
