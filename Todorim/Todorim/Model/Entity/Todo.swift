//
//  Todo.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import Foundation

import RealmSwift

class Todo: Object {
    @objc dynamic var groupId: Int = 0          // 그룹 ID
    @objc dynamic var todoId: Int = 0           // 할일 ID
    @objc dynamic var title: String = ""        // 할일 이름
    @objc dynamic var isComplete: Bool = false  // 완료 여부
    @objc dynamic var order: Int = 0            // 순서
    
    // MARK: 날짜 알림
    @objc dynamic var isDateNoti: Bool = false  // 날짜 알림 여부
    @objc dynamic var date: Date? // 날짜
    @objc private dynamic var week: Int = 0             // 1: 일요일 ~ 7: 토요일
    var weekType: WeekType {
        get {
            return WeekType(rawValue: week) ?? .none
        }
        set {
            week = newValue.rawValue
        }
    }
    @objc dynamic var day: Int = 0              // 1 ~ 31일
    
    @objc private dynamic var repeatType: String = RepeatNotificationType.none.rawValue  // 반복 알림 타입
    var repeatNotiType: RepeatNotificationType {
        get {
            return RepeatNotificationType(storedValue: repeatType)
        }
        set {
            repeatType = newValue.rawValue
        }
    }
    
    // MARK: 위치 알림
    @objc dynamic var isLocationNoti: Bool = false  // 위치 알림 여부
    @objc dynamic var locationName: String = ""     // 위치 이름
    
    // 위치 알림 타입
    @objc private dynamic var locationType: String = LocationNotificationType.none.rawValue
    var locationNotiType: LocationNotificationType {
        get {
            return LocationNotificationType(storedValue: locationType)
        }
        set {
            locationType = newValue.rawValue
        }
    }
    
    @objc dynamic var longitude = 0.0
    @objc dynamic var latitude = 0.0
    @objc dynamic var radius = 100.0
        
    override static func primaryKey() -> String? {
        return "todoId"
    }
}

// MARK: - 값 타입과 변환
extension Todo {
    var item: TodoItem {
        return TodoItem(
            todoId: todoId, groupId: groupId, order: order, title: title, isComplete: isComplete,
            isDateNoti: isDateNoti, date: date, week: week, day: day, repeatType: repeatType,
            isLocationNoti: isLocationNoti, locationName: locationName, locationType: locationType,
            longitude: longitude, latitude: latitude, radius: radius
        )
    }
    
    convenience init(_ item: TodoItem) {
        self.init()
        todoId = item.todoId
        order = item.order
        isComplete = item.isComplete
        setContent(of: item)
    }
    
    /// 작성 화면에서 고칠 수 있는 항목만 바꾼다. 번호, 순서, 완료 여부는 그대로 둔다.
    func setContent(of item: TodoItem) {
        groupId = item.groupId
        title = item.title
        isDateNoti = item.isDateNoti
        date = item.date
        week = item.week
        day = item.day
        repeatType = item.repeatType
        isLocationNoti = item.isLocationNoti
        locationName = item.locationName
        locationType = item.locationType
        longitude = item.longitude
        latitude = item.latitude
        radius = item.radius
    }
}
