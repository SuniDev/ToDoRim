//
//  RealmGroupRepository.swift
//  Todorim
//

import Foundation

import RealmSwift

final class RealmGroupRepository: GroupRepository {
    private let realmManager: RealmManager
    
    init(realmManager: RealmManager) {
        self.realmManager = realmManager
    }
    
    func nextId() -> Int {
        let groupMax = realmManager.fetch(Group.self).max(ofProperty: "groupId") ?? 0
        let todoMax = realmManager.fetch(Todo.self).max(ofProperty: "groupId") ?? 0
        return max(groupMax, todoMax) + 1
    }
    
    func nextOrder() -> Int {
        return (realmManager.fetch(Group.self).max(ofProperty: "order") ?? 0) + 1
    }
    
    func fetchGroups() -> [TodoGroup] {
        return realmManager.fetch(Group.self).sorted(byKeyPath: "order").map { $0.item }
    }
    
    func fetchGroup(id: Int) -> TodoGroup? {
        return realmManager.find(Group.self, id: id)?.item
    }
    
    func add(_ group: TodoGroup) -> Bool {
        return realmManager.add(Group(group))
    }
    
    func update(_ group: TodoGroup) -> Bool {
        return realmManager.update(Group.self, id: group.groupId) { $0.setContent(of: group) }
    }
    
    func delete(id: Int) -> Bool {
        return realmManager.delete(Group.self, id: id, with: realmManager.fetch(Todo.self).filter("groupId == %@", id))
    }
}
