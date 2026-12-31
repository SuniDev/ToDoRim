//
//  Alert.swift
//  Todorim
//
//  Created by suni on 8/24/24.
//

import UIKit

class Alert {
    static func showDestructive(_ viewController: UIViewController,
                                title: String? = "",
                                message: String? = "",
                                cancelTitle: String = L10n.Alert.Button.cancel,
                                destructiveTitle: String = L10n.Alert.Button.delete,
                                cancelHandler: (() -> Void)? = nil,
                                destructiveHandler: (() -> Void)? = nil) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            
            let cancelAction = UIAlertAction(title: cancelTitle, style: .default) { _ in
                alert.dismiss(animated: true)
                cancelHandler?()
            }
            let destructiveAction = UIAlertAction(title: destructiveTitle, style: .destructive) { _ in
                destructiveHandler?()
            }
            alert.addAction(cancelAction)
            alert.addAction(destructiveAction)
            
            viewController.present(alert, animated: true)
        }
    }
    
    static func showCancelAndDone(_ viewController: UIViewController,
                                  title: String? = "",
                                  message: String? = "",
                                  cancelTitle: String = L10n.Alert.Button.cancel,
                                  doneTitle: String = L10n.Alert.Button.done,
                                  cancelHandler: (() -> Void)? = nil,
                                  doneHandler: (() -> Void)? = nil) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            
            let cancelAction = UIAlertAction(title: cancelTitle, style: .cancel) { _ in
                alert.dismiss(animated: true)
                cancelHandler?()
            }
            let doneAction = UIAlertAction(title: doneTitle, style: .default) { _ in
                alert.dismiss(animated: true)
                doneHandler?()
            }
            alert.addAction(cancelAction)
            alert.addAction(doneAction)
            
            viewController.present(alert, animated: true)
        }
    }
    
    static func showDone(_ viewController: UIViewController,
                         title: String? = "",
                         message: String? = "",
                         doneTitle: String? = L10n.Alert.Button.done,
                         doneHandler: (() -> Void)? = nil,
                         withDismiss: Bool = true) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            
            let doneAction = UIAlertAction(title: doneTitle, style: .default) { _ in
                if withDismiss {
                    alert.dismiss(animated: true)
                }
                doneHandler?()
            }
            alert.addAction(doneAction)
            
            viewController.present(alert, animated: true)
        }
    }
    
    private static weak var forceUpdateAlert: UIAlertController?
    
    /// 강제 업데이트 안내. 다른 화면이 떠 있으면 그 위에 띄우고, 이미 안내하고 있으면 겹쳐 띄우지 않는다.
    static func showForceUpdate(on rootViewController: UIViewController) {
        DispatchQueue.main.async {
            var topViewController = rootViewController
            while let presented = topViewController.presentedViewController, !presented.isBeingDismissed {
                guard presented !== forceUpdateAlert else { return }
                topViewController = presented
            }
            
            let alert = UIAlertController(title: L10n.Alert.ForceUpdate.title, message: L10n.Alert.ForceUpdate.message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.Alert.Button.update, style: .default) { _ in
                AnalyticsManager.shared.logEvent(.TAP_UPDATE_GO)
                Utils.moveAppStore()
            })
            topViewController.present(alert, animated: true)
            forceUpdateAlert = alert
        }
    }
    
    static func showError(_ viewController: UIViewController,
                          title: String = "",
                          doneHandler: (() -> Void)? = nil) {
        AnalyticsManager.shared.logEvent(
            .ALERT_ERROR,
            parameters: [.ERROR_TITLE: title]
        )
        Alert.showDone(
            viewController,
            title: L10n.Alert.Error.title(title),
            message: L10n.Alert.Error.message,
            doneHandler: doneHandler
        )
    }
    
}
