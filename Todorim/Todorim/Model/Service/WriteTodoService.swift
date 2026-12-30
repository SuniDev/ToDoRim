//
//  WriteTodoService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation
import UserNotifications
import CoreLocation

class WriteTodoService {
    
    let groupRepository: GroupRepository
    let todoRepository: TodoRepository
    private let notificationManager: NotificationManager
    
    init(groupRepository: GroupRepository, todoRepository: TodoRepository, notificationManager: NotificationManager = .shared) {
        self.groupRepository = groupRepository
        self.todoRepository = todoRepository
        self.notificationManager = notificationManager
    }
    
    /// 작성 화면의 초기값. 수정할 할 일이 없으면 그룹에 넣을 새 할 일을 만든다.
    func initializeTodoData(todo: TodoItem?, group: TodoGroup?) -> TodoItem {
        if let todo {
            return todo
        }
        var newTodo = TodoItem()
        if let group {
            newTodo.groupId = group.groupId
            newTodo.todoId = todoRepository.nextId()
            newTodo.order = todoRepository.nextOrder()
        }
        return newTodo
    }
    
    func getGroups() -> [TodoGroup] {
        return groupRepository.fetchGroups()
    }
    
    // 저장된 Todo를 새롭게 업데이트
    func updateTodo(_ todo: TodoItem) -> Bool {
        guard todoRepository.update(todo) else { return false }
        notificationManager.update(with: todo)
        return true
    }
    
    // 새로운 Todo를 저장
    func addTodo(_ todo: TodoItem) -> Bool {
        guard todoRepository.add(todo) else { return false }
        notificationManager.update(with: todo)
        return true
    }
    
    // 알림 권한 요청 및 처리
    func requestNotificationAuthorization(completion: @escaping (Bool) -> Void) {
        getNotificationSettingStatus(completion: { status in
            if status == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { didAllow, _ in 
                    if didAllow {
                        AnalyticsManager.shared.logEvent(.TAP_PERMISSION_PUSH_YES)
                    } else {
                        AnalyticsManager.shared.logEvent(.TAP_PERMISSION_PUSH_NO)
                    }
                    completion(didAllow)
                }
            } else {
                completion(status == .authorized)
            }
        })
    } 
    
    private func getNotificationSettingStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            completion(settings.authorizationStatus)
        }
    }
}
