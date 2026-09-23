//
//  NativeTagView.swift
//  RevJetSDK
//

import SwiftUI

package struct NativeTagView: UIViewRepresentable {

  // MARK: - Properties

  let nativeTag: NativeTag

  // MARK: - UIViewRepresentable

  package func makeUIView(context: Context) -> NativeTagUIView {
    NativeTagUIView(tagModel: nativeTag)
  }

  package func updateUIView(_ uiView: NativeTagUIView, context: Context) {
  }
}
