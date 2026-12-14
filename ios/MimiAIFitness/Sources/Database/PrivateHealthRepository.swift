import Foundation
import SQLite3

public enum PrivateTableName: String, CaseIterable, Sendable {
    case profileConfig = "private_profile_config"
    case measurements = "private_measurements"
    case photos = "private_photos"
    case healthLogs = "private_health_logs"
    case testicularObservations = "private_testicular_observations"
    case masturbationLogs = "private_masturbation_logs"
    case sexualActivityLogs = "private_sexual_activity_logs"
    case reminders = "private_reminders"
    case healthReports = "private_health_reports"
}

public struct PrivateEncryptedPhotoBlob: Codable, Sendable {
    public var filename: String
    public var jpegData: Data
}

public struct PrivateFullBackupPayload: Codable, Sendable {
    public var schemaVersion: Int
    public var exportedAt: Date
    public var profile: PrivateProfile
    public var measurements: [PrivateMeasurement]
    public var photos: [PrivatePhoto]
    public var photoBlobs: [PrivateEncryptedPhotoBlob]
    public var healthLogs: [PrivateHealthLog]
    public var testicularObservations: [PrivateTesticularObservation]
    public var masturbationLogs: [PrivateMasturbationLog]
    public var sexualActivityLogs: [PrivateSexualActivityLog]
    public var reminders: [PrivateReminder]
    public var healthReports: [PrivateHealthReport]
}

public struct MasturbationOnlyBackupPayload: Codable, Sendable {
    public var exportedAt: Date
    public var logs: [PrivateMasturbationLog]
}

public struct SexualActivityOnlyBackupPayload: Codable, Sendable {
    public var exportedAt: Date
    public var logs: [PrivateSexualActivityLog]
}

/// 男性私密健康档案加密仓库（所有结构化数据均经 AES-GCM 加密后写入独立 SQLite 表，绝不与普通健身数据混存）
public final class PrivateHealthRepository: @unchecked Sendable {
    public let db: SQLiteDatabase
    public let crypto: PrivateVaultCrypto

    public init(db: SQLiteDatabase, crypto: PrivateVaultCrypto = PrivateVaultCrypto()) {
        self.db = db
        self.crypto = crypto
    }

    // MARK: - 通用加密表读写、软删除与回收站恢复

