//
//  ServiceTests.swift
//  TodorimTests
//

import XCTest
import GoogleMobileAds
@testable import Todorim

final class ServiceTests: XCTestCase {
    private var database: TestDatabase!
    private var manager: RealmManager!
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
        manager = try database.open()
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
    
    /// 1.1.4의 동작: 제목만 고쳐도 화면이 해석하지 못한 값(모르는 문자열, 없는 요일)은 "없음"이 되고, 나머지는 그대로 남는다.
    func testEditingTitleKeepsValuesTheScreenDoesNotShow() throws {
        try open(.abnormal)
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        var expected = manager.storedTodos
        for (id, changes) in [
            (4, [("날짜 32", "수정")]),
            (5, [("모르는 반복", "수정"), ("yearly", "none")]),
            (6, [("알림은 꺼졌는데 값이 남음", "수정"), ("9, 15, 매일", "0, 15, daily"), ("출발할 때", "exit")]),
            (7, [("시각 없음", "수정")]),
            (8, [("모르는 위치", "수정"), ("nearby", "none")])
        ] {
            let edited = service.initializeTodoData(todo: try todo(id), group: nil, groups: [])
            edited.title = "수정"
            service.updateTodo(with: try todo(id), updateTodo: edited) { XCTAssertTrue($0) }
            for (old, new) in changes {
                XCTAssertTrue(expected[id - 1].contains(old))
                expected[id - 1] = expected[id - 1].replacingOccurrences(of: old, with: new)
            }
        }
        XCTAssertEqual(manager.storedTodos, expected)
    }
    
    func testCompletingChangesNothingElse() throws {
        for fixture in [Fixture.live114, .abnormal] {
            try open(fixture)
            let original = manager.storedTodos
            let detail = GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
            let home = HomeService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
            for id in todoStorage.getTodos().map({ $0.todoId }) {
                let isComplete = try todo(id).isComplete
                detail.completeTodo(todo: try todo(id), isComplete: !isComplete) { XCTAssertTrue($0) }
                XCTAssertEqual(try todo(id).isComplete, !isComplete)
                home.completeTodo(todo: try todo(id), isComplete: isComplete) { XCTAssertTrue($0) }
            }
            XCTAssertEqual(manager.storedTodos, original)
        }
    }
    
    func testGroupDetailShowsAbnormalTodos() throws {
        try open(.abnormal)
        let viewController = try instantiate("Group", as: GroupDetailViewController.self)
        viewController.inject(service: GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager))
        viewController.group = groupStorage.getGroup(id: 1)
        viewController.loadViewIfNeeded()
        runMainQueue()
        
