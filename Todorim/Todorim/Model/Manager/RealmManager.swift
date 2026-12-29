//
//  RealmManager.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import Foundation

import RealmSwift

class RealmManager {
    
    /// 기존 사용자의 DB와 맞춰져 있는 값. 저장하는 항목을 바꾸지 않는 한 올리지 않는다.
    static let schemaVersion: UInt64 = 3
    /// 기존 사용자와 같은 Realm 기본 위치(Documents/default.realm)
    static var fileURL: URL? {
        return Realm.Configuration.defaultConfiguration.fileURL
    }
    
    private let realm: Realm
    
    /// DB를 연다. 실패하면 파일을 그대로 둔 채 오류를 던진다.
    init(preparation: RealmFilePreparation) throws {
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
    
    // MARK: - Start - Old Version: 삭제 예정
    private static func performMigration(migration: Migration, oldSchemaVersion: UInt64) {
        if oldSchemaVersion < 1 {
            migrateFromV100(migration: migration)
        } else if oldSchemaVersion < 3 {
            // 2. DataGroup -> Group으로 변환 및 listTask 내 DataTaskv2 -> Todo로 변환
            migration.enumerateObjects(ofType: DataGroup.className()) { oldObject, _ in
                guard let oldObject = oldObject else {
                    return
                }
                // 새로운 Group 객체 생성
                let newGroup = migration.create(Group.className())
                
                self.mapDataGroupToGroup(oldObject: oldObject, newObject: newGroup)
                
                // DataGroup 내 listTask를 Todo 목록으로 변환
                if let listTask = oldObject["listTask"] as? List<MigrationObject> {
                    for task in listTask {
                        let todo = migration.create(Todo.className())
                        self.mapDataTaskv2ToTodo(oldObject: task, newObject: todo)
                        
                        // groupId는 DataGroup의 groupNo를 사용합니다
                        todo["groupId"] = oldObject["groupNo"] as? Int
                    }
                }
            }
        }
    }
    
    /// v1.0.0(스키마 0) → 현재.
    /// v1.0.0에는 순서(`gOrder`, `tOrder`)가 없고, 할 일은 `DataTask`에 그룹 번호로 연결되어 있다.
    /// v1.0.1이 하던 것과 같이 순서는 번호 순으로 정하고, 그룹이 남아 있는 할 일만 옮긴다.
    private static func migrateFromV100(migration: Migration) {
        var groupNos = Set<Int>()
        migration.enumerateObjects(ofType: DataGroup.className()) { oldObject, _ in
            guard let oldObject, let groupNo = oldObject["groupNo"] as? Int else { return }
            groupNos.insert(groupNo)
            let newGroup = migration.create(Group.className())
            mapDataGroupToGroup(oldObject: oldObject, newObject: newGroup)
            newGroup["order"] = groupNo
        }
        migration.enumerateObjects(ofType: "DataTask") { oldObject, _ in
            guard let oldObject, let groupNo = oldObject["groupNo"] as? Int, groupNos.contains(groupNo) else { return }
            let newTodo = migration.create(Todo.className())
            mapDataTaskv2ToTodo(oldObject: oldObject, newObject: newTodo)
            newTodo["order"] = oldObject["taskNo"] as? Int
            newTodo["groupId"] = groupNo
        }
    }
    
    /// 해당 버전의 스키마에 없는 항목을 읽으면 앱이 종료되므로, 있을 때만 읽는다.
    private static func hasProperty(_ name: String, in object: MigrationObject) -> Bool {
        return object.objectSchema.properties.contains { $0.name == name }
    }
    
    private static func mapDataTaskv2ToTodo(oldObject: MigrationObject, newObject: MigrationObject) {
        if let taskNo = oldObject["taskNo"] as? Int { newObject["todoId"] = taskNo }
        if let title = oldObject["title"] as? String { newObject["title"] = title }
        if let isCheck = oldObject["isCheck"] as? Bool { newObject["isComplete"] = isCheck }
        if hasProperty("tOrder", in: oldObject), let tOrder = oldObject["tOrder"] as? Int { newObject["order"] = tOrder }
        if let isDateNoti = oldObject["isDateNoti"] as? Bool { newObject["isDateNoti"] = isDateNoti }
        newObject["date"] = oldObject["date"] as? Date
        
        if let week = oldObject["week"] as? Int { newObject["week"] = week }
        if let day = oldObject["day"] as? Int { newObject["day"] = day }
        if let repeatType = oldObject["pRepeatType"] as? String { newObject["repeatType"] = repeatType }
        if let isLocNoti = oldObject["isLocNoti"] as? Bool { newObject["isLocationNoti"] = isLocNoti }
        if let locTitle = oldObject["locTitle"] as? String { newObject["locationName"] = locTitle }
        if let locType = oldObject["plocType"] as? String { newObject["locationType"] = locType }
        if let longitude = oldObject["longitude"] as? Double { newObject["longitude"] = longitude }
        if let latitude = oldObject["latitude"] as? Double { newObject["latitude"] = latitude }
        if let radius = oldObject["radius"] as? Double { newObject["radius"] = radius }
    }
    
    private static func mapDataGroupToGroup(oldObject: MigrationObject, newObject: MigrationObject) {
        if let groupNo = oldObject["groupNo"] as? Int { newObject["groupId"] = groupNo }
        if hasProperty("gOrder", in: oldObject), let gOrder = oldObject["gOrder"] as? Int { newObject["order"] = gOrder }
        if let title = oldObject["title"] as? String { newObject["title"] = title }
        
        if let colorIndex = oldObject["colorIndex"] as? Int {
            newObject["appColorIndex"] = colorIndex
            newObject["startColorHax"] = GroupColor.getStart(index: colorIndex).toHexString()
            newObject["endColorHax"] = GroupColor.getEnd(index: colorIndex).toHexString()
        }
    }
    // MARK: - End - Old Version: 삭제 예정
    
    /// 객체의 값을 복사해 저장한다. 넘긴 객체는 DB와 연결되지 않으므로 저장한 뒤에도 자유롭게 바꿀 수 있다.
    func add<T: Object>(_ object: T) -> Bool {
        do {
            try realm.write {
                _ = realm.create(T.self, value: object, update: .error)
            }
            return true
        } catch let error as NSError {
            print("Failed to add object to Realm: \(error.localizedDescription)")
            return false
        }
    }
    
    func delete<T: Object>(object: T, completion: @escaping (_ isSuccess: Bool, _ error: Error?) -> Void) {
        // DB에 연결되지 않았거나 이미 지워진 객체를 지우려 하면 앱이 종료된다.
        guard object.realm != nil, !object.isInvalidated else {
            completion(false, nil)
            return
        }
        do {
            try realm.write {
                realm.delete(object)
                completion(true, nil)
            }
        } catch let error as NSError {
            print("Failed to delete object from Realm: \(error.localizedDescription)")
            completion(false, error)
        }
    }
    
    func delete<T: Object>(object: Results<T>, completion: @escaping (_ isSuccess: Bool, _ error: Error?) -> Void) {
        do {
            try realm.write {
                realm.delete(object)
                completion(true, nil)
            }
        } catch let error as NSError {
            print("Failed to delete object from Realm: \(error.localizedDescription)")
            completion(false, error)
        }
    }
    
    func fetch<T: Object>(_ type: T.Type) -> Results<T>? {
        return realm.objects(type)
    }
    
    func update(block: () -> Void, completion: @escaping (_ isSuccess: Bool, _ error: Error?) -> Void) {
        do {
            try realm.write {
                block()
                completion(true, nil)
            }
        } catch let error as NSError {
            print("Failed to update object in Realm: \(error.localizedDescription)")
            completion(false, error)
        }
    }
}
