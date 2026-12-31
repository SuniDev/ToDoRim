//
//  TestSupport.swift
//  TodorimTests
//

import XCTest
import CoreLocation
import UserNotifications
import RealmSwift
@testable import Todorim

/// 실제 사용자 상태를 본뜬 DB 파일. 만든 방법은 Fixtures/README.md 참고.
enum Fixture: String {
    case v100
    case v101
    case live113FromV101 = "live113_from_v101"
    case live113Fresh = "live113_fresh"
    case live114
    case abnormal
    
    var url: URL {
        return Bundle(for: TestDatabase.self).bundleURL.appendingPathComponent("Fixtures/\(rawValue).realm")
    }
}

/// 테스트마다 따로 쓰는 임시 폴더의 DB. 시뮬레이터에 설치된 앱의 DB는 건드리지 않는다.
final class TestDatabase {
    let directory: URL
    var fileURL: URL { return directory.appendingPathComponent("default.realm") }
    var backupDirectory: URL { return directory.appendingPathComponent("RealmBackup") }
    /// 저장에 실패해 Crashlytics로 보내려던 오류
    private(set) var recordedErrors: [NSError] = []
    var backupNames: [String] {
        return ((try? FileManager.default.contentsOfDirectory(atPath: backupDirectory.path)) ?? []).sorted()
    }
    
    init(_ fixture: Fixture? = nil) throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("TodorimTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let fixture {
            try FileManager.default.copyItem(at: fixture.url, to: fileURL)
        }
    }
    
    deinit {
        try? FileManager.default.removeItem(at: directory)
    }
    
    func open(appVersion: String = "9.9.9") throws -> RealmManager {
        return try RealmManager(preparation: RealmFilePreparation(fileURL: fileURL, backupDirectory: backupDirectory, appVersion: appVersion),
                                recordError: { [weak self] in self?.recordedErrors.append($0) })
    }
    
    /// 저장 공간이 부족할 때처럼 DB 파일이 더 커질 수 없는 상태에서 실행한다.
    func withoutFreeSpace(_ body: () -> Void) throws {
        signal(SIGXFSZ, SIG_IGN) // 한도를 넘겨 쓰면 앱을 종료하는 대신 오류를 돌려주게 한다.
        var original = rlimit()
        getrlimit(RLIMIT_FSIZE, &original)
        var limited = original
        limited.rlim_cur = rlim_t(try Data(contentsOf: fileURL).count)
        setrlimit(RLIMIT_FSIZE, &limited)
        defer { setrlimit(RLIMIT_FSIZE, &original) }
        body()
    }
}

/// 서비스나 화면의 해석을 거치지 않고 DB에 저장된 값을 그대로 읽는다. 한 줄이 그룹 또는 할 일 하나이다.
extension RealmManager {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
    
    private func text(_ value: Any?) -> String {
        guard let value else { return "-" }
        return (value as? Date).map { Self.dateFormatter.string(from: $0) } ?? "\(value)"
    }
    
    /// 번호, 순서, 이름 | 색 번호, 시작 색, 끝 색
    var storedGroups: [String] {
        let ids = RealmGroupRepository(realmManager: self).fetchGroups().map { $0.groupId }.sorted()
        return ids.compactMap { find(Group.self, id: $0) }.map { group in
            [["groupId", "order", "title"], ["appColorIndex", "startColorHax", "endColorHax"]]
                .map { $0.map { text(group[$0]) }.joined(separator: ", ") }.joined(separator: " | ")
        }
    }
    
    /// 번호, 그룹, 순서, 완료, 이름 | 시간 알림, 시각, 요일, 날짜, 반복 | 위치 알림, 이름, 종류, 위도, 경도, 반경
    var storedTodos: [String] {
        let ids = RealmTodoRepository(realmManager: self).fetchTodos().map { $0.todoId }.sorted()
        return ids.compactMap { find(Todo.self, id: $0) }.map { todo in
            [["todoId", "groupId", "order", "isComplete", "title"], ["isDateNoti", "date", "week", "day", "repeatType"],
             ["isLocationNoti", "locationName", "locationType", "latitude", "longitude", "radius"]]
                .map { $0.map { text(todo[$0]) }.joined(separator: ", ") }.joined(separator: " | ")
        }
    }
}

