//
//  ServiceTests.swift
//  TodorimTests
//

import XCTest
import GoogleMobileAds
@testable import Todorim

final class ServiceTests: XCTestCase {
    private var database: TestDatabase!
    private var groupStorage: GroupStorage!
    private var todoStorage: TodoStorage!
    private var center: FakeNotificationCenter!
    private var notificationManager: NotificationManager!
    private var defaults: UserDefaultsRestorer!
    
    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = UserDefaultsRestorer(.isInit, .isInitYn, .isLegacyNotiMigrated, .isAdsRemoved, .showAdsCount)
        try open(.live113FromV101)
    }
    
    override func tearDown() {
        defaults.restore()
        super.tearDown()
    }
    
    private func open(_ fixture: Fixture?) throws {
        database = try TestDatabase(fixture)
        let manager = try database.open()
        groupStorage = GroupStorage(realmManager: manager)
        todoStorage = TodoStorage(realmManager: manager)
        center = FakeNotificationCenter()
        notificationManager = NotificationManager(center: center)
    }
    
    private func todo(_ id: Int) throws -> Todo {
        return try XCTUnwrap(todoStorage.getTodos().first { $0.todoId == id })
    }
    
    private func instantiate<T: UIViewController>(_ storyboard: String, as type: T.Type) throws -> T {
        return try XCTUnwrap(UIStoryboard(name: storyboard, bundle: .main).instantiateViewController(withIdentifier: "\(type)") as? T)
    }
    
    /// 화면 코드가 메인 큐에 미뤄 둔 작업을 실행한다.
    private func runMainQueue() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }
    
    // MARK: - 할 일 수정
    func testEditingV1TodoKeepsItsRepeatAndLocation() throws {
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        for (id, repeatType, locationType) in [(1, RepeatNotificationType.daily, LocationNotificationType.entry), (3, .monthly, .entry), (6, .none, .exit)] {
            let todo = try todo(id)
            let edited = service.initializeTodoData(todo: todo, group: nil, groups: [])
            edited.title = "제목만 수정"
            var isSuccess = false
            service.updateTodo(with: todo, updateTodo: edited) { isSuccess = $0 }
            XCTAssertTrue(isSuccess)
            
            let saved = try self.todo(id)
            XCTAssertEqual(saved.title, "제목만 수정")
            XCTAssertEqual(saved.repeatNotiType, repeatType)
            XCTAssertEqual(saved.locationNotiType, locationType)
            XCTAssertFalse(saved.hasV1RepeatType || saved.hasV1LocationType, "저장하면 현재 방식의 값이 된다.")
        }
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification3", "locationNotification6"])
    }
    
    func testEditingCompletedTodoKeepsItCompletedAndSilent() throws {
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        let todo = try todo(7)
        service.updateTodo(with: todo, updateTodo: service.initializeTodoData(todo: todo, group: nil, groups: [])) { _ in }
        XCTAssertTrue(try self.todo(7).isComplete)
        XCTAssertEqual(center.identifiers, [])
        
        GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
            .completeTodo(todo: todo, isComplete: false) { _ in }
        XCTAssertEqual(center.identifiers, ["dateNotification7"], "완료를 취소하면 다시 울린다.")
    }
    
    func testDeletingTodoRemovesItsV1Notification() throws {
        center.insert("dateNoti0_1", "dateNoti0_2")
        GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
            .deleteTodo(todo: try todo(1)) { XCTAssertTrue($0) }
        XCTAssertEqual(center.identifiers, ["dateNoti0_2"])
        XCTAssertEqual(todoStorage.getTodos().count, 7)
    }
    
    func testAddedTodoStaysEditable() throws {
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        let todo = service.initializeTodoData(todo: nil, group: groupStorage.getGroup(id: 5), groups: [])
        todo.title = "새 할 일"
        XCTAssertEqual(todo.todoId, 10)
        XCTAssertTrue(service.addTodo(todo))
        todo.title = "저장한 뒤에 바꿔도 앱이 종료되지 않는다"
        
        let saved = try self.todo(10)
        XCTAssertEqual(saved.title, "새 할 일")
        XCTAssertEqual(saved.groupId, 5)
    }
    
    // MARK: - 그룹 수정
    func testGroupCanBeEditedTwiceThenDeleted() throws {
        let viewController = try instantiate("Group", as: GroupDetailViewController.self)
        viewController.inject(service: GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager))
        viewController.group = groupStorage.getGroup(id: 2)
        viewController.loadViewIfNeeded()
        let service = WriteGroupService(groupStorage: groupStorage)
        
        for (title, color) in [("첫 번째 수정", 4), ("두 번째 수정", 7)] {
            let group = try XCTUnwrap(viewController.group)
            let edited = service.initializeGroupData(group: group)
            edited.title = title
            edited.appColorIndex = color
            service.updateGroup(group, with: edited) { XCTAssertTrue($0) }
            viewController.completeEditGroup(group: edited)
            
            XCTAssertEqual(groupStorage.getGroup(id: 2)?.title, title)
            XCTAssertEqual(groupStorage.getGroup(id: 2)?.appColorIndex, color)
            XCTAssertEqual(viewController.titleLabel.text, title)
        }
        
        service.deleteGroup(try XCTUnwrap(viewController.group)) { XCTAssertTrue($0) }
        XCTAssertNil(groupStorage.getGroup(id: 2))
    }
    
    func testDeletingUnsavedGroupFailsWithoutCrash() {
        var isSuccess: Bool?
        groupStorage.delete(with: Group()) { isSuccess = $0 }
        XCTAssertEqual(isSuccess, false)
    }
    
    // MARK: - 첫 실행
    private func initialize() {
        InitializationService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager).initializeData()
        runMainQueue()
    }
    
    func testNewUserGetsSampleDataOnce() throws {
        try open(nil)
        initialize()
        initialize()
        XCTAssertEqual(groupStorage.getGroups().map { $0.title }, [L10n.Group.Init.title])
        XCTAssertEqual(todoStorage.getTodos().map { $0.title }, [L10n.Todo.Init.title])
        XCTAssertEqual(UserDefaultStorage.getObject(forKey: .isInit) as? Bool, false)
    }
    
    func testSampleDataIsNotAddedToExistingData() {
        // 데이터는 있는데 첫 실행 표시만 사라진 상태. 이전에는 번호가 겹쳐 앱이 종료되었다.
        initialize()
        XCTAssertEqual(groupStorage.getGroups().count, 4)
        XCTAssertEqual(todoStorage.getTodos().count, 8)
    }
    
    func testFirstLaunchMovesV1Notifications() throws {
        UserDefaultStorage.set("Y", forKey: .isInitYn)
        center.insert("dateNoti0_1", "dateNoti0_2", "dateNoti0_3", "locNoti2_5", "locNoti2_6", "dateNoti2_7", "dateNoti0_44")
        initialize()
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification2", "dateNotification3", "locationNotification5", "locationNotification6"])
        XCTAssertEqual(UserDefaultStorage.getObject(forKey: .isLegacyNotiMigrated) as? Bool, true)
        XCTAssertNil(UserDefaultStorage.getObject(forKey: .isInit), "v1 사용자의 첫 실행 표시는 바꾸지 않는다.")
        
        center.removePendingNotificationRequests(withIdentifiers: ["dateNotification1"])
        initialize()
        XCTAssertFalse(center.identifiers.contains("dateNotification1"), "한 번만 옮긴다.")
    }
    
    func testV1NotificationsMoveOnceNotificationsAreAllowed() {
        UserDefaultStorage.set("Y", forKey: .isInitYn)
        center.insert("dateNoti0_1", "locNoti2_5")
        center.isAuthorized = false
        initialize()
        XCTAssertEqual(center.identifiers, ["dateNoti0_1", "locNoti2_5"])
        XCTAssertNil(UserDefaultStorage.getObject(forKey: .isLegacyNotiMigrated))
        
        center.isAuthorized = true
        initialize()
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification2", "dateNotification3", "locationNotification5", "locationNotification6"])
    }
    
    // MARK: - 작성 화면
    private final class FakeAd: NSObject, GADFullScreenPresentingAd {
        weak var fullScreenContentDelegate: GADFullScreenContentDelegate?
    }
    
    private final class WriteDelegate: WriteTodoViewControllerDelegate, WriteGroupViewControllerDelegate {
        var count = 0
        func completeEditTodo(todo: Todo) { count += 1 }
        func completeWriteTodo(todo: Todo) { count += 1 }
        func completeWriteGroup(group: Group) { count += 1 }
        func completeEditGroup(group: Group) { count += 1 }
        func deleteGroup(groupId: Int) { }
    }
    
    func testAdFailureFinishesWritingOnce() throws {
        let delegate = WriteDelegate()
        let error = NSError(domain: "ad", code: 1)
        
        let todoViewController = try instantiate("Todo", as: WriteTodoViewController.self)
        todoViewController.delegate = delegate
        todoViewController.ad(FakeAd(), didFailToPresentFullScreenContentWithError: error)
        todoViewController.adDidDismissFullScreenContent(FakeAd())
        XCTAssertEqual(delegate.count, 1)
        
        let groupViewController = try instantiate("Group", as: WriteGroupViewController.self)
        groupViewController.delegate = delegate
        groupViewController.ad(FakeAd(), didFailToPresentFullScreenContentWithError: error)
        groupViewController.adDidDismissFullScreenContent(FakeAd())
        XCTAssertEqual(delegate.count, 2)
        XCTAssertEqual(UserDefaultStorage.getObject(forKey: .showAdsCount) as? Int, 2)
    }
    
    func testEditScreenOpensWithOutOfRangeWeekAndDay() throws {
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        for (repeatType, day) in [(RepeatNotificationType.weekly, 1), (.monthly, 0), (.monthly, 32), (.monthly, 31)] {
            let todo = Todo()
            todo.isDateNoti = true
            todo.date = Date()
            todo.repeatNotiType = repeatType
            todo.day = day
            let viewController = try instantiate("Todo", as: WriteTodoViewController.self)
            viewController.inject(service: service)
            viewController.todo = todo
            viewController.loadViewIfNeeded()
            runMainQueue()
            XCTAssertEqual(viewController.weekTextField.text, "")
            XCTAssertEqual(viewController.dayTextField.text, day == 31 ? "31일" : "")
        }
    }
    
    func testDatabaseErrorScreenRetries() {
        var retryCount = 0
        let viewController = DatabaseErrorViewController { retryCount += 1 }
        viewController.loadViewIfNeeded()
        let stackView = viewController.view.subviews.compactMap { $0 as? UIStackView }.first
        let button = stackView?.arrangedSubviews.compactMap { $0 as? UIButton }.first
        button?.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(retryCount, 1)
    }
}
