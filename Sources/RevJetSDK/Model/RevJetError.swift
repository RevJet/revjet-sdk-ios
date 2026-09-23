//
//  RevJetError.swift
//  RevJetSDK
//

import Foundation

enum RevJetError: Error, LocalizedError {
  case invalidConfiguration
  case noClickURL
  case trackingEventDetailsUnavailable
  case invalidLPFormat(base: URL, location: String)
  case noRedirectURL(Error)
  case blockedDestination(URL)

  var errorDescription: String? {
    switch self {
    case .invalidConfiguration:
      return
        "The configuration required to generate a valid ad request URL is incorrect or incomplete. This could be due to missing or malformed components, such as ad properties, domain, or invalid URL format. Please check the configuration settings and try again."
    case .noClickURL:
      return
        "We were unable to retrieve a valid response when attempting to fetch the click URL. This could be caused by an incorrect URL, unreachable server, or a non-HTTP response. Ensure the URL is correct, and the server is accessible."
    case .noRedirectURL(let error):
      return
        "An error occurred while trying to fetch the redirect URL. The specific error is: '\(error.localizedDescription)'. Please verify the URL or check your network connection."
    case let .invalidLPFormat(base, location):
      return "URL construction failed for base: \(base.absoluteString), with location: \(location)"
    case .trackingEventDetailsUnavailable:
      return "Tracking event details are unavailable."
    case .blockedDestination(let url):
      return
        "The SDK refused '\(url.absoluteString)'. A click may only lead to a publicly routable address, or outside the web, so that an ad cannot reach the loopback interface, a private network, or run script."
    }
  }
}
