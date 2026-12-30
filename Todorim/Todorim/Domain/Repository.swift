//
//  Repository.swift
//  Todorim
//

import Foundation

/// 할 일 저장소. 저장·수정·삭제는 DB에 완전히 기록된 뒤에만 성공을 돌려준다. 메인 스레드에서 쓴다.
protocol TodoRepository {
    func nextId() -> Int
    func nextOrder() -> Int
    /// 순서대로 정렬한 할 일
    func fetchTodos() -> [TodoItem]
    func fetchTodos(groupId: Int) -> [TodoItem]
    
    func add(_ todo: TodoItem) -> Bool
    /// 작성 화면에서 고칠 수 있는 항목만 저장한다. 순서와 완료 여부는 바꾸지 않는다.
    func update(_ todo: TodoItem) -> Bool
    /// - Returns: 저장된 할 일. 실패하면 nil.
    func setComplete(_ isComplete: Bool, id: Int) -> TodoItem?
    func delete(id: Int) -> Bool
    func deleteAll(groupId: Int) -> Bool
}

/// 그룹 저장소. 저장·수정·삭제는 DB에 완전히 기록된 뒤에만 성공을 돌려준다. 메인 스레드에서 쓴다.
protocol GroupRepository {
    func nextId() -> Int
    func nextOrder() -> Int
    /// 순서대로 정렬한 그룹
    func fetchGroups() -> [TodoGroup]
    func fetchGroup(id: Int) -> TodoGroup?
    
    func add(_ group: TodoGroup) -> Bool
    /// 이름과 색만 저장한다. 순서는 바꾸지 않는다.
    func update(_ group: TodoGroup) -> Bool
    func delete(id: Int) -> Bool
}
