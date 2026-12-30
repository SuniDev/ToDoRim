//
//  DatabaseUpgradeTests.swift
//  TodorimTests
//

import XCTest
import RealmSwift
@testable import Todorim

/// 기존 사용자가 업데이트했을 때 그룹과 할 일이 하나도 빠지거나 바뀌지 않는지 확인한다.
final class DatabaseUpgradeTests: XCTestCase {
    
    // MARK: - 기대값 (Fixtures/make_v1_fixtures.m 과 같은 내용)
    private struct ExpectedTodo {
        let id: Int
        let group: Int
        let title: String
        var isComplete = false
        var isDateNoti = false
        var repeatType = RepeatNotificationType.none
        var week = 1
        var day = 1
        var isLocationNoti = false
        var locationType = LocationNotificationType.entry
    }
    
    private let expectedTodos = [
        ExpectedTodo(id: 1, group: 0, title: "매일 물 마시기", isDateNoti: true, repeatType: .daily),
        ExpectedTodo(id: 2, group: 0, title: "매주 분리수거", isDateNoti: true, repeatType: .weekly, week: 4),
        ExpectedTodo(id: 3, group: 0, title: "매월 월세", isDateNoti: true, repeatType: .monthly, day: 25),
        ExpectedTodo(id: 4, group: 0, title: "한 번 병원", isDateNoti: true),
        ExpectedTodo(id: 5, group: 2, title: "도착하면 우유", isLocationNoti: true),
        ExpectedTodo(id: 6, group: 2, title: "출발하면 전화", isLocationNoti: true, locationType: .exit),
        ExpectedTodo(id: 7, group: 2, title: "완료한 매일", isComplete: true, isDateNoti: true, repeatType: .daily),
        ExpectedTodo(id: 9, group: 5, title: "알림 없음 🎉")
    ]
    
