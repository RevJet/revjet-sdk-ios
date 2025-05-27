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

    // Calculate base visibility before checking for obstructions
    var visibilityPercentage = calculateVisibilityPercentage(
      contentFrame: contentFrame,
      visibleRect: visibleRect
    )

    // Further refine visibility by checking for overlapping views
    visibilityPercentage = adjustForObscuringElements(
      contentFrame: contentFrame,
      contentFrameInWindow: contentFrameInWindow,
      currentVisibleRect: &visibleRect,
      currentVisibility: visibilityPercentage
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
    let contentArea = contentFrame.width * contentFrame.height
    let visibleArea = visibleRect.width * visibleRect.height
    // Calculate percentage of visible area relative to total content area
    return contentArea > 0 ? (visibleArea / contentArea) * 100 : 0
  }

  /// Adjusts visibility for views that might be overlapping this one
  private func adjustForObscuringElements(
    contentFrame: CGRect,
    contentFrameInWindow: CGRect,
    currentVisibleRect: inout CGRect,
    currentVisibility: CGFloat
  ) -> CGFloat {
    var visibility = currentVisibility
    let contentArea = contentFrame.width * contentFrame.height

    // Check all sibling views that might be on top of this one
    for sibling in getObscuringSiblings() {
      let siblingFrame = sibling.convert(sibling.bounds, to: window)
      let overlap = currentVisibleRect.intersection(siblingFrame)

      guard !overlap.isNull else { continue }

      // Reduce visibility based on overlap area
      let overlapArea = overlap.width * overlap.height
      visibility -= (overlapArea / contentArea) * 100
      // Subtract the overlapping area from visible rect
      currentVisibleRect = currentVisibleRect.subtracting(overlap)

      guard !currentVisibleRect.isNull else {
        return 0  // Fully obscured
      }
    }

    // Check for system UI elements like tab bars
    if let rootVC = window?.rootViewController {
      let systemAdjusted = adjustForSystemUI(
        viewFrame: contentFrameInWindow,
        visibleRect: currentVisibleRect,
        visibility: visibility,
        viewController: rootVC
      )
      visibility = systemAdjusted.exposedPercentage
      currentVisibleRect = systemAdjusted.visibleRectangle ?? .null
    }

    return max(0, visibility)  // Clamp to 0% minimum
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
    let contentArea = contentFrame.width * contentFrame.height
    let visibleImageArea = adjustedVisibleRect.width * adjustedVisibleRect.height
    let adjustedVisibility = contentArea > 0 ? (visibleImageArea / contentArea) * 100 : 0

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

  /// Gets all sibling views that could potentially obscure this view
  /// (views that come after this one in the subviews array and are visible)
  private func getObscuringSiblings() -> [UIView] {
    guard let superview = superview else { return [] }
    // Get index of this view in superview's subviews
    let index = superview.subviews.firstIndex(of: self) ?? 0
    // Return all subsequent views that are visible and interactive
    return Array(superview.subviews[(index + 1)...])
      .filter { !$0.isHidden && $0.alpha > 0 && $0.isUserInteractionEnabled }
  }

  /// Adjusts visibility for system UI components (nav bars, tab bars, etc.)
  private func adjustForSystemUI(
    viewFrame: CGRect,
    visibleRect: CGRect,
    visibility: CGFloat,
    viewController: UIViewController
  ) -> ExposureData {
    var visibility = visibility
    var visibleRect = visibleRect

    // Check for tab bars
    if let tabBarVC = viewController as? UITabBarController, !tabBarVC.tabBar.isHidden {
      adjustForObscuringFrame(
        tabBarVC.view.convert(tabBarVC.tabBar.frame, to: window),
        viewFrame: viewFrame,
        visibility: &visibility,
        visibleRect: &visibleRect
      )
    }

    // Recursively check child view controllers
    for child in viewController.children {
      let result = adjustForSystemUI(
        viewFrame: viewFrame,
        visibleRect: visibleRect,
        visibility: visibility,
        viewController: child
      )
      visibility = result.exposedPercentage
      visibleRect = result.visibleRectangle ?? .null
    }

    return ExposureData(
      exposedPercentage: visibility,
      visibleRectangle: visibleRect.isNull ? nil : visibleRect
    )
  }

  /// Helper to adjust visibility for a single obscuring frame
  private func adjustForObscuringFrame(
    _ frame: CGRect,
    viewFrame: CGRect,
    visibility: inout CGFloat,
    visibleRect: inout CGRect
  ) {
    let overlap = visibleRect.intersection(frame)
    guard !overlap.isNull else { return }

    // Reduce visibility based on overlap percentage
    let viewArea = viewFrame.width * viewFrame.height
    let overlapArea = overlap.width * overlap.height
    visibility -= (overlapArea / viewArea) * 100
    // Subtract overlapping area from visible rect
    visibleRect = visibleRect.subtracting(overlap)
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
