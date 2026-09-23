//
//  RevJetTagView+MountAdView.swift
//  RevJetSDK
//

import UIKit

extension RevJetTagView {

  // MARK: - Public Interface

  /// Where the ad view is placed in its superview
  public enum ConstraintPreset {
    case fillSuperview(padding: UIEdgeInsets = .zero)

    /// Along the top edge, as tall as the creative asks for with `updateDynamicHeight`
    case top(padding: UIEdgeInsets = .zero)

    /// Along the bottom edge, as tall as the creative asks for with `updateDynamicHeight`
    case bottom(padding: UIEdgeInsets = .zero)

    /// Constraints of your own, activated once the view is in the superview
    ///
    /// - Note: The view does not follow the height the creative asks for.
    case custom([NSLayoutConstraint])
  }

  /// Adds the ad view to the superview, placed by the preset.
  ///
  /// - Note: Only `.top` and `.bottom` follow the height the creative asks for.
  public func mountAdView(
    in superview: UIView,
    preset: ConstraintPreset
  ) {
    prepareForAutoLayout(in: superview)

    switch preset {
    case .custom(let constraints):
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

  private struct DynamicConstraints {
    /// The edge away from the anchored one: bottom for `.top`, top for `.bottom`
    var flexibleConstraint: NSLayoutConstraint
    var heightConstraint: NSLayoutConstraint
  }

  // MARK: - Constraint Setup

  private func prepareForAutoLayout(in superview: UIView) {
    superview.addSubview(self)
    translatesAutoresizingMaskIntoConstraints = false
  }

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

  // MARK: - Preset Configurations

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

  private func setupDynamicHeight(using constraints: DynamicConstraints) {
    guard tagModel.updateDynamicHeight else { return }

    configureInitialHeightConstraint(constraints.heightConstraint)
    observeHeightChanges(using: constraints)
  }

  private func configureInitialHeightConstraint(_ constraint: NSLayoutConstraint) {
    constraint.priority = .defaultLow
    constraint.isActive = false
  }

  private func observeHeightChanges(using constraints: DynamicConstraints) {
    tagModel.$responsiveHeight
      .compactMap { $0 }
      .receive(on: DispatchQueue.main)
      .sink { [weak self] height in

        self?.handleHeightChange(height, using: constraints)
      }
      .store(in: &cancellables)
  }

  /// A height of zero leaves the view to its content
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

  private func activateFlexibleConstraints(using constraints: DynamicConstraints) {
    constraints.flexibleConstraint.priority = .defaultHigh
    constraints.flexibleConstraint.isActive = true
    constraints.heightConstraint.isActive = false
  }
}
