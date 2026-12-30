//
//  RealmTodoRepository.swift
//  Todorim
//

import Foundation

import RealmSwift

final class RealmTodoRepository: TodoRepository {
    private let realmManager: RealmManager
    
    init(realmManager: RealmManager) {
        self.realmManager = realmManager
    }
    
    func nextId() -> Int {
        return (realmManager.fetch(Todo.self).max(ofProperty: "todoId") ?? 0) + 1
    }
    
    func nextOrder() -> Int {
        return (realmManager.fetch(Todo.self).max(ofProperty: "order") ?? 0) + 1
    }
    
    func fetchTodos() -> [TodoItem] {
        return realmManager.fetch(Todo.self).sorted(byKeyPath: "order").map { $0.item }
    }
    
    func fetchTodos(groupId: Int) -> [TodoItem] {
        return realmManager.fetch(Todo.self).filter("groupId == %@", groupId).sorted(byKeyPath: "order").map { $0.item }
    }
    
    func add(_ todo: TodoItem) -> Bool {
        return realmManager.add(Todo(todo))
    }
    
    func update(_ todo: TodoItem) -> Bool {
        return realmManager.update(Todo.self, id: todo.todoId) { $0.setContent(of: todo) }
    }
    
    func setComplete(_ isComplete: Bool, id: Int) -> TodoItem? {
        guard realmManager.update(Todo.self, id: id, block: { $0.isComplete = isComplete }) else { return nil }
        return realmManager.find(Todo.self, id: id)?.item
    }
    
    func delete(id: Int) -> Bool {
        return realmManager.delete(Todo.self, id: id)
    }
    
    func deleteAll(groupId: Int) -> Bool {
        return realmManager.delete(realmManager.fetch(Todo.self).filter("groupId == %@", groupId))
    }
}
