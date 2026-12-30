//
//  NotificationManager.swift
//  Todorim
//
//  Created by suni on 8/19/24.
//

import Foundation
import UserNotifications
import CoreLocation

/// UNUserNotificationCenter 중 이 앱이 쓰는 기능. 테스트에서 가짜로 바꿔 끼우기 위한 것이다.
protocol NotificationCenterProtocol: AnyObject {
    func add(_ request: UNNotificationRequest, withCompletionHandler completionHandler: (@Sendable (Error?) -> Void)?)
    func getPendingNotificationRequests(completionHandler: @escaping @Sendable ([UNNotificationRequest]) -> Void)
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
    /// 알림을 등록할 수 있는 권한이 있는지
    func getIsAuthorized(completionHandler: @escaping @Sendable (Bool) -> Void)
}

extension UNUserNotificationCenter: NotificationCenterProtocol {
    func getIsAuthorized(completionHandler: @escaping @Sendable (Bool) -> Void) {
        getNotificationSettings { settings in
            completionHandler([.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus))
        }
    }
}

class NotificationManager {
    static let shared = NotificationManager()
    private let center: NotificationCenterProtocol

    init(center: NotificationCenterProtocol = UNUserNotificationCenter.current()) {
        self.center = center
    }

    // MARK: - 알림 요청 만들기
    private func dateIdentifier(id: Int) -> String {
        return "dateNotification\(id)"
    }

    private func locationIdentifier(id: Int) -> String {
        return "locationNotification\(id)"
    }

    private func makeDateRequest(with todo: TodoItem) -> UNNotificationRequest? {
        guard let date = todo.date else { return nil }

        let content = UNMutableNotificationContent()
        content.title = todo.title
        content.sound = .default

        var triggerDate = DateComponents()
        var isRepeat = false
        switch todo.repeatNotiType {
        case .none:
            triggerDate = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            isRepeat = false
        case .daily:
            triggerDate = Calendar.current.dateComponents([.hour, .minute], from: date)
            isRepeat = true
        case .weekly:
            let dateComponent = Calendar.current.dateComponents([.hour, .minute], from: date)
            triggerDate = DateComponents(hour: dateComponent.hour, minute: dateComponent.minute, weekday: todo.weekType.weekday)
            isRepeat = true
        case .monthly:
            let dateComponent = Calendar.current.dateComponents([.hour, .minute], from: date)
            triggerDate = DateComponents(day: todo.day, hour: dateComponent.hour, minute: dateComponent.minute)
            isRepeat = true
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate,
                                                    repeats: isRepeat)
        return UNNotificationRequest(identifier: dateIdentifier(id: todo.todoId),
                                     content: content, trigger: trigger)
    }

    private func makeLocationRequest(with todo: TodoItem) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = todo.title
        content.sound = .default

        let coordinate = CLLocationCoordinate2D(latitude: todo.latitude, longitude: todo.longitude)
        let identifier = locationIdentifier(id: todo.todoId)
        let region = CLCircularRegion(center: coordinate, radius: todo.radius, identifier: identifier)

        switch todo.locationNotiType {
        case .entry:
            region.notifyOnEntry = true
            region.notifyOnExit = false
        case .exit:
            region.notifyOnExit = true
            region.notifyOnEntry = false
        case .none:
            break
        }

        let trigger = UNLocationNotificationTrigger(region: region, repeats: true)
        return UNNotificationRequest(identifier: identifier,
                                     content: content, trigger: trigger)
    }

    // MARK: - 등록 / 제거
    private func add(_ request: UNNotificationRequest) {
        center.removePendingNotificationRequests(withIdentifiers: [request.identifier])
        center.removeDeliveredNotifications(withIdentifiers: [request.identifier])

        center.add(request, withCompletionHandler: { error in
            if let error {
                print("Notification Add ERROR : \(error)")
            }
        })
    }

    func update(with todo: TodoItem) {
        // 완료한 할 일은 내용을 수정해도 알림을 다시 켜지 않는다.
        guard !todo.isComplete else {
            remove(id: todo.todoId)
            return
        }

        removeLegacy(id: todo.todoId)

        if todo.isDateNoti {
            if let request = makeDateRequest(with: todo) {
                add(request)
            }
        } else {
            center.removePendingNotificationRequests(withIdentifiers: [dateIdentifier(id: todo.todoId)])
        }

        if todo.isLocationNoti {
            add(makeLocationRequest(with: todo))
        } else {
            center.removePendingNotificationRequests(withIdentifiers: [locationIdentifier(id: todo.todoId)])
        }
    }

    func remove(id: Int) {
        center.removePendingNotificationRequests(withIdentifiers: [dateIdentifier(id: id), locationIdentifier(id: id)])
        removeLegacy(id: id)
    }
}

