//
//  _UIView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 17.03.2025.
//

import UIKit

extension UIView {
  /// Calculates the visibility information of the view with special handling for image content
  /// - Returns: ExposureData containing:
  ///   - exposedPercentage: 0-100% of the content that's visible
  ///   - visibleRectangle: The actual visible portion in window coordinates (nil if not visible)
  ///
  /// This method:
  /// 1. Determines the actual content frame (handling UIImageView content modes)
  /// 2. Converts to window coordinates
  /// 3. Accounts for safe areas, navigation bars, and system UI
  /// 4. Adjusts for overlapping views
  /// 5. Returns precise visibility metrics
  func calculateExposure() -> ExposureData {
    // Early exit conditions - view must be visible in hierarchy
    guard !isHidden, alpha > 0, let window = window, superview != nil else {
      return .zero
    }

    // Content frame calculation handles three cases:
    // 1. UIImageView with aspect fit content
    // 2. UIImageView with aspect fill content
    // 3. Regular UIView (uses full bounds)
    let (contentFrame, isAspectFit) = calculateContentFrame()

    // Convert to window coordinates for accurate visibility calculation
    let contentFrameInWindow = convert(contentFrame, to: window)

    // Calculate visible area accounting for navigation bars and safe areas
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

    // Special handling for aspect fit to ensure we only count image area
    if isAspectFit {
      (visibilityPercentage, visibleRect) = adjustForAspectFit(
        contentFrame: contentFrame,
        contentFrameInWindow: contentFrameInWindow,
        visibleRect: visibleRect,
        visibility: visibilityPercentage
      )
    }

    // Final validation and return
    return finalizeExposureData(
      visibility: visibilityPercentage,
      visibleRect: visibleRect
    )
  }

  // MARK: - Content Frame Calculations

  /// Determines the effective frame of the view's content
  /// - Returns: Tuple containing:
  ///   - CGRect: The frame of the actual content
  ///   - Bool: True if content uses aspect fit (needs special handling)
  private func calculateContentFrame() -> (CGRect, Bool) {
    guard let imageView = self as? UIImageView, let image = imageView.image else {
      return (bounds, false)  // Regular view uses full bounds
    }

    // Handle different UIImageView content modes
    switch imageView.contentMode {
    case .scaleAspectFit:
      return (calculateAspectFitFrame(for: image, in: imageView), true)
    case .scaleAspectFill:
      return (calculateAspectFillFrame(for: image, in: imageView), false)
    default:
      return (bounds, false)
    }
  }

  /// Calculates the frame for an image displayed with aspect fit content mode
  /// (maintains aspect ratio while fitting entirely within the view)
  private func calculateAspectFitFrame(for image: UIImage, in imageView: UIImageView) -> CGRect {
    let imageSize = image.size
    guard !imageSize.width.isZero, !imageSize.height.isZero else {
      return imageView.bounds
    }

    let viewSize = imageView.bounds.size
    // Calculate aspect ratios for width and height
    let aspectWidth = viewSize.width / imageSize.width
    let aspectHeight = viewSize.height / imageSize.height
    // Use the smaller ratio to ensure entire image fits
    let aspectRatio = min(aspectWidth, aspectHeight)

    // Calculate scaled size maintaining aspect ratio
    let scaledSize = CGSize(
      width: imageSize.width * aspectRatio,
      height: imageSize.height * aspectRatio
    )

    // Center the image in the view
    return CGRect(
      x: (viewSize.width - scaledSize.width) / 2,
      y: (viewSize.height - scaledSize.height) / 2,
      width: scaledSize.width,
      height: scaledSize.height
    )
  }

