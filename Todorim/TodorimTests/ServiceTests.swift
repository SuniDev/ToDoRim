//
//  ServiceTests.swift
//  TodorimTests
//

import XCTest
import CoreLocation
@testable import Todorim

final class ServiceTests: XCTestCase {
    private var database: TestDatabase!
    private var manager: RealmManager!
    private var groupRepository: RealmGroupRepository!
    private var todoRepository: RealmTodoRepository!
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
        groupRepository = RealmGroupRepository(realmManager: manager)
        todoRepository = RealmTodoRepository(realmManager: manager)
        center = FakeNotificationCenter()
        notificationManager = NotificationManager(center: center)
    }
    
    private func item(_ id: Int) throws -> TodoItem {
        return try XCTUnwrap(todoRepository.fetchTodos().first { $0.todoId == id })
    }
    
    private func group(_ id: Int) -> TodoGroup? {
        return groupRepository.fetchGroup(id: id)
    }
    
    // MARK: - 할 일 수정
    func testEditingV1TodoKeepsItsRepeatAndLocation() throws {
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        for (id, repeatType, locationType) in [(1, RepeatNotificationType.daily, LocationNotificationType.entry), (3, .monthly, .entry), (6, .none, .exit)] {
            var edited = service.initializeTodoData(todo: try item(id), group: nil)
            edited.title = "제목만 수정"
            XCTAssertTrue(service.updateTodo(edited))
            
            let saved = try item(id)
            XCTAssertEqual(saved.title, "제목만 수정")
            XCTAssertEqual(saved.repeatNotiType, repeatType)
            XCTAssertEqual(saved.locationNotiType, locationType)
            XCTAssertEqual(saved.hasV1RepeatType, repeatType != .none, "고치지 않은 값은 다시 쓰지 않는다.")
        }
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification3", "locationNotification6"])
    }
    
    func testEditingCompletedTodoKeepsItCompletedAndSilent() throws {
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        XCTAssertTrue(service.updateTodo(service.initializeTodoData(todo: try item(7), group: nil)))
        XCTAssertTrue(try item(7).isComplete)
        XCTAssertEqual(center.identifiers, [])
        
        let detail = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        XCTAssertTrue(detail.completeTodo(id: 7, isComplete: false))
        XCTAssertEqual(center.identifiers, ["dateNotification7"], "완료를 취소하면 다시 울린다.")
    }
    
    func testDeletingTodoRemovesItsV1Notification() throws {
        center.insert("dateNoti0_1", "dateNoti0_2")
        let detail = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        XCTAssertTrue(detail.deleteTodo(id: 1))
        XCTAssertEqual(center.identifiers, ["dateNoti0_2"])
        XCTAssertEqual(todoRepository.fetchTodos().count, 7)
    }
    
    func testAddingTodoSavesItInGroup() throws {
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        var todo = service.initializeTodoData(todo: nil, group: group(5))
        todo.title = "새 할 일"
        XCTAssertEqual(todo.todoId, 10)
        XCTAssertTrue(service.addTodo(todo))
        
        let saved = try item(10)
        XCTAssertEqual(saved.title, "새 할 일")
        XCTAssertEqual(saved.groupId, 5)
    }
    
    /// 1.1.4에서는 제목만 고쳐도 해석하지 못한 값(모르는 문자열, 없는 요일)이 "없음"으로 바뀌었다. 이제는 모두 그대로 남는다.
    func testEditingTitleChangesOnlyTitle() throws {
        try open(.abnormal)
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        var expected = manager.storedTodos
        for (id, title) in [(4, "날짜 32"), (5, "모르는 반복"), (6, "알림은 꺼졌는데 값이 남음"), (7, "시각 없음"), (8, "모르는 위치")] {
            var edited = service.initializeTodoData(todo: try item(id), group: nil)
            edited.title = "수정"
            XCTAssertTrue(service.updateTodo(edited))
            XCTAssertTrue(expected[id - 1].contains(title))
            expected[id - 1] = expected[id - 1].replacingOccurrences(of: title, with: "수정")
        }
        XCTAssertEqual(manager.storedTodos, expected)
    }
    
    func testCompletingChangesNothingElse() throws {
        for fixture in [Fixture.live114, .abnormal] {
            try open(fixture)
            let original = manager.storedTodos
            let detail = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
            let home = HomeService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
            for id in todoRepository.fetchTodos().map({ $0.todoId }) {
                let isComplete = try item(id).isComplete
                XCTAssertTrue(detail.completeTodo(id: id, isComplete: !isComplete))
                XCTAssertEqual(try item(id).isComplete, !isComplete)
                XCTAssertTrue(home.completeTodo(id: id, isComplete: isComplete))
            }
            XCTAssertEqual(manager.storedTodos, original)
        }
    }
    
    func testGroupDetailShowsAbnormalTodos() throws {
        try open(.abnormal)
        let viewController = try instantiate("Group", as: GroupDetailViewController.self)
        viewController.inject(service: GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        viewController.group = group(1)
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
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        let original = manager.storedTodos
        var edited = service.initializeTodoData(todo: try item(1), group: nil)
        edited.title = hugeTitle
        var added = service.initializeTodoData(todo: nil, group: group(0))
        added.title = hugeTitle
        added.isDateNoti = true
        added.date = Date()
        
        var results: [Bool] = []
        try database.withoutFreeSpace {
            results.append(service.updateTodo(edited))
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
        XCTAssertTrue(service.updateTodo(edited))
        XCTAssertEqual(try item(1).title, hugeTitle)
        XCTAssertEqual(center.identifiers, ["dateNotification1"])
    }
    
    /// 삭제에 실패하면 화면에는 그 할 일과 그룹이 그대로 남아 있다. 다시 눌러도 앱이 종료되지 않고 저장되어야 한다.
    func testCanRetryAfterFailedDelete() throws {
        try open(.live114)
        scheduleAll()
        let identifiers = center.identifiers
        let groupTodos = todoRepository.fetchTodos(groupId: 7)
        let group = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        let detail = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        var results: [Bool] = []
        try database.withoutFreeSpace {
            // 파일 안의 빈 공간을 큰 것부터 작은 것까지 채워 삭제도 할 수 없게 한다.
            var id = 1_000
            for length in [10_000, 1_000, 100, 10, 1] {
                var isAdded = true
                while isAdded {
                    id += 1
                    let title = String(repeating: "a", count: length)
                    let isTodoAdded = todoRepository.add(TodoItem(todoId: id, title: title))
                    isAdded = groupRepository.add(TodoGroup(groupId: id, title: title)) || isTodoAdded
                }
            }
            results.append(detail.deleteTodo(id: 1))
            results.append(group.deleteGroup(id: 7))
        }
        XCTAssertEqual(results, [false, false])
        XCTAssertNotNil(groupRepository.fetchGroup(id: 7))
        XCTAssertEqual(todoRepository.fetchTodos(groupId: 7), groupTodos)
        XCTAssertEqual(groupTodos.count, 2)
        XCTAssertEqual(center.identifiers, identifiers, "지우지 못했으면 알림도 그대로 둔다.")
        
        results.append(detail.completeTodo(id: 1, isComplete: true))
        results.append(group.deleteGroup(id: 7))
        XCTAssertEqual(results, [false, false, true, true])
        XCTAssertTrue(try item(1).isComplete)
        XCTAssertNil(groupRepository.fetchGroup(id: 7))
    }
    
    /// 다른 곳에서 이미 지운 할 일을 저장하려 해도 앱이 종료되지 않고 실패로 끝난다.
    func testWritingMissingTodoOrGroupFailsWithoutCrash() {
        let original = manager.storedTodos + manager.storedGroups
        XCTAssertFalse(todoRepository.update(TodoItem(todoId: 999)))
        XCTAssertNil(todoRepository.setComplete(true, id: 999))
        XCTAssertFalse(todoRepository.delete(id: 999))
        XCTAssertFalse(groupRepository.update(TodoGroup(groupId: 999)))
        XCTAssertFalse(groupRepository.delete(id: 999))
        XCTAssertEqual(manager.storedTodos + manager.storedGroups, original)
        XCTAssertEqual(database.recordedErrors.map { $0.code }, [2, 2, 3, 2, 3])
        XCTAssertEqual(Set(database.recordedErrors.map { $0.userInfo["cause"] as? String }), ["not in database"])
    }
    
    // MARK: - 값 타입
    /// DB에서 읽은 값을 그대로 다시 저장하면 아무것도 바뀌지 않아야 한다.
    func testSavingUnchangedValuesChangesNothing() throws {
        for fixture in [Fixture.live113FromV101, .live114, .abnormal] {
            try open(fixture)
            let original = manager.storedTodos + manager.storedGroups
            let todos = todoRepository.fetchTodos(), groups = groupRepository.fetchGroups()
            XCTAssertTrue(todos.allSatisfy { todoRepository.update($0) })
            XCTAssertTrue(groups.allSatisfy { groupRepository.update($0) })
            XCTAssertEqual(manager.storedTodos + manager.storedGroups, original)
            
            // 추가할 때도 모든 항목이 저장된다.
            XCTAssertTrue(todos.allSatisfy { todoRepository.delete(id: $0.todoId) })
            XCTAssertTrue(groups.allSatisfy { groupRepository.delete(id: $0.groupId) })
            XCTAssertEqual(manager.storedTodos + manager.storedGroups, [])
            XCTAssertTrue(todos.allSatisfy { todoRepository.add($0) })
            XCTAssertTrue(groups.allSatisfy { groupRepository.add($0) })
            XCTAssertEqual(manager.storedTodos + manager.storedGroups, original)
        }
    }
    
    func testUpdateSavesEveryEditableValueAndKeepsOrderAndCompletion() throws {
        var todo = TodoItem(todoId: 7, groupId: 5, order: 999, title: "새 제목", isComplete: false, isDateNoti: false,
                            date: Date(timeIntervalSince1970: 0), day: 3, isLocationNoti: true, locationName: "부산역",
                            longitude: 1, latitude: 2, radius: 3)
        todo.weekType = .friday
        todo.repeatNotiType = .weekly
        todo.locationNotiType = .exit
        let original = try item(7)
        XCTAssertTrue(todoRepository.update(todo))
        todo.order = original.order
        todo.isComplete = original.isComplete
        XCTAssertEqual(try item(7), todo)
        XCTAssertTrue(todo.isComplete)
        
        var group = try XCTUnwrap(groupRepository.fetchGroup(id: 5))
        let order = group.order
        group.title = "새 이름"
        group.appColorIndex = 8
        group.order = 999
        XCTAssertTrue(groupRepository.update(group))
        group.order = order
        XCTAssertEqual(groupRepository.fetchGroup(id: 5), group)
        XCTAssertEqual(group.startColorHex, GroupColor.getStart(index: 8).toHexString())
        XCTAssertEqual(group.endColorHex, GroupColor.getEnd(index: 8).toHexString())
    }
    
    /// 화면은 완료 여부가 바뀌기 전의 값을 들고 있다. 그 값으로 알림을 정하면 완료를 취소해도 울리지 않는다.
    func testCompletingTurnsNotificationOffAndOn() throws {
        let home = HomeService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        let detail = GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        for complete in [home.completeTodo(id:isComplete:), detail.completeTodo(id:isComplete:)] {
            for (id, identifier) in [(1, "dateNotification1"), (5, "locationNotification5")] {
                XCTAssertTrue(complete(id, true))
                XCTAssertFalse(center.identifiers.contains(identifier))
                XCTAssertTrue(complete(id, false))
                XCTAssertTrue(center.identifiers.contains(identifier))
            }
            center.removePendingNotificationRequests(withIdentifiers: center.identifiers)
        }
    }
    
    // MARK: - 그룹 삭제
    private func scheduleAll() {
        todoRepository.fetchTodos().forEach { notificationManager.update(with: $0) }
    }
    
    /// 그룹만 지워진 채 앱이 꺼지면 할 일이 남는다. 그룹을 지우는 것만으로 할 일과 알림까지 모두 정리되어야 한다.
    func testDeletingGroupAlsoDeletesItsTodosAndNotifications() throws {
        try open(.live114)
        scheduleAll()
        XCTAssertEqual(center.identifiers.filter { $0.hasSuffix("8") || $0.hasSuffix("9") }, ["dateNotification8", "dateNotification9", "locationNotification9"])
        let otherTodos = manager.storedTodos.filter { !$0.hasPrefix("8, 7,") && !$0.hasPrefix("9, 7,") }
        let otherGroups = manager.storedGroups.filter { !$0.hasPrefix("7,") }
        let otherNotifications = center.identifiers.filter { !$0.hasSuffix("8") && !$0.hasSuffix("9") }
        XCTAssertEqual(otherTodos.count, 7)
        
        let service = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        XCTAssertTrue(service.deleteGroup(id: 7))
        XCTAssertEqual(manager.storedTodos, otherTodos)
        XCTAssertEqual(manager.storedGroups, otherGroups)
        XCTAssertEqual(center.identifiers, otherNotifications)
        
        XCTAssertTrue(service.deleteGroup(id: 6), "할 일이 없는 그룹도 지울 수 있다.")
        XCTAssertEqual(manager.storedTodos, otherTodos)
    }
    
    /// 이전 버전에서 그룹만 지워져 남은 할 일은 지우지 않고, 새 그룹에도 나타나지 않게 한다.
    func testNewGroupDoesNotShowTodosLeftBehindByDeletedGroup() throws {
        try open(.abnormal)
        let service = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        let original = manager.storedTodos
        let group = service.initializeGroupData(group: nil)
        XCTAssertEqual(group.groupId, 5, "그룹은 3번까지 있고, 남은 할 일이 4번 그룹을 쓴다.")
        XCTAssertTrue(service.addGroup(group))
        XCTAssertEqual(todoRepository.fetchTodos(groupId: group.groupId), [])
        XCTAssertEqual(manager.storedTodos, original)
    }
    
    // MARK: - 그룹 수정
    func testGroupCanBeEditedTwiceThenDeleted() throws {
        let viewController = try instantiate("Group", as: GroupDetailViewController.self)
        viewController.inject(service: GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        viewController.group = groupRepository.fetchGroup(id: 2)
        viewController.loadViewIfNeeded()
        let service = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        
        for (title, color) in [("첫 번째 수정", 4), ("두 번째 수정", 7)] {
            let group = try XCTUnwrap(viewController.group)
            var edited = service.initializeGroupData(group: group)
            edited.title = title
            edited.appColorIndex = color
            XCTAssertTrue(service.updateGroup(edited))
            viewController.completeEditGroup(group: edited)
            
            XCTAssertEqual(groupRepository.fetchGroup(id: 2)?.title, title)
            XCTAssertEqual(groupRepository.fetchGroup(id: 2)?.appColorIndex, color)
            XCTAssertEqual(viewController.titleLabel.text, title)
        }
        
        XCTAssertTrue(service.deleteGroup(id: try XCTUnwrap(viewController.group).groupId))
        XCTAssertNil(groupRepository.fetchGroup(id: 2))
    }
    
    // MARK: - 첫 실행
    private func initialize() {
        InitializationService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager).initializeData()
        runMainQueue()
    }
    
    func testNewUserGetsSampleDataOnce() throws {
        try open(nil)
        initialize()
        initialize()
        XCTAssertEqual(groupRepository.fetchGroups().map { $0.title }, [L10n.Group.Init.title])
        XCTAssertEqual(todoRepository.fetchTodos().map { $0.title }, [L10n.Todo.Init.title])
        XCTAssertEqual(UserDefaultStorage.getObject(forKey: .isInit) as? Bool, false)
    }
    
    func testSampleDataIsNotAddedToExistingData() {
        // 데이터는 있는데 첫 실행 표시만 사라진 상태. 이전에는 번호가 겹쳐 앱이 종료되었다.
        initialize()
        XCTAssertEqual(groupRepository.fetchGroups().count, 4)
        XCTAssertEqual(todoRepository.fetchTodos().count, 8)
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
    func testEditScreenOpensWithOutOfRangeWeekAndDay() throws {
        let service = WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        for (repeatType, day) in [(RepeatNotificationType.weekly, 1), (.monthly, 0), (.monthly, 32), (.monthly, 31)] {
            var todo = TodoItem()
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
    
    private func openWriteTodo(_ todo: TodoItem?, in group: TodoGroup?, service: WriteTodoService? = nil) throws -> WriteTodoViewController {
        let viewController = try instantiate("Todo", as: WriteTodoViewController.self)
        viewController.inject(service: service ?? WriteTodoService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        viewController.todo = todo
        viewController.group = group
        viewController.loadViewIfNeeded()
        runMainQueue()
        return viewController
    }
    
    private func tap(_ action: String, in viewController: UIViewController) {
        viewController.perform(NSSelectorFromString(action), with: UIButton())
    }
    
    /// 수정 화면에서 제목만 고치고 저장하면 다른 값은 그대로여야 한다. 알림 설정이 잘못된 할 일은 다시 고를 때까지 저장하지 않는다.
    func testEditScreenChangesOnlyTitle() throws {
        UserDefaultStorage.set(true, forKey: .isAdsRemoved)
        for (fixture, invalidIds) in [(Fixture.live114, []), (.abnormal, [2, 3, 4, 7, 8])] {
            try open(fixture)
            for id in todoRepository.fetchTodos().map({ $0.todoId }) {
                var expected = try item(id)
                let viewController = try openWriteTodo(try item(id), in: group(expected.groupId))
                viewController.titleTextField.text = "제목만 수정"
                tap("tappedCompleteButton:", in: viewController)
                if !invalidIds.contains(id) {
                    expected.title = "제목만 수정"
                }
                XCTAssertEqual(try item(id), expected)
            }
        }
    }
    
    func testNewWeeklyTodoIsSavedAsEntered() throws {
        let viewController = try openWriteTodo(nil, in: group(5))
        viewController.titleTextField.text = "새 할 일"
        viewController.writeTodo.isDateNoti = true
        tap("tappepDateNotiWeeklyButton:", in: viewController)
        viewController.weekPicker?.pickerView(viewController.weekPickerView, didSelectRow: 5, inComponent: 0)
        let time = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 18, minute: 30)))
        viewController.timePicker?.selectedDate = time
        viewController.timeTextField.text = "오후 06:30"
        viewController.searchLocationMapView(didAddCoordinate: CLLocationCoordinate2D(latitude: 35, longitude: 129), radius: 300, locationType: .exit, name: "부산역")
        viewController.writeTodo.isLocationNoti = true
        runMainQueue()
        tap("tappedCompleteButton:", in: viewController)
        
        var expected = TodoItem(todoId: 10, groupId: 5, order: 101, title: "새 할 일", isDateNoti: true, date: time,
                                isLocationNoti: true, locationName: "부산역", longitude: 129, latitude: 35, radius: 300)
        expected.repeatNotiType = .weekly
        expected.weekType = .friday
        expected.locationNotiType = .exit
        let saved = try item(10)
        expected.order = saved.order
        XCTAssertEqual(saved, expected)
        XCTAssertEqual(center.identifiers, ["dateNotification10", "locationNotification10"])
    }
    
    /// 실제 권한 응답처럼 백그라운드 스레드에서 답한다.
    private final class BackgroundPermissionService: WriteTodoService {
        var isAllowed = true
        
        override func requestNotificationAuthorization(completion: @escaping (Bool) -> Void) {
            let isAnswered = DispatchSemaphore(value: 0)
            DispatchQueue.global().async {
                completion(self.isAllowed)
                isAnswered.signal()
            }
            isAnswered.wait()
        }
    }
    
    /// 권한 응답을 받은 스레드에서 입력값을 바꾸면, 사용자가 그사이 고친 다른 값이 사라질 수 있다.
    func testPermissionAnswerChangesInputOnMainThreadOnly() throws {
        let service = BackgroundPermissionService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        let viewController = try openWriteTodo(try item(9), in: group(5), service: service)
        for isAllowed in [true, false] {
            service.isAllowed = isAllowed
            viewController.dateNotiSwitch.isOn = true
            viewController.dateNotiSwitch.sendActions(for: .valueChanged)
            viewController.locationNotiSwitch.isOn = true
            viewController.locationNotiSwitch.sendActions(for: .valueChanged)
            let isChangedInBackground = viewController.writeTodo.isDateNoti == isAllowed || viewController.writeTodo.isLocationNoti == isAllowed
            XCTAssertFalse(isChangedInBackground)
            viewController.writeTodo.title = "그사이 수정"
            
            runMainQueue()
            XCTAssertEqual(viewController.writeTodo.isDateNoti, isAllowed)
            XCTAssertEqual(viewController.writeTodo.isLocationNoti, isAllowed)
            XCTAssertEqual(viewController.writeTodo.title, "그사이 수정")
            XCTAssertEqual(viewController.dateNotiSwitch.isOn, isAllowed)
            XCTAssertEqual(viewController.locationNotiSwitch.isOn, isAllowed)
        }
    }
    
    /// 완료 여부를 바꾸면 화면의 목록과 진행률도 바로 바뀐다.
    func testListScreensRefreshAfterCompleting() throws {
        let detail = try instantiate("Group", as: GroupDetailViewController.self)
        detail.inject(service: GroupDetailService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        detail.group = groupRepository.fetchGroup(id: 2)
        detail.loadViewIfNeeded()
        let home = try instantiate("Main", as: HomeViewController.self)
        home.inject(service: HomeService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        home.loadViewIfNeeded()
        home.fetchDataAndUI()
        
        let row = try XCTUnwrap(detail.todos.firstIndex { $0.todoId == 5 })
        for isComplete in [true, false] {
            detail.tableView(detail.tableView, didSelectRowAt: IndexPath(row: row, section: 0))
            runMainQueue()
            XCTAssertEqual(detail.todos[row].isComplete, isComplete)
            XCTAssertEqual(detail.percentLabel.text, isComplete ? "66 %" : "33 %")
        }
        for isComplete in [true, false] {
            home.completeTodo(with: try item(6), isComplete: isComplete)
            XCTAssertEqual(home.todos.first { $0.todoId == 6 }?.isComplete, isComplete)
        }
        
        detail.writeGroupDelegate = home
        let service = WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager)
        XCTAssertTrue(service.deleteGroup(id: 2))
        detail.completeDeleteGroup()
        runMainQueue()
        XCTAssertEqual(home.groups.map { $0.groupId }.sorted(), [0, 5, 6])
        XCTAssertEqual(home.todos.filter { $0.groupId == 2 }, [])
    }
    
    /// iPad에서 창 크기를 바꾸거나 iPhone Duo를 접고 펼치면 화면이 열린 채로 크기가 달라진다.
    func testScreensFollowWindowSize() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        func resize(_ width: CGFloat, _ height: CGFloat) {
            window.frame = CGRect(x: 0, y: 0, width: width, height: height)
            window.layoutIfNeeded()
            runMainQueue()
            window.layoutIfNeeded()
        }
        func show(_ viewController: UIViewController) {
            window.rootViewController = viewController
            window.isHidden = false
            resize(390, 700)
        }
        func gradientWidth(of view: UIView) -> CGFloat? {
            view.layer.sublayers?.compactMap { $0 as? CAGradientLayer }.first?.frame.width
        }
        let sizes: [(width: CGFloat, height: CGFloat)] = [(800, 700), (600, 700), (600, 560), (340, 560), (390, 700)]
        
        let home = try instantiate("Main", as: HomeViewController.self)
        home.inject(service: HomeService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        show(home)
        home.collectionView.scrollToItem(at: IndexPath(item: 1, section: 0), at: .centeredHorizontally, animated: false)
        home.currentGroupIndex = 1
        for size in sizes {
            resize(size.width, size.height)
            let card = try XCTUnwrap(home.collectionView.layoutAttributesForItem(at: IndexPath(item: 1, section: 0)))
            XCTAssertEqual(home.collectionView.bounds.width, home.view.safeAreaLayoutGuide.layoutFrame.width)
            XCTAssertEqual(card.size, CGSize(width: home.collectionView.bounds.width - 80, height: home.collectionView.bounds.height))
            XCTAssertEqual(card.center.x, home.collectionView.bounds.midX, accuracy: 1, "보던 카드가 가운데에 남아야 한다")
            XCTAssertEqual(home.gradientLayer.frame, home.view.bounds)
        }
        
        // 그룹이 지워져 보던 순번이 없어도 종료되지 않아야 한다.
        home.currentGroupIndex = 100
        resize(800, 700)
        
        for group in [groupRepository.fetchGroup(id: 2), nil] {
            let writeGroup = try instantiate("Group", as: WriteGroupViewController.self)
            writeGroup.inject(service: WriteGroupService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
            writeGroup.group = group
            show(writeGroup)
            for size in sizes {
                resize(size.width, size.height)
                let button: UIButton = group == nil ? writeGroup.addButton : writeGroup.editButton
                XCTAssertEqual(try XCTUnwrap(gradientWidth(of: button)), button.bounds.width, accuracy: 4)
            }
        }
        
        let writeTodo = try openWriteTodo(nil, in: group(2))
        show(writeTodo)
        for size in sizes {
            resize(size.width, size.height)
            XCTAssertEqual(try XCTUnwrap(gradientWidth(of: writeTodo.completeButtonView)), writeTodo.completeButtonView.bounds.width, accuracy: 4)
        }
    }
    
    /// 그룹이 많아도 보던 카드의 순번을 정확히 알아야, 배경색이 맞고 창 크기를 바꿔도 같은 카드에 머문다.
    func testCardIndexIsExactWithManyGroups() throws {
        for index in 0..<40 {
            var group = TodoGroup()
            group.groupId = 100 + index
            group.order = 100 + index
            group.title = "그룹 \(index)"
            XCTAssertTrue(groupRepository.add(group))
        }
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        defer { window.isHidden = true }
        let home = try instantiate("Main", as: HomeViewController.self)
        home.inject(service: HomeService(groupRepository: groupRepository, todoRepository: todoRepository, notificationManager: notificationManager))
        window.rootViewController = home
        window.isHidden = false
        
        for width in [320, 375, 393, 417, 466] as [CGFloat] {
            window.frame = CGRect(x: 0, y: 0, width: width, height: 700)
            window.layoutIfNeeded()
            runMainQueue()
            for index in 0..<home.collectionView.numberOfItems(inSection: 0) {
                let card = try XCTUnwrap(home.collectionView.layoutAttributesForItem(at: IndexPath(item: index, section: 0)))
                var target = CGPoint(x: card.center.x - home.collectionView.bounds.width / 2, y: 0)
                home.scrollViewWillEndDragging(home.collectionView, withVelocity: CGPoint(x: 1, y: 0), targetContentOffset: &target)
                XCTAssertEqual(home.currentGroupIndex, index, "폭 \(width)")
            }
        }
    }
    
    /// iPad에서 창이 작으면 키보드가 창을 다 가리지 않는다. 가린 높이만큼만 입력 영역을 줄여야 한다.
    func testInputAreaShrinksOnlyByCoveredHeight() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        let writeTodo = try openWriteTodo(nil, in: group(2))
        window.rootViewController = writeTodo
        window.isHidden = false
        window.layoutIfNeeded()
        runMainQueue()
        
        func showKeyboard(top: CGFloat, height: CGFloat) {
            let frame = writeTodo.view.convert(CGRect(x: 0, y: top, width: writeTodo.view.bounds.width, height: height), to: scene.screen.coordinateSpace)
            writeTodo.keyboardWillShow(Notification(name: UIResponder.keyboardWillShowNotification, userInfo: [UIResponder.keyboardFrameEndUserInfoKey: frame]))
            runMainQueue()
        }
        let bottom = writeTodo.view.bounds.height
        showKeyboard(top: bottom - 336, height: 336)
        XCTAssertEqual(writeTodo.scrollViewBottomMargin.constant, 336, accuracy: 0.5, "키보드가 다 가리면 키보드 높이만큼")
        showKeyboard(top: bottom - 120, height: 336)
        XCTAssertEqual(writeTodo.scrollViewBottomMargin.constant, 120, accuracy: 0.5, "일부만 가리면 가린 만큼")
        for top in [bottom - 20, bottom, bottom + 80] {
            showKeyboard(top: top, height: 336)
            XCTAssertEqual(writeTodo.scrollViewBottomMargin.constant, 50, accuracy: 0.5, "거의 가리지 않으면 키보드가 없을 때와 같게")
        }
    }
    
    /// iPad의 창 조절 버튼이 뒤로 가기 버튼을 가리면 위치 선택 화면에서 나올 수 없다. iPhone에서는 여백이 그대로여야 한다.
    func testScreenStaysBelowWindowControls() throws {
        guard #available(iOS 26.0, *) else { return }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        let viewController = UIViewController()
        let navigation = MainNavigationController(rootViewController: viewController)
        navigation.isNavigationBarHidden = true
        window.rootViewController = navigation
        window.isHidden = false
        window.layoutIfNeeded()
        runMainQueue()
        
        XCTAssertEqual(viewController.view.safeAreaInsets.top, window.edgeInsets(for: .safeArea(cornerAdaptation: .vertical)).top)
        if UIDevice.current.model == "iPhone", window.safeAreaInsets.right == 0 {
            XCTAssertEqual(viewController.view.safeAreaInsets.top, window.safeAreaInsets.top)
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