// MARK: - Start - Old Version: 삭제 예정
extension NotificationManager {

    /// v1이 등록한 알림의 식별자
    /// - v1.0.0: `dateNoti{할일}` / `locNoti{할일}`
    /// - v1.0.1: `dateNoti{그룹}_{할일}` / `locNoti{그룹}_{할일}`
    struct LegacyIdentifier {
        enum Kind: String {
            case date = "dateNoti"
            case location = "locNoti"
        }

        let rawValue: String
        let kind: Kind
        let todoId: Int

        /// 현재 식별자(`dateNotification…`)와 앞부분이 같으므로 전체 모양이 맞을 때만 인정한다.
        init?(_ identifier: String) {
            guard identifier.range(of: "^(dateNoti|locNoti)([0-9]+_)?[0-9]+$", options: .regularExpression) != nil,
                  let kind = [Kind.date, .location].first(where: { identifier.hasPrefix($0.rawValue) }),
                  let number = identifier.dropFirst(kind.rawValue.count).split(separator: "_").last,
                  let todoId = Int(number) else { return nil }
            self.rawValue = identifier
            self.kind = kind
            self.todoId = todoId
        }
    }

    /// 이 할 일로 v1이 등록한 알림을 지운다. 그룹을 옮긴 할 일도 찾도록 예약된 알림 목록에서 고른다.
    private func removeLegacy(id: Int) {
        center.getPendingNotificationRequests { [center] requests in
            let identifiers = requests
                .compactMap { LegacyIdentifier($0.identifier) }
                .filter { $0.todoId == id }
                .map { $0.rawValue }
            if !identifiers.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: identifiers)
            }
        }
    }

    /// v1에서 넘어온 알림을 현재 방식으로 옮긴다. 앱을 켤 때 메인 스레드에서 호출한다.
    ///
    /// - 울려야 하는 알림: 새 알림 등록에 성공한 뒤에만 v1 알림을 지운다. 실패하면 그대로 두고 다음 실행에 다시 한다.
    /// - 울리면 안 되는 알림(완료·삭제했거나 알림을 끈 할 일): 바로 지운다.
    /// - 새 알림이 울릴 수 없는 상태(지난 날짜 등)이면 지금 울리고 있는 v1 알림을 건드리지 않는다.
    /// - 알림 권한이 없으면 아무것도 바꾸지 않는다. 권한 없이 등록하면 iOS가 오류 없이 버리기 때문이다.
    ///
    /// - Parameter completion: 메인 스레드에서 호출된다. 모두 옮겼으면 true.
    func migrateLegacyNotifications(fetchTodos: @escaping () -> [TodoItem], completion: @escaping (Bool) -> Void) {
        center.getIsAuthorized { [center] isAuthorized in
            guard isAuthorized else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            center.getPendingNotificationRequests { requests in
                DispatchQueue.main.async {
                    self.migrate(requests.compactMap { LegacyIdentifier($0.identifier) }, fetchTodos: fetchTodos, completion: completion)
                }
            }
        }
    }
    
    private func migrate(_ legacies: [LegacyIdentifier], fetchTodos: @escaping () -> [TodoItem], completion: @escaping (Bool) -> Void) {
        var unnecessary = Set(legacies.map { $0.rawValue })
        var replacements: [Replacement] = []
        
        for todo in fetchTodos() where !todo.isComplete {
            for kind in [LegacyIdentifier.Kind.date, .location] where isOn(kind, todo: todo) {
                let identifiers = legacies.filter { $0.todoId == todo.todoId && $0.kind == kind }.map { $0.rawValue }
                unnecessary.subtract(identifiers)
                if !identifiers.isEmpty || hasV1Value(kind, todo: todo) {
                    replacements.append(Replacement(todoId: todo.todoId, kind: kind, legacyIdentifiers: identifiers))
                }
            }
        }
        
        if !unnecessary.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: Array(unnecessary))
        }
        replace(replacements[...], fetchTodos: fetchTodos, isSuccess: true, completion: completion)
    }
    
    private struct Replacement {
        let todoId: Int
        let kind: LegacyIdentifier.Kind
        let legacyIdentifiers: [String]
    }
    
    /// iOS가 앱마다 예약해 두는 알림 수. 넘겨서 등록하면 오류 없이 다른 알림이 사라진다.
    private static let maximumPendingCount = 64
    
    /// 예약할 수 있는 알림 수를 넘지 않도록 하나씩 바꾼다.
    private func replace(_ replacements: ArraySlice<Replacement>, fetchTodos: @escaping () -> [TodoItem],
                         isSuccess: Bool, completion: @escaping (Bool) -> Void) {
        guard let replacement = replacements.first else {
            completion(isSuccess)
            return
        }
        center.getPendingNotificationRequests { requests in
            DispatchQueue.main.async {
                self.replace(replacement, pendingRequests: requests, fetchTodos: fetchTodos) { isReplaced in
                    self.replace(replacements.dropFirst(), fetchTodos: fetchTodos, isSuccess: isSuccess && isReplaced, completion: completion)
                }
            }
        }
    }
    
    /// 그사이 사용자가 할 일을 수정·완료·삭제할 수 있으므로, 등록 직전의 할 일로 요청을 만든다.
    private func replace(_ replacement: Replacement, pendingRequests: [UNNotificationRequest], fetchTodos: @escaping () -> [TodoItem],
                         completion: @escaping (Bool) -> Void) {
        guard let todo = fetchTodos().first(where: { $0.todoId == replacement.todoId }),
              let request = makeReplacementRequest(replacement.kind, todo: todo) else {
            completion(true)
            return
        }
        let legacyRequests = pendingRequests.filter { replacement.legacyIdentifiers.contains($0.identifier) }
        let isFull = pendingRequests.filter { $0.identifier != request.identifier }.count >= Self.maximumPendingCount
        if isFull {
            guard !legacyRequests.isEmpty else {
                completion(false) // 다른 알림을 밀어내지 않는다. 자리가 나면 다음 실행에 등록한다.
                return
            }
            center.removePendingNotificationRequests(withIdentifiers: replacement.legacyIdentifiers)
        }
        center.add(request) { [center] error in
            // 오류가 없어도 등록되지 않을 수 있으므로 실제로 예약됐는지 확인한 뒤에 v1 알림을 지운다.
            center.getPendingNotificationRequests { requests in
                DispatchQueue.main.async {
                    let isAdded = error == nil && requests.contains { $0.identifier == request.identifier }
                    if isAdded {
                        center.removePendingNotificationRequests(withIdentifiers: replacement.legacyIdentifiers)
                    } else if isFull, fetchTodos().contains(where: { $0.todoId == replacement.todoId && !$0.isComplete }) {
                        legacyRequests.forEach { center.add($0, withCompletionHandler: nil) }
                    }
                    completion(isAdded)
                }
            }
        }
    }
    
    /// 실제로 울릴 수 있는 알림일 때만 돌려준다.
    private func makeReplacementRequest(_ kind: LegacyIdentifier.Kind, todo: TodoItem) -> UNNotificationRequest? {
        guard !todo.isComplete, isOn(kind, todo: todo) else { return nil }
        switch kind {
        case .date:
            guard let request = makeDateRequest(with: todo),
                  (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() != nil else { return nil }
            return request
        case .location:
            return todo.locationNotiType == .none ? nil : makeLocationRequest(with: todo)
        }
    }
    
    private func isOn(_ kind: LegacyIdentifier.Kind, todo: TodoItem) -> Bool {
        return kind == .date ? todo.isDateNoti : todo.isLocationNoti
    }
    
    private func hasV1Value(_ kind: LegacyIdentifier.Kind, todo: TodoItem) -> Bool {
        return kind == .date ? todo.hasV1RepeatType : todo.hasV1LocationType
    }
}
// MARK: - End - Old Version: 삭제 예정
