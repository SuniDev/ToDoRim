//
//  TodoGroup.swift
//  Todorim
//

import UIKit

/// 할 일 그룹. 화면과 서비스는 DB 객체 대신 이 값을 쓴다. DB의 `Group`과 항목이 1:1로 같다.
struct TodoGroup: Equatable {
    var groupId = 0
    var order = 0
    var title = ""
    /// 색 번호를 고르면 저장할 색도 함께 바뀐다.
    var appColorIndex = 0 {
        didSet {
            startColorHex = GroupColor.getStart(index: appColorIndex).toHexString()
            endColorHex = GroupColor.getEnd(index: appColorIndex).toHexString()
        }
    }
    private(set) var startColorHex = ""
    private(set) var endColorHex = ""
    
    var startColor: UIColor {
        return UIColor(hexString: startColorHex)
    }
    var endColor: UIColor {
        return UIColor(hexString: endColorHex)
    }
}
