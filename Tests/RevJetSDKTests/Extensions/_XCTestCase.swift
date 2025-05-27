//
//  XCTestCase.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 29.04.2025.
//

import XCTest

// MARK: - XCTest Helpers
extension XCTestCase {
  /// Async version of XCTUnwrap that works with async expressions
  func XCTUnwrapAsync<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws -> T {
    let value = try expression()
    return try XCTUnwrap(value, message(), file: file, line: line)
  }
}

extension XCTestCase {
  func waitForCondition(
    timeout: TimeInterval,
    condition: @escaping () -> Bool
  ) async throws {
    let startTime = Date()
    let timeoutInterval = TimeInterval(timeout)

    while !condition() {
      if Date().timeIntervalSince(startTime) > timeoutInterval {
        XCTFail("Condition not met within timeout")
        return
      }
      try await Task.sleep(nanoseconds: 100_000_000)  // 0.1 second\
    }
  }
}
