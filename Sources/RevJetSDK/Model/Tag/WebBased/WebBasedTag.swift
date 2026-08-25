//
//  WebBasedTag.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 20.03.2025.
//

import UIKit
import WebKit

/// Enum representing possible events from the web-based tag
enum WebBasedTagEvent: String, CaseIterable {
  case onLoad
  case onTrackingEvent
  case onClick
  case close
  case logDebug
  case onResize
  case onMRAIDInit
}

/// Main class for handling web-based tags in the RevJet SDK
final package class WebBasedTag: TagProtocol, TagEventful {
  // MARK: - Published Properties

  /// Indicates if the tag has finished loading
  @Published public var isLoaded = false

  /// Indicates if the tag is currently loading
  @Published public var isLoading = false

  /// Indicates if the tag was closed by user interaction
  @Published public var isClosedByUser = false

  /// Indicates preferred height of the tag from javascript side
  @Published package var responsiveHeight: CGFloat?

  // MARK: - Package Properties

  /// Type of the tag
  package let type: TagType

  /// Unique identifier for the tag
  package let tag: String

  /// Key for the tag
  package let key: String

  /// Placement identifier (optional)
  package let plcId: String?

  /// Option to enable scrolling in web-based tags
  package let isScrollEnabled: Bool

  /// Determines if the tag should attempt to automatically adjust its height
  package let updateDynamicHeight: Bool

  /// Determines whether the tag should reload when the network becomes available
  package let reloadsOnReachable: Bool

  /// Debug mode setting (optional)
  package let debugMode: DebugMode?

  /// Additional options for the tag
  package let options: [Option]

  /// Custom parameters for the tag
  package let customParameters: [String: String]

  /// Type of placement for MRAID
  package var placementType: MRAID.PlacementType = .inline

  /// Indicates if the tag is ready for interaction
  package var isReady = false

  /// Last exposure data for the tag
  package var lastExposureData: ExposureData?

  /// Last exposure data delivered to the creative
  private var lastNotifiedExposureData: ExposureData?

  /// Container position last delivered to the creative
  private var lastNotifiedPosition: CGRect?

  /// Current view state for MRAID
  package var viewState: MRAID.ViewState = .default

  // MARK: - Event Handlers
  package var onBeforeLoad: (() -> Void)?
  package var onLoad: (() -> Void)?
  package var onClick: ((URL) -> Void)?
  package var onTrackingEvent: (([String: Any]) -> Void)?
  package var onError: ((Error) -> Void)?
  package var onClose: (() -> Void)?

  // MARK: - Constants
  private let exposedPercentage = "exposedPercentage"
  private let visibleRectangle = "visibleRectangle"
  private let xCoord = "x"
  private let yCoord = "y"
  private let width = "width"
  private let height = "height"

  // MARK: - Lazy Properties

  package lazy var reachabilityManager = {
    ReachabilityManager()
  }()

  /// Coordinator for handling JavaScript communication
  package lazy var coordinator: JavascriptTagCoordinator = {
    JavascriptTagCoordinator(tagModel: self)
  }()

  /// WebView instance for displaying the tag
  package lazy var webView = {
    let configuration = WKWebViewConfiguration()

    // Video creatives are expected to play in place, `mraid.supports('inlineVideo')` reports it
    configuration.allowsInlineMediaPlayback = true

    // Register all event handlers
    WebBasedTagEvent.allCases.forEach {
      configuration.userContentController.add(coordinator, name: $0.rawValue)
    }

    // Inject MRAID script
    configuration.userContentController.addUserScript(
      WKUserScript(
        source: MRAID.script,
        injectionTime: .atDocumentStart,
        forMainFrameOnly: true
      )
    )

    let webView = WKWebView(frame: .zero, configuration: configuration)

    webView.navigationDelegate = coordinator
    webView.isOpaque = false
    webView.backgroundColor = .clear
    webView.allowsLinkPreview = false
    webView.scrollView.isScrollEnabled = isScrollEnabled

    if #available(iOS 16.4, *) {
      webView.isInspectable = true
    }

    return webView
  }()

  // MARK: - Computed Properties

  /// Domain for the tag requests
  var domain: String {
    options.compactMap {
      if case let .customDomain(value) = $0 { value } else { nil }
    }.first ?? Constants.adsDomain
  }

  /// Is custom domain used for the tag
  var isCustomDomain: Bool {
    options.compactMap {
      if case let .customDomain(value) = $0 { value } else { nil }
    }.first != nil
  }

  /// Base URL constructed from domain
  var baseURL: URL? {
    URL(string: "\(URLScheme.https)://\(domain)")
  }

  /// HTML script for the tag
  var script: String {
    var debugParam = String()
    var customDomain = String()

    if let debugMode {
      debugParam = "debug: \(debugMode.rawValue.jsStringLiteral),"
    }

    if isCustomDomain {
      customDomain = "custom_domain: \(domain.jsStringLiteral),"
    }

    return """
      <!DOCTYPE html>
      <html lang="en">
      <head>
          <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, minimum-scale=1, user-scalable=no, shrink-to-fit=no" />
          <title></title>
          <style>
              * { padding: 0; margin: 0; }
              html { height: 100%; }
              body { height: 100%; overflow: visible; }
              #revjet-creative { min-height: 100%; }
          </style>
      </head>
      <body>
          <div id="revjet-creative"></div>
          <script type="text/javascript" src="https://\(domain)/bg"></script>
          <script type="text/javascript">
          REVJET_Tag({
              _tag: \(tag.jsStringLiteral),
              _key: \(key.jsStringLiteral),
              \(debugParam)
              _plc_id: \((plcId ?? "").jsStringLiteral),
              _opts: {
                  \(customDomain)
                  embd_tag_id: 'revjet-creative',
                  /* Additional options including custom options... */
                  \(formattedCustomOptions(customOptions))
                  onload: function(tagObject) {
                      window.webkit.messageHandlers.\(WebBasedTagEvent.onLoad.rawValue).postMessage('{}');
                  },
                  onresize: function(tagObject) {
                      const newHeight = tagObject.getHeight();
                      window.webkit.messageHandlers.\(WebBasedTagEvent.onResize.rawValue).postMessage(newHeight);
                  },
                  ontrackingevent: function(tagObject, properties) {
                      window.webkit.messageHandlers.\(WebBasedTagEvent.onTrackingEvent.rawValue).postMessage(properties);
                  }
              },
              /* Additional custom properties (with any keys/values)... */
              \(formattedCustomParameters(customParameters))
          });
          </script>
      </body>
      </html>
      """.trimmingCharacters(in: .newlines)
  }

  /// Custom options dictionary constructed from options array
  var customOptions: [String: OptionValue] {
    var parameters: [String: OptionValue] = [:]

    let allOptions = options.filter({
      if case .customDomain = $0 { return false }

      return true
    })

    allOptions.forEach { option in
      parameters.merge(option.queryItem, uniquingKeysWith: { current, new in new })
    }

    return parameters
  }

  // MARK: - Initialization

  package init(
    type: TagType,
    tag: String,
    key: String,
    plcId: String? = nil,
    isScrollEnabled: Bool,
    updateDynamicHeight: Bool,
    reloadsOnReachable: Bool,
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
    self.reloadsOnReachable = reloadsOnReachable
    self.debugMode = debugMode
    self.options = options
    self.customParameters = customParameters

    if reloadsOnReachable {
      reachabilityManager.delegate = self
    }
  }

  // MARK: - Public Methods

  /// Loads the tag content
  @discardableResult
  public func load() -> Self {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }

      self.isClosedByUser = false
      self.isReady = false
      self.lastExposureData = nil
      self.lastNotifiedExposureData = nil
      self.lastNotifiedPosition = nil
      self.isLoaded = false
      self.isLoading = true

      webView.loadHTMLString(
        script,
        baseURL: baseURL
      )
    }

    return self
  }

  /// Reloads the tag content
  @discardableResult
  public func reload() -> Self {
    self.load()
    return self
  }

  /// Preloads the tag content
  @discardableResult
  public func preload() -> Self {
    DispatchQueue.main.async { [weak self] in
      self?.webView.frame = .zero
    }

    return load()
  }

  // MARK: - MRAID Methods

  /// Fires a change event to the web view
  func fireChangeEvent(_ event: String?) {
    guard let event = event else { return }

    let script = "window.mraid._fireChangeEvent({\(event)});"
    self.webView.evaluateJavaScript(script)
  }

  /// Notifies the web view that the tag is ready
  func notifyReadyEvent() {
    let script = "window.mraid._notifyReadyEvent();"
    self.webView.evaluateJavaScript(script) { [weak self] in

      guard let self else { return }

      if $1 == nil {
        isReady = true
        notifyExposureChange(lastExposureData)
      }
    }
  }

  /// Notifies the web view about exposure changes only if the data has changed
  func notifyExposureChange(_ data: ExposureData?) {
    guard let data else { return }

    lastExposureData = data

    // Kept above, so `notifyReadyEvent()` can deliver it once MRAID is ready
    guard isReady else {
      return
    }

    if let lastNotified = lastNotifiedExposureData, lastNotified == data {
      return
    }

    lastNotifiedExposureData = data

    updatePosition()

    let exposedPercentage = data.exposedPercentage
    let visibleRectangle = data.visibleRectangle

    var eventData: [String: Any] = [
      self.exposedPercentage: exposedPercentage
    ]

    if let visibleRectangle = visibleRectangle {
      eventData[self.visibleRectangle] = [
        xCoord: visibleRectangle.origin.x,
        yCoord: visibleRectangle.origin.y,
        width: visibleRectangle.size.width,
        height: visibleRectangle.size.height,
      ]
    }

    let jsonString: String
    do {
      let jsonData = try JSONSerialization.data(withJSONObject: eventData, options: [])
      jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"
    } catch {
      logDebug("MRAID: Failed to serialize event data to JSON: \(error)")
      return
    }

    let script = "window.mraid._notifyExposureChangeEvent(\(jsonString));"
    webView.evaluateJavaScript(script) { _, error in
      if let error = error {
        logDebug("MRAID: Failed to evaluate JavaScript: \(error)")
      } else {
        logDebug("MRAID: Notified exposure change event with script: \(script)")
      }
    }
  }

  /// The ad container, in the coordinate space of the view that contains the app
  private var containerPosition: CGRect {
    guard let window = webView.window else { return webView.frame }

    return webView.convert(webView.bounds, to: window)
  }

  /// The largest size the ad container could take
  private var maxSize: CGSize {
    webView.window?.bounds.size ?? UIScreen.main.bounds.size
  }

  /// The orientation the app is displayed in
  ///
  /// - Note: `locked` reports that `forceOrientation` is not acted on.
  private var formattedAppOrientation: String {
    let bounds = UIScreen.main.bounds
    let orientation = bounds.width > bounds.height ? "landscape" : "portrait"

    return "{ orientation: '\(orientation)', locked: true }"
  }

  /// Formats a position for the MRAID change event
  private func formattedPosition(_ position: CGRect) -> String {
    "{ x: \(position.origin.x), y: \(position.origin.y), width: \(position.width), height: \(position.height) }"
  }

  /// Reports the ad container's position, whenever it has changed
  ///
  /// - Note: An inline ad never leaves its default state, so both positions are the same.
  func updatePosition() {
    guard isReady else { return }

    let position = containerPosition
    guard position != lastNotifiedPosition else { return }

    lastNotifiedPosition = position

    fireChangeEvent(
      """
          sizeChange: { width: \(UIScreen.main.bounds.size.width), height: \(UIScreen.main.bounds.size.height) },
          maxSize: { width: \(maxSize.width), height: \(maxSize.height) },
          currentAppOrientation: \(formattedAppOrientation),
          currentPosition: \(formattedPosition(position)),
          defaultPosition: \(formattedPosition(position))
      """
    )
  }

  /// Initializes the view with MRAID support
  func initializeView() {
    let checkSMSSupported = UIApplication.shared.canOpenURL(URL(string: "sms://")!)
    let checkTELSupported = UIApplication.shared.canOpenURL(URL(string: "tel://")!)

    // `calendar`, `storePicture`, `vpaid` and `location` are the features this container
    // does not implement, an ad is expected to compensate for them
    let initialState =
      """
          placementType: '\(placementType.rawValue)',
          state: '\(viewState.rawValue)',
          sizeChange: { width: \(UIScreen.main.bounds.size.width), height: \(UIScreen.main.bounds.size.height) },
          maxSize: { width: \(maxSize.width), height: \(maxSize.height) },
          currentAppOrientation: \(formattedAppOrientation),
          currentPosition: \(formattedPosition(containerPosition)),
          defaultPosition: \(formattedPosition(containerPosition)),
          supports: {
              sms: \(checkSMSSupported),
              tel: \(checkTELSupported),
              calendar: false,
              storePicture: false,
              inlineVideo: true,
              vpaid: false,
              location: false
          }
      """

    lastNotifiedPosition = containerPosition
    fireChangeEvent(initialState)
  }

  // MARK: - Private Methods

  /// Formats custom options for JavaScript
  ///
  /// Each entry carries its own trailing comma, so an empty set leaves no dangling one.
  private func formattedCustomOptions(_ options: [String: OptionValue]) -> String {
    return options.map { "\($0.key.jsStringLiteral): \($0.value.jsLiteral)," }
      .joined(separator: "\n            ")
  }

  /// Formats custom parameters for JavaScript
  private func formattedCustomParameters(_ parameters: [String: String]) -> String {
    return parameters.map { "\($0.key.jsStringLiteral): \($0.value.jsStringLiteral)" }
      .joined(separator: ",\n        ")
  }

}

extension WebBasedTag: ReachabilityManagerDelegate {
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
