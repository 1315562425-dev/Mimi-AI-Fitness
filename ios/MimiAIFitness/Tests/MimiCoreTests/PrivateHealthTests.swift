import XCTest
import CryptoKit
import SQLite3
@testable import MimiFitnessCore

final class PrivateHealthTests: XCTestCase {

    private func makePrivateRepo() throws -> (FitnessRepository, PrivateHealthRepository, SQLiteDatabase) {
        let db = try SQLiteDatabase(path: ":memory:")
        let key = SymmetricKey(size: .bits256)
        let crypto = PrivateVaultCrypto(ephemeralKeyForTesting: key)
        let fitnessRepo = FitnessRepository(db: db)
        let privateRepo = PrivateHealthRepository(db: db, crypto: crypto)
        return (fitnessRepo, privateRepo, db)
    }

    func testNonDestructiveMigrationAndAESGCMEncryption() throws {
        let (fitnessRepo, privateRepo, db) = try makePrivateRepo()

        // V1 普通健身数据保留不受影响
        try fitnessRepo.saveBodyComposition(BodyCompositionRecord(weightKg: 76.5))
        XCTAssertEqual(try fitnessRepo.fetchBodyCompositions().count, 1)

        // 写入私密记录，验证数据库中存储为密文（不含明文关键词）
        let secretNote = "PRIVATE_SECRET_MEASUREMENT_NOTE_98765"
        let measurement = PrivateMeasurement(
            flaccidLengthCm: 8.5,
            erectLengthCm: 14.8,
            hardnessGrade: 4,
            state: .fullyErect,
            note: secretNote
        )
        try privateRepo.saveMeasurement(measurement)

        let rawCipher: String = try db.syncDB { rawDB in
            let stmt = try SQLiteDatabase.prepare(rawDB, sql: "SELECT payload_cipher FROM private_measurements WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: measurement.id)
            XCTAssertEqual(sqlite3_step(stmt), SQLITE_ROW)
            return SQLiteDatabase.columnString(stmt, index: 0) ?? ""
        }
        XCTAssertFalse(rawCipher.isEmpty)
        XCTAssertFalse(rawCipher.contains(secretNote))

        let decrypted = try privateRepo.fetchMeasurements()
        XCTAssertEqual(decrypted.count, 1)
        XCTAssertEqual(decrypted[0].note, secretNote)
        XCTAssertEqual(decrypted[0].erectLengthCm, 14.8)
    }

    func testStrictIsolationBetweenMasturbationAndSexualActivity() throws {
        let (_, privateRepo, _) = try makePrivateRepo()
        let now = Date()

        // 1. 新增手淫记录，性生活统计保持 0
        var mLog = PrivateMasturbationLog(
            id: "m_1",
            eventDate: now,
            ejaculationStatus: .yes,
            durationMinutes: 12,
            subjectiveFeeling: "MASTURBATION_ONLY_MARKER"
        )
        try privateRepo.saveMasturbationLog(mLog)
        XCTAssertEqual(try privateRepo.fetchMasturbationLogs().count, 1)
        XCTAssertEqual(try privateRepo.fetchSexualActivityLogs().count, 0)

        // 2. 新增性生活记录，手淫统计保持 1
        let sLog = PrivateSexualActivityLog(
            id: "s_1",
            eventDate: now.addingTimeInterval(-3600),
            condomUsage: .yes,
            ejaculationStatus: .yes,
            satisfaction: 5,
            physicalFeeling: "SEXUAL_ONLY_MARKER"
        )
        try privateRepo.saveSexualActivityLog(sLog)
        XCTAssertEqual(try privateRepo.fetchMasturbationLogs().count, 1)
        XCTAssertEqual(try privateRepo.fetchSexualActivityLogs().count, 1)

        // 3. 修改手淫记录不影响性生活记录
        mLog.durationMinutes = 18
        try privateRepo.saveMasturbationLog(mLog)
        XCTAssertEqual(try privateRepo.fetchSexualActivityLogs().first?.satisfaction, 5)

        // 4. 删除性生活记录不影响手淫记录
        try privateRepo.softDelete(id: sLog.id, table: .sexualActivityLogs)
        XCTAssertEqual(try privateRepo.fetchSexualActivityLogs().count, 0)
        XCTAssertEqual(try privateRepo.fetchMasturbationLogs().count, 1)

        // 恢复性生活记录用于 AI 隔离测试
        try privateRepo.restore(id: sLog.id, table: .sexualActivityLogs)
        let mLogs = try privateRepo.fetchMasturbationLogs()
        let sLogs = try privateRepo.fetchSexualActivityLogs()

        let ai = PrivateDeepSeekAIService()
        // 5. 手淫单独 AI 分析严禁包含性生活数据
        let mastPreview = ai.buildPayloadPreview(
            mode: .masturbationOnly,
            userQuestion: "分析手淫记录",
            measurements: [],
            photos: [],
            healthLogs: [],
            testicularObservations: [],
            masturbationLogs: mLogs,
            sexualActivityLogs: sLogs,
            sleepRecords: [],
            comprehensiveAuthorized: false
        )
        XCTAssertTrue(mastPreview.containsMasturbationData)
        XCTAssertFalse(mastPreview.containsSexualActivityData)
        XCTAssertFalse(mastPreview.structuredSummary.contains("SEXUAL_ONLY_MARKER"))

        // 6. 性生活单独 AI 分析严禁包含手淫数据
        let sexPreview = ai.buildPayloadPreview(
            mode: .sexualActivityOnly,
            userQuestion: "分析性生活记录",
            measurements: [],
            photos: [],
            healthLogs: [],
            testicularObservations: [],
            masturbationLogs: mLogs,
            sexualActivityLogs: sLogs,
            sleepRecords: [],
            comprehensiveAuthorized: false
        )
        XCTAssertFalse(sexPreview.containsMasturbationData)
        XCTAssertTrue(sexPreview.containsSexualActivityData)
        XCTAssertFalse(sexPreview.structuredSummary.contains("MASTURBATION_ONLY_MARKER"))

        // 7. 未授权综合分析不得读取两类行为数据
        let unauthComp = ai.buildPayloadPreview(
            mode: .comprehensiveAuthorized,
            userQuestion: "综合分析",
            measurements: [],
            photos: [],
            healthLogs: [],
            testicularObservations: [],
            masturbationLogs: mLogs,
            sexualActivityLogs: sLogs,
            sleepRecords: [],
            comprehensiveAuthorized: false
        )
        XCTAssertFalse(unauthComp.containsMasturbationData)
        XCTAssertFalse(unauthComp.containsSexualActivityData)

        // 8. 授权综合分析分章节呈现且保持独立统计
        let authComp = ai.buildPayloadPreview(
            mode: .comprehensiveAuthorized,
            userQuestion: "综合分析",
            measurements: [],
            photos: [],
            healthLogs: [],
            testicularObservations: [],
            masturbationLogs: mLogs,
            sexualActivityLogs: sLogs,
            sleepRecords: [],
            comprehensiveAuthorized: true
        )
        XCTAssertTrue(authComp.containsMasturbationData)
        XCTAssertTrue(authComp.containsSexualActivityData)
        XCTAssertTrue(authComp.structuredSummary.contains("【手淫独立统计】"))
        XCTAssertTrue(authComp.structuredSummary.contains("【性生活独立统计】"))
    }

    func testEncryptedBackupIntegrityAndTesticularUrgentFlag() throws {
        let (_, privateRepo, _) = try makePrivateRepo()
        try privateRepo.saveMasturbationLog(PrivateMasturbationLog(id: "m_bak"))
        try privateRepo.saveSexualActivityLog(PrivateSexualActivityLog(id: "s_bak"))

        let encryptedBlob = try privateRepo.exportEncryptedFullBackup(password: "StrongVaultPass!2026")
        XCTAssertThrowsError(try privateRepo.importEncryptedFullBackup(encryptedBlob, password: "WrongPassword"))

        let (_, privateRepo2, _) = try makePrivateRepo()
        try privateRepo2.importEncryptedFullBackup(encryptedBlob, password: "StrongVaultPass!2026")
        XCTAssertEqual(try privateRepo2.fetchMasturbationLogs().count, 1)
        XCTAssertEqual(try privateRepo2.fetchSexualActivityLogs().count, 1)

        // 睾丸突发剧烈疼痛或明显肿胀必须立即触发就医标志
        XCTAssertTrue(PrivateTesticularObservation(isSevereSuddenPain: true).requiresImmediateMedicalAttention)
        XCTAssertTrue(PrivateTesticularObservation(hasSwelling: true).requiresImmediateMedicalAttention)
        XCTAssertFalse(PrivateTesticularObservation(hasPain: false, isSevereSuddenPain: false, hasSwelling: false).requiresImmediateMedicalAttention)
    }

    func testPrivateFrequencyStats7_30_90AndInterval() {
        let now = Date()
        let dates = [
            now,
            Calendar.current.date(byAdding: .day, value: -3, to: now)!,
            Calendar.current.date(byAdding: .day, value: -10, to: now)!,
            Calendar.current.date(byAdding: .day, value: -45, to: now)!
        ]
        let stats = PrivateStatsService.computeFrequencyStats(dates: dates, referenceDate: now)
        XCTAssertEqual(stats.totalCount, 4)
        XCTAssertEqual(stats.last7DaysCount, 2)
        XCTAssertEqual(stats.last30DaysCount, 3)
        XCTAssertEqual(stats.last90DaysCount, 4)
        XCTAssertEqual(stats.averageIntervalDays ?? 0, 15.0, accuracy: 0.2)
    }
}
