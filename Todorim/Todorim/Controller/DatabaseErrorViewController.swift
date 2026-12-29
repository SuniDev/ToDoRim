//
//  DatabaseErrorViewController.swift
//  Todorim
//

import UIKit

/// DB를 열지 못했을 때 앱을 종료하는 대신 보여 주는 안내 화면.
/// 이 화면에서는 저장된 파일을 바꾸거나 지우지 않는다.
class DatabaseErrorViewController: UIViewController {
    
    private let retryHandler: () -> Void
    
    init(retryHandler: @escaping () -> Void) {
        self.retryHandler = retryHandler
        super.init(nibName: nil, bundle: nil)
    }
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        
        let titleLabel = makeLabel(text: L10n.DatabaseError.title, style: .title2, color: .label)
        let messageLabel = makeLabel(text: L10n.DatabaseError.message, style: .body, color: .secondaryLabel)
        
        var retryConfiguration = UIButton.Configuration.filled()
        retryConfiguration.title = L10n.DatabaseError.retry
        let retryButton = UIButton(configuration: retryConfiguration, primaryAction: UIAction { [weak self] _ in
            self?.retryHandler()
        })
        
        var contactConfiguration = UIButton.Configuration.plain()
        contactConfiguration.title = L10n.DatabaseError.contact
        let contactButton = UIButton(configuration: contactConfiguration, primaryAction: UIAction { [weak self] _ in
            self?.openMail()
        })
        
        let stackView = UIStackView(arrangedSubviews: [titleLabel, messageLabel, retryButton, contactButton])
        stackView.axis = .vertical
        stackView.spacing = 16
        stackView.setCustomSpacing(32, after: messageLabel)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stackView)
        
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor, constant: 8),
            stackView.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor, constant: -8),
            stackView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    private func makeLabel(text: String, style: UIFont.TextStyle, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }
    
    private func openMail() {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = Constants.appMail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "[\(Constants.appName) 문의] 할 일을 불러오지 못함 (\(Constants.appVersion))")
        ]
        if let url = components.url {
            UIApplication.shared.open(url)
        }
    }
}
