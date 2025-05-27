//
//  NativeTagContentModifier.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 04.04.2025.
//

import Foundation
import RevJetSDK
import SwiftUI

extension RevJetTag {
  /// A preference key for tracking the height of the native tag content view.
  ///
  /// This is used to dynamically adjust the container height to match the native ad content.
  private struct ViewHeightKey: PreferenceKey {
    static var defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
      // Keep the first non-nil value, or update if a new non-nil value arrives
      value = nextValue() ?? value
    }
  }

  /// Adds native tag content display capability to a RevJetTag.
  ///
  /// This modifier is essential for displaying native ad content within a RevJetTag. It handles:
  /// - Content rendering when native ad data is available
  /// - Automatic height adjustment of the container
  /// - Proper click handling for ad tracking
  /// - Loading state management
  ///
  /// - Parameters:
  ///   - content: A view builder closure that creates the custom SwiftUI view for the native ad content
  /// - Returns: A modified view capable of displaying native ad content
  ///
  /// ## Usage Notes:
  /// 1. This should be the final modifier applied to the `RevJetTag`
  /// 2. The provided content view will be automatically sized to fit its contents
  /// 3. Click handling is automatically managed while preserving your custom view's interactivity
  ///
  /// ## Example:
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

  /// A view modifier that handles the display and interaction of native tag content.
  ///
  /// This private implementation handles the core functionality:
  /// 1. Displays custom content when native ad data is available
  /// 2. Manages view height based on content size
  /// 3. Handles click tracking for the ad
  /// 4. Updates loading state when content is displayed
  private struct NativeTagContentModifier<OverlayContent: View>: ViewModifier {
    /// The builder for creating custom native ad content views
    let contentBuilder: (NativeTagResponse) -> OverlayContent

    /// The tag model containing ad data and state
    let model: Tag

    /// The current height of the content view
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
      .task {  // Update loading state when view appears
        model.isLoading = false
      }
      .frame(height: height)
      .onPreferenceChange(ViewHeightKey.self) { newHeight in  // Update container height when content size changes
        if let newHeight {
          height = newHeight
        }
      }
    }
  }
}
