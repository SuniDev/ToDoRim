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
    
    var url: URL {
        return Bundle(for: TestDatabase.self).bundleURL.appendingPathComponent("Fixtures/\(rawValue).realm")
    }
}

/// 테스트마다 따로 쓰는 임시 폴더의 DB. 시뮬레이터에 설치된 앱의 DB는 건드리지 않는다.
final class TestDatabase {
    let directory: URL
    var fileURL: URL { return directory.appendingPathComponent("default.realm") }
    var backupDirectory: URL { return directory.appendingPathComponent("RealmBackup") }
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
        return try RealmManager(preparation: RealmFilePreparation(fileURL: fileURL, backupDirectory: backupDirectory, appVersion: appVersion))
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
