//
//  JavascriptTagCoordinator.swift
//  RevJetSDK
//

import SwiftUI
import WebKit

/// Receives what the ad document reports, and decides where it may navigate.
///
/// Both halves are security boundaries: a message is accepted from the ad document's main frame
/// only, and navigation away from that document is refused.
package final class JavascriptTagCoordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {

  /// - Note: Weak, as the tag owns both this coordinator and the web view holding on to it.
  weak var tagModel: WebBasedTag?

  package init(tagModel: WebBasedTag) {
    self.tagModel = tagModel
  }

  // MARK: - WKNavigationDelegate

  /// The ad document starting to load is the tag's `onBeforeLoad`.
  package func webView(
    _ webView: WKWebView,
    didStartProvisionalNavigation navigation: WKNavigation!
  ) {
    tagModel?.onBeforeLoad?()
  }

  package func webView(
    _ webView: WKWebView,
    didFinish navigation: WKNavigation!
  ) {}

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
    tagModel?.isLoading = false
    tagModel?.onError?(error)
  }

  package func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    // A tap on a link is a click, for the application to open
    if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
      tagModel?.onClick?(url)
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

    return decisionHandler(.allow)
  }

  /// Whether the URL is the document the SDK loaded, rather than somewhere a creative points to
  private func isAdDocumentURL(_ url: URL?) -> Bool {
    guard let baseURL = tagModel?.baseURL, let host = baseURL.host else { return true }
    guard let url else { return false }

    return url.scheme == baseURL.scheme && url.host == host
  }

  // MARK: - WKScriptMessageHandler

  package func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    guard isFromAdDocument(message.frameInfo) else {
      logDebug("❌ Ignoring \(message.name) from a frame that is not the ad document")
      return
    }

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

  private func handleWebBasedTagEvent(_ message: WKScriptMessage) {
    guard let event = WebBasedTagEvent(rawValue: message.name) else {
      logDebug("❌ Unknown JS Message Name: \(message.name), Body: \(message.body)")
      return
    }

    switch event {
    case .onLoad:
      tagModel?.isLoaded = true
      tagModel?.isLoading = false

      tagModel?.onLoad?()
      logDebug("🟢 onLoad called")
    case .onTrackingEvent:
      guard let trackingEventJson = message.body as? [String: Any] else {
        logDebug("❌ Invalid Tracking Event format: \(message.body)")
        return
      }
      tagModel?.onTrackingEvent?(trackingEventJson)
      logDebug("🟢 Tracking Event: \(trackingEventJson)")
    case .onClick:
      // `message` may only be read here, on the main thread, and not in the task below
      guard let tagModel,
        let urlString = message.body as? String,
        let url = URL(string: urlString)
      else {
        tagModel?.onError?(RevJetError.noClickURL)
        logDebug("❌ Invalid URL in onClick: \(message.body)")
        return
      }

      Task {
        do {
          if let redirectURL = try await tagModel.fetchRedirectURL(from: url) {
            await MainActor.run {
              tagModel.onClick?(redirectURL)
              logDebug("MRAID: onClick: \(redirectURL.absoluteString)")
            }
          }
        } catch let error as RevJetError {
          // A refusal is reported as it is, so that the application can tell why
          await MainActor.run { tagModel.onError?(error) }
        } catch {
          await MainActor.run { tagModel.onError?(RevJetError.noRedirectURL(error)) }
        }
      }
    case .close:
      tagModel?.isClosedByUser = true
      tagModel?.onClose?()
      logDebug("MRAID: close")
    case .logDebug:
      logDebug("MRAID: \(message.body)")
    case .onResize:
      guard let tagModel, tagModel.updateDynamicHeight else { return }

      let height = message.body as? CGFloat

      tagModel.responsiveHeight = height
      logDebug("🟢 Dynamic height: \(String(describing: height))")
    case .onMRAIDInit:
      tagModel?.initializeView()

      // After the view is initialized: an ad registering late checks `getState()`, and must not
      // find the tag still loading
      tagModel?.notifyReadyEvent()
    }
  }
}
