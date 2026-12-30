//
//  WriteGroupService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class WriteGroupService {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    private let notificationManager: NotificationManager
    
    init(groupRepository: GroupRepository, todoRepository: TodoRepository, notificationManager: NotificationManager = .shared) {
        self.groupRepository = groupRepository
        self.todoRepository = todoRepository
        self.notificationManager = notificationManager
    }
    
    /// 작성 화면의 초기값. 수정할 그룹이 없으면 새 그룹을 만든다.
    func initializeGroupData(group: TodoGroup?) -> TodoGroup {
        if let group {
            return group
        }
        var newGroup = TodoGroup()
        newGroup.groupId = groupRepository.nextId()
        newGroup.order = groupRepository.nextOrder()
        newGroup.appColorIndex = 0
        return newGroup
    }
    
    func addGroup(_ group: TodoGroup) -> Bool {
        return groupRepository.add(group)
    }
    
    func updateGroup(_ group: TodoGroup) -> Bool {
        return groupRepository.update(group)
    }
    
    /// 그룹과 그 안의 할 일을 지우고, 할 일의 알림도 지운다.
    func deleteGroup(id: Int) -> Bool {
        let todoIds = todoRepository.fetchTodos(groupId: id).map { $0.todoId }
        guard groupRepository.delete(id: id) else { return false }
        todoIds.forEach { notificationManager.remove(id: $0) }
        AnalyticsManager.shared.logEvent(.SUCCESS_DELETE_GROUP, parameters: [.TODO_COUNT: todoIds.count])
        return true
    }
}
