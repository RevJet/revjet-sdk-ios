//
//  TapLocationView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 07.04.2025.
//

import SwiftUI

// View modifier to track tap coordinates
struct TapCoordinateTracker: ViewModifier {
  let action: (CGPoint, CGSize) -> Void

  func body(content: Content) -> some View {
    GeometryReader { proxy in
      content
        .simultaneousGesture(
          DragGesture(minimumDistance: 0)
            .onEnded { gesture in
              action(gesture.location, proxy.size)
            }
        )
    }
  }
}

extension View {
  func onTapCoordinate(perform action: @escaping (CGPoint, CGSize) -> Void) -> some View {
    self.modifier(TapCoordinateTracker(action: action))
  }
}
