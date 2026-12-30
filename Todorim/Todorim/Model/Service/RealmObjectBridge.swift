//
//  RealmObjectBridge.swift
//  Todorim
//

import Foundation

// 아직 값 타입으로 옮기지 않은 화면을 서비스와 이어 주는 임시 코드. 화면을 모두 옮기면 이 파일을 지운다.
// 화면에 넘기는 객체는 모두 DB와 연결되지 않은 복사본이다.

extension HomeService {
    func fetchGroups() -> [Group] {
        return groupRepository.fetchGroups().map { Group($0) }
    }
    
    func fetchTodos() -> [Todo] {
        return todoRepository.fetchTodos().map { Todo($0) }
    }
    
    func completeTodo(todo: Todo, isComplete: Bool, completion: (Bool) -> Void) {
        completion(completeTodo(id: todo.todoId, isComplete: isComplete))
    }
    
    func deleteGroup(groupId: Int, completion: (Bool) -> Void) {
        completion(deleteGroup(id: groupId))
    }
}

extension GroupDetailService {
    func fetchGroup(id: Int) -> Group? {
        return groupRepository.fetchGroup(id: id).map { Group($0) }
    }
    
    func fetchTodos(for group: Group) -> [Todo] {
        return fetchTodos(groupId: group.groupId).map { Todo($0) }
    }
    
    func completeTodo(todo: Todo, isComplete: Bool, completion: (Bool) -> Void) {
        completion(completeTodo(id: todo.todoId, isComplete: isComplete))
    }
    
    func deleteTodo(todo: Todo, completion: (Bool) -> Void) {
        completion(deleteTodo(id: todo.todoId))
    }
}

extension WriteGroupService {
    func initializeGroupData(group: Group?) -> Group {
        return Group(initializeGroupData(group: group?.item))
    }
    
    func addGroup(_ group: Group, completion: (Bool) -> Void) {
        completion(addGroup(group.item))
    }
    
    func updateGroup(_ group: Group, with newGroupData: Group, completion: (Bool) -> Void) {
        completion(updateGroup(newGroupData.item))
    }
    
    func deleteGroup(_ group: Group, completion: (Bool) -> Void) {
        completion(deleteGroup(id: group.groupId))
    }
}

extension WriteTodoService {
    func initializeTodoData(todo: Todo?, group: Group?, groups: [Group]) -> Todo {
        return Todo(initializeTodoData(todo: todo?.item, group: group?.item))
    }
    
    func getGroups() -> [Group] {
        return groupRepository.fetchGroups().map { Group($0) }
    }
    
    func updateTodo(with todo: Todo, updateTodo: Todo, completion: (Bool) -> Void) {
        completion(self.updateTodo(updateTodo.item))
    }
    
    func addTodo(_ todo: Todo) -> Bool {
        return addTodo(todo.item)
    }
    
    func resetDateNotificationSettings(for todo: Todo) {
        var item = todo.item
        item.resetDateNotification()
        todo.setContent(of: item)
    }
    
    func resetLocationNotificationSettings(for todo: Todo) {
        var item = todo.item
        item.resetLocationNotification()
        todo.setContent(of: item)
    }
}
