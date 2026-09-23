//
//  _UIView.swift
//  RevJetSDK
//

import UIKit

extension UIView {
  /// How much of the view is on screen, past the safe area, navigation and tab bars, and the
  /// views drawn over it
  ///
  /// - Note: For an image view, only the image itself counts.
  func calculateExposure() -> ExposureData {
    guard !isHiddenOrFadedOut, let window = window, superview != nil else {
      return .zero
    }

    let (contentFrame, isAspectFit) = calculateContentFrame()

    let contentFrameInWindow = convert(contentFrame, to: window)

    var visibleRect = calculateVisibleRect(contentFrameInWindow: contentFrameInWindow, window: window)

    guard !visibleRect.isNull else {
      return .zero
    }

    // Obstructions shrink the visible rectangle, the percentage follows from its area
    visibleRect = subtractingObscuringElements(from: visibleRect)

    var visibilityPercentage = calculateVisibilityPercentage(
      contentFrame: contentFrame,
      visibleRect: visibleRect
    )

    if isAspectFit {
      (visibilityPercentage, visibleRect) = adjustForAspectFit(
        contentFrame: contentFrame,
        contentFrameInWindow: contentFrameInWindow,
        visibleRect: visibleRect,
        visibility: visibilityPercentage
      )
    }

    return finalizeExposureData(
      visibility: visibilityPercentage,
      visibleRect: visibleRect
    )
  }

  /// A parent that is hidden or faded out hides the view with it
  private var isHiddenOrFadedOut: Bool {
    sequence(first: self, next: \.superview).contains { $0.isHidden || $0.alpha <= 0 }
  }

  // MARK: - Content Frame Calculations

  /// Where the content is drawn, and whether it is an aspect fit image, smaller than the view
  private func calculateContentFrame() -> (CGRect, Bool) {
    guard let imageView = self as? UIImageView, let image = imageView.image else {
      return (bounds, false)
    }

    switch imageView.contentMode {
    case .scaleAspectFit:
      return (calculateAspectFitFrame(for: image, in: imageView), true)
    case .scaleAspectFill:
      return (calculateAspectFillFrame(for: image, in: imageView), false)
    default:
      return (bounds, false)
    }
  }

  private func calculateAspectFitFrame(for image: UIImage, in imageView: UIImageView) -> CGRect {
    let imageSize = image.size
    guard !imageSize.width.isZero, !imageSize.height.isZero else {
      return imageView.bounds
    }

    let viewSize = imageView.bounds.size
    let aspectWidth = viewSize.width / imageSize.width
    let aspectHeight = viewSize.height / imageSize.height
    let aspectRatio = min(aspectWidth, aspectHeight)

    let scaledSize = CGSize(
      width: imageSize.width * aspectRatio,
      height: imageSize.height * aspectRatio
    )

    return CGRect(
      x: (viewSize.width - scaledSize.width) / 2,
      y: (viewSize.height - scaledSize.height) / 2,
      width: scaledSize.width,
      height: scaledSize.height
    )
  }

  private func calculateAspectFillFrame(for image: UIImage, in imageView: UIImageView) -> CGRect {
    let imageSize = image.size
    guard !imageSize.width.isZero, !imageSize.height.isZero else {
      return imageView.bounds
    }

    let viewSize = imageView.bounds.size
    let aspectWidth = viewSize.width / imageSize.width
    let aspectHeight = viewSize.height / imageSize.height
    let aspectRatio = max(aspectWidth, aspectHeight)

    let scaledSize = CGSize(
      width: imageSize.width * aspectRatio,
      height: imageSize.height * aspectRatio
    )

    return CGRect(
      x: (viewSize.width - scaledSize.width) / 2,
      y: (viewSize.height - scaledSize.height) / 2,
      width: scaledSize.width,
      height: scaledSize.height
    )
  }

  // MARK: - Visibility Calculations

  /// The part of the content inside the safe area and below the navigation bar
  private func calculateVisibleRect(contentFrameInWindow: CGRect, window: UIWindow) -> CGRect {
    var visibleFrame = window.bounds.inset(by: window.safeAreaInsets)

    if let navBar = findNavigationBar(), !navBar.isHidden, navBar.alpha > 0 {
      let navBarFrame = navBar.convert(navBar.bounds, to: window)

      if navBar.isTranslucent {
        visibleFrame = CGRect(
          x: 0,
          y: navBarFrame.maxY,
          width: window.bounds.width,
          height: window.bounds.height - navBarFrame.maxY
        )
      } else {
        visibleFrame = visibleFrame.intersection(
          CGRect(
            x: 0,
            y: navBarFrame.maxY,
            width: window.bounds.width,
            height: window.bounds.height - navBarFrame.maxY
          )
        )
      }
    }

    return contentFrameInWindow.intersection(visibleFrame)
  }

