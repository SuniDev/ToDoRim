//
//  LocationType.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import Foundation

// MARK: - 위치 알림 타입
enum LocationNotificationType: String {
    case none
    case entry
    case exit
    
    /// DB에 저장된 값을 읽는다.
    /// v1에서 옮겨 온 할 일에는 한글 값("도착할 때")이 그대로 남아 있어 함께 해석한다.
    init(storedValue: String) {
        if let type = LocationNotificationType(rawValue: storedValue) {
            self = type
            return
        }
        switch LocationConfig(rawValue: storedValue) {
        case .entry: self = .entry
        case .exit: self = .exit
        case nil: self = .none
        }
    }
    
    var title: String {
        switch self {
        case .none: return ""
        case .entry: return L10n.Location.entry
        case .exit: return L10n.Location.exit
        }
    }
    
    var log: String {
        switch self {
        case .none: return ""
        case .entry: return "ENTRY"
        case .exit: return "EXIT"
        }
    }
}

// MARK: - 반복 알림 타입
enum RepeatNotificationType: String {
    case none
    case daily
    case weekly
    case monthly
    
    /// DB에 저장된 값을 읽는다.
    /// v1에서 옮겨 온 할 일에는 한글 값("매일")이 그대로 남아 있어 함께 해석한다.
    init(storedValue: String) {
        if let type = RepeatNotificationType(rawValue: storedValue) {
            self = type
            return
        }
        switch RepeatConfig(rawValue: storedValue) {
        case .daily: self = .daily
        case .weekly: self = .weekly
        case .monthly: self = .monthly
        case .some(.none), nil: self = .none
        }
    }
    
    var title: String {
        switch self {
        case .none: return L10n.Repeat.none
        case .daily: return L10n.Repeat.daily
        case .weekly: return L10n.Repeat.weekly
        case .monthly: return L10n.Repeat.monthly
        }
    }
    
    var log: String {
        switch self {
        case .none: return "NONE"
        case .daily: return "DAILY"
        case .weekly: return "WEEKLY"
        case .monthly: return "MONTHLY"
        }
    }
}

// MARK: - 요일 타입
enum WeekType: Int, CaseIterable {
    case none = 0
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7
    
    var title: String {
        switch self {
        case .none: return ""
        case .sunday: return L10n.Week.sunday
        case .monday: return L10n.Week.monday
        case .tuesday: return L10n.Week.tuesday
        case .wednesday: return L10n.Week.wednesday
        case .thursday: return L10n.Week.thursday
        case .friday: return L10n.Week.friday
        case .saturday: return L10n.Week.saturday
        }
    }
    
    var weekday: Int {
        return self.rawValue
    }
}
