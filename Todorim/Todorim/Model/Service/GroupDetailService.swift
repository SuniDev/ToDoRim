//
//  GroupDetailService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class GroupDetailService {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    
    private let notificationManager: NotificationManager

    init(groupRepository: GroupRepository, todoRepository: TodoRepository, notificationManager: NotificationManager = .shared) {
        self.groupRepository = groupRepository
        self.todoRepository = todoRepository
        self.notificationManager = notificationManager
    }
    
    func fetchGroup(id: Int) -> TodoGroup? {
        return groupRepository.fetchGroup(id: id)
    }
    
    func fetchTodos(groupId: Int) -> [TodoItem] {
        return todoRepository.fetchTodos(groupId: groupId)
    }
    
    func completeTodo(id: Int, isComplete: Bool) -> Bool {
        // 화면이 들고 있는 값은 완료 여부가 바뀌기 전의 값이므로, 저장된 할 일로 알림을 정한다.
        guard let todo = todoRepository.setComplete(isComplete, id: id) else { return false }
        if todo.isComplete {
            notificationManager.remove(id: todo.todoId)
        } else {
            notificationManager.update(with: todo)
        }
        return true
    }
    
    func deleteTodo(id: Int) -> Bool {
        guard todoRepository.delete(id: id) else { return false }
        notificationManager.remove(id: id)
        return true
    }
}
