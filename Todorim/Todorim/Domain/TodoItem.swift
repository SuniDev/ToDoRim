//
//  TodoItem.swift
//  Todorim
//

import Foundation

/// 할 일. 화면과 서비스는 DB 객체 대신 이 값을 쓴다.
///
/// DB의 `Todo`와 항목이 1:1로 같다. 앱이 해석하지 못하는 값도 고치지 않고 그대로 들고 있어야,
/// 제목만 수정했을 때 나머지 값이 사라지지 않는다.
struct TodoItem: Equatable {
    var todoId = 0
    var groupId = 0
    var order = 0
    var title = ""
    var isComplete = false
    
    // MARK: 날짜 알림
    var isDateNoti = false
    var date: Date?
    private(set) var week = 0   // 1: 일요일 ~ 7: 토요일
    var day = 0                 // 1 ~ 31일
    private(set) var repeatType = RepeatNotificationType.none.rawValue
    
    // MARK: 위치 알림
    var isLocationNoti = false
    var locationName = ""
    private(set) var locationType = LocationNotificationType.none.rawValue
    var longitude = 0.0
    var latitude = 0.0
    var radius = 100.0
}

// MARK: - 저장된 값의 해석
extension TodoItem {
    var weekType: WeekType {
        get { return WeekType(rawValue: week) ?? .none }
        set { week = newValue.rawValue }
    }
    
    var repeatNotiType: RepeatNotificationType {
        get { return RepeatNotificationType(storedValue: repeatType) }
        set { repeatType = newValue.rawValue }
    }
    
    var locationNotiType: LocationNotificationType {
        get { return LocationNotificationType(storedValue: locationType) }
        set { locationType = newValue.rawValue }
    }
    
    /// v1에서 옮겨 온 한글 알림 값이 남아 있는지 여부
    var hasV1RepeatType: Bool {
        return repeatNotiType != .none && RepeatNotificationType(rawValue: repeatType) == nil
    }
    var hasV1LocationType: Bool {
        return locationNotiType != .none && LocationNotificationType(rawValue: locationType) == nil
    }
}

// MARK: - 알림 초기화
extension TodoItem {
    mutating func resetDateNotification() {
        isDateNoti = false
        date = nil
        weekType = .none
        day = 0
        repeatNotiType = .none
    }
    
    mutating func resetLocationNotification() {
        isLocationNoti = false
        longitude = 0
        latitude = 0
        radius = 100.0
        locationName = ""
        locationNotiType = .none
    }
}
