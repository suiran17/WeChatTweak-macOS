//
//  Backup.swift
//  WeChatTweak
//
//  Keeps pristine Mach-O backups outside the app bundle so codesign --deep
//  cannot discover and re-sign them.
//

import Foundation

enum Backup {
    @discardableResult
    static func create(binary: URL, app: URL) throws -> URL {
        let backup = backupURL(binary: binary, app: app)
        if FileManager.default.fileExists(atPath: backup.path) {
            print("Backup exists: \(backup.path)")
            return backup
        }

        try FileManager.default.copyItem(at: binary, to: backup)
        print("Backup created: \(backup.path)")
        return backup
    }

    static func backupURL(binary: URL, app: URL) -> URL {
        let appPath = app.standardizedFileURL.path
        let binaryPath = binary.standardizedFileURL.path
        let relativePath: String
        if binaryPath.hasPrefix(appPath + "/") {
            relativePath = String(binaryPath.dropFirst(appPath.count + 1))
        } else {
            relativePath = binary.lastPathComponent
        }
        let safeRelativePath = relativePath.replacingOccurrences(of: "/", with: "_")
        let backupName = app.lastPathComponent
            + "." + safeRelativePath
            + ".wechattweak-backup"
        return app.deletingLastPathComponent().appendingPathComponent(backupName)
    }
}
