//
//  IntroViewController.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import UIKit

class IntroViewController: BaseViewController {
    
    // MARK: - Dependencies
    private var initService: InitializationService?
    
    // MARK: - Data
    /// 업데이트 확인을 기다리는 최대 시간. 응답이 늦어도 할 일을 볼 수 있어야 한다.
    private let updateCheckTimeLimit: TimeInterval = 3
    private var isUpdateCheckFinished = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        checkAppStatus()
    }
    
    // MARK: - 의존성 주입 메서드
    func inject(initService: InitializationService) {
        self.initService = initService
    }
    
    func checkAppStatus() {
        if Utils.isJailbroken() {
            Alert.showDone(
                self,
                title: L10n.Alert.Jailbroken.title,
                doneHandler: {
                    exit(0)
                }, withDismiss: false)
        } else {
            checkForUpdate()
        }
    }
    
    private func checkForUpdate() {
        Utils.initConfig()
        Utils.checkForUpdate { [weak self, weak navigationController] appUpdate, _ in
            // 응답은 백그라운드 스레드로도 온다. 제한 시간과 겹쳐도 한 번만 넘어가도록 메인 스레드에서 처리한다.
            DispatchQueue.main.async {
                if let self, !self.isUpdateCheckFinished {
                    self.isUpdateCheckFinished = true
                    self.handleUpdate(appUpdate)
                } else if appUpdate == .forceUpdate, let navigationController {
                    // 이미 홈으로 넘어갔으면 강제 업데이트만 안내한다. 최신 업데이트는 다음 실행 때 안내한다.
                    Alert.showForceUpdate(on: navigationController)
                }
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + updateCheckTimeLimit) { [weak self] in
            guard let self, !self.isUpdateCheckFinished else { return }
            self.isUpdateCheckFinished = true
            self.moveToHome()
        }
    }
    
    private func handleUpdate(_ appUpdate: Utils.AppUpdate) {
        switch appUpdate {
        case .forceUpdate:
            Alert.showForceUpdate(on: self)
        case .latestUpdate:
            Alert.showCancelAndDone(
                self,
                title: L10n.Alert.LatestUpdate.title,
                message: L10n.Alert.LatestUpdate.message,
                cancelTitle: L10n.Alert.Button.update,
                doneTitle: L10n.Alert.Button.later,
                cancelHandler: { [weak self] in
                    AnalyticsManager.shared.logEvent(.TAP_UPDATE_GO)
                    self?.moveToHome()
                    Utils.moveAppStore()
                }, doneHandler: { [weak self] in
                    AnalyticsManager.shared.logEvent(.TAP_UPDATE_LATER)
                    self?.moveToHome()
                })
        case .none:
            moveToHome()
        }
    }
    
    // MARK: - Data 설정
    override func fetchData() {
        initService?.initializeData()
    }
    
    // MARK: - Navigation
    func moveToHome() {
        guard let groupRepository = initService?.groupRepository, let todoRepository = initService?.todoRepository else { return }
        let service = HomeService(groupRepository: groupRepository, todoRepository: todoRepository)
        
        performUIUpdatesOnMain {
            guard let viewController = UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "HomeViewController") as? HomeViewController else { return }
            
            viewController.inject(service: service)
        
            self.navigationController?.setViewControllers([viewController], animated: false)
        }
    }
}
