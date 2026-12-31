//
//  InterstitialAdTests.swift
//  TodorimTests
//

import XCTest
import GoogleMobileAds
@testable import Todorim

/// 할 일과 그룹을 저장한 뒤의 전면 광고. 광고 SDK의 불러오기를 가로채므로 실제 광고는 요청하지 않는다.
final class InterstitialAdTests: XCTestCase {
    
    private typealias LoadCompletion = @convention(block) (GADInterstitialAd?, NSError?) -> Void
    
    private final class FakeAd: GADInterstitialAd {
        private(set) var presentCount = 0
        override func present(fromRootViewController rootViewController: UIViewController?) { presentCount += 1 }
        func dismiss() { fullScreenContentDelegate?.adDidDismissFullScreenContent?(self) }
        func fail() { fullScreenContentDelegate?.ad?(self, didFailToPresentFullScreenContentWithError: NSError(domain: "ad", code: 1)) }
    }
    
    private enum LoadResult { case success, failure, pending }
    
    private final class Delegate: WriteTodoViewControllerDelegate, WriteGroupViewControllerDelegate {
        var calls: [String] = []
        func completeWriteTodo(todo: TodoItem) { calls.append("새 할 일") }
        func completeEditTodo(todo: TodoItem) { calls.append("할 일 수정") }
        func completeWriteGroup(group: TodoGroup) { calls.append("새 그룹") }
        func completeEditGroup(group: TodoGroup) { calls.append("그룹 수정") }
        func completeDeleteGroup() { calls.append("그룹 삭제") }
    }
    
    /// 열어 둔 작성 화면 하나
    private struct Screen {
        let name: String
        let viewController: UIViewController
        let navigation: UINavigationController
        let window: UIWindow
        let saveAction: String
        let adUnitID: String
        let successEvent: String
        let delegate = Delegate()
        
        func tap(_ action: String) { viewController.perform(NSSelectorFromString(action), with: UIButton()) }
        func save() { tap(saveAction) }
        func close() { tap("tappedCloseButton:") }
    }
    
    private static let names = ["새 할 일", "할 일 수정", "새 그룹", "그룹 수정"]
    
    private var database: TestDatabase!
    private var groupRepository: RealmGroupRepository!
    private var todoRepository: RealmTodoRepository!
    private var notificationManager: NotificationManager!
    private var defaults: UserDefaultsRestorer!
    private var requestedIDs: [String] = []
    private var loadResult = LoadResult.success
    private var pendingCompletion: LoadCompletion?
    private var ad: FakeAd!
    private var events: [String] = []
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = UserDefaultsRestorer(.isAdsRemoved, .showAdsCount, .writeTodoCount)
        
