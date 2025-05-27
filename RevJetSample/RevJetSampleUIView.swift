//
//  RevJetSampleUIView.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 14.03.2025.
//

import RevJetSDK
import SwiftUI
import UIKit

class RevJetSampleUIView: UIViewController, RevJetTagViewDelegate {

  var tagView: RevJetTagView?

  var tag: Tag?

  override func viewDidLoad() {
    super.viewDidLoad()

    tag = Tag(
      type: .native,
      tag: "tag355022",
      key: "b37",
      debugMode: .emulate,
      options: []
    )

    let tagView = RevJetTagView(
      tag: tag!,
      delegate: self
    )

    self.tagView = tagView

    tagView.mountAdView(
      in: view,
      preset: .bottom()
    )
  }

  func createWildfirePreventionView(
    response: NativeTagResponse
  ) -> UIView {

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

    let personalization = try! JSONDecoder().decode(
      PersonalizationData.self,
      from: response.data
    )

    let buttonTitle = personalization.personalization.first(where: { $0.id == "el250348828" })!.value
    let headline = personalization.personalization.first(where: { $0.id == "el250343824" })!.value
    let logoURL = personalization.personalization.first(where: { $0.id == "el250343827" })!.value

    let containerView = UIView()
    containerView.backgroundColor = .white
    containerView.clipsToBounds = true
    containerView.layer.borderColor = UIColor.black.cgColor
    containerView.layer.borderWidth = 1

    let verticalStackView = UIStackView()
    verticalStackView.axis = .vertical
    verticalStackView.alignment = .center
    verticalStackView.spacing = 20
    verticalStackView.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(verticalStackView)

    let horizontalStackView = UIStackView()
    horizontalStackView.axis = .horizontal
    horizontalStackView.alignment = .leading
    horizontalStackView.spacing = 10
    horizontalStackView.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(verticalStackView)

    // Logo image view
    let logoImageView = UIImageView()
    logoImageView.contentMode = .scaleAspectFit
    logoImageView.translatesAutoresizingMaskIntoConstraints = false
    logoImageView.widthAnchor.constraint(equalToConstant: 80).isActive = true

    if let url = URL(string: logoURL) {
      URLSession.shared.dataTask(with: url) { data, _, _ in
        if let data = data, let image = UIImage(data: data) {
          DispatchQueue.main.async {
            logoImageView.image = image
          }
        }
      }.resume()
    }

    let headerLabel = UILabel()
    headerLabel.text = headline
    headerLabel.font = .boldSystemFont(ofSize: 20)
    headerLabel.textAlignment = .center
    headerLabel.numberOfLines = 0

    let actionButton = UIButton(type: .system)
    actionButton.setTitle(buttonTitle, for: .normal)
    actionButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .regular)
    actionButton.backgroundColor = .systemBlue
    actionButton.setTitleColor(.white, for: .normal)
    actionButton.layer.cornerRadius = 8
    actionButton.contentEdgeInsets = UIEdgeInsets(
      top: 10,
      left: 10,
      bottom: 10,
      right: 10
    )
    actionButton.addAction(
      UIAction(handler: { [weak self] _ in
        let buttonURL = "https://www.google.com"
        self?.tag?.goToLP(buttonURL)
      }),
      for: .touchUpInside
    )

    horizontalStackView.addArrangedSubview(logoImageView)
    horizontalStackView.addArrangedSubview(headerLabel)

    verticalStackView.addArrangedSubview(horizontalStackView)
    verticalStackView.addArrangedSubview(actionButton)

    NSLayoutConstraint.activate([
      verticalStackView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 25),
      verticalStackView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
      verticalStackView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
      verticalStackView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -25),
    ])

    return containerView
  }

  func showURLOpenConfirmation(url: URL?) {
    guard let url = url else { return }

    let alertController = UIAlertController(
      title: "Open URL?",
      message: url.absoluteString,
      preferredStyle: .alert
    )

    // Open action
    let openAction = UIAlertAction(title: "Open", style: .default) { _ in
      UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
    alertController.addAction(openAction)

    // Cancel action
    let cancelAction = UIAlertAction(title: "Cancel", style: .cancel) { _ in }
    alertController.addAction(cancelAction)

    // Present the alert
    if let viewController = UIApplication.shared.keyWindow?.rootViewController {
      viewController.present(alertController, animated: true, completion: nil)
    }
  }

  // MARK: - RevJetTagViewDelegate

  func revJetTagView(_ view: RevJetTagView, onBeforeLoad tag: Tag) {
    print("Preview: Before load for tag: \(tag)")
  }

  func revJetTagView(_ view: RevJetTagView, onLoad tag: Tag) {
    print("Preview: Loaded for tag: \(tag)")
  }

  func revJetTagView(_ view: RevJetTagView, respondedWith response: NativeTagResponse, for tag: Tag) -> UIView {
    print("Preview: Native tag: \(tag) responded with: \(response)")

    return createWildfirePreventionView(response: response)
  }

  func revJetTagView(_ view: RevJetTagView, onClick url: URL, for tag: Tag) {
    print("Preview: Clicked URL: \(url) for tag: \(tag)")

    showURLOpenConfirmation(url: url)
  }

  func revJetTagView(_ view: RevJetTagView, onError error: Error, for tag: Tag) {
    print("Preview: Error: \(error) for tag: \(tag)")
  }

  func revJetTagView(_ view: RevJetTagView, onClose tag: Tag) {
    print("Preview: Closed tag: \(tag)")
  }

  func revJetTagView(_ view: RevJetTagView, onTrackingEvent event: [String: Any], for tag: Tag) {
    print("Preview: Tracking event: \(event)")
  }
}

// Wrapper to use UIViewController in SwiftUI Preview
struct RevJetSampleUIKitVCWrapper: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> RevJetSampleUIView {
    return RevJetSampleUIView()
  }

  func updateUIViewController(_ uiViewController: RevJetSampleUIView, context: Context) {}
}

#Preview {
  RevJetSampleUIKitVCWrapper()
}
