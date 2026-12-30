//
//  TodoCompleting.swift
//  Todorim
//

import Foundation

/// 할 일의 완료 여부를 바꾸는 서비스. 홈과 그룹 상세가 같은 방법으로 처리한다.
protocol TodoCompleting {
    var todoRepository: TodoRepository { get }
    var notificationManager: NotificationManager { get }
}

extension TodoCompleting {
    func completeTodo(id: Int, isComplete: Bool) -> Bool {
        // 화면이 들고 있는 값은 완료 여부가 바뀌기 전의 값이므로, 저장된 할 일로 알림을 켜고 끈다.
        guard let todo = todoRepository.setComplete(isComplete, id: id) else { return false }
        notificationManager.update(with: todo)
        return true
    }
}