        let rows = try viewController.todos.indices.map { row -> String in
            let cell = try XCTUnwrap(viewController.tableView(viewController.tableView, cellForRowAt: IndexPath(row: row, section: 0)) as? TodoTableViewCell)
            return [cell.titleLabel.text, cell.dateNotiView.isHidden ? nil : cell.dateNotiLabel.text, cell.locationNotiView.isHidden ? nil : cell.locationNotiLabel.text]
                .map { $0 ?? "-" }.joined(separator: " | ")
        }
        XCTAssertEqual(rows.sorted(), [
            " | - | -",
            "날짜 0 | \(L10n.Repeat.monthly) 0일 오후 06:30 | -",
            "날짜 32 | \(L10n.Repeat.monthly) 32일 오후 06:30 | -",
            "모르는 반복 | 3월 15일(일요일) 오후 06:30 | -",
            "모르는 위치 | - |  ",
            "시각 없음 |  | -",
            "알림은 꺼졌는데 값이 남음 | - | -",
            "요일 0 | \(L10n.Repeat.weekly)  오후 06:30 | -"
        ])
        XCTAssertEqual(viewController.percentLabel.text, "12 %")
    }
    
    // MARK: - 저장 실패
    /// DB 파일이 커져야만 저장할 수 있는 제목
    private let hugeTitle = String(repeating: "가", count: 300_000)
    
    func testFailedWriteIsReportedOnceAndNextWriteWorks() throws {
        try open(.live114)
        let service = WriteTodoService(groupStoreage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        let original = manager.storedTodos
        let edited = service.initializeTodoData(todo: try todo(1), group: nil, groups: [])
        edited.title = hugeTitle
        let added = service.initializeTodoData(todo: nil, group: groupStorage.getGroup(id: 0), groups: [])
        added.title = hugeTitle
        added.isDateNoti = true
        added.date = Date()
        
        let todo = try todo(1)
        var results: [Bool] = []
        try database.withoutFreeSpace {
            service.updateTodo(with: todo, updateTodo: edited) { results.append($0) }
            results.append(service.addTodo(added))
        }
        XCTAssertEqual(results, [false, false])
        XCTAssertEqual(manager.storedTodos, original)
        XCTAssertEqual(center.identifiers, [], "저장하지 못한 내용으로 알림을 바꾸지 않는다.")
        
        XCTAssertEqual(database.recordedErrors.map { $0.domain }, [RealmManager.writeErrorDomain, RealmManager.writeErrorDomain])
        XCTAssertEqual(database.recordedErrors.map { $0.code }, [2, 1])
        for error in database.recordedErrors {
            XCTAssertEqual(error.userInfo["type"] as? String, "Todo")
            XCTAssertEqual(error.userInfo.keys.sorted(), ["cause", "operation", "type"])
            XCTAssertFalse("\(error)".contains("가가"), "사용자가 입력한 내용은 보내지 않는다.")
        }
        
        // 1.1.4에서는 여기서 앱이 종료되었다.
        service.updateTodo(with: todo, updateTodo: edited) { results.append($0) }
        XCTAssertEqual(results, [false, false, true])
        XCTAssertEqual(try self.todo(1).title, hugeTitle)
        XCTAssertEqual(center.identifiers, ["dateNotification1"])
    }
    
    /// 삭제에 실패하면 화면에는 그 할 일과 그룹이 그대로 남아 있다. 다시 눌러도 앱이 종료되지 않아야 한다.
    func testObjectsStayUsableAfterFailedDelete() throws {
        try open(.live114)
        let todo = try todo(1)
        let group = try XCTUnwrap(groupStorage.getGroup(id: 7))
        let detail = GroupDetailService(groupStorage: groupStorage, todoStorage: todoStorage, notificationManager: notificationManager)
        var results: [Bool] = []
        try database.withoutFreeSpace {
            // 파일 안의 빈 공간을 큰 것부터 작은 것까지 채워 삭제도 할 수 없게 한다.
            var id = 1_000
            for length in [10_000, 1_000, 100, 10, 1] {
                var isAdded = true
                while isAdded {
                    id += 1
                    let todo = Todo()
                    todo.todoId = id
                    todo.title = String(repeating: "a", count: length)
                    let group = Group()
                    group.groupId = id
                    group.title = todo.title
                    let isTodoAdded = todoStorage.add(todo)
                    isAdded = groupStorage.add(group) || isTodoAdded
                }
            }
            detail.deleteTodo(todo: todo) { results.append($0) }
            groupStorage.delete(with: group) { results.append($0) }
        }
        XCTAssertEqual(results, [false, false])
        
        detail.completeTodo(todo: todo, isComplete: true) { results.append($0) }
        groupStorage.delete(with: group) { results.append($0) }
        XCTAssertEqual(results, [false, false, true, true])
        XCTAssertTrue(try self.todo(1).isComplete)
        XCTAssertNil(groupStorage.getGroup(id: 7))
    }
    
    func testResultIsReportedAfterCommit() throws {
        try open(.live114)
        let realm = try XCTUnwrap(try todo(1).value(forKey: "realm") as? NSObject)
        var isCommitted: [Bool] = []
        let check: (Bool) -> Void = { isSuccess in
            isCommitted.append(isSuccess && realm.value(forKey: "inWriteTransaction") as? Bool == false)
        }
        let group = try XCTUnwrap(groupStorage.getGroup(id: 7))
        groupStorage.update(with: group, writeGroup: WriteGroupService(groupStorage: groupStorage).initializeGroupData(group: group), completion: check)
        todoStorage.update(with: try todo(1), writeTodo: Todo(), completion: check)
        todoStorage.updateComplete(with: try todo(2), isComplete: true, completion: check)
        todoStorage.deleteTodo(with: try todo(2), completion: check)
        todoStorage.deleteTodos(groupId: 7, completion: check)
        groupStorage.delete(with: group, completion: check)
        XCTAssertEqual(isCommitted, Array(repeating: true, count: 6))
        XCTAssertEqual(database.recordedErrors, [])
    }
    
    // MARK: - 그룹 삭제
    func testDeletingGroupLeavesNoTodosEvenIfAppIsKilled() throws {
        try open(.live114)
        // 지금은 그룹을 지운 뒤 홈 화면이 할 일을 따로 지운다. 그사이에 앱이 꺼진 상태를 확인한다.
        WriteGroupService(groupStorage: groupStorage).deleteGroup(try XCTUnwrap(groupStorage.getGroup(id: 7))) { XCTAssertTrue($0) }
        XCTExpectFailure("1.1.5의 5단계에서 그룹과 할 일을 한 번에 지우도록 고친다.") {
            XCTAssertEqual(todoStorage.getTodos(groupId: 7).map { $0.todoId }, [])
        }
    }
    
    func testNewGroupDoesNotShowTodosLeftBehindByDeletedGroup() throws {
        try open(.abnormal)
        let group = WriteGroupService(groupStorage: groupStorage).initializeGroupData(group: nil)
        XCTExpectFailure("1.1.5의 5단계에서 남아 있는 할 일의 그룹 번호를 피하도록 고친다.") {
            XCTAssertEqual(todoStorage.getTodos(groupId: group.groupId).map { $0.title }, [])
        }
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
        XCTAssertEqual(database.recordedErrors.map { $0.userInfo["cause"] as? String }, ["not in database"])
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
