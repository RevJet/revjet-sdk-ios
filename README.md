# RevJetSDK

https://github.com/RevJet/revjet-sdk-ios

RevJet SDK is a mobile advertising SDK for iOS that supports both UIKit and SwiftUI. With built-in support for Swift Package Manager and robust event handling APIs, it enables seamless ad integration, native ad customization, tracking, and privacy compliance.

## Overview

```swift
// Basic import statements
import RevJetSDK       // For UIKit
import RevJetSwiftUI   // For SwiftUI
```

## Requirements

- **iOS 15+**: RevJetSDK requires iOS 15 or later for integration.

## Features

- **Seamless Ad Integration**: Easily integrate & display ads.
- **UIKit & SwiftUI Support**: Exposes UIKit views for UIKit apps and SwiftUI views for SwiftUI apps.
- **Flexible Layout Options**: Advanced ad view positioning with dynamic height support via `mountAdView(in:preset:)` and `ConstraintPreset`.
- **Native Views**: Allows complete customization of native ad rendering with your own UI components.
- **WebView Ad Support**: Uses WKWebView for secure, high-performance web-based ads.
- **Tracking & Analytics**: Ensures proper tracking of ad impressions, clicks, and engagement.
- **Viewability Compliance**: Ensures ads are visible, tappable, and not obstructed.
- **GDPR & CCPA Compliance**: Supports user privacy regulations.
- **Optimized Ad Targeting**: Utilizes the Identifier for Advertisers (IFA) to serve more relevant ads and improve ad performance.
- **Debugging Support**: Enable/disable debug logging to help troubleshoot issues during development.

## Installation

### Swift Package Manager

Add the following to your `Package.swift`:

```swift
.package(url: "https://github.com/revjet/RevJetSDK.git", from: "2.0.0")
```

## Products

RevJetSDK provides two separate products:

### UIKit

- **`RevJetSDK`**: The UIKit-based library for ad rendering and tracking in UIKit applications.
- **Usage**: This library contains the core functionality for displaying ads in `UIView` components, making it suitable for traditional UIKit applications.
  
### SwiftUI

- **`RevJetSDKSwiftUI`**: A SwiftUI-specific library that wraps the UIKit-based ad rendering functionality into SwiftUI views.
- **Usage**: This library allows you to seamlessly use ad rendering and tracking functionality within SwiftUI applications, while depending on the UIKit-based components under the hood.

## Public Interface

### `RevJetSDK` (Struct)
- **Description**: Provides access to advertising-related information and SDK configuration.
- **Properties**:
  - `static let version: String`: The SDK version (read-only).
- **Methods**:
  - `static func setDebugEnabled(_ enabled: Bool)`: Enables or disables debug console output.
  - `static func setCOPPACompliance(enabled: Bool)`: Configures COPPA compliance mode for child-directed apps.

  Example usage:
  ```swift
  // Configure for child-directed app (COPPA compliant)
  RevJetSDK.setCOPPACompliance(enabled: true)
  
  // Enable debug logging
  RevJetSDK.setDebugEnabled(true)
  ```
  
### COPPA Compliance

