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
  let tagModel: WebBasedTag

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
    tagModel.onBeforeLoad?()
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
    tagModel.isLoading = false
    tagModel.onError?(error)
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
      tagModel.onClick?(url)
      // Cancel the navigation to allow custom handling
      return decisionHandler(.cancel)
    }

    // Allow all other navigation actions
    return decisionHandler(.allow)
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
    // Handle the JavaScript message
    handleWebBasedTagEvent(message)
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
      tagModel.isLoaded = true
      tagModel.isLoading = false

      // Call the `onLoad` handler
      tagModel.onLoad?()
      logDebug("🟢 onLoad called")
    case .onTrackingEvent:
      // Handle tracking events
      guard let trackingEventJson = message.body as? [String: Any] else {
        logDebug("❌ Invalid Tracking Event format: \(message.body)")
        return
      }
      tagModel.onTrackingEvent?(trackingEventJson)
      logDebug("🟢 Tracking Event: \(trackingEventJson)")
    case .onClick:
      // Handle click events
      Task.detached {
        guard let urlString = await message.body as? String,
          let url = URL(string: urlString)
        else {
          await MainActor.run {
            self.tagModel.onError?(RevJetError.noClickURL)
          }
          logDebug("❌ Invalid URL in onClick: \(await message.body)")
          return
        }

        do {
          // Fetch the redirect URL
          if let redirectURL = try await self.tagModel.fetchRedirectURL(from: url) {
            await MainActor.run {
              // Call the `onClick` handler with the redirect URL
              self.tagModel.onClick?(redirectURL)
              logDebug("MRAID: onClick: \(redirectURL.absoluteString)")
            }
          }
        } catch {
          await MainActor.run {
            // Handle errors during URL fetching
            self.tagModel.onError?(RevJetError.noRedirectURL(error))
          }
        }
      }
    case .close:
      // Handle close events
      tagModel.isClosedByUser = true
      tagModel.onClose?()
      logDebug("MRAID: close")
    case .logDebug:
      // Handle debug messages
      logDebug("MRAID: \(message.body)")
    case .onResize:
      guard self.tagModel.updateDynamicHeight else { return }

      // Handle dynamic height of ad
      let height = message.body as? CGFloat

      tagModel.responsiveHeight = height
      logDebug("🟢 Dynamic height: \(String(describing: height))")
    // Handles
    case .onMRAIDInit:
      // Notify that the ad is ready
      tagModel.notifyReadyEvent()

      // Initialize the ad view with placement type, state, size, and supported properties
      tagModel.initializeView()
    }
  }
}
