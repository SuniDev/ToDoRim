//
//  HomeService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class HomeService {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    
    private let notificationManager: NotificationManager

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
    
    func completeTodo(id: Int, isComplete: Bool) -> Bool {
        // 화면이 들고 있는 값은 완료 여부가 바뀌기 전의 값이므로, 저장된 할 일로 알림을 정한다.
        guard let todo = todoRepository.setComplete(isComplete, id: id) else { return false }
        if todo.isComplete {
            notificationManager.remove(id: todo.todoId)
        } else if todo.isDateNoti || todo.isLocationNoti {
            notificationManager.update(with: todo)
        }
        return true
    }
    
    func deleteGroup(id: Int) -> Bool {
        let todoIds = todoRepository.fetchTodos(groupId: id).map { $0.todoId }
        
        AnalyticsManager.shared.logEvent(.SUCCESS_DELETE_GROUP, parameters: [.TODO_COUNT: todoIds.count])
        
        guard todoRepository.deleteAll(groupId: id) else { return false }
        todoIds.forEach { notificationManager.remove(id: $0) }
        return true
    }
}
