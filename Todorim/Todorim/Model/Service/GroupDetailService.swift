//
//  GroupDetailService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class GroupDetailService: TodoCompleting {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    
    let notificationManager: NotificationManager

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
    
    func deleteTodo(id: Int) -> Bool {
        guard todoRepository.delete(id: id) else { return false }
        notificationManager.remove(id: id)
        return true
    }
}
