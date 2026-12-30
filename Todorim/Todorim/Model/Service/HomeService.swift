//
//  HomeService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class HomeService: TodoCompleting {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    
    let notificationManager: NotificationManager

    init(groupRepository: GroupRepository, todoRepository: TodoRepository, notificationManager: NotificationManager = .shared) {
        self.groupRepository = groupRepository
        self.todoRepository = todoRepository
        self.notificationManager = notificationManager
    }
    
    func fetchGroups() -> [TodoGroup] {
        return groupRepository.fetchGroups()
    }
    
    func fetchTodos() -> [TodoItem] {
        return todoRepository.fetchTodos()
    }
}