  /// Calculates the frame for an image displayed with aspect fill content mode
  /// (maintains aspect ratio while filling the entire view, may crop)
  private func calculateAspectFillFrame(for image: UIImage, in imageView: UIImageView) -> CGRect {
    let imageSize = image.size
    guard !imageSize.width.isZero, !imageSize.height.isZero else {
      return imageView.bounds
    }

    let viewSize = imageView.bounds.size
    // Calculate aspect ratios for width and height
    let aspectWidth = viewSize.width / imageSize.width
    let aspectHeight = viewSize.height / imageSize.height
    // Use the larger ratio to ensure view is filled
    let aspectRatio = max(aspectWidth, aspectHeight)

    // Calculate scaled size maintaining aspect ratio
    let scaledSize = CGSize(
      width: imageSize.width * aspectRatio,
      height: imageSize.height * aspectRatio
    )

    // Center the image in the view
    return CGRect(
      x: (viewSize.width - scaledSize.width) / 2,
      y: (viewSize.height - scaledSize.height) / 2,
      width: scaledSize.width,
      height: scaledSize.height
    )
  }

  // MARK: - Visibility Calculations

  /// Calculates the visible rectangle accounting for safe areas and navigation bars
  private func calculateVisibleRect(contentFrameInWindow: CGRect, window: UIWindow) -> CGRect {
    // Start with window bounds adjusted for safe area insets
    var visibleFrame = window.bounds.inset(by: window.safeAreaInsets)

    // Adjust for navigation bar if present
    if let navBar = findNavigationBar(), !navBar.isHidden, navBar.alpha > 0 {
      let navBarFrame = navBar.convert(navBar.bounds, to: window)

      if navBar.isTranslucent {
        // For translucent nav bars, content can scroll underneath
        visibleFrame = CGRect(
          x: 0,
          y: navBarFrame.maxY,
          width: window.bounds.width,
          height: window.bounds.height - navBarFrame.maxY
        )
      } else {
        // For opaque nav bars, they fully obscure content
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

    // Return intersection of content frame with visible area
    return contentFrameInWindow.intersection(visibleFrame)
  }

  /// Calculates what percentage of the content is visible
  private func calculateVisibilityPercentage(contentFrame: CGRect, visibleRect: CGRect) -> CGFloat {
    // Calculate percentage of visible area relative to total content area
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
          return .null  // Fully obscured
        }
      }

      view = superview
    }

    // Check for system UI elements like tab bars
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

  /// Special adjustment for aspect fit content to only count visible image area
  private func adjustForAspectFit(
    contentFrame: CGRect,
    contentFrameInWindow: CGRect,
    visibleRect: CGRect,
    visibility: CGFloat
  ) -> (CGFloat, CGRect) {
    // Convert the image's actual frame (not the view's bounds) to window coordinates
    let imageFrameInWindow = convert(contentFrame, to: window)
    // Get intersection with visible rect
    let adjustedVisibleRect = visibleRect.intersection(imageFrameInWindow)

    guard !adjustedVisibleRect.isNull else {
      return (0, .null)
    }

    // Recalculate visibility based on image area rather than view area
    let adjustedVisibility = calculateVisibilityPercentage(
      contentFrame: contentFrame,
      visibleRect: adjustedVisibleRect
    )

    return (adjustedVisibility, adjustedVisibleRect)
  }

  // MARK: - Helper Methods

  /// Finds the nearest navigation bar in the view hierarchy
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

    // Check for tab bars
    if let tabBarController = viewController as? UITabBarController, !tabBarController.tabBar.isHidden {
      remaining = remaining.subtracting(
        tabBarController.view.convert(tabBarController.tabBar.frame, to: window)
      )
    }

    // Recursively check child view controllers
    for child in viewController.children {
      guard !remaining.isNull else {
        return .null
      }

      remaining = subtractingSystemUI(from: remaining, viewController: child)
    }

    return remaining
  }

  /// Final validation of exposure data before returning
  private func finalizeExposureData(visibility: CGFloat, visibleRect: CGRect) -> ExposureData {
    // Clamp to 0-100% to handle potential floating-point errors and over-subtraction
    let clampedVisibility = max(0, min(100, visibility))
    // Return nil rect if fully obscured or invalid
    let finalVisibleRect = visibleRect.isNull || clampedVisibility <= 0 ? nil : visibleRect

    return ExposureData(
      exposedPercentage: clampedVisibility,
      visibleRectangle: finalVisibleRect
    )
  }
}
