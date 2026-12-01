// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "RevJetSDK",
  platforms: [
    .iOS(.v15)  // Minimum iOS version
  ],
  products: [
    // UIKit product
    .library(
      name: "RevJetSDK",
      targets: ["RevJetSDK"]
    ),
    // SwiftUI product (depends on UIKit)
    .library(
      name: "RevJetSDKSwiftUI",
      targets: ["RevJetSDKSwiftUI"]
    ),
  ],
  targets: [
    // Main target, UIKit-based tag
    .target(
      name: "RevJetSDK",
      path: "Sources/RevJetSDK",
      resources: [.copy("PrivacyInfo.xcprivacy")]
    ),

    // SwiftUI target (depends on UIKit)
    .target(
      name: "RevJetSDKSwiftUI",
      dependencies: ["RevJetSDK"],
      path: "Sources/SwiftUI"
    ),

    // Tests (only testing the public APIs, not internal dependencies)
    .testTarget(
      name: "RevJetSDKTests",
      dependencies: ["RevJetSDKSwiftUI"]
    ),
  ]
)
