//
//  RealmFilePreparation.swift
//  Todorim
//

import Foundation
import LegacyRealmUpgrade

/// Realm을 열기 전에 DB 파일을 준비한다. 원본 파일을 지우는 코드는 이곳에 두지 않는다.
///
/// 1. 앱 버전마다 한 번, 새 버전이 손대기 전의 파일을 복사해 둔다.
/// 2. 2019년 v1이 만든 파일(포맷 9)은 현재 Realm이 열지 못하므로 열 수 있는 포맷으로 바꾼다.
struct RealmFilePreparation {
    
    enum PreparationError: LocalizedError {
        case upgradeFailed(String)
        case replaceFailed(Int32)
        
        var errorDescription: String? {
            switch self {
            case .upgradeFailed(let reason): return "Legacy Realm file upgrade failed: \(reason)"
            case .replaceFailed(let code): return "Legacy Realm file replace failed: errno \(code)"
            }
        }
    }
    
    /// 현재 Realm이 직접 열 수 있는 가장 오래된 파일 포맷
    private static let oldestSupportedFormat: UInt8 = 10
    private static let keepingBackupCount = 2
    
    let fileURL: URL
    let backupDirectory: URL
    let appVersion: String
    
    private let fileManager = FileManager.default
    
    init(fileURL: URL, backupDirectory: URL? = nil, appVersion: String = Constants.appVersion) {
        self.fileURL = fileURL
        self.backupDirectory = backupDirectory
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("RealmBackup")
        self.appVersion = appVersion
    }
    
    func prepare() throws {
        guard fileManager.fileExists(atPath: fileURL.path) else { return }
        
        do {
            try backUpOncePerVersion()
        } catch {
            // 복사하지 못해도(저장 공간 부족 등) 원본은 그대로이므로 앱은 계속 연다.
            print("Failed to back up Realm file: \(error.localizedDescription)")
        }
        try upgradeLegacyFormatIfNeeded()
    }
    
    // MARK: - 복사본
    private func backUpOncePerVersion() throws {
        let backupURL = backupDirectory.appendingPathComponent("before-\(appVersion).realm")
        guard !fileManager.fileExists(atPath: backupURL.path) else { return }
        try copyFile(to: backupURL)
        
        // 이 폴더의 버전별 복사본만 최근 버전 몇 개를 남기고 정리한다.
        // 파일을 복사하면 생성일도 원본 것을 따라가므로 날짜가 아니라 이름의 버전으로 순서를 정한다.
        let oldBackups = try fileManager.contentsOfDirectory(atPath: backupDirectory.path)
            .filter { $0.hasPrefix("before-") && $0 != backupURL.lastPathComponent }
            .map { ($0 as NSString).deletingPathExtension }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        try oldBackups.dropFirst(Self.keepingBackupCount - 1).forEach {
            try fileManager.removeItem(at: backupDirectory.appendingPathComponent("\($0).realm"))
        }
    }
    
    /// 복사가 중간에 끊겨도 반쪽 파일이 복사본으로 남지 않도록, 다 복사한 뒤에 이름을 바꾼다.
    private func copyFile(to destination: URL) throws {
        try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        let temporaryURL = backupDirectory.appendingPathComponent("copying-\(UUID().uuidString)")
        do {
            try fileManager.copyItem(at: fileURL, to: temporaryURL)
            try fileManager.moveItem(at: temporaryURL, to: destination)
        } catch {
            try? fileManager.removeItem(at: temporaryURL)
            throw error
        }
    }
    
    // MARK: - 파일 포맷
    private func upgradeLegacyFormatIfNeeded() throws {
        guard let format = Self.fileFormat(of: fileURL), format > 0, format < Self.oldestSupportedFormat else { return }
        
        // 바꾸기 전 원본은 계속 보관한다.
        let originalURL = backupDirectory.appendingPathComponent("original-format\(format).realm")
        if !fileManager.fileExists(atPath: originalURL.path) {
            try copyFile(to: originalURL)
        }
        
        let workDirectory = backupDirectory.appendingPathComponent("upgrading-\(UUID().uuidString)")
        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDirectory) }
        
        // 복사본을 바꾸고, 성공했을 때만 원본 자리에 한 번에 넣는다.
        let copyURL = workDirectory.appendingPathComponent("default.realm")
        try fileManager.copyItem(at: fileURL, to: copyURL)
        
        var message = [CChar](repeating: 0, count: 512)
        guard legacy_realm_upgrade(copyURL.path, &message, message.count) == 0,
              let newFormat = Self.fileFormat(of: copyURL), newFormat >= Self.oldestSupportedFormat else {
            throw PreparationError.upgradeFailed(String(cString: message))
        }
        guard rename(copyURL.path, fileURL.path) == 0 else {
            throw PreparationError.replaceFailed(errno)
        }
    }
    
    /// Realm 파일 머리말에서 파일 포맷을 읽는다. Realm 파일이 아니면 nil.
    /// 구조: [0..<16] 시작 위치 2개, [16..<20] "T-DB", [20..<22] 포맷 2개, [23] 둘 중 쓰는 쪽(0번 비트)
    static func fileFormat(of url: URL) -> UInt8? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 24), data.count == 24 else { return nil }
        let header = [UInt8](data)
        guard Array(header[16..<20]) == Array("T-DB".utf8) else { return nil }
        return header[20 + Int(header[23] & 1)]
    }
}
