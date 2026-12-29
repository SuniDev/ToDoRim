//
//  DataContractTests.swift
//  TodorimTests
//

import XCTest
import RealmSwift
@testable import Todorim

/// 기존 사용자의 기기에 이미 저장된 이름들. 이 테스트가 실패하면 테스트가 아니라 코드를 되돌려야 한다.
final class DataContractTests: XCTestCase {
    
    /// Realm이 실제로 저장하는 항목. (RealmSwift의 스키마 API는 테스트 타깃에서 링크되지 않아 Objective-C 쪽 정보를 읽는다)
    private func columns(_ type: Object.Type) -> [String] {
        let schema = (type as AnyObject).perform(NSSelectorFromString("sharedSchema"))?.takeUnretainedValue()
        let properties = schema?.value(forKey: "properties") as? [NSObject] ?? []
        return properties.map { property in
            let name = property.value(forKey: "name") as? String ?? ""
            let isArray = property.value(forKey: "array") as? Bool == true
            let type = isArray ? "list<\(property.value(forKey: "objectClassName") as? String ?? "")>" : "\(property.value(forKey: "type") ?? "")"
            return "\(name):\(type)\(property.value(forKey: "optional") as? Bool == true ? "?" : "")"
        }.sorted()
    }
    
    func testStoredClassesAndProperties() {
        let int = PropertyType.int.rawValue, bool = PropertyType.bool.rawValue, string = PropertyType.string.rawValue
        let double = PropertyType.double.rawValue, date = PropertyType.date.rawValue
        
        XCTAssertEqual(Group.className(), "Group")
        XCTAssertEqual(Group.primaryKey(), "groupId")
        XCTAssertEqual(columns(Group.self), [
            "appColorIndex:\(int)", "endColorHax:\(string)", "groupId:\(int)", "order:\(int)", "startColorHax:\(string)", "title:\(string)"
        ])
        
        XCTAssertEqual(Todo.className(), "Todo")
        XCTAssertEqual(Todo.primaryKey(), "todoId")
        XCTAssertEqual(columns(Todo.self), [
            "date:\(date)?", "day:\(int)", "groupId:\(int)", "isComplete:\(bool)", "isDateNoti:\(bool)", "isLocationNoti:\(bool)",
            "latitude:\(double)", "locationName:\(string)", "locationType:\(string)", "longitude:\(double)", "order:\(int)",
            "radius:\(double)", "repeatType:\(string)", "title:\(string)", "todoId:\(int)", "week:\(int)"
        ])
        
        XCTAssertEqual(DataGroup.className(), "DataGroup")
        XCTAssertEqual(columns(DataGroup.self), [
            "colorIndex:\(int)", "gOrder:\(int)", "groupNo:\(int)", "listTask:list<DataTaskv2>", "title:\(string)"
        ])
        XCTAssertEqual(DataTaskv2.className(), "DataTaskv2")
        XCTAssertEqual(columns(DataTaskv2.self), [
            "date:\(date)", "day:\(int)", "isCheck:\(bool)", "isDateNoti:\(bool)", "isLocNoti:\(bool)", "latitude:\(double)",
            "locTitle:\(string)", "longitude:\(double)", "pRepeatType:\(string)", "plocType:\(string)", "radius:\(double)",
            "tOrder:\(int)", "taskNo:\(int)", "title:\(string)", "week:\(int)"
        ])
    }
    
    func testFileLocationAndSchemaVersion() throws {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        XCTAssertEqual(RealmManager.fileURL?.standardizedFileURL.path,
                       documents.appendingPathComponent("default.realm").standardizedFileURL.path)
        
        let database = try TestDatabase(.v101)
        _ = try database.open()
        XCTAssertEqual(RealmManager.schemaVersion, 3)
        XCTAssertEqual(RealmFilePreparation.fileFormat(of: database.fileURL), 24, "라이브 1.1.3과 같은 파일 포맷이어야 한다.")
    }
    
    func testStoredStrings() {
        XCTAssertEqual([RepeatNotificationType.none, .daily, .weekly, .monthly].map { $0.rawValue }, ["none", "daily", "weekly", "monthly"])
        XCTAssertEqual([LocationNotificationType.none, .entry, .exit].map { $0.rawValue }, ["none", "entry", "exit"])
        XCTAssertEqual(WeekType.allCases.map { $0.rawValue }, Array(0...7))
        XCTAssertEqual(WeekType.sunday.rawValue, 1)
        XCTAssertEqual([RepeatConfig.none, .daily, .weekly, .monthly].map { $0.rawValue }, ["반복안함", "매일", "매주", "매월"])
        XCTAssertEqual([LocationConfig.entry, .exit].map { $0.rawValue }, ["도착할 때", "출발할 때"])
    }
    
    func testUserDefaultsKeysAndIdentifiers() {
        let keys: [UserDefaultStorage.UserDefaultsKey] = [
            .isInitYn, .isInit, .isShowRequestIDAFAuth, .isAdsRemoved, .showAdsCount, .requestAppReviewCount, .writeTodoCount
        ]
        XCTAssertEqual(keys.map { $0.rawValue }, [
            "isInitYn", "isInit", "isShowRequestIDAFAuth", "isAdsRemoved", "showAdsCount", "requestAppReviewCount", "writeTodoCount"
        ])
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.adcapsule.ToDoRim")
        XCTAssertEqual(Constants.appProductId, "com.adcapsule.ToDoRim.product")
    }
    
    func testForceUpdateDefaultDoesNotLockOutThisVersion() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "RemoteConfigDefaults", withExtension: "plist"))
        let defaults = try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: Any])
        let force = try XCTUnwrap(defaults["forceUpdateVersion"] as? String)
        XCTAssertNotEqual(Constants.appVersion.compare(force, options: .numeric), .orderedAscending)
    }
}
