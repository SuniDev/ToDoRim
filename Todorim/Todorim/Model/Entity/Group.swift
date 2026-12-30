//
//  Group.swift
//  Todorim
//
//  Created by suni on 8/12/24.
//

import Foundation

import RealmSwift

class Group: Object {
    @objc dynamic var groupId: Int = 0          // 그룹 번호
    @objc dynamic var order: Int = 0            // 그룹 순서
    @objc dynamic var title: String = ""  // 그룹 이름
    
    @objc private dynamic var startColorHax: String = ""
    @objc private dynamic var endColorHax: String = ""
    @objc dynamic var appColorIndex: Int = 0
    
    override static func primaryKey() -> String? {
        return "groupId"
    }
}

// MARK: - 값 타입과 변환
extension Group {
    var item: TodoGroup {
        return TodoGroup(groupId: groupId, order: order, title: title, appColorIndex: appColorIndex,
                         startColorHex: startColorHax, endColorHex: endColorHax)
    }
    
    convenience init(_ item: TodoGroup) {
        self.init()
        groupId = item.groupId
        order = item.order
        setContent(of: item)
    }
    
    /// 작성 화면에서 고칠 수 있는 항목만 바꾼다. 번호와 순서는 그대로 둔다.
    func setContent(of item: TodoGroup) {
        title = item.title
        appColorIndex = item.appColorIndex
        startColorHax = item.startColorHex
        endColorHax = item.endColorHex
    }
}
