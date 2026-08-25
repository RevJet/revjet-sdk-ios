//
//  JavascriptTagCoordinator.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//

import SwiftUI
import WebKit

/// A coordinator class for handling JavaScript events and navigation in a `WKWebView` used for web-based ad tags.
/// This class implements `WKNavigationDelegate` and `WKScriptMessageHandler` to manage ad loading, user interactions, and event tracking.
package final class JavascriptTagCoordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {

  /// The `Tag` object representing the web-based ad tag.
  /// This object contains the ad's metadata, event handlers, and state.
  ///
  /// - Note: Weak, as the tag owns both this coordinator and the web view holding on to it.
  weak var tagModel: WebBasedTag?

  /// Initializes the coordinator with a `Tag` object.
  /// - Parameter tagModel: The `Tag` object representing the web-based ad tag.
  package init(tagModel: WebBasedTag) {
    self.tagModel = tagModel
  }

  // MARK: - WKNavigationDelegate

  /// Called when the web view starts loading content.
  /// - Parameters:
  ///   - webView: The web view that started loading content.
  ///   - navigation: The navigation object representing the loading process.
  package func webView(
    _ webView: WKWebView,
    didStartProvisionalNavigation navigation: WKNavigation!
  ) {
    // Call the `onBeforeLoad` handler if provided
    tagModel?.onBeforeLoad?()
  }

  /// Called when the web view finishes loading content.
  /// - Parameters:
  ///   - webView: The web view that finished loading content.
  ///   - navigation: The navigation object representing the loading process.
  package func webView(
    _ webView: WKWebView,
    didFinish navigation: WKNavigation!
  ) {}

  /// Called when the web view fails to load content.
  /// - Parameters:
  ///   - webView: The web view that failed to load content.
  ///   - navigation: The navigation object representing the failed loading process.
  ///   - error: The error that occurred during loading.
  package func webView(
    _ webView: WKWebView,
    didFail navigation: WKNavigation!,
    withError error: any Error
  ) {
    handleWebViewError(error)
  }

  package func webView(
    _ webView: WKWebView,
    didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error
  ) {
    handleWebViewError(error)
  }

  private func handleWebViewError(_ error: Error) {
    // Update loading state and notify error handler
    tagModel?.isLoading = false
    tagModel?.onError?(error)
  }

  /// Called when the web view needs to decide whether to allow or cancel a navigation action.
  /// - Parameters:
  ///   - webView: The web view that triggered the navigation action.
  ///   - navigationAction: The navigation action to evaluate.
  ///   - decisionHandler: A closure to call with the decision (allow or cancel).
  package func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    // Handle link-activated navigation (e.g., user clicks)
    if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
      // Call the `onClick` handler with the URL
      tagModel?.onClick?(url)
      // Cancel the navigation to allow custom handling
      return decisionHandler(.cancel)
    }

    // Creative content renders in subframes, only the ad document itself is restricted
    guard navigationAction.targetFrame?.isMainFrame == true else {
      return decisionHandler(.allow)
    }

    // An ad is opened through `onClick`, so nothing else may navigate the document away
    guard isAdDocumentURL(navigationAction.request.url) else {
      logDebug(
        "❌ Refusing to navigate the ad away to \(navigationAction.request.url?.absoluteString ?? "an invalid URL")"
      )
      return decisionHandler(.cancel)
    }

    // Allow all other navigation actions
    return decisionHandler(.allow)
  }

  /// Whether the URL is the document the SDK loaded, rather than somewhere a creative points to
  private func isAdDocumentURL(_ url: URL?) -> Bool {
    guard let baseURL = tagModel?.baseURL, let host = baseURL.host else { return true }
    guard let url else { return false }

    return url.scheme == baseURL.scheme && url.host == host
  }

  // MARK: - WKScriptMessageHandler

  /// Called when a JavaScript message is received from the web view.
  /// - Parameters:
  ///   - userContentController: The user content controller that received the message.
  ///   - message: The message received from JavaScript.
  package func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    guard isFromAdDocument(message.frameInfo) else {
      logDebug("❌ Ignoring \(message.name) from a frame that is not the ad document")
      return
    }

    // Handle the JavaScript message
    handleWebBasedTagEvent(message)
  }

  /// Whether the message came from the document the SDK loaded
  ///
  /// - Note: A subframe inherits the origin of the ad document, so the frame itself is what
  ///   separates the SDK's own script from creative content running in an iframe.
  private func isFromAdDocument(_ frameInfo: WKFrameInfo) -> Bool {
    guard frameInfo.isMainFrame else { return false }
    guard let baseURL = tagModel?.baseURL, let host = baseURL.host else { return true }

    let origin = frameInfo.securityOrigin

    return origin.protocol == baseURL.scheme && origin.host == host
  }

  // MARK: - Event Handling

  /// Handles JavaScript messages received from the web view.
  /// - Parameter message: The message received from JavaScript.
  private func handleWebBasedTagEvent(_ message: WKScriptMessage) {
    // Ensure the message name corresponds to a known event
    guard let event = WebBasedTagEvent(rawValue: message.name) else {
      logDebug("❌ Unknown JS Message Name: \(message.name), Body: \(message.body)")
      return
    }

    // Handle the event based on its type
    switch event {
    case .onLoad:
      // Update the tag's loading state
      tagModel?.isLoaded = true
      tagModel?.isLoading = false

      // Call the `onLoad` handler
      tagModel?.onLoad?()
      logDebug("🟢 onLoad called")
    case .onTrackingEvent:
      // Handle tracking events
      guard let trackingEventJson = message.body as? [String: Any] else {
        logDebug("❌ Invalid Tracking Event format: \(message.body)")
        return
      }
      tagModel?.onTrackingEvent?(trackingEventJson)
      logDebug("🟢 Tracking Event: \(trackingEventJson)")
    case .onClick:
      // Handle click events, `message` may only be read here on the main thread
      guard let tagModel,
        let urlString = message.body as? String,
        let url = URL(string: urlString)
      else {
        tagModel?.onError?(RevJetError.noClickURL)
        logDebug("❌ Invalid URL in onClick: \(message.body)")
        return
      }

      // Only web links have a redirect to resolve, the rest is for the app to open
      guard ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
        tagModel.onClick?(url)
        logDebug("🟢 onClick: \(url.absoluteString)")
        return
      }

      Task {
        do {
          // Fetch the redirect URL
          if let redirectURL = try await tagModel.fetchRedirectURL(from: url) {
            await MainActor.run {
              // Call the `onClick` handler with the redirect URL
              tagModel.onClick?(redirectURL)
              logDebug("MRAID: onClick: \(redirectURL.absoluteString)")
            }
          }
        } catch {
          await MainActor.run {
            // Handle errors during URL fetching
            tagModel.onError?(RevJetError.noRedirectURL(error))
          }
        }
      }
    case .close:
      // Handle close events
      tagModel?.isClosedByUser = true
      tagModel?.onClose?()
      logDebug("MRAID: close")
    case .logDebug:
      // Handle debug messages
      logDebug("MRAID: \(message.body)")
    case .onResize:
      guard let tagModel, tagModel.updateDynamicHeight else { return }

      // Handle dynamic height of ad
      let height = message.body as? CGFloat

      tagModel.responsiveHeight = height
      logDebug("🟢 Dynamic height: \(String(describing: height))")
    // Handles
    case .onMRAIDInit:
      // Initialize the ad view with placement type, state, size, and supported properties
      tagModel?.initializeView()

      // Notify that the ad is ready, an ad registering late checks `getState()` and must
      // not find the tag still loading
      tagModel?.notifyReadyEvent()
    }
  }
}
