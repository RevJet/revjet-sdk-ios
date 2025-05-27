//
//  RevJetTagView+MountAdView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 09.04.2025.
//

import UIKit

extension RevJetTagView {

  // MARK: - Public Interface

  /// Defines the layout constraint options for positioning the ad view
  public enum ConstraintPreset {
    /// Fills the entire superview with optional padding
    /// - Parameter padding: Insets from superview edges (default: .zero)
    case fillSuperview(padding: UIEdgeInsets = .zero)

    /// Anchors to the top of superview with optional padding
    /// - Parameter padding: Insets from superview edges (default: .zero)
    case top(padding: UIEdgeInsets = .zero)

    /// Anchors to the bottom of superview with optional padding
    /// - Parameter padding: Insets from superview edges (default: .zero)
    case bottom(padding: UIEdgeInsets = .zero)

    /// Custom constraints provided by the developer
    /// - Note: Dynamic height is not supported with custom constraints
    /// - Parameter constraints: Array of NSLayoutConstraint to activate
    case custom([NSLayoutConstraint])
  }

  /// Mounts the ad view in the specified superview using the given layout preset
  /// - Parameters:
  ///   - superview: The parent view to contain this ad view
  ///   - preset: The layout configuration to apply
  /// - Note: For dynamic height ads, use .top or .bottom presets
  public func mountAdView(
    in superview: UIView,
    preset: ConstraintPreset
  ) {
    prepareForAutoLayout(in: superview)

    switch preset {
    case .custom(let constraints):
      // Directly activate user-provided constraints
      NSLayoutConstraint.activate(constraints)

    case .fillSuperview(let padding):
      activateCommonConstraints(
        in: superview,
        padding: padding
      )
      activateFillSuperviewConstraints(
        padding: padding,
        superview: superview
      )

    case .top(let padding):
      activateCommonConstraints(
        in: superview,
        padding: padding
      )
      let dynamicConstraints = setupTopConstraints(
        padding: padding,
        superview: superview
      )
      setupDynamicHeight(using: dynamicConstraints)

    case .bottom(let padding):
      activateCommonConstraints(
        in: superview,
        padding: padding
      )
      let dynamicConstraints = setupBottomConstraints(
        padding: padding,
        superview: superview
      )
      setupDynamicHeight(using: dynamicConstraints)
    }
  }

  // MARK: - Private Implementation

  /// Stores constraints needed for dynamic height adjustment
  private struct DynamicConstraints {
    /// The flexible constraint (bottom for .top, top for .bottom preset)
    var flexibleConstraint: NSLayoutConstraint
    /// The height constraint that gets adjusted dynamically
    var heightConstraint: NSLayoutConstraint
  }

  // MARK: - Constraint Setup

  /// Prepares the view for Auto Layout
  private func prepareForAutoLayout(in superview: UIView) {
    superview.addSubview(self)
    translatesAutoresizingMaskIntoConstraints = false
  }

  /// Activates common leading/trailing constraints with padding
  private func activateCommonConstraints(in superview: UIView, padding: UIEdgeInsets) {
    NSLayoutConstraint.activate(
      [
        leadingAnchor.constraint(
          equalTo: superview.leadingAnchor,
          constant: padding.left
        ),
        trailingAnchor.constraint(
          equalTo: superview.trailingAnchor,
          constant: -padding.right
        ),
      ]
    )
  }

  /// Activates constraints specific to each preset
  private func activatePresetSpecificConstraints(
    _ preset: ConstraintPreset,
    in superview: UIView
  ) {
    switch preset {
    case .fillSuperview(let padding):
      activateCommonConstraints(
        in: superview,
        padding: padding
      )
      activateFillSuperviewConstraints(
        padding: padding,
        superview: superview
      )

    case .top(let padding):
      activateCommonConstraints(
        in: superview,
        padding: padding
      )
      let dynamicConstraints = setupTopConstraints(
        padding: padding,
        superview: superview
      )
      setupDynamicHeight(using: dynamicConstraints)

    case .bottom(let padding):
      activateCommonConstraints(in: superview, padding: padding)
      let dynamicConstraints = setupBottomConstraints(
        padding: padding,
        superview: superview
      )
      setupDynamicHeight(using: dynamicConstraints)

    case .custom:
      break  // Handled in mountAdView
    }
  }

