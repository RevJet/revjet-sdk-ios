//
//  NativeTagContentModifier.swift
//  RevJetSDK
//

import Foundation
import RevJetSDK
import SwiftUI

extension RevJetTag {
  /// The height of the application's content, which the tag takes
  private struct ViewHeightKey: PreferenceKey {
    static var defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
      value = nextValue() ?? value
    }
  }

  /// Renders a native ad with a view of your own.
  ///
  /// The tag takes the height of the content, and reports taps on it, while the content's own
  /// controls keep working. Apply it last, directly to the `RevJetTag`.
  ///
  /// ```swift
  /// RevJetTag(tag: nativeTag, onClick: { _ in })
  ///     .withNativeTagContent { response in
  ///         NativeAdView(response: response)
  ///             .padding()
  ///             .background(Color.gray.opacity(0.1))
  ///     }
  /// ```
  public func withNativeTagContent<Content: View>(
    @ViewBuilder content: @escaping (NativeTagResponse) -> Content
  ) -> some View {

    modifier(NativeTagContentModifier(contentBuilder: content, model: model))
  }

  private struct NativeTagContentModifier<OverlayContent: View>: ViewModifier {
    let contentBuilder: (NativeTagResponse) -> OverlayContent

    let model: Tag

    @State private var height: CGFloat?

    func body(content: Content) -> some View {
      ZStack {
        content
        if let nativeTagModel = (model.model as? NativeTag),
          let response = nativeTagModel.tagResponse
        {
          GeometryReader { geometry in
            contentBuilder(response)
              .background(
                GeometryReader { geometry in
                  Color.clear
                    .preference(key: ViewHeightKey.self, value: geometry.size.height)
                }
              )
          }
        } else {
          ProgressView()
        }
      }
      .onTapCoordinate(perform: { tapPoint, viewSize in
        if let nativeTagModel = (model.model as? NativeTag),
          let _ = nativeTagModel.tagResponse
        {
          nativeTagModel.handleClick(in: tapPoint, viewSize: viewSize)
        }
      })
      .task {
        model.isLoading = false
      }
      .frame(height: height)
      .onPreferenceChange(ViewHeightKey.self) { newHeight in
        if let newHeight {
          height = newHeight
        }
      }
    }
  }
}
