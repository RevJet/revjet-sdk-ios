//
//  NativeTagView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 13.02.2025.
//

import SwiftUI

/// SwiftUI wrapper for displaying RevJet native ads.
/// Bridges NativeTagUIView (UIKit) to SwiftUI.
package struct NativeTagView: UIViewRepresentable {

  // MARK: - Properties

  /// The native ad tag containing configuration and content
  let nativeTag: NativeTag

  // MARK: - UIViewRepresentable

  /// Creates the underlying UIKit view that displays the native ad
  package func makeUIView(context: Context) -> NativeTagUIView {
    NativeTagUIView(tagModel: nativeTag)
  }

  /// Updates the view when SwiftUI state changes
  package func updateUIView(_ uiView: NativeTagUIView, context: Context) {
    // No updates needed - NativeTag manages its own state
  }
}

// #Preview {
//   let nativeTag = NativeTag(
//     type: .native,
//     tag: "tag355022",
//     key: "b37",
//     debugMode: .emulate,
//     options: [:]
//   )
//
//   NativeTagView(nativeTag: nativeTag)
// }
