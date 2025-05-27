import RevJetSDKSwiftUI
//
//  RevJetSampleView.swift
//  RevJetSample
//
//  Created by Yulian Baranetskyy on 10.02.2025.
//
import SwiftUI

struct RevJetSampleView: View {
  @Environment(\.openURL) var openURL

  // State for handling URL alerts
  @State private var showOpenURLAlert = false
  @State var url: URL? {
    didSet {
      // Show alert when a new URL is set
      showOpenURLAlert = url != nil
    }
  }

  // Tag instance with predefined options and custom options
  @StateObject var webBasedTag1 = Tag(
    type: .webBased,
    tag: "tag291317",
    key: "05c",
    plcId: "181905075",
    debugMode: .emulate,
    options: [
      .autoscale(true, mode: .bestFit)
    ],
    customParameters: [:]
  )

  // Another tag instance with additional custom parameters
  @StateObject var webBasedTag2 = Tag(
    type: .webBased,
    tag: "tag390451",
    key: "7c2",
    plcId: "266512461",
    isScrollEnabled: true,
    debugMode: .emulate,
    options: [
      .responsive(true),
      .responsiveHeight(ResponsiveDimension.dynamic),
    ],
    customParameters: [:]
  )

  @StateObject var nativeTag = Tag(
    type: .native,
    tag: "tag355022",
    key: "b37",
    reloadsOnReachable: true,
    debugMode: .emulate,
    options: []
  )

  var body: some View {
    NavigationStack {
      List {
        Group {
          // Ad section that loads on display (no preloading)
          Section(header: Text("Native tag - preload: false, sized according to content")) {
            RevJetTag(
              tag: nativeTag,
              onBeforeLoad: {
                // Callback before the tag starts loading (Optional)
              },
              onLoad: {
                // Callback after the tag has loaded (Optional)
              },
              onClick: { clickedURL in
                url = clickedURL  // Capture clicked ad URL
              }
            )
            .withNativeTagContent { response in
              WildfirePreventionView(response: response)
            }
          }

          Section(header: Text("JS, preload: false, updateDynamicHeight: \(webBasedTag2.updateDynamicHeight)")) {
            if !webBasedTag2.isClosedByUser {
              RevJetTag(
                tag: webBasedTag2,
                onClick: { clickedURL in
                  url = clickedURL  // Capture clicked ad URL
                }
              )
              .frame(height: 400)
            }
          }

          if !webBasedTag1.isClosedByUser {
            Section(header: Text("JS, preload: true, updateDynamicHeight: \(webBasedTag1.updateDynamicHeight)")) {
              if webBasedTag1.isLoaded, !webBasedTag1.isLoading {
                // Display ad only after it has fully loaded
                RevJetTag(
                  tag: webBasedTag1,
                  onClick: { clickedURL in
                    url = clickedURL  // Capture clicked ad URL
                  }
                )
                .frame(height: 270)
              } else {
                if webBasedTag1.isLoading {
                  // Show loading indicator while the ad is loading
                  ProgressView()
                    .frame(
                      maxWidth: .infinity,
                      alignment: .center
                    )
                } else {
                  // Button to load the ad if it's not already loaded

                  Button {
                    webBasedTag1.preload(
                      onBeforeLoad: {
                        // Callback before the tag starts loading (Optional)
                      },
                      onLoad: {
                        // Callback after the tag has loaded (Optional)
                      }
                    )
                  } label: {
                    Text("Load tag")
                  }
                  .buttonStyle(.borderedProminent)
                  .frame(
                    maxWidth: .infinity,
                    alignment: .center
                  )
                }
              }
            }
          }
        }
      }
      .navigationTitle("RevJet Tag")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        // Button to refresh ads
        Button {
          webBasedTag1.isLoaded = false
          webBasedTag2.reload()  // Reload tag2
          nativeTag.reload()
        } label: {
          Label("Refresh", systemImage: "arrow.clockwise")
        }
      }
      .alert(
        "Open URL?",
        isPresented: $showOpenURLAlert,
        actions: {
          Button("Open") {
            if let url {
              openURL(url)  // Open the clicked ad URL
              self.url = nil
            }
          }
          Button("Cancel", role: .cancel) {
            self.url = nil
          }
        }
      ) {
        // Show the URL in the alert
        Text(self.url?.absoluteString ?? "")
      }
    }
  }

  // Move these declarations outside the view builder
  struct PersonalizationData: Decodable {
    let personalization: [PersonalizationItem]
  }

  struct PersonalizationItem: Decodable {
    let id: String
    let type: String
    let value: String
    let elpID: String
    let persType: String

    enum CodingKeys: String, CodingKey {
      case id, type, value
      case elpID = "elp_id"
      case persType = "pers_type"
    }
  }

  @ViewBuilder
  func WildfirePreventionView(response: NativeTagResponse) -> some View {
    if let personalization = try? JSONDecoder().decode(PersonalizationData.self, from: response.data),
      let buttonTitle = personalization.personalization.first(where: { $0.id == "el250348828" })?.value,
      let headline = personalization.personalization.first(where: { $0.id == "el250343824" })?.value,
      let logoURL = personalization.personalization.first(where: { $0.id == "el250343827" })?.value
    {

      VStack(spacing: 20) {
        HStack(alignment: .center, spacing: 10) {
          AsyncImage(url: URL(string: logoURL)) { phase in
            switch phase {
            case let .success(image):
              image
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
            @unknown default:
              EmptyView()
            }
          }

          Text(headline)
            .font(.system(size: 20, weight: .bold))
            .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        Button {
          let buttonURL = "https://www.google.com"
          nativeTag.goToLP(buttonURL)
        } label: {
          Text(buttonTitle)
            .foregroundStyle(.white)
            .padding(10)
            .background(.blue)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)  // Removes automatic highlight effects
      }
      .padding(25)
      .background(.white)
      .border(.black, width: 1)
    } else {
      EmptyView()
    }
  }

}

#Preview {
  RevJetSampleView()
}
