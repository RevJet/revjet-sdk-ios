//
//  WebBasedTagView.swift
//  RevJetSDK
//

import RevJetSDK
import SwiftUI

package struct WebBasedTagView: UIViewRepresentable {

  // MARK: - Properties

  var webBasedTag: WebBasedTag

  // MARK: - Initialization

  package init(webBasedTag: WebBasedTag) {
    self.webBasedTag = webBasedTag
  }

  // MARK: - UIViewRepresentable Methods

  package func makeUIView(context: Context) -> WebBasedTagUIView {
    return WebBasedTagUIView(tagModel: webBasedTag)
  }

  package func updateUIView(_ uiView: WebBasedTagUIView, context: Context) {
  }
}
