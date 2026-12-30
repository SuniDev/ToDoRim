//
//  InitializationService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class InitializationService {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    private let notificationManager: NotificationManager
    
    init(groupRepository: GroupRepository, todoRepository: TodoRepository, notificationManager: NotificationManager = .shared) {
        self.groupRepository = groupRepository
        self.todoRepository = todoRepository
        self.notificationManager = notificationManager
    }
    
    func initializeData() {
        // MARK: Old Version: isInitYn 삭제 예정
        let isInitYn = UserDefaultStorage.getObject(forKey: .isInitYn) as? String ?? "N"
        if isInitYn == "N" {
            let isInit = UserDefaultStorage.getObject(forKey: .isInit) as? Bool ?? true            
            if isInit {
                // 초기 그룹과 할일 데이터를 추가 (이미 데이터가 있으면 건드리지 않는다)
                if groupRepository.fetchGroups().isEmpty && todoRepository.fetchTodos().isEmpty {
                    _ = groupRepository.add(getInitGroup())
                    _ = todoRepository.add(getInitTodo())
                }
                UserDefaultStorage.set(false, forKey: .isInit)
            }
        }
        
        migrateLegacyNotifications()
    }
    
    // MARK: Old Version: 삭제 예정
    /// v1이 등록한 알림을 현재 방식으로 옮긴다. 모두 옮길 때까지 앱을 켤 때마다 다시 시도한다.
    private func migrateLegacyNotifications() {
        guard UserDefaultStorage.getObject(forKey: .isLegacyNotiMigrated) as? Bool != true else { return }
        
        notificationManager.migrateLegacyNotifications(fetchTodos: { [groupRepository, todoRepository] in
            // 그룹이 지워져 화면에 보이지 않는 할 일의 알림은 옮기지 않는다.
            let groupIds = Set(groupRepository.fetchGroups().map { $0.groupId })
            return todoRepository.fetchTodos().filter { groupIds.contains($0.groupId) }
        }, completion: { isSuccess in
            if isSuccess {
                UserDefaultStorage.set(true, forKey: .isLegacyNotiMigrated)
            }
        })
    }
    
    private func getInitGroup() -> TodoGroup {
        var group = TodoGroup()
        group.title = L10n.Group.Init.title
        group.appColorIndex = 1
        return group
    }
    
    private func getInitTodo() -> TodoItem {
        var todo = TodoItem()
        todo.title = L10n.Todo.Init.title
        return todo
    }
}
