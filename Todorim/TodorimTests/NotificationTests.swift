//
//  NotificationTests.swift
//  TodorimTests
//

import XCTest
import CoreLocation
import UserNotifications
@testable import Todorim

final class NotificationTests: XCTestCase {
    private var center: FakeNotificationCenter!
    private var manager: NotificationManager!
    
    override func setUp() {
        super.setUp()
        center = FakeNotificationCenter()
        manager = NotificationManager(center: center)
    }
    
    private let halfPastNine = Calendar.current.date(from: DateComponents(hour: 9, minute: 30))
    
    /// repeatType/locationType에는 DB에 저장된 문자열을 그대로 넣는다.
    private func makeTodo(id: Int = 12, group: Int = 1, isComplete: Bool = false, repeatType: String? = nil, date: Date? = nil,
                          week: WeekType = .sunday, day: Int = 1, locationType: String? = nil) -> Todo {
        let todo = Todo()
        todo.todoId = id
        todo.groupId = group
        todo.title = "할 일 \(id)"
        todo.isComplete = isComplete
        todo.weekType = week
        todo.day = day
        if let repeatType {
            todo.isDateNoti = true
            todo.date = date ?? halfPastNine
            todo.setValue(repeatType, forKey: "repeatType")
        }
        if let locationType {
            todo.isLocationNoti = true
            todo.setValue(locationType, forKey: "locationType")
            todo.latitude = 37.5
            todo.longitude = 127
        }
        return todo
    }
    
    @discardableResult
    private func migrate(_ todos: @escaping () -> [Todo]) -> Bool {
        let expectation = expectation(description: "migrate")
        var result = false
        manager.migrateLegacyNotifications(fetchTodos: todos) {
            result = $0
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 5)
        return result
    }
    
    // MARK: - v1 한글 값
    func testReadsStoredValues() {
        let repeats: [String: RepeatNotificationType] = [
            "반복안함": .none, "매일": .daily, "매주": .weekly, "매월": .monthly,
            "none": .none, "daily": .daily, "weekly": .weekly, "monthly": .monthly, "모르는 값": .none, "": .none
        ]
        for (value, expected) in repeats {
            XCTAssertEqual(makeTodo(repeatType: value).repeatNotiType, expected, value)
        }
        let locations: [String: LocationNotificationType] = [
            "도착할 때": .entry, "출발할 때": .exit, "none": .none, "entry": .entry, "exit": .exit, "모르는 값": .none, "": .none
        ]
        for (value, expected) in locations {
            XCTAssertEqual(makeTodo(locationType: value).locationNotiType, expected, value)
        }
    }
    
    func testV1RepeatsAreScheduledAsV1Did() {
        manager.update(with: makeTodo(id: 1, repeatType: "매일"))
        manager.update(with: makeTodo(id: 2, repeatType: "매주", week: .wednesday))
        manager.update(with: makeTodo(id: 3, repeatType: "매월", day: 25))
        manager.update(with: makeTodo(id: 4, locationType: "도착할 때"))
        manager.update(with: makeTodo(id: 5, locationType: "출발할 때"))
        
        XCTAssertEqual(center.dateTrigger("dateNotification1")?.dateComponents, DateComponents(hour: 9, minute: 30))
        XCTAssertEqual(center.dateTrigger("dateNotification2")?.dateComponents, DateComponents(hour: 9, minute: 30, weekday: 4))
        XCTAssertEqual(center.dateTrigger("dateNotification3")?.dateComponents, DateComponents(day: 25, hour: 9, minute: 30))
        XCTAssertTrue((1...3).allSatisfy { center.dateTrigger("dateNotification\($0)")?.repeats == true })
        XCTAssertEqual(center.region("locationNotification4").map { [$0.notifyOnEntry, $0.notifyOnExit] }, [true, false])
        XCTAssertEqual(center.region("locationNotification5").map { [$0.notifyOnEntry, $0.notifyOnExit] }, [false, true])
    }
    
