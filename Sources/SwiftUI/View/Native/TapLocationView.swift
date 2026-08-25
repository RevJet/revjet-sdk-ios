//
//  TapLocationView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 07.04.2025.
//

import SwiftUI

// View modifier to track tap coordinates
struct TapCoordinateTracker: ViewModifier {
  /// Movement beyond which the gesture is a scroll rather than a tap
  private static let tapSlop: CGFloat = 10

  let action: (CGPoint, CGSize) -> Void

  func body(content: Content) -> some View {
    GeometryReader { proxy in
      content
        .simultaneousGesture(
          DragGesture(minimumDistance: 0)
            .onEnded { gesture in
              guard abs(gesture.translation.width) <= Self.tapSlop,
                abs(gesture.translation.height) <= Self.tapSlop
              else { return }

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
