//
//  WriteGroupService.swift
//  Todorim
//
//  Created by suni on 8/20/24.
//

import Foundation

class WriteGroupService {
    
    let groupRepository: GroupRepository
    
    init(groupRepository: GroupRepository) {
        self.groupRepository = groupRepository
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
    
    func deleteGroup(id: Int) -> Bool {
        return groupRepository.delete(id: id)
    }
}