    private func date(year: Int?, month: Int?, day: Int?) -> Date? {
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 9, minute: 30))
    }
    
    private func assertV1Data(_ manager: RealmManager, groupOrders: [Int: Int], todoOrder: (Int) -> Int,
                              file: StaticString = #filePath, line: UInt = #line) {
        let groups = RealmGroupRepository(realmManager: manager).fetchGroups()
        XCTAssertEqual(groups.map { $0.groupId }, groupOrders.sorted { $0.value < $1.value }.map { $0.key }, file: file, line: line)
        let expectedGroups: [Int: (title: String, color: Int)] = [0: ("기본그룹", 0), 2: ("집 💫", 3), 5: ("회사", 9), 6: ("빈 그룹", 1)]
        for group in groups {
            XCTAssertEqual(group.title, expectedGroups[group.groupId]?.title, file: file, line: line)
            XCTAssertEqual(group.appColorIndex, expectedGroups[group.groupId]?.color, file: file, line: line)
            XCTAssertEqual(group.order, groupOrders[group.groupId], file: file, line: line)
            XCTAssertEqual(group.startColorHex, GroupColor.getStart(index: group.appColorIndex).toHexString(), file: file, line: line)
            XCTAssertEqual(group.endColorHex, GroupColor.getEnd(index: group.appColorIndex).toHexString(), file: file, line: line)
        }
        
        let todos = RealmTodoRepository(realmManager: manager).fetchTodos()
        XCTAssertEqual(todos.map { $0.todoId }.sorted(), expectedTodos.map { $0.id }, file: file, line: line)
        for expected in expectedTodos {
            guard let todo = todos.first(where: { $0.todoId == expected.id }) else { continue }
            let name = expected.title
            XCTAssertEqual(todo.title, expected.title, file: file, line: line)
            XCTAssertEqual(todo.groupId, expected.group, name, file: file, line: line)
            XCTAssertEqual(todo.order, todoOrder(expected.id), name, file: file, line: line)
            XCTAssertEqual(todo.isComplete, expected.isComplete, name, file: file, line: line)
            XCTAssertEqual(todo.isDateNoti, expected.isDateNoti, name, file: file, line: line)
            XCTAssertEqual(todo.repeatNotiType, expected.repeatType, name, file: file, line: line)
            XCTAssertEqual(todo.weekType.rawValue, expected.week, name, file: file, line: line)
            XCTAssertEqual(todo.day, expected.day, name, file: file, line: line)
            // v1은 반복 알림의 날짜에 시각만 저장했다.
            let expectedDate = expected.repeatType == .none ? date(year: 2020, month: 3, day: 15) : date(year: nil, month: nil, day: nil)
            XCTAssertEqual(todo.date, expectedDate, name, file: file, line: line)
            XCTAssertEqual(todo.isLocationNoti, expected.isLocationNoti, name, file: file, line: line)
            XCTAssertEqual(todo.locationNotiType, expected.locationType, name, file: file, line: line)
            XCTAssertEqual(todo.locationName, expected.isLocationNoti ? "서울역" : "", name, file: file, line: line)
            XCTAssertEqual(todo.latitude, expected.isLocationNoti ? 37.5547 : 0, name, file: file, line: line)
            XCTAssertEqual(todo.longitude, expected.isLocationNoti ? 126.9707 : 0, name, file: file, line: line)
            XCTAssertEqual(todo.radius, expected.isLocationNoti ? 250 : 100, name, file: file, line: line)
        }
    }
    
    // MARK: - 업데이트 경로
    func testV100UserKeepsEverything() throws {
        let database = try TestDatabase(.v100)
        XCTAssertEqual(RealmFilePreparation.fileFormat(of: database.fileURL), 9)
        assertV1Data(try database.open(), groupOrders: [0: 0, 2: 2, 5: 5, 6: 6], todoOrder: { $0 })
    }
    
    func testV101UserKeepsEverything() throws {
        let database = try TestDatabase(.v101)
        XCTAssertEqual(RealmFilePreparation.fileFormat(of: database.fileURL), 9)
        assertV1Data(try database.open(), groupOrders: [0: 3, 2: 2, 5: 1, 6: 0], todoOrder: { 100 - $0 })
    }
    
    func testLiveUserFromV101KeepsEverything() throws {
        let database = try TestDatabase(.live113FromV101)
        assertV1Data(try database.open(), groupOrders: [0: 3, 2: 2, 5: 1, 6: 0], todoOrder: { 100 - $0 })
        XCTAssertEqual(database.backupNames, ["before-9.9.9.realm"])
    }
    
    func testLiveFreshUserKeepsEverything() throws {
        let manager = try TestDatabase(.live113Fresh).open()
        let groups = RealmGroupRepository(realmManager: manager).fetchGroups()
        let todos = RealmTodoRepository(realmManager: manager).fetchTodos()
        XCTAssertEqual(groups.map { $0.title }, [L10n.Group.Init.title])
        XCTAssertEqual(groups.map { $0.appColorIndex }, [1])
        XCTAssertEqual(todos.map { $0.title }, [L10n.Todo.Init.title])
    }
    
    /// 1.1.4에서 추가·수정·완료·삭제한 사용자. 수정하지 않은 v1 할 일에는 한글 값이 남아 있다.
    func testLive114UserKeepsEverything() throws {
        let database = try TestDatabase(.live114)
        let manager = try database.open()
        XCTAssertEqual(manager.storedGroups.map { $0.components(separatedBy: " | ")[0] }, [
            "0, 3, 기본그룹", "2, 2, 집 💫", "5, 1, 회사", "6, 0, 빈 그룹", "7, 4, 1.1.4 그룹"
        ])
        XCTAssertEqual(manager.storedTodos, [
            "1, 0, 99, 0, 매일 물 마시기 | 1, 0001-01-01 09:30, 1, 1, 매일 | 0, , 도착할 때, 0, 0, 100",
            "2, 0, 98, 0, 매주 분리수거 | 1, 0001-01-01 09:30, 4, 1, 매주 | 0, , 도착할 때, 0, 0, 100",
            "3, 0, 97, 0, 매월 월세 수정 | 1, 0001-01-01 09:30, 1, 25, monthly | 0, , entry, 0, 0, 100",
            "4, 0, 96, 1, 한 번 병원 | 1, 2020-03-15 09:30, 1, 1, 반복안함 | 0, , 도착할 때, 0, 0, 100",
            "5, 2, 95, 0, 도착하면 우유 | 0, 2020-03-15 09:30, 1, 1, 반복안함 | 1, 서울역, 도착할 때, 37.5547, 126.9707, 250",
            "6, 2, 94, 0, 출발하면 전화 | 0, 2020-03-15 09:30, 1, 1, 반복안함 | 1, 서울역, 출발할 때, 37.5547, 126.9707, 250",
            "7, 2, 93, 1, 완료한 매일 | 1, 0001-01-01 09:30, 1, 1, 매일 | 0, , 도착할 때, 0, 0, 100",
            "8, 7, 100, 0, 매주 금요일 | 1, 2026-12-30 18:30, 6, 0, weekly | 0, , none, 0, 0, 100",
            "9, 7, 101, 0, 매월 말일에 출발하면 | 1, 2026-12-30 18:30, 0, 31, monthly | 1, 부산역, exit, 35.1152, 129.0422, 300"
        ])
        XCTAssertEqual(RealmFilePreparation.fileFormat(of: database.fileURL), 24)
    }
    
    /// 해석할 수 없는 값도 고치거나 지우지 않는다.
    func testAbnormalDataIsKeptAsIs() throws {
        let manager = try TestDatabase(.abnormal).open()
        XCTAssertEqual(manager.storedGroups.dropFirst(), [
            "2, 1, 없는 색 번호 | 99, #ff123456, #ff654321",
            "3, 0,  | 0, , 색상 아님"
        ])
        XCTAssertEqual(manager.storedTodos, [
            "1, 4, 0, 0, 그룹이 없는 할 일 | 1, 2020-03-15 18:30, 0, 0, daily | 0, , none, 0, 0, 100",
            "2, 1, 0, 0, 요일 0 | 1, 2020-03-15 18:30, 0, 0, weekly | 0, , none, 0, 0, 100",
            "3, 1, 0, 0, 날짜 0 | 1, 2020-03-15 18:30, 0, 0, monthly | 0, , none, 0, 0, 100",
            "4, 1, 0, 0, 날짜 32 | 1, 2020-03-15 18:30, 0, 32, monthly | 0, , none, 0, 0, 100",
            "5, 1, 0, 0, 모르는 반복 | 1, 2020-03-15 18:30, 0, 0, yearly | 0, , none, 0, 0, 100",
            "6, 1, 0, 0, 알림은 꺼졌는데 값이 남음 | 0, 2020-03-15 18:30, 9, 15, 매일 | 0, 서울역, 출발할 때, 37.5547, 126.9707, 250",
            "7, 1, 0, 0, 시각 없음 | 1, -, 0, 0, daily | 0, , none, 0, 0, 100",
            "8, 1, 0, 0, 모르는 위치 | 0, -, 0, 0, none | 1, , nearby, 999, -999, 0",
            "9, 1, -1, 1,  | 0, -, 0, 0, none | 0, , none, 0, 0, 100"
        ])
    }
    
    func testNewInstallOpensEmptyDatabase() throws {
        let database = try TestDatabase()
        let manager = try database.open()
        XCTAssertTrue(RealmGroupRepository(realmManager: manager).fetchGroups().isEmpty)
        XCTAssertEqual(database.backupNames, [])
    }
    
    func testOpeningAgainChangesNothing() throws {
        let database = try TestDatabase(.v100)
        for _ in 0..<3 {
            try autoreleasepool {
                assertV1Data(try database.open(), groupOrders: [0: 0, 2: 2, 5: 5, 6: 6], todoOrder: { $0 })
            }
        }
    }
    
    // MARK: - 업데이트 직후 저장
    /// 저장할 때마다 번호로 다시 찾으므로, 마이그레이션이 번호를 바꿔 넣은 직후에도 모두 찾아야 한다.
    func testV1UserCanSaveRightAfterUpdating() throws {
        for fixture in [Fixture.v100, .v101] {
            let database = try TestDatabase(fixture)
            XCTAssertEqual(RealmFilePreparation.fileFormat(of: database.fileURL), 9)
            var saved: [String] = []
            try autoreleasepool {
                let manager = try database.open()
                try saveEverything(manager)
                saved = manager.storedTodos + manager.storedGroups
            }
            XCTAssertEqual(database.recordedErrors, [])
            try autoreleasepool {
                let manager = try database.open()
                XCTAssertEqual(manager.storedTodos + manager.storedGroups, saved, "다시 실행해도 저장한 그대로여야 한다.")
            }
        }
    }
    
    private func saveEverything(_ manager: RealmManager) throws {
        let groups = RealmGroupRepository(realmManager: manager), todos = RealmTodoRepository(realmManager: manager)
        let center = FakeNotificationCenter()
        let notifications = NotificationManager(center: center)
        let home = HomeService(groupRepository: groups, todoRepository: todos, notificationManager: notifications)
        let detail = GroupDetailService(groupRepository: groups, todoRepository: todos, notificationManager: notifications)
        let writeTodo = WriteTodoService(groupRepository: groups, todoRepository: todos, notificationManager: notifications)
        let writeGroup = WriteGroupService(groupRepository: groups, todoRepository: todos, notificationManager: notifications)
        
        // 완료했다가 취소하면 처음과 같다.
        let original = manager.storedTodos
        XCTAssertEqual(original.count, expectedTodos.count)
        for expected in expectedTodos {
            XCTAssertTrue(home.completeTodo(id: expected.id, isComplete: !expected.isComplete), expected.title)
            XCTAssertEqual(todos.fetchTodos().first { $0.todoId == expected.id }?.isComplete, !expected.isComplete, expected.title)
            XCTAssertTrue(detail.completeTodo(id: expected.id, isComplete: expected.isComplete), expected.title)
        }
        XCTAssertEqual(manager.storedTodos, original)
        
        // 제목을 고치면 제목만 바뀐다.
        for todo in todos.fetchTodos() {
            var edited = writeTodo.initializeTodoData(todo: todo, group: nil)
            edited.title += " 수정"
            XCTAssertTrue(writeTodo.updateTodo(edited), todo.title)
        }
        XCTAssertEqual(manager.storedTodos, zip(original, expectedTodos).map { $0.replacingOccurrences(of: $1.title, with: "\($1.title) 수정") })
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification2", "dateNotification3", "dateNotification4",
                                            "locationNotification5", "locationNotification6"], "완료한 할 일(7)의 알림은 켜지지 않는다.")
        
        // 그룹 수정, 번호가 0인 그룹에 추가, 새 그룹 추가
        var group = try XCTUnwrap(groups.fetchGroup(id: 0))
        group.title = "기본그룹 수정"
        XCTAssertTrue(writeGroup.updateGroup(group))
        XCTAssertEqual(groups.fetchGroup(id: 0)?.title, "기본그룹 수정")
        var newTodo = writeTodo.initializeTodoData(todo: nil, group: group)
        newTodo.title = "새 할 일"
        XCTAssertTrue(writeTodo.addTodo(newTodo))
        XCTAssertEqual(todos.fetchTodos(groupId: 0).map { $0.todoId }.sorted(), [1, 2, 3, 4, 10])
        var newGroup = group
        newGroup.groupId = groups.nextId()
        XCTAssertTrue(writeGroup.addGroup(newGroup))
        XCTAssertEqual(groups.fetchGroups().map { $0.groupId }.sorted(), [0, 2, 5, 6, 7])
        
        // 할 일 하나, 할 일이 든 그룹, 빈 그룹 삭제
        XCTAssertTrue(detail.deleteTodo(id: 9))
        XCTAssertTrue(writeGroup.deleteGroup(id: 2))
        XCTAssertTrue(writeGroup.deleteGroup(id: 6))
        XCTAssertEqual(todos.fetchTodos().map { $0.todoId }.sorted(), [1, 2, 3, 4, 10])
        XCTAssertEqual(groups.fetchGroups().map { $0.groupId }.sorted(), [0, 5, 7])
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification2", "dateNotification3", "dateNotification4"])
    }
    
    // MARK: - 원본 보호
    func testOriginalV1FileIsKept() throws {
        let database = try TestDatabase(.v101)
        let original = try Data(contentsOf: Fixture.v101.url)
        _ = try database.open()
        XCTAssertEqual(database.backupNames, ["before-9.9.9.realm", "original-format9.realm"])
        for name in database.backupNames {
            XCTAssertEqual(try Data(contentsOf: database.backupDirectory.appendingPathComponent(name)), original, name)
        }
    }
    
    func testDamagedV1FileThrowsAndStaysUntouched() throws {
        let database = try TestDatabase(.v101)
        var damaged = try Data(contentsOf: database.fileURL)
        damaged.removeSubrange(4096...)
        try damaged.write(to: database.fileURL)
        
        XCTAssertThrowsError(try database.open())
        XCTAssertEqual(try Data(contentsOf: database.fileURL), damaged)
        XCTAssertFalse(database.backupNames.contains { $0.hasPrefix("upgrading-") || $0.hasPrefix("copying-") })
    }
    
    func testFileThatIsNotRealmThrowsAndStaysUntouched() throws {
        let database = try TestDatabase()
        let data = Data(repeating: 7, count: 5000)
        try data.write(to: database.fileURL)
        XCTAssertThrowsError(try database.open())
        XCTAssertEqual(try Data(contentsOf: database.fileURL), data)
    }
    
    func testCanOpenAfterFailure() throws {
        let database = try TestDatabase()
        try Data(repeating: 7, count: 5000).write(to: database.fileURL)
        XCTAssertThrowsError(try database.open())
        
        try FileManager.default.removeItem(at: database.fileURL)
        try FileManager.default.copyItem(at: Fixture.v101.url, to: database.fileURL)
        assertV1Data(try database.open(), groupOrders: [0: 3, 2: 2, 5: 1, 6: 0], todoOrder: { 100 - $0 })
    }
    
    // MARK: - 버전별 복사본
    func testBackupIsMadeOncePerVersionAndOldOnesArePruned() throws {
        let database = try TestDatabase(.v101)
        let expected = [
            ("1.1.8", ["before-1.1.8.realm"]),
            ("1.1.8", ["before-1.1.8.realm"]),
            ("1.1.9", ["before-1.1.8.realm", "before-1.1.9.realm"]),
            ("1.1.10", ["before-1.1.10.realm", "before-1.1.9.realm"]),
            ("1.2", ["before-1.1.10.realm", "before-1.2.realm"]),
            ("1.2.1", ["before-1.2.1.realm", "before-1.2.realm"]),
            ("1.3", ["before-1.2.1.realm", "before-1.3.realm"])
        ]
        for (version, names) in expected {
            try autoreleasepool { _ = try database.open(appVersion: version) }
            XCTAssertEqual(database.backupNames, names + ["original-format9.realm"], version)
        }
    }
    
    func testOpensEvenIfBackupIsImpossible() throws {
        let database = try TestDatabase(.live113FromV101)
        try Data().write(to: database.backupDirectory) // 폴더를 만들 자리에 파일이 있어 복사할 수 없다.
        assertV1Data(try database.open(), groupOrders: [0: 3, 2: 2, 5: 1, 6: 0], todoOrder: { 100 - $0 })
    }
}
