//
//  IntroTests.swift
//  TodorimTests
//

import XCTest
import FirebaseRemoteConfig
@testable import Todorim

/// 스플래시의 업데이트 확인. Firebase의 응답을 가로채 원하는 시점에 원하는 버전을 돌려준다.
final class IntroTests: XCTestCase {
    
    private typealias FetchCompletion = @convention(block) (Int, NSError?) -> Void
    private typealias ActivateCompletion = @convention(block) (Bool, NSError?) -> Void
    
    private final class FakeValue: RemoteConfigValue {
        private let text: String
        init(_ text: String) { self.text = text }
        override var stringValue: String { return text }
    }
    
    private var database: TestDatabase!
    private var defaults: UserDefaultsRestorer!
    private var navigation: MainNavigationController!
    private var pendingFetches: [FetchCompletion] = []
    private var forceVersion = "1.0.0"
    private var latestVersion = "1.0.0"
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = UserDefaultsRestorer(.isInit, .isInitYn, .isLegacyNotiMigrated)
        
        let fetch: @convention(block) (AnyObject, @escaping FetchCompletion) -> Void = { [weak self] _, completion in self?.pendingFetches.append(completion) }
        try replaceMethod("fetchWithCompletionHandler:", with: fetch)
        // 실제 SDK처럼 백그라운드 스레드로 응답한다.
        let activate: @convention(block) (AnyObject, @escaping ActivateCompletion) -> Void = { _, completion in DispatchQueue.global().async { completion(true, nil) } }
        try replaceMethod("activateWithCompletion:", with: activate)
        let value: @convention(block) (AnyObject, String) -> RemoteConfigValue = { [weak self] _, key in
            return FakeValue((key.hasPrefix("forceUpdateVersion") ? self?.forceVersion : self?.latestVersion) ?? "")
        }
        try replaceMethod("configValueForKey:", with: value)
    }
    
    override func tearDown() {
        navigation?.view.window?.isHidden = true
        defaults.restore()
        super.tearDown()
    }
    
    private func replaceMethod(_ selector: String, with block: Any) throws {
        let method = try XCTUnwrap(class_getInstanceMethod(RemoteConfig.self, NSSelectorFromString(selector)))
        let original = method_setImplementation(method, imp_implementationWithBlock(block))
        addTeardownBlock { method_setImplementation(method, original) }
    }
    
    // MARK: - 조작
    private func openIntro() throws {
        database = try TestDatabase(.live113FromV101)
        let manager = try database.open()
        let service = InitializationService(groupRepository: RealmGroupRepository(realmManager: manager), todoRepository: RealmTodoRepository(realmManager: manager),
                                            notificationManager: NotificationManager(center: FakeNotificationCenter()))
        let viewController = try instantiate("Intro", as: IntroViewController.self)
        viewController.inject(initService: service)
        navigation = MainNavigationController(rootViewController: viewController)
        navigation.isNavigationBarHidden = true
        
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        window.rootViewController = navigation
        window.isHidden = false
        window.layoutIfNeeded()
        runMainQueue()
        XCTAssertEqual(pendingFetches.count, 1)
    }
    
    private func respond(force: String = "1.0.0", latest: String = "1.0.0", error: NSError? = nil) {
        forceVersion = force
        latestVersion = latest
        let status: RemoteConfigFetchStatus = error == nil ? .success : .failure
        pendingFetches.removeFirst()(status.rawValue, error)
    }
    
    private func wait(_ seconds: TimeInterval, until condition: () -> Bool = { false }) {
        let limit = Date().addingTimeInterval(seconds)
        while Date() < limit && !condition() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }
    
    private var home: HomeViewController? { return navigation.viewControllers.first as? HomeViewController }
    private var alert: UIAlertController? { return navigation.presentedViewController as? UIAlertController }
    
    private func assertStaysOnIntro(for seconds: TimeInterval, line: UInt = #line) {
        wait(seconds, until: { home != nil })
        XCTAssertTrue(navigation.viewControllers.first is IntroViewController, line: line)
    }
    
    private func assertStaysOnHome(_ expected: HomeViewController?, for seconds: TimeInterval, line: UInt = #line) {
        XCTAssertNotNil(expected, line: line)
        wait(seconds, until: { home !== expected })
        XCTAssertTrue(home === expected, "홈으로 두 번 넘어가면 안 된다.", line: line)
        XCTAssertEqual(navigation.viewControllers.count, 1, line: line)
    }
    
    // MARK: - 제때 온 응답
    func testMovesToHomeOnceWhenUpToDate() throws {
        try openIntro()
        respond()
        wait(1, until: { home != nil })
        assertStaysOnHome(home, for: 3.5)
        XCTAssertNil(alert)
    }
    
    func testMovesToHomeWhenRequestFails() throws {
        try openIntro()
        respond(force: "99.0.0", error: NSError(domain: "test", code: 1))
        wait(1, until: { home != nil })
        XCTAssertNotNil(home)
        runMainQueue()
        XCTAssertNil(alert)
    }
    
    func testForceUpdateKeepsUserOnIntro() throws {
        try openIntro()
        respond(force: "99.0.0", latest: "99.0.0")
        wait(2, until: { alert != nil })
        XCTAssertEqual(alert?.title, L10n.Alert.ForceUpdate.title)
        XCTAssertEqual(alert?.message, L10n.Alert.ForceUpdate.message)
        XCTAssertEqual(alert?.actions.map { $0.title }, [L10n.Alert.Button.update])
        assertStaysOnIntro(for: 3.5)
        XCTAssertNotNil(alert)
    }
    
    /// 최신 업데이트 안내를 보는 동안 제한 시간이 지나도 화면이 넘어가지 않는다.
    func testLatestUpdateWaitsForAnswer() throws {
        try openIntro()
        respond(latest: "99.0.0")
        wait(2, until: { alert != nil })
        XCTAssertEqual(alert?.title, L10n.Alert.LatestUpdate.title)
        XCTAssertEqual(alert?.actions.map { $0.title }, [L10n.Alert.Button.update, L10n.Alert.Button.later])
        assertStaysOnIntro(for: 3.5)
        XCTAssertNotNil(alert)
    }
    
    // MARK: - 늦게 온 응답
    func testMovesToHomeAfterThreeSecondsWithoutResponse() throws {
        let start = Date()
        try openIntro()
        assertStaysOnIntro(for: 2.5 - Date().timeIntervalSince(start))
        wait(2, until: { home != nil })
        XCTAssertNotNil(home)
        XCTAssertLessThan(Date().timeIntervalSince(start), 4.5)
        
        // 최신 업데이트는 다음 실행 때 안내한다.
        respond(latest: "99.0.0")
        assertStaysOnHome(home, for: 1)
        XCTAssertNil(alert)
    }
    
    func testLateForceUpdateIsShownOnHomeOnce() throws {
        try openIntro()
        wait(5, until: { home != nil })
        let firstHome = home
        respond(force: "99.0.0")
        wait(2, until: { alert != nil })
        XCTAssertEqual(alert?.title, L10n.Alert.ForceUpdate.title)
        
        // 앱으로 돌아올 때의 확인까지 겹쳐도 한 번만 띄운다.
        let firstAlert = alert
        Alert.showForceUpdate(on: navigation)
        assertStaysOnHome(firstHome, for: 1)
        XCTAssertTrue(alert === firstAlert)
        XCTAssertNil(firstAlert?.presentedViewController)
    }
    
    /// 그사이 설정 화면을 열었어도 강제 업데이트를 안내한다.
    func testLateForceUpdateIsShownOverOpenedScreen() throws {
        try openIntro()
        wait(5, until: { home != nil })
        let sheet = UIViewController()
        sheet.modalPresentationStyle = .pageSheet
        home?.present(sheet, animated: false)
        runMainQueue()
        XCTAssertTrue(navigation.presentedViewController === sheet)
        
        respond(force: "99.0.0")
        wait(2, until: { sheet.presentedViewController != nil })
        XCTAssertEqual((sheet.presentedViewController as? UIAlertController)?.title, L10n.Alert.ForceUpdate.title)
        
        // 안내를 닫고 돌아오면 다시 안내한다.
        wait(1)
        sheet.dismiss(animated: false)
        wait(2, until: { sheet.presentedViewController == nil })
        XCTAssertNil(sheet.presentedViewController)
        Alert.showForceUpdate(on: navigation)
        wait(2, until: { sheet.presentedViewController != nil })
        XCTAssertNotNil(sheet.presentedViewController)
    }
    
    /// 열어 둔 화면이 닫히는 순간에 응답이 와도 안내가 빠지지 않는다.
    func testLateForceUpdateIsShownWhileScreenIsClosing() throws {
        try openIntro()
        wait(5, until: { home != nil })
        let sheet = UIViewController()
        sheet.modalPresentationStyle = .pageSheet
        home?.present(sheet, animated: true)
        wait(2)
        XCTAssertTrue(navigation.presentedViewController === sheet)
        
        sheet.dismiss(animated: true)
        XCTAssertTrue(sheet.isBeingDismissed)
        Alert.showForceUpdate(on: navigation)
        wait(3, until: { alert != nil })
        XCTAssertEqual(alert?.title, L10n.Alert.ForceUpdate.title)
    }
}
