//
//  WebBasedTagView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 07.02.2025.
//

import RevJetSDK
import SwiftUI

/// A SwiftUI view that wraps a `WebBasedTag` for use in SwiftUI interfaces.
/// This view bridges UIKit's `WKWebView` (through `WebBasedTagUIView`) to SwiftUI.
package struct WebBasedTagView: UIViewRepresentable {

  // MARK: - Properties

  /// The WebBasedTag model that manages the web-based advertising content.
  /// This property holds all the configuration and state for the displayed ad tag.
  var webBasedTag: WebBasedTag

  // MARK: - Initialization

  /// Creates a new WebBasedTagView with the specified tag.
  /// - Parameter webBasedTag: The `WebBasedTag` instance to display in this view.
  package init(webBasedTag: WebBasedTag) {
    self.webBasedTag = webBasedTag
  }

  // MARK: - UIViewRepresentable Methods

  /// Creates and returns the UIKit view to be displayed.
  /// - Parameter context: The context for coordinating with other SwiftUI views.
  /// - Returns: A configured `WebBasedTagUIView` instance.
  package func makeUIView(context: Context) -> WebBasedTagUIView {
    return WebBasedTagUIView(tagModel: webBasedTag)
  }

  /// Updates the state of the specified UIKit view with new information from SwiftUI.
  /// - Parameters:
  ///   - uiView: The UIKit view to update.
  ///   - context: The context for coordinating with other SwiftUI views.
  package func updateUIView(_ uiView: WebBasedTagUIView, context: Context) {
    // Currently no update logic needed as the tag manages its own state
  }
}

// #Preview {
//   let tag = Tag(
//     type: .webBased,
//     tag: "tag291317",
//     key: "05c",
//     plcId: "181905075",
//     options: [
//       .autoscale(
//         true,
//         mode: .fitToWidth
//       )
//     ],
//     customParameters: [:]
//   )
//   .preload {
//     debugPrint("Before loading ad")
//   } onLoad: {
//     debugPrint("After loading ad")
//   }
//
//   RevJetTag(tag: tag) { clickedURL in
//     debugPrint("Clicked URL: \(clickedURL.absoluteString)")
//   } onError: {
//     debugPrint("Image Tag error: \($0.localizedDescription)")
//   }
// }