  // MARK: - Preset Configurations

  /// Sets up fillSuperview constraints
  private func activateFillSuperviewConstraints(
    padding: UIEdgeInsets,
    superview: UIView
  ) {
    NSLayoutConstraint.activate(
      [
        topAnchor.constraint(
          equalTo: superview.topAnchor,
          constant: padding.top
        ),
        bottomAnchor.constraint(
          equalTo: superview.bottomAnchor,
          constant: -padding.bottom
        ),
      ]
    )
  }

  /// Sets up top-anchored constraints
  private func setupTopConstraints(
    padding: UIEdgeInsets,
    superview: UIView
  ) -> DynamicConstraints {
    let bottomConstraint = bottomAnchor.constraint(
      lessThanOrEqualTo: superview.bottomAnchor,
      constant: -padding.bottom
    )
    bottomConstraint.priority = .defaultHigh

    NSLayoutConstraint.activate(
      [
        topAnchor.constraint(
          equalTo: superview.topAnchor,
          constant: padding.top
        ),
        bottomConstraint,
      ]
    )

    return DynamicConstraints(
      flexibleConstraint: bottomConstraint,
      heightConstraint: heightAnchor.constraint(equalToConstant: 0)
    )
  }

  /// Sets up bottom-anchored constraints
  private func setupBottomConstraints(
    padding: UIEdgeInsets,
    superview: UIView
  ) -> DynamicConstraints {
    let topConstraint = topAnchor.constraint(
      greaterThanOrEqualTo: superview.topAnchor,
      constant: padding.top
    )
    topConstraint.priority = .defaultHigh

    NSLayoutConstraint.activate(
      [
        bottomAnchor.constraint(
          equalTo: superview.bottomAnchor,
          constant: -padding.bottom
        ),
        topConstraint,
      ]
    )

    return DynamicConstraints(
      flexibleConstraint: topConstraint,
      heightConstraint: heightAnchor.constraint(equalToConstant: 0)
    )
  }

  // MARK: - Dynamic Height Handling

  /// Configures dynamic height observation
  private func setupDynamicHeight(using constraints: DynamicConstraints) {
    guard tagModel.updateDynamicHeight else { return }

    configureInitialHeightConstraint(constraints.heightConstraint)
    observeHeightChanges(using: constraints)
  }

  /// Sets up the initial state of the height constraint
  private func configureInitialHeightConstraint(_ constraint: NSLayoutConstraint) {
    constraint.priority = .defaultLow
    constraint.isActive = false
  }

  /// Observes height changes from the tag model
  private func observeHeightChanges(using constraints: DynamicConstraints) {
    tagModel.$responsiveHeight
      .compactMap { $0 }
      .receive(on: DispatchQueue.main)
      .sink { [weak self] height in

        self?.handleHeightChange(height, using: constraints)
      }
      .store(in: &cancellables)
  }

  /// Handles height updates from the tag model
  private func handleHeightChange(
    _ height: CGFloat,
    using constraints: DynamicConstraints
  ) {
    if height > 0 {
      activateFixedHeight(height, using: constraints)
    } else {
      activateFlexibleConstraints(using: constraints)
    }
    superview?.layoutIfNeeded()
  }

  /// Activates fixed height mode
  private func activateFixedHeight(
    _ height: CGFloat,
    using constraints: DynamicConstraints
  ) {
    constraints.heightConstraint.constant = height
    constraints.heightConstraint.priority = .required
    constraints.heightConstraint.isActive = true

    constraints.flexibleConstraint.priority = .defaultLow
    constraints.flexibleConstraint.isActive = false
  }

  /// Activates flexible constraints mode
  private func activateFlexibleConstraints(using constraints: DynamicConstraints) {
    constraints.flexibleConstraint.priority = .defaultHigh
    constraints.flexibleConstraint.isActive = true
    constraints.heightConstraint.isActive = false
  }
}