    // MARK: - 완료한 할 일
    func testEditingCompletedTodoDoesNotTurnNotificationOn() {
        center.insert("dateNotification12", "locationNotification12", "dateNoti1_12")
        manager.update(with: makeTodo(isComplete: true, repeatType: "daily", locationType: "entry"))
        XCTAssertEqual(center.identifiers, [])
    }
    
    // MARK: - v1 알림 식별자
    func testRemoveAlsoRemovesLegacyNotificationsOfTheSameTodoOnly() {
        center.insert("dateNotification12", "locationNotification12", "dateNoti12", "locNoti12", "dateNoti1_12", "locNoti7_12")
        let others = ["dateNotification1", "dateNotification112", "locationNotification2", "dateNoti1", "dateNoti112", "dateNoti12_1", "locNoti1_112"]
        others.forEach { center.insert($0) }
        manager.remove(id: 12)
        XCTAssertEqual(center.identifiers, others.sorted())
    }
    
    func testUpdateReplacesLegacyNotificationEvenIfGroupChanged() {
        center.insert("dateNoti3_12", "dateNoti12")
        manager.update(with: makeTodo(group: 8, repeatType: "daily"))
        XCTAssertEqual(center.identifiers, ["dateNotification12"])
    }
    
    func testLegacyIdentifierAcceptsOnlyExactForms() {
        for identifier in ["dateNotification1", "locationNotification1", "dateNoti", "dateNoti1_", "dateNoti1_2_3", "dateNoti-1", "xdateNoti1", "locNoti1a", ""] {
            XCTAssertNil(NotificationManager.LegacyIdentifier(identifier), identifier)
        }
        XCTAssertEqual(NotificationManager.LegacyIdentifier("dateNoti0_7")?.todoId, 7)
        XCTAssertEqual(NotificationManager.LegacyIdentifier("locNoti15")?.todoId, 15)
    }
    
    // MARK: - 업데이트 후 첫 실행
    func testMigrationMovesOnlyNotificationsThatShouldRing() {
        let todos = [
            makeTodo(id: 1, repeatType: "매일"),                       // v1 알림이 남아 있음
            makeTodo(id: 2, repeatType: "매주", week: .monday),        // v1 알림은 사라졌지만 값은 v1 그대로
            makeTodo(id: 3, isComplete: true, repeatType: "매일"),     // 완료함
            makeTodo(id: 4),                                          // 알림을 끔
            makeTodo(id: 5, repeatType: "daily"),                     // 1.1.x에서 만든 할 일
            makeTodo(id: 6, locationType: "출발할 때")
        ]
        center.insert("dateNoti0_1", "dateNoti1", "dateNoti0_3", "locNoti4", "dateNotification5", "dateNoti0_99", "locNoti2_6")
        
        XCTAssertTrue(migrate { todos })
        XCTAssertEqual(center.identifiers, ["dateNotification1", "dateNotification2", "dateNotification5", "locationNotification6"])
        XCTAssertNil(center.pending["dateNotification5"]?.trigger, "v1과 관계없는 알림은 다시 등록하지 않는다.")
        XCTAssertEqual(center.region("locationNotification6")?.notifyOnExit, true)
    }
    
    func testMigrationKeepsLegacyNotificationIfAddFails() {
        center.insert("dateNoti0_1")
        center.addError = NSError(domain: "test", code: 1)
        XCTAssertFalse(migrate { [self.makeTodo(id: 1, repeatType: "매일")] })
        XCTAssertEqual(center.identifiers, ["dateNoti0_1"])
        
        center.addError = nil
        XCTAssertTrue(migrate { [self.makeTodo(id: 1, repeatType: "매일")] })
        XCTAssertEqual(center.identifiers, ["dateNotification1"])
    }
    
    /// 권한 없이 등록하면 iOS는 오류 없이 버린다. 이때 v1 알림을 지우면 나중에 알림을 켜도 울리지 않는다.
    func testMigrationWaitsForPermission() {
        let todos = [makeTodo(id: 1, repeatType: "매일"), makeTodo(id: 2, isComplete: true, repeatType: "매일")]
        center.insert("dateNoti0_1", "dateNoti0_2")
        center.isAuthorized = false
        XCTAssertFalse(migrate { todos })
        XCTAssertEqual(center.identifiers, ["dateNoti0_1", "dateNoti0_2"])
        
        center.isAuthorized = true
        XCTAssertTrue(migrate { todos })
        XCTAssertEqual(center.identifiers, ["dateNotification1"])
    }
    
