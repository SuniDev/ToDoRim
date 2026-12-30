// 앱스토어 1.1.4 코드(태그 AppStore(v1.1.4))로 live114.realm과 abnormal.realm을 만든 코드. (컴파일되지 않는 기록용 파일이다)
// 그 태그의 ServiceTests.swift에 이 메서드를 넣고 실행했다. 이후 버전의 코드로 다시 만들면 1.1.4가 만든 파일이 아니게 된다.

func testMakeV114Fixtures() throws {
    let output = URL(fileURLWithPath: "<저장할 폴더>")
    func date(_ year: Int, _ month: Int, _ day: Int) -> Date? {
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 18, minute: 30))
    }
    
    // MARK: live114.realm - 1.1.3에서 업데이트한 v1 출신 사용자가 1.1.4에서 추가·수정·완료·삭제한 상태
    try autoreleasepool {
        let database = try TestDatabase(.live113FromV101)
        let manager = try database.open(appVersion: "1.1.4")
        let groups = GroupStorage(realmManager: manager), todos = TodoStorage(realmManager: manager)
        let center = NotificationManager(center: FakeNotificationCenter())
        let writeTodo = WriteTodoService(groupStoreage: groups, todoStorage: todos, notificationManager: center)
        let writeGroup = WriteGroupService(groupStorage: groups)
        let detail = GroupDetailService(groupStorage: groups, todoStorage: todos, notificationManager: center)
        func todo(_ id: Int) throws -> Todo { return try XCTUnwrap(todos.getTodos().first { $0.todoId == id }) }
        
        // 수정하면 한글 값이 영문으로 바뀐다. 수정하지 않은 1, 2, 5, 6, 7번은 한글 값이 남는다.
        let edited = writeTodo.initializeTodoData(todo: try todo(3), group: nil, groups: [])
        edited.title = "매월 월세 수정"
        writeTodo.updateTodo(with: try todo(3), updateTodo: edited) { XCTAssertTrue($0) }
        detail.completeTodo(todo: try todo(4), isComplete: true) { XCTAssertTrue($0) }
        detail.deleteTodo(todo: try todo(9)) { XCTAssertTrue($0) }
        
        let group = writeGroup.initializeGroupData(group: nil)
        group.title = "1.1.4 그룹"
        group.appColorIndex = 4
        writeGroup.addGroup(group) { XCTAssertTrue($0) }
        
        let weekly = writeTodo.initializeTodoData(todo: nil, group: group, groups: [])
        weekly.title = "매주 금요일"
        weekly.isDateNoti = true
        weekly.repeatNotiType = .weekly
        weekly.weekType = .friday
        weekly.date = date(2026, 12, 30)
        XCTAssertTrue(writeTodo.addTodo(weekly))
        
        let monthly = writeTodo.initializeTodoData(todo: nil, group: group, groups: [])
        monthly.title = "매월 말일에 출발하면"
        monthly.isDateNoti = true
        monthly.repeatNotiType = .monthly
        monthly.day = 31
        monthly.date = date(2026, 12, 30)
        monthly.isLocationNoti = true
        monthly.locationNotiType = .exit
        monthly.locationName = "부산역"
        monthly.latitude = 35.1152
        monthly.longitude = 129.0422
        monthly.radius = 300
        XCTAssertTrue(writeTodo.addTodo(monthly))
        try FileManager.default.copyItem(at: database.fileURL, to: output.appendingPathComponent("live114.realm"))
    }
    
    // MARK: abnormal.realm - 화면으로는 만들기 어려운 값을 컬럼에 직접 넣은 상태
    try autoreleasepool {
        let database = try TestDatabase()
        let manager = try database.open(appVersion: "1.1.4")
        let groups: [[String: Any]] = [
            ["groupId": 1, "order": 1, "title": "정상 그룹", "appColorIndex": 2],
            ["groupId": 2, "order": 1, "title": "없는 색 번호", "appColorIndex": 99, "startColorHax": "#ff123456", "endColorHax": "#ff654321"],
            ["groupId": 3, "order": 0, "title": "", "appColorIndex": 0, "startColorHax": "", "endColorHax": "색상 아님"]
        ]
        for values in groups {
            let group = Group()
            values.keys.sorted().forEach { group[$0] = values[$0] } // 색 번호를 먼저 넣고 저장된 색을 덮어쓴다.
            XCTAssertTrue(manager.add(group))
        }
        
        let fixed = date(2020, 3, 15)
        let todos: [[String: Any?]] = [
            ["todoId": 1, "groupId": 4, "title": "그룹이 없는 할 일", "isDateNoti": true, "repeatType": "daily", "date": fixed],
            ["todoId": 2, "groupId": 1, "title": "요일 0", "isDateNoti": true, "repeatType": "weekly", "week": 0, "date": fixed],
            ["todoId": 3, "groupId": 1, "title": "날짜 0", "isDateNoti": true, "repeatType": "monthly", "day": 0, "date": fixed],
            ["todoId": 4, "groupId": 1, "title": "날짜 32", "isDateNoti": true, "repeatType": "monthly", "day": 32, "date": fixed],
            ["todoId": 5, "groupId": 1, "title": "모르는 반복", "isDateNoti": true, "repeatType": "yearly", "date": fixed],
            ["todoId": 6, "groupId": 1, "title": "알림은 꺼졌는데 값이 남음", "repeatType": "매일", "week": 9, "day": 15, "date": fixed,
             "locationType": "출발할 때", "locationName": "서울역", "latitude": 37.5547, "longitude": 126.9707, "radius": 250.0],
            ["todoId": 7, "groupId": 1, "title": "시각 없음", "isDateNoti": true, "repeatType": "daily", "date": nil],
            ["todoId": 8, "groupId": 1, "title": "모르는 위치", "isLocationNoti": true, "locationType": "nearby", "latitude": 999.0, "longitude": -999.0, "radius": 0.0],
            ["todoId": 9, "groupId": 1, "title": "", "isComplete": true, "order": -1]
        ]
        for values in todos {
            let todo = Todo()
            values.forEach { todo[$0.key] = $0.value }
            XCTAssertTrue(manager.add(todo))
        }
        try FileManager.default.copyItem(at: database.fileURL, to: output.appendingPathComponent("abnormal.realm"))
    }
}