  private func calculateVisibilityPercentage(contentFrame: CGRect, visibleRect: CGRect) -> CGFloat {
    return contentFrame.area > 0 ? (visibleRect.area / contentFrame.area) * 100 : 0
  }

  /// Removes the parts of the visible rectangle that other views are covering
  private func subtractingObscuringElements(from visibleRect: CGRect) -> CGRect {
    var remaining = visibleRect
    var view: UIView = self

    // Anything drawn on top of the ad, at any level up to the window
    while let superview = view.superview {
      let index = superview.subviews.firstIndex(of: view) ?? 0

      for sibling in superview.subviews[(index + 1)...] {
        remaining = sibling.subtractingPaintedArea(from: remaining, in: window)

        guard !remaining.isNull else {
          return .null
        }
      }

      view = superview
    }

    if let rootViewController = window?.rootViewController {
      remaining = subtractingSystemUI(from: remaining, viewController: rootViewController)
    }

    return remaining
  }

  /// Removes the area this view paints over
  ///
  /// - Note: A view that only groups others paints nothing itself, so its subviews are the
  ///   ones that can obscure the ad.
  private func subtractingPaintedArea(from rect: CGRect, in window: UIWindow?) -> CGRect {
    guard !isHidden, alpha > 0, !RevJetSDK.isFriendlyObstruction(self) else { return rect }

    let frameInWindow = convert(bounds, to: window)
    guard frameInWindow.intersects(rect) else { return rect }

    guard !paintsOverContent else { return rect.subtracting(frameInWindow) }

    var remaining = rect
    for subview in subviews {
      remaining = subview.subtractingPaintedArea(from: remaining, in: window)

      guard !remaining.isNull else { return .null }
    }

    return remaining
  }

  /// Whether the view draws over what is behind it
  private var paintsOverContent: Bool {
    if let backgroundColor, backgroundColor.cgColor.alpha > 0 { return true }
    if layer.contents != nil { return true }
    if self is UIVisualEffectView { return true }
    if let imageView = self as? UIImageView { return imageView.image != nil }
    if let label = self as? UILabel { return !(label.text ?? "").isEmpty }

    return false
  }

  /// Counts only the image, not the empty space an aspect fit leaves around it
  private func adjustForAspectFit(
    contentFrame: CGRect,
    contentFrameInWindow: CGRect,
    visibleRect: CGRect,
    visibility: CGFloat
  ) -> (CGFloat, CGRect) {
    let imageFrameInWindow = convert(contentFrame, to: window)
    let adjustedVisibleRect = visibleRect.intersection(imageFrameInWindow)

    guard !adjustedVisibleRect.isNull else {
      return (0, .null)
    }

    let adjustedVisibility = calculateVisibilityPercentage(
      contentFrame: contentFrame,
      visibleRect: adjustedVisibleRect
    )

    return (adjustedVisibility, adjustedVisibleRect)
  }

  // MARK: - Helper Methods

  private func findNavigationBar() -> UINavigationBar? {
    var responder: UIResponder? = self
    while responder != nil {
      if let navController = (responder as? UIViewController)?.navigationController {
        return navController.navigationBar
      }
      responder = responder?.next
    }
    return nil
  }

  /// Removes the parts of the rectangle that system UI components are covering
  private func subtractingSystemUI(from rect: CGRect, viewController: UIViewController) -> CGRect {
    var remaining = rect

    if let tabBarController = viewController as? UITabBarController, !tabBarController.tabBar.isHidden {
      remaining = remaining.subtracting(
        tabBarController.view.convert(tabBarController.tabBar.frame, to: window)
      )
    }

    for child in viewController.children {
      guard !remaining.isNull else {
        return .null
      }

      remaining = subtractingSystemUI(from: remaining, viewController: child)
    }

    return remaining
  }

  private func finalizeExposureData(visibility: CGFloat, visibleRect: CGRect) -> ExposureData {
    // Rounding, or a scaled view, can take it past either end
    let clampedVisibility = max(0, min(100, visibility))
    // MRAID measures the rectangle from the view's own corner
    let finalVisibleRect =
      visibleRect.isNull || clampedVisibility <= 0 ? nil : convert(visibleRect, from: window)

    return ExposureData(
      exposedPercentage: clampedVisibility,
      visibleRectangle: finalVisibleRect
    )
  }
}