    func testMigrationKeepsLegacyNotificationIfNewOneIsSilentlyIgnored() {
        for count in [2, 64] { // 자리가 있을 때와 꽉 찼을 때
            setUp()
            let todos = (1...count).map { makeTodo(id: $0, repeatType: "매일") }
            todos.forEach { center.insert("dateNoti0_\($0.todoId)") }
            center.silentlyIgnored = ["dateNotification2"]
            XCTAssertFalse(migrate { todos })
            XCTAssertEqual(center.identifiers.count, count)
            XCTAssertTrue(center.identifiers.contains("dateNoti0_2"))
        }
    }
    
    /// 1.1.x에서 수정하며 반복이 "없음"으로 덮어써진 할 일: 새 알림은 울릴 수 없으므로 아직 울리는 v1 알림을 남긴다.
    func testMigrationKeepsLegacyNotificationIfNewOneWouldNeverRing() {
        center.insert("dateNoti0_1")
        XCTAssertTrue(migrate { [self.makeTodo(id: 1, repeatType: "none")] })
        XCTAssertEqual(center.identifiers, ["dateNoti0_1"])
    }
    
    func testMigrationRespectsChangesMadeMeanwhile() {
        let first = makeTodo(id: 1, repeatType: "매일"), second = makeTodo(id: 2, repeatType: "매일")
        center.insert("dateNoti0_1", "dateNoti0_2")
        center.willAdd = { [manager] request in
            if request.identifier == "dateNotification1" { // 첫 알림을 옮기는 사이 사용자가 두 번째 할 일을 완료했다.
                second.isComplete = true
                manager?.remove(id: 2)
            }
        }
        XCTAssertTrue(migrate { [first, second] })
        XCTAssertEqual(center.identifiers, ["dateNotification1"])
    }
    
    func testMigrationLosesNothingWhenPendingLimitIsReached() {
        let todos = (1...64).map { makeTodo(id: $0, repeatType: "매일") }
        todos.forEach { center.insert("dateNoti0_\($0.todoId)") }
        XCTAssertTrue(migrate { todos })
        XCTAssertEqual(center.identifiers, todos.map { "dateNotification\($0.todoId)" }.sorted())
        XCTAssertEqual(center.dropped, [])
    }
    
    func testMigrationWaitsForRoomInsteadOfPushingOthersOut() {
        let todos = (1...65).map { makeTodo(id: $0, repeatType: "매일") } // 65번의 v1 알림은 이미 사라진 상태
        todos.dropLast().forEach { center.insert("dateNoti0_\($0.todoId)") }
        XCTAssertFalse(migrate { todos })
        XCTAssertEqual(center.identifiers, todos.dropLast().map { "dateNotification\($0.todoId)" }.sorted())
        
        todos[0].isComplete = true
        manager.remove(id: 1)
        XCTAssertTrue(migrate { todos })
        XCTAssertEqual(center.identifiers, todos.dropFirst().map { "dateNotification\($0.todoId)" }.sorted())
        XCTAssertEqual(center.dropped, [])
    }
    
    func testMigrationRestoresLegacyNotificationIfAddFailsWhenFull() {
        let todos = (1...64).map { makeTodo(id: $0, repeatType: "매일") }
        todos.forEach { center.insert("dateNoti0_\($0.todoId)") }
        center.willAdd = { [center] request in
            center?.addError = request.identifier == "dateNotification5" ? NSError(domain: "test", code: 1) : nil
        }
        XCTAssertFalse(migrate { todos })
        XCTAssertEqual(center.identifiers.count, 64)
        XCTAssertTrue(center.identifiers.contains("dateNoti0_5"))
        XCTAssertEqual(center.dropped, [])
    }
}