    public func saveRecord<T: Codable>(_ item: T, id: String, eventDate: Date, table: PrivateTableName) throws {
        let cipher = try crypto.encryptCodable(item)
        try db.syncDB { db in
            let sql = """
            INSERT OR REPLACE INTO \(table.rawValue) (id, event_date, updated_at, deleted_at, payload_cipher)
            VALUES (?, ?, ?, NULL, ?);
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: id)
            SQLiteDatabase.bindDate(stmt, index: 2, value: eventDate)
            SQLiteDatabase.bindDate(stmt, index: 3, value: Date())
            SQLiteDatabase.bindText(stmt, index: 4, value: cipher)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func fetchRecords<T: Codable>(_ type: T.Type, table: PrivateTableName, includeDeleted: Bool = false) throws -> [T] {
        try db.syncDB { db in
            let whereClause = includeDeleted ? "WHERE deleted_at IS NOT NULL" : "WHERE deleted_at IS NULL"
            let sql = "SELECT payload_cipher FROM \(table.rawValue) \(whereClause) ORDER BY event_date DESC;"
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            var results: [T] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cipher = SQLiteDatabase.columnString(stmt, index: 0),
                   let decoded = try? crypto.decryptCodable(T.self, base64Cipher: cipher) {
                    results.append(decoded)
                }
            }
            return results
        }
    }

    public func softDelete(id: String, table: PrivateTableName) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "UPDATE \(table.rawValue) SET deleted_at = ? WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindDate(stmt, index: 1, value: Date())
            SQLiteDatabase.bindText(stmt, index: 2, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func restore(id: String, table: PrivateTableName) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "UPDATE \(table.rawValue) SET deleted_at = NULL WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func permanentlyDelete(id: String, table: PrivateTableName) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "DELETE FROM \(table.rawValue) WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    // MARK: - 各模块专属便捷接口（手淫与性生活严格分离）

    public func loadProfile() -> PrivateProfile {
        (try? fetchRecords(PrivateProfile.self, table: .profileConfig).first) ?? PrivateProfile()
    }

    public func saveProfile(_ profile: PrivateProfile) throws {
        try saveRecord(profile, id: "private_profile_singleton", eventDate: Date(), table: .profileConfig)
    }

    public func saveMeasurement(_ item: PrivateMeasurement) throws {
        try saveRecord(item, id: item.id, eventDate: item.measuredAt, table: .measurements)
    }

    public func fetchMeasurements(includeDeleted: Bool = false) throws -> [PrivateMeasurement] {
        try fetchRecords(PrivateMeasurement.self, table: .measurements, includeDeleted: includeDeleted)
    }

    public func savePhotoMeta(_ item: PrivatePhoto) throws {
        try saveRecord(item, id: item.id, eventDate: item.takenAt, table: .photos)
    }

    public func fetchPhotos(includeDeleted: Bool = false) throws -> [PrivatePhoto] {
        try fetchRecords(PrivatePhoto.self, table: .photos, includeDeleted: includeDeleted)
    }

    public func saveHealthLog(_ item: PrivateHealthLog) throws {
        try saveRecord(item, id: item.id, eventDate: item.logDate, table: .healthLogs)
    }

    public func fetchHealthLogs(includeDeleted: Bool = false) throws -> [PrivateHealthLog] {
        try fetchRecords(PrivateHealthLog.self, table: .healthLogs, includeDeleted: includeDeleted)
    }

    public func saveTesticularObservation(_ item: PrivateTesticularObservation) throws {
        try saveRecord(item, id: item.id, eventDate: item.discoveredAt, table: .testicularObservations)
    }

    public func fetchTesticularObservations(includeDeleted: Bool = false) throws -> [PrivateTesticularObservation] {
        try fetchRecords(PrivateTesticularObservation.self, table: .testicularObservations, includeDeleted: includeDeleted)
    }

    // 手淫记录（独立表：private_masturbation_logs）
    public func saveMasturbationLog(_ item: PrivateMasturbationLog) throws {
        try saveRecord(item, id: item.id, eventDate: item.eventDate, table: .masturbationLogs)
    }

    public func fetchMasturbationLogs(includeDeleted: Bool = false) throws -> [PrivateMasturbationLog] {
        try fetchRecords(PrivateMasturbationLog.self, table: .masturbationLogs, includeDeleted: includeDeleted)
    }

    // 性生活记录（独立表：private_sexual_activity_logs）
    public func saveSexualActivityLog(_ item: PrivateSexualActivityLog) throws {
        try saveRecord(item, id: item.id, eventDate: item.eventDate, table: .sexualActivityLogs)
    }

    public func fetchSexualActivityLogs(includeDeleted: Bool = false) throws -> [PrivateSexualActivityLog] {
        try fetchRecords(PrivateSexualActivityLog.self, table: .sexualActivityLogs, includeDeleted: includeDeleted)
    }

    public func saveReminder(_ item: PrivateReminder) throws {
        try saveRecord(item, id: item.id, eventDate: item.updatedAt, table: .reminders)
    }

    public func fetchReminders() throws -> [PrivateReminder] {
        try fetchRecords(PrivateReminder.self, table: .reminders)
    }

    public func saveReport(_ item: PrivateHealthReport) throws {
        try saveRecord(item, id: item.id, eventDate: item.createdAt, table: .healthReports)
    }

    public func fetchReports() throws -> [PrivateHealthReport] {
        try fetchRecords(PrivateHealthReport.self, table: .healthReports)
    }

    // MARK: - 独立加密备份与恢复（支持全量私密备份、仅手淫备份、仅性生活备份）

    public func exportEncryptedFullBackup(password: String) throws -> Data {
        let photos = try fetchPhotos()
        var blobs: [PrivateEncryptedPhotoBlob] = []
        for p in photos {
            if let jpeg = try? crypto.loadDecryptedPhoto(filename: p.encryptedFilename) {
                blobs.append(PrivateEncryptedPhotoBlob(filename: p.encryptedFilename, jpegData: jpeg))
            }
        }
        let payload = PrivateFullBackupPayload(
            schemaVersion: 2,
            exportedAt: Date(),
            profile: loadProfile(),
            measurements: try fetchMeasurements(),
            photos: photos,
            photoBlobs: blobs,
            healthLogs: try fetchHealthLogs(),
            testicularObservations: try fetchTesticularObservations(),
            masturbationLogs: try fetchMasturbationLogs(),
            sexualActivityLogs: try fetchSexualActivityLogs(),
            reminders: try fetchReminders(),
            healthReports: try fetchReports()
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let raw = try encoder.encode(payload)
        return try crypto.encryptBackup(raw, password: password)
    }

    public func importEncryptedFullBackup(_ archiveData: Data, password: String) throws {
        let raw = try crypto.decryptBackup(archiveData, password: password)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(PrivateFullBackupPayload.self, from: raw)

        try saveProfile(payload.profile)
        for item in payload.measurements { try saveMeasurement(item) }
        for blob in payload.photoBlobs {
            let id = blob.filename.replacingOccurrences(of: ".enc", with: "")
            _ = try crypto.saveEncryptedPhoto(blob.jpegData, id: id)
        }
        for item in payload.photos { try savePhotoMeta(item) }
        for item in payload.healthLogs { try saveHealthLog(item) }
        for item in payload.testicularObservations { try saveTesticularObservation(item) }
        for item in payload.masturbationLogs { try saveMasturbationLog(item) }
        for item in payload.sexualActivityLogs { try saveSexualActivityLog(item) }
        for item in payload.reminders { try saveReminder(item) }
        for item in payload.healthReports { try saveReport(item) }
    }

    public func exportMasturbationBackup(password: String) throws -> Data {
        let payload = MasturbationOnlyBackupPayload(exportedAt: Date(), logs: try fetchMasturbationLogs())
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try crypto.encryptBackup(try encoder.encode(payload), password: password)
    }

    public func importMasturbationBackup(_ archiveData: Data, password: String) throws {
        let raw = try crypto.decryptBackup(archiveData, password: password)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(MasturbationOnlyBackupPayload.self, from: raw)
        for item in payload.logs { try saveMasturbationLog(item) }
    }

    public func exportSexualActivityBackup(password: String) throws -> Data {
        let payload = SexualActivityOnlyBackupPayload(exportedAt: Date(), logs: try fetchSexualActivityLogs())
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try crypto.encryptBackup(try encoder.encode(payload), password: password)
    }

    public func importSexualActivityBackup(_ archiveData: Data, password: String) throws {
        let raw = try crypto.decryptBackup(archiveData, password: password)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(SexualActivityOnlyBackupPayload.self, from: raw)
        for item in payload.logs { try saveSexualActivityLog(item) }
    }
}
