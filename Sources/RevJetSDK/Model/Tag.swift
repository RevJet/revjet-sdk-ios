import Combine
import SwiftUI
//
//  Tag.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 20.03.2025.
//
import UIKit
import WebKit

final public class Tag: NSObject, ObservableObject {
  // MARK: - Published Properties

  /// Indicates whether the tag has finished loading its content.
  @Published public var isLoaded = false

  /// Indicates whether the tag is currently in the process of loading its content.
  @Published public var isLoading = false

  /// Indicates whether the tag was closed by the user.
  @Published public var isClosedByUser = false

  /// Indicates preferred height of the tag from javascript side
  @Published public var responsiveHeight: CGFloat?

  // MARK: - Public Properties

  /// The type of the tag (native or web-based).
  public let type: TagType

  /// A unique identifier for the tag.
  public let tag: String

  /// A key associated with the tag, typically used for configuration or identification.
  public let key: String

  /// An optional placement identifier, used to specify where the tag should be displayed.
  public let plcId: String?

  /// Determines if the tag should attempt to automatically adjust its height
  public let updateDynamicHeight: Bool

  /// Enables SDK debug mode to prevent test runs from affecting production statistics.
  /// Only use during development/testing.
  public let debugMode: DebugMode?

  /// An option to enable scrolling in web-based ads.
  /// Applied only to web-based tags.
  public let isScrollEnabled: Bool

  /// A list of options that configure the tag's behavior.
  public let options: [Option]

  /// Custom parameters that can be passed to the tag for additional configuration.
  public let customParameters: [String: String]

  // MARK: - Event Handlers

  /// A closure that is called before the tag begins loading its content.
  package var onBeforeLoad: (() -> Void)?

  /// A closure that is called when the tag has successfully loaded its content.
  package var onLoad: (() -> Void)?

  /// A closure that is called when the tag is clicked, providing the associated URL.
  package var onClick: ((URL) -> Void)?

  /// A closure that is called when a tracking event occurs, providing event data.
  package var onTrackingEvent: (([String: Any]) -> Void)?

  /// A closure that is called when an error occurs during the tag's lifecycle.
  package var onError: ((Error) -> Void)?

  /// A closure that is called when the tag is closed, either by the user or programmatically.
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

  /// A set of cancellables used to manage Combine subscriptions.
  private var cancellables = Set<AnyCancellable>()

  /// The underlying model that implements the `TagProtocol` and handles the tag's behavior.
  package let model: any TagProtocol

  // MARK: - Initializer

  /// Initializes a new tag instance.
  ///
  /// - Parameters:
  ///   - type: The tag type (.native or .webBased)
  ///   - tag: Unique identifier of the tag
  ///   - key: Associated key
  ///   - plcId: Optional placement identifier
  ///   - isScrollEnabled: Option to enable scrolling in web-based ads. Defaults to `false`.
  ///   - updateDynamicHeight: Determines if the tag should attempt to automatically adjust its height
  ///   - reloadsOnReachable: Determines if the tag should reload once the network is available again
  ///   - debugMode: Optional debug flag to exclude test runs from analytics
  ///   - options: Configuration options
  ///   - customParameters: Additional custom parameters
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
        .receive(on: DispatchQueue.main)
        .sink { [weak self] newValue in
          self?[keyPath: keyPath] = newValue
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

  /// Reloads the tag's content.
  public func reload() {
    model.reload()
  }

  /// Preloads the tag's content, optionally specifying closures to be called before and after loading.
  ///
  /// - Parameters:
  ///   - onBeforeLoad: A closure to be called before the tag begins loading.
  ///   - onLoad: A closure to be called after the tag has successfully loaded.
  /// - Returns: The tag instance for method chaining.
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

  /// Opens landing page, optionally with destination URL
  /// - Parameter url: URL to append as 'lp' parameter (optional)
  public func goToLP(_ url: String? = nil) {
    (model as? NativeTag)?.goToLP(url)
  }

  /// Tracks event by tag and opens landing page
  /// - Parameter eventTag: Event ID to track as 'prm_tag'
  public func goToLPEvent(_ eventTag: String) {
    (model as? NativeTag)?.goToLPEvent(eventTag)
  }

  /// Tracks event by name and opens landing page
  /// - Parameter eventName: Event name to track as 'prm_name'
  public func goToLPEventByName(_ eventName: String) {
    (model as? NativeTag)?.goToLPEventByName(eventName)
  }

}
