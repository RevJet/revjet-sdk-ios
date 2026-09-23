//
//  RevJetTag.swift
//  RevJetSDK
//

@_exported import RevJetSDK
import SwiftUI

/// Shows a tag's ad in SwiftUI.
///
/// Its handlers are called alongside those set on the `Tag`, and only while the view is on screen.
/// The view takes the height the creative asks for, when the tag has `updateDynamicHeight`.
public struct RevJetTag: View {
  // MARK: - Properties

  @ObservedObject public var model: Tag

  private let representable: RevJetTagRepresentable

  // MARK: - Initializer

  /// - Parameters:
  ///   - onClick: Called with where the click leads, for the application to open.
  ///   - onClose: Called when the creative closes the ad.
  ///   - onError: Called when the ad fails to load, or a click cannot be followed.
  public init(
    tag: Tag,
    onBeforeLoad: (() -> Void)? = nil,
    onLoad: (() -> Void)? = nil,
    onClick: @escaping (URL) -> Void,
    onClose: (() -> Void)? = nil,
    onTrackingEvent: (([String: Any]) -> Void)? = nil,
    onError: ((Error) -> Void)? = nil
  ) {
    self.model = tag
    self.representable = RevJetTagRepresentable(
      tag: tag,
      onBeforeLoad: onBeforeLoad,
      onLoad: onLoad,
      onClick: onClick,
      onClose: onClose,
      onTrackingEvent: onTrackingEvent,
      onError: onError
    )
  }

  // MARK: - View Body

  public var body: some View {
    representable
      .modifier(DefaultSizeModifier(model: model))
  }
}

// MARK: - UIViewRepresentable Implementation

/// Its handlers are the screen's: they reach the view as its delegate, alongside those the
/// application set on the `Tag` itself, and stop being called once the view is gone.
private struct RevJetTagRepresentable: UIViewRepresentable {
  @ObservedObject var model: Tag

  private let handlers: Handlers

  init(
    tag: Tag,
    onBeforeLoad: (() -> Void)? = nil,
    onLoad: (() -> Void)? = nil,
    onClick: @escaping (URL) -> Void,
    onClose: (() -> Void)? = nil,
    onTrackingEvent: (([String: Any]) -> Void)? = nil,
    onError: ((Error) -> Void)? = nil
  ) {
    self.model = tag
    self.handlers = Handlers(
      beforeLoad: onBeforeLoad,
      load: onLoad,
      click: onClick,
      close: onClose,
      trackingEvent: onTrackingEvent,
      error: onError
    )
  }

  /// Created before the view, so that a load the view starts as it is created already sees them.
  func makeCoordinator() -> Coordinator {
    Coordinator(handlers: handlers)
  }

  func makeUIView(context: Context) -> RevJetTagView {
    RevJetTagView(tag: model, delegate: context.coordinator)
  }

  func updateUIView(_ uiView: RevJetTagView, context: Context) {
    context.coordinator.handlers = handlers
  }

  /// The tag can outlive the screen, so nothing may reach the screen's handlers once it is gone.
  static func dismantleUIView(_ uiView: RevJetTagView, coordinator: Coordinator) {
    coordinator.handlers = nil
    uiView.delegate = nil
  }

  struct Handlers {
    let beforeLoad: (() -> Void)?
    let load: (() -> Void)?
    let click: (URL) -> Void
    let close: (() -> Void)?
    let trackingEvent: (([String: Any]) -> Void)?
    let error: ((Error) -> Void)?
  }

  final class Coordinator: NSObject, RevJetTagViewDelegate {
    var handlers: Handlers?

    init(handlers: Handlers) {
      self.handlers = handlers
    }

    func revJetTagView(_ view: RevJetTagView, onClick url: URL, for tag: Tag) {
      handlers?.click(url)
    }

    func revJetTagView(_ view: RevJetTagView, onBeforeLoad tag: Tag) {
      handlers?.beforeLoad?()
    }

    func revJetTagView(_ view: RevJetTagView, onLoad tag: Tag) {
      handlers?.load?()
    }

    func revJetTagView(_ view: RevJetTagView, onError error: Error, for tag: Tag) {
      handlers?.error?(error)
    }

    func revJetTagView(_ view: RevJetTagView, onClose tag: Tag) {
      handlers?.close?()
    }

    func revJetTagView(_ view: RevJetTagView, onTrackingEvent: [String: Any], for tag: Tag) {
      handlers?.trackingEvent?(onTrackingEvent)
    }
  }
}

// MARK: - Size Modifier

private struct DefaultSizeModifier: ViewModifier {
  @ObservedObject var model: Tag

  func body(content: Content) -> some View {
    content
      .frame(height: model.responsiveHeight)
  }
}
