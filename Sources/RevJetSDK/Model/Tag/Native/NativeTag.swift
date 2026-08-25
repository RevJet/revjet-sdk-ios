//
//  NativeTag.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 20.03.2025.
//

import SwiftUI
import UIKit

/// A class representing a native tag in the RevJetSDK.
/// This class conforms to `TagProtocol` and is responsible for managing the lifecycle of a native ad tag,
/// including loading, tracking visibility, and handling user interactions.
final package class NativeTag: TagProtocol, TagEventful {
  // MARK: - Published Properties

  /// Indicates if the tag has finished loading
  @Published public var isLoaded = false

  /// Indicates if the tag is currently loading
  @Published public var isLoading = false

  /// Indicates if the tag was closed by user interaction
  @Published public var isClosedByUser = false

  /// Tag response from `adRequestURL`.
  @Published public var tagResponse: NativeTagResponse?

  // MARK: - Package Properties

  /// Type of the tag
  package let type: TagType

  /// Unique identifier for the tag
  package let tag: String

  /// Key for the tag
  package let key: String

  /// Placement identifier (optional)
  package let plcId: String?

  /// Debug mode setting (optional)
  package let debugMode: DebugMode?

  /// Determines if the tag should attempt to automatically adjust its height
  package let updateDynamicHeight: Bool

  /// Determines whether the tag should reload when the network becomes available
  package let reloadsOnReachable: Bool

  /// Additional options for the tag
  package let options: [Option]

  /// Custom parameters for the tag
  package let customParameters: [String: String]

  // MARK: - Private Properties
  private var viewableTimer: Timer?
  private var invisibilityTimer: Timer?
  private var lastExposureData: ExposureData?
  private var totalViewableTime: TimeInterval = 0
  private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
  private var firedEvents = Set<VisibilityEvent>()
  private var lastTapLocation: CGPoint?

  // MARK: - Event Handlers
  package var onBeforeLoad: (() -> Void)?
  package var onLoad: (() -> Void)?
  package var onClick: ((URL) -> Void)?
  package var onTrackingEvent: (([String: Any]) -> Void)?
  package var onError: ((Error) -> Void)?
  package var onClose: (() -> Void)?

  // MARK: - Lazy Properties

  package lazy var reachabilityManager = {
    ReachabilityManager()
  }()

  // MARK: - Constants
  private let plcIdQueryParam = "_plc_id"
  private let keyQueryParam = "adkey"
  private let debugQueryParam = "debug"
  private let sdkQueryParam = "_js_sdk"
  private let ifaQueryParam = "_js_ifa"
  private let appIdQueryParam = "_js_app_id"
  private let cxQueryParam = "_cx"
  private let cyQueryParam = "_cy"
  private let cwQueryParam = "_cw"
  private let chQueryParam = "_ch"
  private let defaultPathComponent = "/"
  private let timerInterval: TimeInterval = 0.5
  private let invisibilityTimerInterval: TimeInterval = 10
  private let maxViewableTime: TimeInterval = 30
  private let firstQuartileTime: TimeInterval = 7.5
  private let midpointTime: TimeInterval = 15
  private let thirdQuartileTime: TimeInterval = 22.5

  /// The domain used for ad requests, derived from the tag's options or a default value.
  package var domain: String {
    options.compactMap {
      if case let .customDomain(value) = $0 { value } else { nil }
    }.first ?? Constants.adsDomain
  }

  /// The URL used to request the ad content.
  package var adRequestURL: URL {
    get throws {
      var urlComponents = URLComponents()
      urlComponents.scheme = URLScheme.https
      urlComponents.host = domain
      urlComponents.path = defaultPathComponent + tag
      urlComponents.queryItems = queryItems

      guard let url = urlComponents.url else {
        throw RevJetError.invalidConfiguration
      }

      return url
    }
  }

  /// The query items used in the ad request URL.
  package var queryItems: [URLQueryItem] {
    var items = [
      URLQueryItem(name: plcIdQueryParam, value: plcId ?? ""),
      URLQueryItem(name: keyQueryParam, value: key),
    ]

    if let debugMode {
      items.append(URLQueryItem(name: debugQueryParam, value: debugMode.rawValue))
    }

    // The same identity the JavaScript tag reports through `MRAID_ENV`
    items.append(URLQueryItem(name: sdkQueryParam, value: RevJetSDK.name))
    items.append(URLQueryItem(name: appIdQueryParam, value: RevJetSDK.hostAppBundleID))

    let advertisingIdentifier = RevJetSDK.advertisingIdentifier
    if !advertisingIdentifier.isEmpty {
      items.append(URLQueryItem(name: ifaQueryParam, value: advertisingIdentifier))
    }

    let allOptions = options.filter({
      if case .customDomain = $0 { return false }

      return true
    })

    let allQueryItems = allOptions.flatMap { option in
      option.queryItem.map({
        URLQueryItem(name: $0.0, value: $0.1.stringValue)
      })
    }

    items.append(contentsOf: allQueryItems)
    items.append(
      contentsOf: customParameters.sorted(by: { $0.key < $1.key })
        .map({ URLQueryItem(name: $0.key, value: $0.value) })
    )

    return items
  }

  // MARK: - Initialization
  package init(
    type: TagType,
    tag: String,
    key: String,
    plcId: String? = nil,
    debugMode: DebugMode? = nil,
    updateDynamicHeight: Bool,
    reloadsOnReachable: Bool,
    options: [Option] = [],
    customParameters: [String: String] = [:]
  ) {
    self.type = type
    self.tag = tag
    self.key = key
    self.plcId = plcId
    self.debugMode = debugMode
    self.updateDynamicHeight = updateDynamicHeight
    self.reloadsOnReachable = reloadsOnReachable
    self.options = options
    self.customParameters = customParameters

    if reloadsOnReachable {
      reachabilityManager.delegate = self
    }
  }

  deinit {
    stopAllTimers()
  }

  // MARK: - Visibility Tracking
  package func updateExposure(_ exposureData: ExposureData) {
    lastExposureData = exposureData

    // Handle viewable events
    if exposureData.isHalfVisible {
      handleViewableState()
    } else {
      handleNotViewableState()
    }

    // Handle invisibility timer
    updateInvisibilityTimer(with: exposureData)
  }

  private func handleViewableState() {
    startViewableTimer()
    stopInvisibilityTimer()
  }

  private func handleNotViewableState() {
    stopViewableTimer()
  }

  private func updateInvisibilityTimer(with exposureData: ExposureData) {
    if exposureData.isInvisible {
      stopViewableTimer()
      startInvisibilityTimer()
    } else {
      stopInvisibilityTimer()
    }
  }

  // MARK: - Timer Management
  private func startViewableTimer() {
    guard viewableTimer == nil else { return }

    viewableTimer = Timer.scheduledTimer(
      withTimeInterval: timerInterval,
      repeats: true
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.trackViewableDuration()
      }
    }
    RunLoop.main.add(viewableTimer!, forMode: .common)
  }

  private func trackViewableDuration() {
    guard totalViewableTime < maxViewableTime else { return }
    totalViewableTime += timerInterval

    switch totalViewableTime {
    case 1:
      trackEvent(.adViewableShown)
      trackEvent(.adViewable)
    case firstQuartileTime:
      trackEvent(.firstQuartile)
    case midpointTime:
      trackEvent(.midpoint)
    case thirdQuartileTime:
      trackEvent(.thirdQuartile)
    case maxViewableTime:
      trackEvent(.complete)
      stopViewableTimer()
    default:
      break
    }
  }

  private func startInvisibilityTimer() {
    guard invisibilityTimer == nil else { return }

    invisibilityTimer = Timer.scheduledTimer(
      withTimeInterval: invisibilityTimerInterval,
      repeats: false
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.evaluateInvisibility()
      }
    }
    RunLoop.main.add(invisibilityTimer!, forMode: .common)

    // Begin background task if needed
    beginBackgroundTask()
  }

  private func beginBackgroundTask() {
    // End any existing task if there's one
    endBackgroundTask()

    // Start new background task
    backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
      // This block will be called when time is about to expire
      self?.endBackgroundTask()
    }
  }

  private func endBackgroundTask() {
    if backgroundTask != .invalid {
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }
  }

  private func evaluateInvisibility() {
    endBackgroundTask()

    if let lastExposure = lastExposureData, lastExposure.isInvisible {
      trackEvent(.invisible)
    }

    invisibilityTimer = nil
  }

  private func stopViewableTimer() {
    viewableTimer?.invalidate()
    viewableTimer = nil
  }

  private func stopInvisibilityTimer() {
    invisibilityTimer?.invalidate()
    invisibilityTimer = nil
  }

  private func stopAllTimers() {
    stopViewableTimer()
    stopInvisibilityTimer()
  }

  // MARK: - Event Tracking
  /// Tracks an advertisement visibility event and fires associated tracking pixels.
  package func trackEvent(
    _ event: VisibilityEvent,
    parameters: [URLQueryItem] = []
  ) {
    // Validate event should be emitted
    guard shouldEmit(event) else { return }

    // Find matching tracking configuration
    guard let trackingEvent = tagResponse?.tracking.first(where: { $0.type == event }) else {
      return
    }

    // Fire tracking pixels asynchronously
    trackingEvent.sendPixelRequests(parameters: parameters)

    do {
      // Notify subscribers with event data
      onTrackingEvent?(try trackingEvent.toDictionary())
      logDebug("🟢 Tracking Event: \(try trackingEvent.toDictionary())")
    } catch {
      onError?(error)
    }
  }

  private func shouldEmit(_ newEvent: VisibilityEvent) -> Bool {
    guard tagResponse != nil else {
      return false
    }

    // Don't emit if we've already fired this event
    if firedEvents.contains(newEvent) {
      return false
    }

    // Special cases where we might want to allow multiple fires
    switch newEvent {
    case .adClicked, .heatmapPixel:
      return true  // Allow multiple clicks/heatmap events
    default:
      firedEvents.insert(newEvent)
      return true
    }
  }

  // MARK: - Ad Lifecycle
  @discardableResult
  public func load() -> Self {
    // The reset has to be in place before the response can arrive
    Task { @MainActor [weak self] in
      guard let self else { return }

      firedEvents.removeAll()
      tagResponse = nil
      isLoaded = false
      isLoading = true
      onBeforeLoad?()

      await fetchTagData()
    }

    return self
  }

  package func fetchTagData() async {
    do {
      let (data, _) = try await URLSession.shared.data(from: adRequestURL)
      let response = try JSONDecoder().decode(NativeTagResponse.self, from: data)

      // The state below is also read and written by the timers, which run on the main thread
      await MainActor.run {
        tagResponse = response

        trackEvent(.adLoadStart)

        isLoaded = true

        trackEvent(.adLoaded)
        onLoad?()

        isLoading = false
      }
    } catch {
      await MainActor.run {
        isLoaded = false
        onError?(error)

        isLoading = false
      }
    }
  }

  /// Handles a click event on the tag.
  package func handleClick(in location: CGPoint, viewSize: CGSize) {
    trackEvent(.adClicked)
    trackHeatmapPixel(
      location: location,
      viewSize: viewSize
    )
  }

  // MARK: - Public Methods

  func goToLP(_ url: String?) {
    buildAndProcessURL { components in
      if let url {
        components.queryItems?.append(
          URLQueryItem(
            name: "lp",
            value: url
          )
        )
      }
    }
  }

  func goToLPEvent(_ eventTag: String) {
    buildAndProcessURL { components in
      components.queryItems?.append(
        URLQueryItem(
          name: "prm_tag",
          value: eventTag
        )
      )
    }
  }

  func goToLPEventByName(_ eventName: String) {
    buildAndProcessURL { components in
      components.queryItems?.append(
        URLQueryItem(
          name: "prm_name",
          value: eventName
        )
      )
    }
  }

  // MARK: - Private Helper Methods

  private func buildAndProcessURL(queryItemsModifier: (inout URLComponents) -> Void) {
    guard let tagResponse else { return }

    guard
      var components = buildBaseURLComponents(
        from: tagResponse.link,
        lastTapLocation: lastTapLocation
      )
    else { return }

    queryItemsModifier(&components)

    if let finalLink = components.url {
      processFinalURL(finalLink)
    }
  }

  private func buildBaseURLComponents(from url: URL, lastTapLocation: CGPoint?) -> URLComponents? {
    var urlString = url.absoluteString

    if let lastTapLocation {
      // Replace placeholders with actual coordinates
      urlString = urlString.replacingOccurrences(
        of: "$$CX$$",
        with: "\(Int(lastTapLocation.x))"
      )
      urlString = urlString.replacingOccurrences(
        of: "$$CY$$",
        with: "\(Int(lastTapLocation.y))"
      )
    }

    guard var components = URLComponents(string: urlString) else {
      onError?(RevJetError.invalidLPFormat(base: url, location: lastTapLocation?.debugDescription ?? "nil"))
      return nil
    }

    // Create a new array if queryItems is nil, otherwise use existing ones
    components.queryItems = components.queryItems ?? []
    return components
  }

  private func processFinalURL(_ url: URL) {
    Task {
      async let redirectURLResult = fetchRedirectURL(from: url)
      if let redirectURLResult = try await redirectURLResult {
        await MainActor.run {
          onClick?(redirectURLResult)
        }
      }
    }
  }

  /// Tracks a heatmap pixel event with normalized tap location and view size.
  package func trackHeatmapPixel(location: CGPoint, viewSize: CGSize) {
    lastTapLocation = location

    let validWidth = max(1, viewSize.width)
    let validHeight = max(1, viewSize.height)

    let cxPercentage = Int(min(max(0, (location.x / validWidth) * 100), 100))
    let cyPercentage = Int(min(max(0, (location.y / validHeight) * 100), 100))

    trackEvent(
      .heatmapPixel,
      parameters: [
        URLQueryItem(name: cxQueryParam, value: "\(cxPercentage)"),
        URLQueryItem(name: cyQueryParam, value: "\(cyPercentage)"),
        URLQueryItem(name: cwQueryParam, value: "\(Int(validWidth))"),
        URLQueryItem(name: chQueryParam, value: "\(Int(validHeight))"),
      ]
    )
  }

  /// Reloads the tag's content.
  ///
  /// - Returns: The tag instance, conforming to `TagProtocol`.
  @discardableResult
  public func reload() -> Self {
    load()

    return self
  }

  // MARK: - Loading and Preloading

  /// Preloads the tag's content.
  ///
  /// - Returns: The tag instance for method chaining.
  @discardableResult
  public func preload() -> Self {
    return load()
  }
}

extension NativeTag: ReachabilityManagerDelegate {
  /// Handles network reachability changes and reloads the tag if network becomes available
  /// - Parameter isReachable: Boolean indicating current network reachability status
  package func reachabilityDidChange(isReachable: Bool) {
    // Only attempt reload if network is available and content isn't already loaded
    guard isReachable, !isLoaded else { return }

    DispatchQueue.main.async { [weak self] in
      self?.reload()
    }
  }
}
