//
//  Tag.swift
//  RevJetSDK
//

import Combine
import SwiftUI
import UIKit
import WebKit

/// An ad placement: what to request, and what happens as the ad loads and is used.
///
/// Show it with a `RevJetTagView`, or `RevJetTag` in SwiftUI.
final public class Tag: NSObject, ObservableObject {
  // MARK: - Published Properties

  /// Whether an ad has loaded
  @Published public var isLoaded = false

  /// Whether an ad is on its way
  @Published public var isLoading = false

  /// Whether the user closed the ad
  @Published public var isClosedByUser = false

  /// The height the creative asked for, when `updateDynamicHeight` is set
  @Published public var responsiveHeight: CGFloat?

  // MARK: - Public Properties

  public let type: TagType

  /// The tag's identifier, such as `tag390451`
  public let tag: String

  public let key: String

  /// The placement the ad is shown in
  public let plcId: String?

  /// Whether the tag follows the height the creative asks for
  public let updateDynamicHeight: Bool

  /// Keeps test runs out of production statistics, for development only
  public let debugMode: DebugMode?

  /// Whether a web-based ad scrolls within its view
  public let isScrollEnabled: Bool

  public let options: [Option]

  /// Passed on to the ad server as they are
  public let customParameters: [String: String]

  // MARK: - Event Handlers

  package var onBeforeLoad: (() -> Void)?

  package var onLoad: (() -> Void)?

  /// Called with where the click leads, for the application to open
  package var onClick: ((URL) -> Void)?

  package var onTrackingEvent: (([String: Any]) -> Void)?

  package var onError: ((Error) -> Void)?

  package var onClose: (() -> Void)?

  /// Event handlers of the presenting view, invoked after the handlers above
  package var viewHandlers = ViewHandlers()

  /// Event handlers installed by a `RevJetTagView`, kept apart from the app's own handlers
  /// so that neither can overwrite the other.
  package struct ViewHandlers {
    package var onBeforeLoad: (() -> Void)?
    package var onLoad: (() -> Void)?
    package var onClick: ((URL) -> Void)?
    package var onTrackingEvent: (([String: Any]) -> Void)?
    package var onError: ((Error) -> Void)?
    package var onClose: (() -> Void)?

    package init() {}
  }

  // MARK: - Private Properties

  private var cancellables = Set<AnyCancellable>()

  package let model: any TagProtocol

  // MARK: - Initializer

  /// - Parameters:
  ///   - isScrollEnabled: Whether a web-based ad scrolls within its view.
  ///   - updateDynamicHeight: Whether the tag follows the height the creative asks for.
  ///   - reloadsOnReachable: Whether a tag that has no ad loads again once the network is back.
  ///   - debugMode: Keeps test runs out of production statistics.
  public init(
    type: TagType,
    tag: String,
    key: String,
    plcId: String? = nil,
    isScrollEnabled: Bool = false,
    updateDynamicHeight: Bool = false,
    reloadsOnReachable: Bool = false,
    debugMode: DebugMode? = nil,
    options: [Option] = [],
    customParameters: [String: String] = [:]
  ) {
    self.type = type
    self.tag = tag
    self.key = key
    self.plcId = plcId
    self.isScrollEnabled = isScrollEnabled
    self.updateDynamicHeight = updateDynamicHeight
    self.debugMode = debugMode
    self.options = options
    self.customParameters = customParameters

    switch type {
    case .native:
      self.model = NativeTag(
        type: type,
        tag: tag,
        key: key,
        plcId: plcId,
        debugMode: debugMode,
        updateDynamicHeight: updateDynamicHeight,
        reloadsOnReachable: reloadsOnReachable,
        options: options,
        customParameters: customParameters
      )
    case .webBased:
      self.model = WebBasedTag(
        type: type,
        tag: tag,
        key: key,
        plcId: plcId,
        isScrollEnabled: isScrollEnabled,
        updateDynamicHeight: updateDynamicHeight,
        reloadsOnReachable: reloadsOnReachable,
        debugMode: debugMode,
        options: options,
        customParameters: customParameters
      )
    }

    super.init()
    bindModelEvents()
  }

  private func bindModelEvents() {
    func bind<T>(_ keyPath: WritableKeyPath<Tag, T>, to publisher: Published<T>.Publisher) {
      publisher
        .sink { [weak self] newValue in
          // At once on the main thread, where the models publish, so that the tag's state has
          // settled by the time its handlers are called
          if Thread.isMainThread {
            self?[keyPath: keyPath] = newValue
          } else {
            DispatchQueue.main.async { self?[keyPath: keyPath] = newValue }
          }
        }
        .store(in: &cancellables)
    }

    if let nativeTag = model as? NativeTag {
      bind(\.isLoading, to: nativeTag.$isLoading)
      bind(\.isLoaded, to: nativeTag.$isLoaded)
      bind(\.isClosedByUser, to: nativeTag.$isClosedByUser)
    } else if let webBasedTag = model as? WebBasedTag {
      bind(\.isLoading, to: webBasedTag.$isLoading)
      bind(\.isLoaded, to: webBasedTag.$isLoaded)
      bind(\.isClosedByUser, to: webBasedTag.$isClosedByUser)
      bind(\.responsiveHeight, to: webBasedTag.$responsiveHeight)
    }

    model.onBeforeLoad = { [weak self] in
      self?.onBeforeLoad?()
      self?.viewHandlers.onBeforeLoad?()
    }

    model.onLoad = { [weak self] in
      self?.onLoad?()
      self?.viewHandlers.onLoad?()
    }

    model.onClick = { [weak self] url in
      self?.onClick?(url)
      self?.viewHandlers.onClick?(url)
    }

    model.onTrackingEvent = { [weak self] event in
      self?.onTrackingEvent?(event)
      self?.viewHandlers.onTrackingEvent?(event)
    }

    model.onError = { [weak self] error in
      self?.onError?(error)
      self?.viewHandlers.onError?(error)
    }

    model.onClose = { [weak self] in
      self?.onClose?()
      self?.viewHandlers.onClose?()
    }
  }

  public func reload() {
    model.reload()
  }

  /// Loads the ad ahead of showing it.
  ///
  /// The handlers passed stay in place for later loads.
  @discardableResult
  public func preload(
    onBeforeLoad: (() -> Void)? = nil,
    onLoad: (() -> Void)? = nil
  ) -> Self {
    if let onBeforeLoad { self.onBeforeLoad = onBeforeLoad }
    if let onLoad { self.onLoad = onLoad }

    model.preload()
    return self
  }

  /// Opens the landing page of a native ad, delivering the resolved URL to `onClick`.
  ///
  /// - Parameter url: A destination overriding the ad's own.
  public func goToLP(_ url: String? = nil) {
    (model as? NativeTag)?.goToLP(url)
  }

  /// Tracks an event by its identifier, and opens the landing page of a native ad.
  public func goToLPEvent(_ eventTag: String) {
    (model as? NativeTag)?.goToLPEvent(eventTag)
  }

  /// Tracks an event by its name, and opens the landing page of a native ad.
  public func goToLPEventByName(_ eventName: String) {
    (model as? NativeTag)?.goToLPEventByName(eventName)
  }

}