When enabled (`true`), this setting activates compliance with the [Children's Online Privacy Protection Act (COPPA)](https://www.ftc.gov/enforcement/rules/rulemaking-regulatory-reform-proceedings/childrens-online-privacy-protection-rule) and will:

✅ **Disable**  
- Personalized ad targeting  
- User data collection for targeting  

✅ **Enforce**  
- Content suitability filters  
- Restricted data sharing  

⚠️ **Important Usage Notes**  
- Must be called **before** initializing any ad tags  
- Recommended in `AppDelegate`/`SceneDelegate` or early in app startup  

```swift
// Recommended implementation:
func application(_ application: UIApplication, 
                didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    
    RevJetSDK.setCOPPACompliance(enabled: false)  // For child-directed apps
    RevJetSDK.setDebugEnabled(true)             // During development
    
    return true
}
```

### Classes & Structs

#### `Tag`
- **Description**: Represents an ad tag. It is an `ObservableObject` that manages the state and behavior of the tag, including loading, tracking, and event handling.
- **Initializer**:
  ```swift
  init(
      type: TagType,
      tag: String,
      key: String,
      plcId: String? = nil,
      debugMode: DebugMode? = nil,  // Enable debug/testing modes
      options: [Option] = [],
      customParameters: [String: String] = [:]
  )
  ```
- **Properties**:
  - `type: TagType`: The type of the tag (e.g., `.native` or `.webBased`).
  - `tag: String`: A unique identifier for the tag.
  - `key: String`: A key associated with the tag, typically used for configuration or identification.
  - `plcId: String?`: An optional placement identifier, used to specify where the tag should be displayed.
  - `debugMode: DebugMode?`: Controls debug behavior (`.emulate` for testing).
  - `options: [Option]`: A list of options that configure the tag's behavior.
  - `customParameters: [String: String]`: Custom parameters that can be passed to the tag for additional configuration.
  - `isLoaded: Bool`: Indicates whether the tag has finished loading its content.
  - `isLoading: Bool`: Indicates whether the tag is currently in the process of loading its content.
  - `isClosedByUser: Bool`: Indicates whether the tag was closed by the user.
- **Methods**:
  - `reload()`: Reloads the tag's content.
  - `preload(onBeforeLoad: (() -> Void)?, onLoad: (() -> Void)?) -> Self`: Preloads the tag's content, optionally specifying closures to be called before and after loading.

#### `RevJetTagView`
- **Description**: A `UIView` subclass for rendering ads in UIKit-based applications.
- **Initializer**:
  ```swift
  init(
      tag: Tag,
      delegate: RevJetTagViewDelegate?
  )
  ```

## Public Interface

### Ad View Mounting (`mountAdView(in:preset:)`)

Mounts the ad view into a specified superview with automatic layout constraints:

```swift
public func mountAdView(in superview: UIView, preset: ConstraintPreset)
```

#### Parameters:
- `superview`: The parent view to contain the ad view
- `preset`: Layout configuration (see `ConstraintPreset` options below)

#### `ConstraintPreset` Options:

1. **`.fillSuperview(padding:)`**
   - Fills the entire superview
   - Optional padding insets (default: `.zero`)

2. **`.top(padding:)`**
   - Anchors to top of superview
   - Supports dynamic height changes
   - Optional padding insets (default: `.zero`)

3. **`.bottom(padding:)`**
   - Anchors to bottom of superview
   - Supports dynamic height changes
   - Optional padding insets (default: `.zero`)

4. **`.custom([NSLayoutConstraint])`**
   - Fully custom constraints
   - Note: Dynamic height not supported

#### Dynamic Height Behavior:
- Automatically observes `responsiveHeight` changes
- Smoothly animates height adjustments
- Maintains proper edge constraints during transitions

#### Example Usage:
```swift
let adView = RevJetTagView(tag: myTag, delegate: self)
adView.mountAdView(in: containerView, preset: .top(padding: UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)))
```

#### `RevJetTag`
- **Description**: A SwiftUI wrapper for displaying ads. The `RevJetTag` SwiftUI component automatically sizes itself to fit your native ad content when using the `withNativeTagContent` modifier.
- **Initializer**:
  ```swift
  init(
      tag: Tag,
      onBeforeLoad: (() -> Void)? = nil,
      onLoad: (() -> Void)? = nil,
      onClick: @escaping (URL) -> Void,
      onClose: (() -> Void)? = nil,
      onTrackingEvent: (([String: Any]) -> Void)? = nil,
      onError: ((Error) -> Void)? = nil
  )
  ```

### Protocols

#### `RevJetTagViewDelegate`
- **Methods**:
  - `revJetTagView(_:onBeforeLoad:)`
  - `revJetTagView(_:onLoad:)`
  - `revJetTagView(_:onClick:for:)` (Required)
  - `revJetTagView(_:respondedWith:for:)` - Returns custom UIView for native tags
  - `revJetTagView(_:onError:for:)`
  - `revJetTagView(_:onClose:)`
  - `revJetTagView(_:onTrackingEvent:for:)`
  
## Custom Native Ad Views

RevJetSDK allows complete customization of native ad rendering by providing your own UI components when using native tags (`type: .native`).

#### Usage Example:
```swift
RevJetTag(tag: nativeTag, onClick: { _ in })
    .withNativeTagContent { response in
        // Your native ad content
    }
```

#### Key Features:
- **Automatic Size Adjustment**: The container view dynamically matches the height of your custom native ad content
- **Seamless Integration**: Works with any SwiftUI view hierarchy
- **Built-in Interaction Handling**: Preserves ad tracking while allowing custom view interactivity

## Usage

### Requesting Tracking Permission (iOS 14+)

If your app requires tracking, you must request permission using `NSUserTrackingUsageDescription`. Add the following key to your `Info.plist`:

```xml
<key>NSUserTrackingUsageDescription</key>
<string>This identifier will be used to deliver personalized ads to you</string>
```

Then, request permission in your app:

```swift
import AppTrackingTransparency
import AdSupport

func requestTrackingPermission() {
    ATTrackingManager.requestTrackingAuthorization { status in
        switch status {
        case .authorized:
            print("Tracking authorized")
        case .denied, .restricted, .notDetermined:
            print("Tracking not authorized")
        @unknown default:
            break
        }
    }
}
```

## Example Integration

### UIKit

Below is an example of how to integrate RevJetSDK into a UIKit application:

```swift
import RevJetSDK
import UIKit

class ViewController: UIViewController, RevJetTagViewDelegate {
    var tagView: RevJetTagView?
    
    let tag = Tag(
        type: .webBased,
        tag: "your_tag_id",
        key: "your_key",
        plcId: "your_placement_id",
        debugMode: .emulate,  // Enable emulation mode
        options: [.autoscale(true)]
    )

    override func viewDidLoad() {
        super.viewDidLoad()
        
        tagView = RevJetTagView(
            tag: tag,
            delegate: self
        )        
        
        tagView?.mountAdView(
            in: view,
            preset: .top()
        )
    }
    
    // MARK: - RevJetTagViewDelegate
    
    // Note: All delegate functions are optional except for `revJetTagView(_:onClick:for:)`.
    
    func revJetTagView(_ view: RevJetTagView, onBeforeLoad tag: Tag) {
        // Optional: Called before the ad starts loading.
    }
    
    func revJetTagView(_ view: RevJetTagView, onLoad tag: Tag) {
        // Optional: Called when the ad has finished loading successfully.
    }
    
    func revJetTagView(_ view: RevJetTagView, onClick url: URL, for tag: Tag) {
        // Required: Handle clicked URL.
        // This is the only required callback to handle ad clicks.
    }
    
    func revJetTagView(_ view: RevJetTagView, respondedWith response: NativeTagResponse, for tag: Tag) -> UIView {
        // Required: For native tags
        
        // Implement only for native tags
        // Parse the response and create your custom view
        struct PersonalizationData: Decodable {
            let personalization: [PersonalizationItem]
        }

        struct PersonalizationItem: Decodable {
            let id: String
            let value: String
        }

        let personalization = try! JSONDecoder().decode(
            PersonalizationData.self,
            from: response.data // Parse response raw data into a model object
        )
    
        // Build your custom ad view
        let nativeAdView = CustomAdView(personalizationData: personalization)
        return nativeAdView
    }
    
    func revJetTagView(_ view: RevJetTagView, onError error: Error, for tag: Tag) {
        // Optional: Called when an error occurs during ad loading or rendering.
    }
    
    func revJetTagView(_ view: RevJetTagView, onClose tag: Tag) {
        // Optional: Called when the user triggers the ad to close.
    }
    
    func revJetTagView(_ view: RevJetTagView, onTrackingEvent event: [String : Any], for tag: Tag) {
        // Optional: Called when the tracking event occurs on a tag.
    }
}
```

### SwiftUI

```swift
import RevJetSwiftUI
import SwiftUI

struct AdView: View {
    @StateObject var tag = Tag(
        type: .webBased,
        tag: "your_tag_id",
        key: "your_key",
        plcId: "your_placement_id",
        debugMode: .emulate,  // Enable emulation mode
        options: [.autoscale(true)],
        customParameters: [:]
    )

    var body: some View {
        RevJetTag(
            tag: tag,
            onBeforeLoad: {
                // Optional: Called before the ad starts loading.
            },
            onLoad: {
                // Optional: Called when the ad has finished loading successfully.
            },
            onClick: { url in
                // Required: Called when the ad is clicked, passing the clicked URL.
            },
            onClose: {
                // Optional: Called when the user triggers the ad to close.
            },
            onTrackingEvent: {
                // Optional: Called when the tracking event occurs on a tag.
            },
            onError: { error in
                // Optional: Called when an error occurs during ad loading or rendering.
            },
        )
        .withNativeTagContent { response in
            // Implement only for native tags
            // Parse the response and create your custom view
            struct PersonalizationData: Decodable {
                let personalization: [PersonalizationItem]
            }

            struct PersonalizationItem: Decodable {
                let id: String
                let value: String
            }
    
            let personalization = try! JSONDecoder().decode(
                PersonalizationData.self,
                from: response.data // Parse response raw data into a model object
            )
            
            // Return composed view
            CustomNativeAd(personalizationData: personalization)
        }
    }
    
    @ViewBuilder
    func CustomNativeAd(personalizationData: PersonalizationData) -> some View {
        // Your implementation
    }
}
```

### `Tag` Implementation Details

The `Tag` class is the core component of the RevJetSDK, responsible for managing the lifecycle of an ad tag. It is an `ObservableObject` that binds to the underlying model (`TagProtocol`) and propagates state changes and events to the UI.

#### Key Features:
- **State Management**: The `Tag` class manages the loading state (`isLoading`, `isLoaded`, `isClosedByUser`) and propagates these states to the UI using Combine's `@Published` properties.
- **Event Handling**: The class provides event handlers (`onBeforeLoad`, `onLoad`, `onClick`, etc.) that allow developers to respond to key events during the tag's lifecycle.
- **Model Binding**: The `Tag` class binds to an underlying model (`NativeTag` or `WebBasedTag`) that implements the `TagProtocol`. This allows the `Tag` class to abstract away the implementation details of different tag types.
- **Method Chaining**: Method `preload()` returns `Self`, enabling method chaining for a more fluent API.
