//
//  RealmManager.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import Foundation

import FirebaseCrashlytics
import RealmSwift

class RealmManager {
    
    /// 기존 사용자의 DB와 맞춰져 있는 값. 저장하는 항목을 바꾸지 않는 한 올리지 않는다.
    static let schemaVersion: UInt64 = 3
    /// 기존 사용자와 같은 Realm 기본 위치(Documents/default.realm)
    static var fileURL: URL? {
        return Realm.Configuration.defaultConfiguration.fileURL
    }
    
    private let realm: Realm
    private let recordError: (NSError) -> Void
    
    /// DB를 연다. 실패하면 파일을 그대로 둔 채 오류를 던진다.
    /// - Parameter recordError: 저장에 실패했을 때 호출한다.
    init(preparation: RealmFilePreparation,
         recordError: @escaping (NSError) -> Void = { Crashlytics.crashlytics().record(error: $0) }) throws {
        self.recordError = recordError
        try preparation.prepare()
        
        let config = Realm.Configuration(
            fileURL: preparation.fileURL,
            schemaVersion: RealmManager.schemaVersion,
            migrationBlock: { migration, oldSchemaVersion in
                RealmManager.performMigration(migration: migration, oldSchemaVersion: oldSchemaVersion)
            }
        )
        realm = try Realm(configuration: config)
    }
    
    private static var opened: RealmManager?
    
    /// 앱이 쓰는 DB를 연다. 한 번 열면 같은 객체를 돌려주고, 실패하면 다시 호출할 수 있다.
    static func open() throws -> RealmManager {
        if let opened {
            return opened
        }
        guard let fileURL else {
            throw CocoaError(.fileNoSuchFile)
        }
        let realmManager = try RealmManager(preparation: RealmFilePreparation(fileURL: fileURL))
        opened = realmManager
        return realmManager
    }
    
    // MARK: - 저장
    enum WriteOperation: Int {
        case add = 1
        case update
        case delete
    }
    
    static let writeErrorDomain = "com.adcapsule.ToDoRim.RealmWrite"
    
    /// 커밋까지 끝났을 때만 true를 돌려준다.
    private func write(_ operation: WriteOperation, _ type: Object.Type, block: () -> Void) -> Bool {
        do {
            try realm.write(block)
            return true
        } catch {
            // Realm은 커밋에 실패하면 트랜잭션을 연 채로 둔다. 취소하지 않으면 다음 저장에서 앱이 종료된다.
            if realm.isInWriteTransaction {
                realm.cancelWrite()
            }
            let cause = error as NSError
            record(operation, type, cause: "\(cause.domain) \(cause.code)")
            return false
        }
    }
    
    /// 할 일 제목 같은 사용자 입력이 섞이지 않도록 작업, 종류, 원인 코드만 남긴다.
    private func record(_ operation: WriteOperation, _ type: Object.Type, cause: String) {
        recordError(NSError(domain: Self.writeErrorDomain, code: operation.rawValue, userInfo: [
            "operation": "\(operation)",
            "type": type.className(),
            "cause": cause
        ]))
    }
    
    func add<T: Object>(_ object: T) -> Bool {
        return write(.add, T.self) {
            _ = realm.create(T.self, value: object, update: .error)
        }
    }
    
    func update<T: Object>(_ type: T.Type, id: Int, block: (T) -> Void) -> Bool {
        guard let object = find(type, id: id) else {
            record(.update, type, cause: "not in database")
            return false
        }
        return write(.update, type) {
            block(object)
        }
    }
    
    func delete<T: Object>(_ type: T.Type, id: Int) -> Bool {
        guard let object = find(type, id: id) else {
            record(.delete, type, cause: "not in database")
            return false
        }
        return write(.delete, type) {
            realm.delete(object)
        }
    }
    
    /// 딸린 객체까지 한 트랜잭션에서 지운다. 도중에 앱이 꺼지거나 실패하면 모두 남는다.
    func delete<T: Object, Child: Object>(_ type: T.Type, id: Int, with children: Results<Child>) -> Bool {
        guard let object = find(type, id: id) else {
            record(.delete, type, cause: "not in database")
            return false
        }
        return write(.delete, type) {
            realm.delete(children)
            realm.delete(object)
        }
    }
    
    // MARK: - 조회
    func fetch<T: Object>(_ type: T.Type) -> Results<T> {
        return realm.objects(type)
    }
    
    func find<T: Object>(_ type: T.Type, id: Int) -> T? {
        return realm.object(ofType: type, forPrimaryKey: id)
    }
}