        let load: @convention(block) (AnyObject, String, AnyObject?, @escaping LoadCompletion) -> Void = { [weak self] _, adUnitID, _, completion in
            guard let self else { return }
            requestedIDs.append(adUnitID)
            switch loadResult {
            case .success: completion(ad, nil)
            case .failure: completion(nil, NSError(domain: "ad", code: 1))
            case .pending: pendingCompletion = completion
            }
        }
        try replaceClassMethod("GADInterstitialAd", "loadWithAdUnitID:request:completionHandler:", with: load)
        let logEvent: @convention(block) (AnyObject, String, AnyObject?) -> Void = { [weak self] _, name, _ in self?.events.append(name) }
        try replaceClassMethod("FIRAnalytics", "logEventWithName:parameters:", with: logEvent)
    }
    
    override func tearDown() {
        defaults.restore()
        super.tearDown()
    }
    
    private func replaceClassMethod(_ className: String, _ selector: String, with block: Any) throws {
        let type: AnyClass = try XCTUnwrap(NSClassFromString(className))
        let method = try XCTUnwrap(class_getClassMethod(type, NSSelectorFromString(selector)))
        let original = method_setImplementation(method, imp_implementationWithBlock(block))
        addTeardownBlock { method_setImplementation(method, original) }
    }
    
    private var showAdsCount: Int? { return UserDefaultStorage.getObject(forKey: .showAdsCount) as? Int }
    
    /// 저장한 횟수가 count인 사용자가 작성 화면을 연다.
    private func open(_ name: String, count: Int?, isAdsRemoved: Bool = false, load: LoadResult = .success) throws -> Screen {
        UserDefaultStorage.set(count, forKey: .showAdsCount)
        UserDefaultStorage.set(isAdsRemoved, forKey: .isAdsRemoved)
        loadResult = load
        requestedIDs = []
        ad = FakeAd()
        database = try TestDatabase(.live113FromV101)
        let manager = try database.open()
        groupRepository = RealmGroupRepository(realmManager: manager)
        todoRepository = RealmTodoRepository(realmManager: manager)
        notificationManager = NotificationManager(center: FakeNotificationCenter())
        
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let navigation = UINavigationController()
        window.rootViewController = navigation
        window.isHidden = false
        addTeardownBlock { window.isHidden = true }
        
        let screen: Screen
        if name.contains("할 일") {
            let viewController = try instantiate("Todo", as: WriteTodoViewController.self)
            viewController.inject(service: WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
            viewController.todo = name == "할 일 수정" ? todoRepository.fetchTodos().first : nil
            viewController.group = groupRepository.fetchGroup(id: 2)
            screen = Screen(name: name, viewController: viewController, navigation: navigation, window: window, saveAction: "tappedCompleteButton:",
                            adUnitID: Constants.gadTodoID, successEvent: name == "할 일 수정" ? "SUCCESS_EDIT_TODO" : "SUCCESS_WRITE_TODO")
            viewController.delegate = screen.delegate
        } else {
            let viewController = try instantiate("Group", as: WriteGroupViewController.self)
            viewController.inject(service: WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
            viewController.group = name == "그룹 수정" ? groupRepository.fetchGroup(id: 2) : nil
            screen = Screen(name: name, viewController: viewController, navigation: navigation, window: window, saveAction: name == "그룹 수정" ? "tappedEditButton:" : "tappedAddButton:",
                            adUnitID: Constants.gadGroupID, successEvent: name == "그룹 수정" ? "SUCCESS_EDIT_GROUP" : "SUCCESS_WRITE_GROUP")
            viewController.delegate = screen.delegate
        }
        // 화면을 두 번 닫으면 아래 화면까지 닫히는지 보려고 두 장을 깔아 둔다.
        navigation.setViewControllers([UIViewController(), UIViewController(), screen.viewController], animated: false)
        screen.viewController.loadViewIfNeeded()
        runMainQueue()
        (screen.viewController as? WriteTodoViewController)?.titleTextField.text = "제목"
        (screen.viewController as? WriteGroupViewController)?.textfield.text = "제목"
        events = []
        return screen
    }
    
    private func assertWaiting(_ screen: Screen, count: Int?, line: UInt = #line) {
        runMainQueue()
        XCTAssertEqual(screen.delegate.calls, [], screen.name, line: line)
        XCTAssertEqual(showAdsCount, count, screen.name, line: line)
        XCTAssertEqual(screen.navigation.viewControllers.count, 3, screen.name, line: line)
    }
    
    /// 저장을 알리고, 횟수를 올리고, 화면을 닫는 일이 한 번씩만 일어났는지 확인한다.
    private func assertFinishedOnce(_ screen: Screen, count: Int, events expectedEvents: [String], line: UInt = #line) {
        let limit = Date().addingTimeInterval(3)
        repeat { runMainQueue() } while screen.navigation.viewControllers.count > 2 && Date() < limit
        XCTAssertEqual(screen.delegate.calls, [screen.name], line: line)
        XCTAssertEqual(showAdsCount, count, screen.name, line: line)
        XCTAssertEqual(screen.navigation.viewControllers.count, 2, screen.name, line: line)
        XCTAssertEqual(events, expectedEvents, screen.name, line: line)
    }
    
    // MARK: - 불러오기
    func testAdIsLoadedOnEveryFifthSave() throws {
        // 디버그 빌드는 두 화면이 같은 테스트용 광고 ID를 쓴다.
        XCTAssertFalse(Constants.gadTodoID.isEmpty)
        XCTAssertFalse(Constants.gadGroupID.isEmpty)
        
        for name in Self.names {
            for count in [nil, 0, 1, 4, 5, 6, 10] {
                let isTurn = count.map { $0 % 5 == 0 } ?? false
                let screen = try open(name, count: count)
                XCTAssertEqual(requestedIDs, isTurn ? [screen.adUnitID] : [], "\(name) \(count ?? -1)")
                _ = try open(name, count: count, isAdsRemoved: true)
                XCTAssertEqual(requestedIDs, [], "광고 제거를 구매한 사용자, \(name) \(count ?? -1)")
            }
        }
    }
    
    // MARK: - 보여주기
    func testScreenClosesOnceAfterAdIsDismissed() throws {
        for name in Self.names {
            let screen = try open(name, count: 5)
            screen.save()
            screen.save()
            XCTAssertEqual(ad.presentCount, 1, name)
            assertWaiting(screen, count: 5)
            XCTAssertEqual(events, ["VIEW_ADS"], name)
            
            ad.dismiss()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
            ad.dismiss()
            ad.fail()
            screen.save()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
            XCTAssertEqual(ad.presentCount, 1, name)
        }
    }
    
    /// 저장은 이미 끝났으므로 광고를 띄우지 못해도 화면을 닫는다.
    func testScreenClosesOnceIfAdFailsToPresent() throws {
        for name in Self.names {
            let screen = try open(name, count: 5)
            screen.save()
            ad.fail()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
            ad.dismiss()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
        }
    }
    
    /// 광고가 닫혔다는 응답이 오지 않아도 닫기 버튼으로 나갈 수 있다.
    func testCloseButtonFinishesOnceIfAdNeverReports() throws {
        for name in Self.names {
            let screen = try open(name, count: 5)
            screen.save()
            assertWaiting(screen, count: 5)
            screen.close()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
            ad.dismiss()
            assertFinishedOnce(screen, count: 6, events: ["VIEW_ADS", screen.successEvent])
        }
    }
    
    // MARK: - 보여주지 않기
    func testScreenClosesRightAwayWithoutAd() throws {
        for name in Self.names {
            for (count, isAdsRemoved, load) in [(4, false, LoadResult.success), (5, true, .success), (5, false, .failure), (5, false, .pending)] {
                let screen = try open(name, count: count, isAdsRemoved: isAdsRemoved, load: load)
                screen.save()
                assertFinishedOnce(screen, count: count + 1, events: [screen.successEvent])
                
                // 화면을 닫은 뒤에 광고가 도착해도 보여주지 않는다.
                pendingCompletion?(ad, nil)
                pendingCompletion = nil
                assertFinishedOnce(screen, count: count + 1, events: [screen.successEvent])
                XCTAssertEqual(ad.presentCount, 0, name)
            }
        }
    }
    
    /// 광고를 불러온 뒤 저장하기 전에 광고 제거를 구매한 경우
    func testLoadedAdIsNotShownAfterPurchase() throws {
        for name in Self.names {
            let screen = try open(name, count: 5)
            UserDefaultStorage.set(true, forKey: .isAdsRemoved)
            screen.save()
            assertFinishedOnce(screen, count: 6, events: [screen.successEvent])
            XCTAssertEqual(ad.presentCount, 0, name)
        }
    }
    
    func testClosingWithoutSavingDoesNotCount() throws {
        for name in Self.names {
            let screen = try open(name, count: 5)
            screen.close()
            let limit = Date().addingTimeInterval(3)
            repeat { runMainQueue() } while screen.navigation.viewControllers.count > 2 && Date() < limit
            XCTAssertEqual(screen.navigation.viewControllers.count, 2, name)
            XCTAssertEqual(screen.delegate.calls, [], name)
            XCTAssertEqual(showAdsCount, 5, name)
            XCTAssertEqual(ad.presentCount, 0, name)
            XCTAssertEqual(events, [], name)
        }
    }
}
