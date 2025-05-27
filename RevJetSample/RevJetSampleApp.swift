//
//  RevJetSampleApp.swift
//  RevJetSample
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//

import AppTrackingTransparency
import RevJetSDK
import SwiftUI

@main
struct RevJetSampleApp: App {
  var body: some Scene {
    WindowGroup {
      RevJetSampleView()
        .task {
          RevJetSDK.setDebugEnabled(true)

          DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            Task {
              await ATTrackingManager.requestTrackingAuthorization()
            }
          }
        }
    }
  }
}