/// 등록된 알림을 기억하기만 하는 가짜 알림 센터.
/// iOS처럼 64개가 찬 뒤에 새로 등록하면 오류 없이 기존 알림 하나를 버린다. (iOS 26.5 시뮬레이터에서 확인한 동작)
final class FakeNotificationCenter: NotificationCenterProtocol, @unchecked Sendable {
    private(set) var pending: [String: UNNotificationRequest] = [:]
    private(set) var dropped: [String] = []
    var addError: Error?
    var isAuthorized = true
    /// 이 식별자는 iOS가 권한이 없을 때처럼 오류 없이 버린다.
    var silentlyIgnored: Set<String> = []
    var willAdd: ((UNNotificationRequest) -> Void)?
    
    var identifiers: [String] { return pending.keys.sorted() }
    
    func insert(_ identifiers: String...) {
        for identifier in identifiers {
            pending[identifier] = UNNotificationRequest(identifier: identifier, content: UNNotificationContent(), trigger: nil)
        }
    }
    
    func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: (@Sendable (Error?) -> Void)?) {
        willAdd?(request)
        if addError == nil, isAuthorized, !silentlyIgnored.contains(request.identifier) {
            if pending[request.identifier] == nil, pending.count >= 64, let victim = identifiers.first {
                pending[victim] = nil
                dropped.append(victim)
            }
            pending[request.identifier] = request
        }
        completionHandler?(addError)
    }
    
    func getPendingNotificationRequests(completionHandler: @escaping @Sendable ([UNNotificationRequest]) -> Void) {
        completionHandler(Array(pending.values))
    }
    
    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        identifiers.forEach { pending[$0] = nil }
    }
    
    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) { }
    
    func getIsAuthorized(completionHandler: @escaping @Sendable (Bool) -> Void) {
        completionHandler(isAuthorized)
    }
    
    func dateTrigger(_ identifier: String) -> UNCalendarNotificationTrigger? {
        return pending[identifier]?.trigger as? UNCalendarNotificationTrigger
    }
    
    func region(_ identifier: String) -> CLRegion? {
        return (pending[identifier]?.trigger as? UNLocationNotificationTrigger)?.region
    }
}

/// 테스트가 바꾼 UserDefaults 값을 원래대로 되돌린다.
final class UserDefaultsRestorer {
    private let saved: [(key: UserDefaultStorage.UserDefaultsKey, value: Any?)]
    
    init(_ keys: UserDefaultStorage.UserDefaultsKey...) {
        saved = keys.map { ($0, UserDefaultStorage.getObject(forKey: $0)) }
        keys.forEach { UserDefaultStorage.remove(forKey: $0) }
    }
    
    func restore() {
        saved.forEach { UserDefaultStorage.set($0.value, forKey: $0.key) }
    }
}

// MARK: - 화면
extension XCTestCase {
    func instantiate<T: UIViewController>(_ storyboard: String, as type: T.Type) throws -> T {
        return try XCTUnwrap(UIStoryboard(name: storyboard, bundle: .main).instantiateViewController(withIdentifier: "\(type)") as? T)
    }
    
    /// 화면 코드가 메인 큐에 미뤄 둔 작업을 실행한다.
    /// 시간만 기다리면 컴퓨터가 바쁠 때 작업이 남은 채로 넘어가므로, 뒤에 넣은 표시의 차례가 올 때까지 기다린다.
    func runMainQueue() {
        // 미뤄 둔 작업이 다시 작업을 미루는 경우까지 기다린다.
        for _ in 0..<3 {
            var isDone = false
            DispatchQueue.main.async { isDone = true }
            while !isDone {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }
}
