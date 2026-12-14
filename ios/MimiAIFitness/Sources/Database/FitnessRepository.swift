import Foundation
import SQLite3

public struct StorageStats: Codable, Sendable {
    public var databaseBytes: Int64
    public var bodyCompositionCount: Int
    public var metricSampleCount: Int
    public var deletedSampleCount: Int
    public var workoutSessionCount: Int
    public var mealLogCount: Int
    public var sleepRecordCount: Int
    public var photoCount: Int
    public var photoBytes: Int64
}

public struct FullBackupArchive: Codable, Sendable {
    public var schemaVersion: Int
    public var exportedAt: Date
    public var appVersion: String
    public var userProfile: UserProfile
    public var healthSafety: HealthSafetyProfile
    public var nutritionTarget: NutritionTarget
    public var bodyCompositions: [BodyCompositionRecord]
    public var metricSamples: [MetricSample]
    public var sourcePreferences: [MetricSourcePreference]
    public var editAudits: [DataEditAuditRecord]
    public var customCircumferences: [CustomCircumferenceRecord]
    public var exercises: [ExerciseDefinition]
    public var workoutPlans: [WorkoutPlan]
    public var workoutSessions: [WorkoutSession]
    public var customFoods: [FoodDatabaseItem]
    public var mealLogs: [MealLogEntry]
    public var sleepRecords: [SleepRecord]
    public var dailyActivities: [DailyActivityRecord]
    public var evolutionPhotos: [BodyEvolutionPhoto]
    public var goals: [FitnessGoal]
    public var aiInsights: [AIInsightRecord]
}

/// 统一数据仓库：负责所有本地 SQLite 读写、去重、优先级查询、回收站、备份与导出
public final class FitnessRepository: @unchecked Sendable {
    public let db: SQLiteDatabase
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(db: SQLiteDatabase) {
        self.db = db
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public static func defaultDatabasePath() -> String {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return docs.appendingPathComponent("MimiAIFitness/mimi_fitness.sqlite").path
    }

    // MARK: - 小米体脂秤 19 项独立字段读写

    public func saveBodyComposition(_ record: BodyCompositionRecord) throws {
        try db.withTransaction { db in
            let sql = """
            INSERT OR REPLACE INTO body_composition_records (
                id, measured_at, recorded_at,
                weight_kg, body_score, bmi,
                body_fat_percent, fat_mass_kg, visceral_fat_level, waist_hip_ratio,
                muscle_mass_kg, muscle_percent, skeletal_muscle_mass_kg,
                body_water_kg, body_water_percent, protein_kg, protein_percent, bone_mass_kg, bone_mass_percent,
                bmr_kcal, body_age, lean_body_mass_kg,
                standard_weight_kg, weight_control_advice, fat_control_advice, muscle_control_advice, body_type,
                device_name, source_id, source_name, import_method, confidence, notes, deleted_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL);
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: record.id)
            SQLiteDatabase.bindDate(stmt, index: 2, value: record.measuredAt)
            SQLiteDatabase.bindDate(stmt, index: 3, value: record.recordedAt)
            SQLiteDatabase.bindDouble(stmt, index: 4, value: record.weightKg)
            SQLiteDatabase.bindDouble(stmt, index: 5, value: record.bodyScore)
            SQLiteDatabase.bindDouble(stmt, index: 6, value: record.bmi)
            SQLiteDatabase.bindDouble(stmt, index: 7, value: record.bodyFatPercent)
            SQLiteDatabase.bindDouble(stmt, index: 8, value: record.fatMassKg)
            SQLiteDatabase.bindDouble(stmt, index: 9, value: record.visceralFatLevel)
            SQLiteDatabase.bindDouble(stmt, index: 10, value: record.waistHipRatio)
            SQLiteDatabase.bindDouble(stmt, index: 11, value: record.muscleMassKg)
            SQLiteDatabase.bindDouble(stmt, index: 12, value: record.musclePercent)
            SQLiteDatabase.bindDouble(stmt, index: 13, value: record.skeletalMuscleMassKg)
            SQLiteDatabase.bindDouble(stmt, index: 14, value: record.bodyWaterKg)
            SQLiteDatabase.bindDouble(stmt, index: 15, value: record.bodyWaterPercent)
            SQLiteDatabase.bindDouble(stmt, index: 16, value: record.proteinKg)
            SQLiteDatabase.bindDouble(stmt, index: 17, value: record.proteinPercent)
            SQLiteDatabase.bindDouble(stmt, index: 18, value: record.boneMassKg)
            SQLiteDatabase.bindDouble(stmt, index: 19, value: record.boneMassPercent)
            SQLiteDatabase.bindDouble(stmt, index: 20, value: record.bmrKcal)
            SQLiteDatabase.bindDouble(stmt, index: 21, value: record.bodyAge)
            SQLiteDatabase.bindDouble(stmt, index: 22, value: record.leanBodyMassKg)
            SQLiteDatabase.bindDouble(stmt, index: 23, value: record.standardWeightKg)
            SQLiteDatabase.bindText(stmt, index: 24, value: record.weightControlAdvice)
            SQLiteDatabase.bindText(stmt, index: 25, value: record.fatControlAdvice)
            SQLiteDatabase.bindText(stmt, index: 26, value: record.muscleControlAdvice)
            SQLiteDatabase.bindText(stmt, index: 27, value: record.bodyType)
            SQLiteDatabase.bindText(stmt, index: 28, value: record.deviceName)
            SQLiteDatabase.bindText(stmt, index: 29, value: record.sourceId)
            SQLiteDatabase.bindText(stmt, index: 30, value: record.sourceName)
            SQLiteDatabase.bindText(stmt, index: 31, value: record.importMethod.rawValue)
            SQLiteDatabase.bindDouble(stmt, index: 32, value: record.confidence)
            SQLiteDatabase.bindText(stmt, index: 33, value: record.notes)
            try SQLiteDatabase.step(stmt, db: db)

            // 同步拆分为独立 MetricSample 以便单指标历史、趋势和优先级引擎统一管理
            let samples = record.toMetricSamples(sourceRecordPrefix: record.id)
            for sample in samples {
                try insertSampleInternal(db, sample: sample)
            }
        }
    }

    public func fetchBodyCompositions(limit: Int = 100) throws -> [BodyCompositionRecord] {
        try db.syncDB { db in
            let sql = """
            SELECT id, measured_at, recorded_at,
                   weight_kg, body_score, bmi,
                   body_fat_percent, fat_mass_kg, visceral_fat_level, waist_hip_ratio,
                   muscle_mass_kg, muscle_percent, skeletal_muscle_mass_kg,
                   body_water_kg, body_water_percent, protein_kg, protein_percent, bone_mass_kg, bone_mass_percent,
                   bmr_kcal, body_age, lean_body_mass_kg,
                   standard_weight_kg, weight_control_advice, fat_control_advice, muscle_control_advice, body_type,
                   device_name, source_id, source_name, import_method, confidence, notes
            FROM body_composition_records
            WHERE deleted_at IS NULL
            ORDER BY measured_at DESC
            LIMIT ?;
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindInt(stmt, index: 1, value: limit)

            var results: [BodyCompositionRecord] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let id = SQLiteDatabase.columnString(stmt, index: 0),
                      let measuredAt = SQLiteDatabase.columnDate(stmt, index: 1),
                      let recordedAt = SQLiteDatabase.columnDate(stmt, index: 2) else { continue }
                let importMethod = ImportMethod(rawValue: SQLiteDatabase.columnString(stmt, index: 30) ?? "manual") ?? .manual
                let rec = BodyCompositionRecord(
                    id: id,
                    measuredAt: measuredAt,
                    recordedAt: recordedAt,
                    weightKg: SQLiteDatabase.columnDouble(stmt, index: 3),
                    bodyScore: SQLiteDatabase.columnDouble(stmt, index: 4),
                    bmi: SQLiteDatabase.columnDouble(stmt, index: 5),
                    bodyFatPercent: SQLiteDatabase.columnDouble(stmt, index: 6),
                    fatMassKg: SQLiteDatabase.columnDouble(stmt, index: 7),
                    visceralFatLevel: SQLiteDatabase.columnDouble(stmt, index: 8),
                    waistHipRatio: SQLiteDatabase.columnDouble(stmt, index: 9),
                    muscleMassKg: SQLiteDatabase.columnDouble(stmt, index: 10),
                    musclePercent: SQLiteDatabase.columnDouble(stmt, index: 11),
                    skeletalMuscleMassKg: SQLiteDatabase.columnDouble(stmt, index: 12),
                    bodyWaterKg: SQLiteDatabase.columnDouble(stmt, index: 13),
                    bodyWaterPercent: SQLiteDatabase.columnDouble(stmt, index: 14),
                    proteinKg: SQLiteDatabase.columnDouble(stmt, index: 15),
                    proteinPercent: SQLiteDatabase.columnDouble(stmt, index: 16),
                    boneMassKg: SQLiteDatabase.columnDouble(stmt, index: 17),
                    boneMassPercent: SQLiteDatabase.columnDouble(stmt, index: 18),
                    bmrKcal: SQLiteDatabase.columnDouble(stmt, index: 19),
                    bodyAge: SQLiteDatabase.columnDouble(stmt, index: 20),
                    leanBodyMassKg: SQLiteDatabase.columnDouble(stmt, index: 21),
                    standardWeightKg: SQLiteDatabase.columnDouble(stmt, index: 22),
                    weightControlAdvice: SQLiteDatabase.columnString(stmt, index: 23),
                    fatControlAdvice: SQLiteDatabase.columnString(stmt, index: 24),
                    muscleControlAdvice: SQLiteDatabase.columnString(stmt, index: 25),
                    bodyType: SQLiteDatabase.columnString(stmt, index: 26),
                    deviceName: SQLiteDatabase.columnString(stmt, index: 27) ?? "小米体脂秤",
                    sourceId: SQLiteDatabase.columnString(stmt, index: 28) ?? DataSourceID.xiaomiScale.rawValue,
                    sourceName: SQLiteDatabase.columnString(stmt, index: 29) ?? "小米体脂秤",
                    importMethod: importMethod,
                    confidence: SQLiteDatabase.columnDouble(stmt, index: 31) ?? 1.0,
                    notes: SQLiteDatabase.columnString(stmt, index: 32)
                )
                results.append(rec)
            }
            return results
        }
    }

    // MARK: - 指标样本写入与去重

    /// 批量写入指标样本，自动依据 (source_id, source_record_id, metric_type) 去重，返回新增条数
    @discardableResult
    public func insertMetricSamples(_ samples: [MetricSample]) throws -> Int {
        var inserted = 0
        try db.withTransaction { db in
            for sample in samples {
                if try insertSampleInternal(db, sample: sample) {
                    inserted += 1
                }
            }
        }
        return inserted
    }

    @discardableResult
    private func insertSampleInternal(_ db: OpaquePointer, sample: MetricSample) throws -> Bool {
        let sql = """
        INSERT OR IGNORE INTO metric_samples (
            id, metric_type, value, unit, measured_at, recorded_at,
            source_id, source_name, device_name, source_record_id,
            import_method, confidence, is_manual, is_verified, sync_status, deleted_at, notes
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?);
        """
        let stmt = try SQLiteDatabase.prepare(db, sql: sql)
        defer { sqlite3_finalize(stmt) }
        SQLiteDatabase.bindText(stmt, index: 1, value: sample.id)
        SQLiteDatabase.bindText(stmt, index: 2, value: sample.metricType.rawValue)
        SQLiteDatabase.bindDouble(stmt, index: 3, value: sample.value)
        SQLiteDatabase.bindText(stmt, index: 4, value: sample.unit)
        SQLiteDatabase.bindDate(stmt, index: 5, value: sample.measuredAt)
        SQLiteDatabase.bindDate(stmt, index: 6, value: sample.recordedAt)
        SQLiteDatabase.bindText(stmt, index: 7, value: sample.sourceId)
        SQLiteDatabase.bindText(stmt, index: 8, value: sample.sourceName)
        SQLiteDatabase.bindText(stmt, index: 9, value: sample.deviceName)
        SQLiteDatabase.bindText(stmt, index: 10, value: sample.sourceRecordId)
        SQLiteDatabase.bindText(stmt, index: 11, value: sample.importMethod.rawValue)
        SQLiteDatabase.bindDouble(stmt, index: 12, value: sample.confidence)
        SQLiteDatabase.bindBool(stmt, index: 13, value: sample.isManual)
        SQLiteDatabase.bindBool(stmt, index: 14, value: sample.isVerified)
        SQLiteDatabase.bindText(stmt, index: 15, value: sample.syncStatus.rawValue)
        SQLiteDatabase.bindText(stmt, index: 16, value: sample.notes)
        try SQLiteDatabase.step(stmt, db: db)
        return sqlite3_changes(db) > 0
    }

    public func fetchMetricSamples(
        metricType: BodyMetricType? = nil,
        sourceId: String? = nil,
        includeDeleted: Bool = false,
        limit: Int = 500
    ) throws -> [MetricSample] {
        try db.syncDB { db in
            var clauses: [String] = []
            if !includeDeleted { clauses.append("deleted_at IS NULL") }
            if metricType != nil { clauses.append("metric_type = ?") }
            if sourceId != nil { clauses.append("source_id = ?") }
            let whereClause = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")

            let sql = """
            SELECT id, metric_type, value, unit, measured_at, recorded_at,
                   source_id, source_name, device_name, source_record_id,
                   import_method, confidence, is_manual, is_verified, sync_status, deleted_at, notes
            FROM metric_samples
            \(whereClause)
            ORDER BY measured_at DESC
            LIMIT ?;
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            var idx: Int32 = 1
            if let metricType {
                SQLiteDatabase.bindText(stmt, index: idx, value: metricType.rawValue)
                idx += 1
            }
            if let sourceId {
                SQLiteDatabase.bindText(stmt, index: idx, value: sourceId)
                idx += 1
            }
            SQLiteDatabase.bindInt(stmt, index: idx, value: limit)

            var items: [MetricSample] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let id = SQLiteDatabase.columnString(stmt, index: 0),
                      let metricRaw = SQLiteDatabase.columnString(stmt, index: 1),
                      let mType = BodyMetricType(rawValue: metricRaw),
                      let val = SQLiteDatabase.columnDouble(stmt, index: 2),
                      let unit = SQLiteDatabase.columnString(stmt, index: 3),
                      let measuredAt = SQLiteDatabase.columnDate(stmt, index: 4),
                      let recordedAt = SQLiteDatabase.columnDate(stmt, index: 5),
                      let sId = SQLiteDatabase.columnString(stmt, index: 6),
                      let sName = SQLiteDatabase.columnString(stmt, index: 7),
                      let dName = SQLiteDatabase.columnString(stmt, index: 8),
                      let sRecId = SQLiteDatabase.columnString(stmt, index: 9),
                      let impRaw = SQLiteDatabase.columnString(stmt, index: 10),
                      let imp = ImportMethod(rawValue: impRaw) else { continue }
                let syncRaw = SQLiteDatabase.columnString(stmt, index: 14) ?? "local_only"
                let sample = MetricSample(
                    id: id,
                    metricType: mType,
                    value: val,
                    unit: unit,
                    measuredAt: measuredAt,
                    recordedAt: recordedAt,
                    sourceId: sId,
                    sourceName: sName,
                    deviceName: dName,
                    sourceRecordId: sRecId,
                    importMethod: imp,
                    confidence: SQLiteDatabase.columnDouble(stmt, index: 11) ?? 1.0,
                    isManual: SQLiteDatabase.columnBool(stmt, index: 12),
                    isVerified: SQLiteDatabase.columnBool(stmt, index: 13),
                    syncStatus: SyncStatus(rawValue: syncRaw) ?? .localOnly,
                    deletedAt: SQLiteDatabase.columnDate(stmt, index: 15),
                    notes: SQLiteDatabase.columnString(stmt, index: 16)
                )
                items.append(sample)
            }
            return items
        }
    }

    /// 修改指标数值并保留审计记录（不抹除原始来源）
    public func updateSampleValue(sampleId: String, newValue: Double, reason: String?) throws {
        try db.withTransaction { db in
            let selectStmt = try SQLiteDatabase.prepare(
                db,
                sql: "SELECT metric_type, value, source_id FROM metric_samples WHERE id = ?;"
            )
            defer { sqlite3_finalize(selectStmt) }
            SQLiteDatabase.bindText(selectStmt, index: 1, value: sampleId)
            guard sqlite3_step(selectStmt) == SQLITE_ROW,
                  let metricRaw = SQLiteDatabase.columnString(selectStmt, index: 0),
                  let oldVal = SQLiteDatabase.columnDouble(selectStmt, index: 1),
                  let origSource = SQLiteDatabase.columnString(selectStmt, index: 2) else {
                return
            }

            let updateStmt = try SQLiteDatabase.prepare(
                db,
                sql: "UPDATE metric_samples SET value = ?, is_verified = 1 WHERE id = ?;"
            )
            defer { sqlite3_finalize(updateStmt) }
            SQLiteDatabase.bindDouble(updateStmt, index: 1, value: newValue)
            SQLiteDatabase.bindText(updateStmt, index: 2, value: sampleId)
            try SQLiteDatabase.step(updateStmt, db: db)

            let auditStmt = try SQLiteDatabase.prepare(
                db,
                sql: """
                INSERT INTO data_edit_audits (id, sample_id, metric_type, previous_value, new_value, original_source_id, edited_at, reason)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                """
            )
            defer { sqlite3_finalize(auditStmt) }
            SQLiteDatabase.bindText(auditStmt, index: 1, value: UUID().uuidString)
            SQLiteDatabase.bindText(auditStmt, index: 2, value: sampleId)
            SQLiteDatabase.bindText(auditStmt, index: 3, value: metricRaw)
            SQLiteDatabase.bindDouble(auditStmt, index: 4, value: oldVal)
            SQLiteDatabase.bindDouble(auditStmt, index: 5, value: newValue)
            SQLiteDatabase.bindText(auditStmt, index: 6, value: origSource)
            SQLiteDatabase.bindDate(auditStmt, index: 7, value: Date())
            SQLiteDatabase.bindText(auditStmt, index: 8, value: reason)
            try SQLiteDatabase.step(auditStmt, db: db)
        }
    }

    public func fetchEditAudits(sampleId: String? = nil) throws -> [DataEditAuditRecord] {
        try db.syncDB { db in
            let sql = sampleId == nil
                ? "SELECT id, sample_id, metric_type, previous_value, new_value, original_source_id, edited_at, reason FROM data_edit_audits ORDER BY edited_at DESC LIMIT 200;"
                : "SELECT id, sample_id, metric_type, previous_value, new_value, original_source_id, edited_at, reason FROM data_edit_audits WHERE sample_id = ? ORDER BY edited_at DESC;"
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            if let sampleId {
                SQLiteDatabase.bindText(stmt, index: 1, value: sampleId)
            }
            var list: [DataEditAuditRecord] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let id = SQLiteDatabase.columnString(stmt, index: 0),
                      let sId = SQLiteDatabase.columnString(stmt, index: 1),
                      let mRaw = SQLiteDatabase.columnString(stmt, index: 2),
                      let mType = BodyMetricType(rawValue: mRaw),
                      let prev = SQLiteDatabase.columnDouble(stmt, index: 3),
                      let next = SQLiteDatabase.columnDouble(stmt, index: 4),
                      let orig = SQLiteDatabase.columnString(stmt, index: 5),
                      let editedAt = SQLiteDatabase.columnDate(stmt, index: 6) else { continue }
                list.append(DataEditAuditRecord(
                    id: id,
                    sampleId: sId,
                    metricType: mType,
                    previousValue: prev,
                    newValue: next,
                    originalSourceId: orig,
                    editedAt: editedAt,
                    reason: SQLiteDatabase.columnString(stmt, index: 7)
                ))
            }
            return list
        }
    }

    // MARK: - 回收站（软删除与恢复）

    public func softDeleteSample(id: String) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "UPDATE metric_samples SET deleted_at = ? WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindDate(stmt, index: 1, value: Date())
            SQLiteDatabase.bindText(stmt, index: 2, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func restoreSample(id: String) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "UPDATE metric_samples SET deleted_at = NULL WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func permanentlyDeleteSample(id: String) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(db, sql: "DELETE FROM metric_samples WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func fetchDeletedSamples() throws -> [MetricSample] {
        try db.syncDB { db in
            let sql = """
            SELECT id, metric_type, value, unit, measured_at, recorded_at,
                   source_id, source_name, device_name, source_record_id,
                   import_method, confidence, is_manual, is_verified, sync_status, deleted_at, notes
            FROM metric_samples
            WHERE deleted_at IS NOT NULL
            ORDER BY deleted_at DESC
            LIMIT 200;
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            var items: [MetricSample] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let id = SQLiteDatabase.columnString(stmt, index: 0),
                      let mRaw = SQLiteDatabase.columnString(stmt, index: 1),
                      let mType = BodyMetricType(rawValue: mRaw),
                      let val = SQLiteDatabase.columnDouble(stmt, index: 2),
                      let unit = SQLiteDatabase.columnString(stmt, index: 3),
                      let measuredAt = SQLiteDatabase.columnDate(stmt, index: 4),
                      let recordedAt = SQLiteDatabase.columnDate(stmt, index: 5),
                      let sId = SQLiteDatabase.columnString(stmt, index: 6),
                      let sName = SQLiteDatabase.columnString(stmt, index: 7),
                      let dName = SQLiteDatabase.columnString(stmt, index: 8),
                      let sRecId = SQLiteDatabase.columnString(stmt, index: 9),
                      let impRaw = SQLiteDatabase.columnString(stmt, index: 10),
                      let imp = ImportMethod(rawValue: impRaw) else { continue }
                items.append(MetricSample(
                    id: id, metricType: mType, value: val, unit: unit,
                    measuredAt: measuredAt, recordedAt: recordedAt,
                    sourceId: sId, sourceName: sName, deviceName: dName,
                    sourceRecordId: sRecId, importMethod: imp,
                    confidence: SQLiteDatabase.columnDouble(stmt, index: 11) ?? 1.0,
                    isManual: SQLiteDatabase.columnBool(stmt, index: 12),
                    isVerified: SQLiteDatabase.columnBool(stmt, index: 13),
                    syncStatus: SyncStatus(rawValue: SQLiteDatabase.columnString(stmt, index: 14) ?? "local_only") ?? .localOnly,
                    deletedAt: SQLiteDatabase.columnDate(stmt, index: 15),
                    notes: SQLiteDatabase.columnString(stmt, index: 16)
                ))
            }
            return items
        }
    }

    // MARK: - 每项指标独立的数据来源优先级配置

    public func saveSourcePreferences(_ prefs: [MetricSourcePreference]) throws {
        try db.withTransaction { db in
            for pref in prefs {
                let sql = """
                INSERT OR REPLACE INTO metric_source_preferences (metric_type, source_id, priority_order, is_enabled)
                VALUES (?, ?, ?, ?);
                """
                let stmt = try SQLiteDatabase.prepare(db, sql: sql)
                defer { sqlite3_finalize(stmt) }
                SQLiteDatabase.bindText(stmt, index: 1, value: pref.metricType.rawValue)
                SQLiteDatabase.bindText(stmt, index: 2, value: pref.sourceId)
                SQLiteDatabase.bindInt(stmt, index: 3, value: pref.priorityOrder)
                SQLiteDatabase.bindBool(stmt, index: 4, value: pref.isEnabled)
                try SQLiteDatabase.step(stmt, db: db)
            }
        }
    }

    public func fetchSourcePreferences(for metricType: BodyMetricType? = nil) throws -> [MetricSourcePreference] {
        try db.syncDB { db in
            let sql = metricType == nil
                ? "SELECT metric_type, source_id, priority_order, is_enabled FROM metric_source_preferences ORDER BY metric_type, priority_order ASC;"
                : "SELECT metric_type, source_id, priority_order, is_enabled FROM metric_source_preferences WHERE metric_type = ? ORDER BY priority_order ASC;"
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            if let metricType {
                SQLiteDatabase.bindText(stmt, index: 1, value: metricType.rawValue)
            }
            var list: [MetricSourcePreference] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let mRaw = SQLiteDatabase.columnString(stmt, index: 0),
                      let mType = BodyMetricType(rawValue: mRaw),
                      let sId = SQLiteDatabase.columnString(stmt, index: 1),
                      let order = SQLiteDatabase.columnInt(stmt, index: 2) else { continue }
                list.append(MetricSourcePreference(
                    metricType: mType,
                    sourceId: sId,
                    priorityOrder: order,
                    isEnabled: SQLiteDatabase.columnBool(stmt, index: 3)
                ))
            }
            return list
        }
    }

    public func countSamples(bySourceId sourceId: String) throws -> Int {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(
                db,
                sql: "SELECT COUNT(*) FROM metric_samples WHERE source_id = ? AND deleted_at IS NULL;"
            )
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: sourceId)
            if sqlite3_step(stmt) == SQLITE_ROW {
                return Int(sqlite3_column_int64(stmt, 0))
            }
            return 0
        }
    }

    // MARK: - 数据来源状态持久化

    public func saveDataSourceState(_ info: DataSourceInfo) throws {
        try db.syncDB { db in
            let sql = """
            INSERT OR REPLACE INTO data_sources (
                source_id, source_name, device_name, icon_name,
                connection_state, last_sync_at, read_permission, write_permission, last_sync_message
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: info.sourceId)
            SQLiteDatabase.bindText(stmt, index: 2, value: info.sourceName)
            SQLiteDatabase.bindText(stmt, index: 3, value: info.deviceName)
            SQLiteDatabase.bindText(stmt, index: 4, value: info.iconName)
            SQLiteDatabase.bindText(stmt, index: 5, value: info.connectionState.rawValue)
            SQLiteDatabase.bindDate(stmt, index: 6, value: info.lastSyncAt)
            SQLiteDatabase.bindText(stmt, index: 7, value: info.readPermission.rawValue)
            SQLiteDatabase.bindText(stmt, index: 8, value: info.writePermission.rawValue)
            SQLiteDatabase.bindText(stmt, index: 9, value: info.lastSyncMessage)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func fetchSavedDataSourceStates() throws -> [String: (DataSourceConnectionState, Date?, PlatformPermissionState, PlatformPermissionState, String?)] {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(
                db,
                sql: "SELECT source_id, connection_state, last_sync_at, read_permission, write_permission, last_sync_message FROM data_sources;"
            )
            defer { sqlite3_finalize(stmt) }
            var map: [String: (DataSourceConnectionState, Date?, PlatformPermissionState, PlatformPermissionState, String?)] = [:]
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let id = SQLiteDatabase.columnString(stmt, index: 0),
                      let stateRaw = SQLiteDatabase.columnString(stmt, index: 1),
                      let state = DataSourceConnectionState(rawValue: stateRaw) else { continue }
                let readP = PlatformPermissionState(rawValue: SQLiteDatabase.columnString(stmt, index: 3) ?? "local_ready") ?? .localReady
                let writeP = PlatformPermissionState(rawValue: SQLiteDatabase.columnString(stmt, index: 4) ?? "unavailable") ?? .unavailable
                map[id] = (state, SQLiteDatabase.columnDate(stmt, index: 2), readP, writeP, SQLiteDatabase.columnString(stmt, index: 5))
            }
            return map
        }
    }

    // MARK: - 通用 JSON 文档集合读写（训练/饮食/睡眠/活动/档案/目标/AI）

    public func saveDocument<T: Codable>(_ value: T, collection: String, id: String, updatedAt: Date = Date()) throws {
        let data = try encoder.encode(value)
        guard let json = String(data: data, encoding: .utf8) else { return }
        try db.syncDB { db in
            let sql = """
            INSERT OR REPLACE INTO kv_documents (collection, doc_id, updated_at, deleted_at, payload_json)
            VALUES (?, ?, ?, NULL, ?);
            """
            let stmt = try SQLiteDatabase.prepare(db, sql: sql)
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: collection)
            SQLiteDatabase.bindText(stmt, index: 2, value: id)
            SQLiteDatabase.bindDate(stmt, index: 3, value: updatedAt)
            SQLiteDatabase.bindText(stmt, index: 4, value: json)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    public func fetchDocuments<T: Codable>(_ type: T.Type, collection: String) throws -> [T] {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(
                db,
                sql: "SELECT payload_json FROM kv_documents WHERE collection = ? AND deleted_at IS NULL ORDER BY updated_at DESC;"
            )
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: collection)
            var list: [T] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let json = SQLiteDatabase.columnString(stmt, index: 0),
                   let data = json.data(using: .utf8),
                   let decoded = try? decoder.decode(T.self, from: data) {
                    list.append(decoded)
                }
            }
            return list
        }
    }

    public func fetchDocument<T: Codable>(_ type: T.Type, collection: String, id: String) throws -> T? {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(
                db,
                sql: "SELECT payload_json FROM kv_documents WHERE collection = ? AND doc_id = ? AND deleted_at IS NULL;"
            )
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: collection)
            SQLiteDatabase.bindText(stmt, index: 2, value: id)
            if sqlite3_step(stmt) == SQLITE_ROW,
               let json = SQLiteDatabase.columnString(stmt, index: 0),
               let data = json.data(using: .utf8) {
                return try? decoder.decode(T.self, from: data)
            }
            return nil
        }
    }

    public func deleteDocument(collection: String, id: String) throws {
        try db.syncDB { db in
            let stmt = try SQLiteDatabase.prepare(
                db,
                sql: "DELETE FROM kv_documents WHERE collection = ? AND doc_id = ?;"
            )
            defer { sqlite3_finalize(stmt) }
            SQLiteDatabase.bindText(stmt, index: 1, value: collection)
            SQLiteDatabase.bindText(stmt, index: 2, value: id)
            try SQLiteDatabase.step(stmt, db: db)
        }
    }

    // MARK: - 完整备份、恢复与 CSV 导出

    public func exportFullBackupJSON() throws -> Data {
        let archive = FullBackupArchive(
            schemaVersion: 1,
            exportedAt: Date(),
            appVersion: "1.0.0",
            userProfile: try fetchDocument(UserProfile.self, collection: "singleton", id: "user_profile") ?? UserProfile(),
            healthSafety: try fetchDocument(HealthSafetyProfile.self, collection: "singleton", id: "health_safety") ?? HealthSafetyProfile(),
            nutritionTarget: try fetchDocument(NutritionTarget.self, collection: "singleton", id: "nutrition_target") ?? NutritionTarget(),
            bodyCompositions: try fetchBodyCompositions(limit: 5000),
            metricSamples: try fetchMetricSamples(includeDeleted: true, limit: 50000),
            sourcePreferences: try fetchSourcePreferences(),
            editAudits: try fetchEditAudits(),
            customCircumferences: try fetchDocuments(CustomCircumferenceRecord.self, collection: "custom_circumferences"),
            exercises: try fetchDocuments(ExerciseDefinition.self, collection: "exercises"),
            workoutPlans: try fetchDocuments(WorkoutPlan.self, collection: "workout_plans"),
            workoutSessions: try fetchDocuments(WorkoutSession.self, collection: "workout_sessions"),
            customFoods: try fetchDocuments(FoodDatabaseItem.self, collection: "custom_foods"),
            mealLogs: try fetchDocuments(MealLogEntry.self, collection: "meal_logs"),
            sleepRecords: try fetchDocuments(SleepRecord.self, collection: "sleep_records"),
            dailyActivities: try fetchDocuments(DailyActivityRecord.self, collection: "daily_activities"),
            evolutionPhotos: try fetchDocuments(BodyEvolutionPhoto.self, collection: "evolution_photos"),
            goals: try fetchDocuments(FitnessGoal.self, collection: "goals"),
            aiInsights: try fetchDocuments(AIInsightRecord.self, collection: "ai_insights")
        )
        let pretty = JSONEncoder()
        pretty.dateEncodingStrategy = .iso8601
        pretty.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try pretty.encode(archive)
    }

    public func importFullBackupJSON(_ data: Data) throws {
        let archive = try decoder.decode(FullBackupArchive.self, from: data)
        try saveDocument(archive.userProfile, collection: "singleton", id: "user_profile")
        try saveDocument(archive.healthSafety, collection: "singleton", id: "health_safety")
        try saveDocument(archive.nutritionTarget, collection: "singleton", id: "nutrition_target")
        for item in archive.bodyCompositions { try saveBodyComposition(item) }
        try insertMetricSamples(archive.metricSamples)
        try saveSourcePreferences(archive.sourcePreferences)
        for item in archive.customCircumferences { try saveDocument(item, collection: "custom_circumferences", id: item.id, updatedAt: item.measuredAt) }
        for item in archive.exercises { try saveDocument(item, collection: "exercises", id: item.id) }
        for item in archive.workoutPlans { try saveDocument(item, collection: "workout_plans", id: item.id, updatedAt: item.createdAt) }
        for item in archive.workoutSessions { try saveDocument(item, collection: "workout_sessions", id: item.id, updatedAt: item.startedAt) }
        for item in archive.customFoods { try saveDocument(item, collection: "custom_foods", id: item.id) }
        for item in archive.mealLogs { try saveDocument(item, collection: "meal_logs", id: item.id, updatedAt: item.eatenAt) }
        for item in archive.sleepRecords { try saveDocument(item, collection: "sleep_records", id: item.id, updatedAt: item.wakeTime) }
        for item in archive.dailyActivities { try saveDocument(item, collection: "daily_activities", id: item.id, updatedAt: item.activityDate) }
        for item in archive.evolutionPhotos { try saveDocument(item, collection: "evolution_photos", id: item.id, updatedAt: item.takenAt) }
        for item in archive.goals { try saveDocument(item, collection: "goals", id: item.id, updatedAt: item.createdAt) }
        for item in archive.aiInsights { try saveDocument(item, collection: "ai_insights", id: item.id, updatedAt: item.createdAt) }
    }

    public func exportMetricsCSV() throws -> String {
        let samples = try fetchMetricSamples(includeDeleted: false, limit: 50000)
        let iso = ISO8601DateFormatter()
        var lines = ["id,metric_type,metric_name,value,unit,measured_at,recorded_at,source_id,source_name,device_name,source_record_id,import_method,confidence,is_manual,is_verified,sync_status"]
        for s in samples {
            let row = [
                s.id,
                s.metricType.rawValue,
                s.metricType.displayName,
                String(s.value),
                s.unit,
                iso.string(from: s.measuredAt),
                iso.string(from: s.recordedAt),
                s.sourceId,
                s.sourceName,
                s.deviceName,
                s.sourceRecordId,
                s.importMethod.rawValue,
                String(format: "%.2f", s.confidence),
                s.isManual ? "true" : "false",
                s.isVerified ? "true" : "false",
                s.syncStatus.rawValue
            ].map { "\"\($0.replacingOccurrences(of: "\"", with: "\"\""))\"" }.joined(separator: ",")
            lines.append(row)
        }
        return lines.joined(separator: "\n")
    }

    public func storageStats(photoDirectory: URL? = nil) throws -> StorageStats {
        let dbBytes: Int64 = {
            guard db.dbPath != ":memory:",
                  let attrs = try? FileManager.default.attributesOfItem(atPath: db.dbPath),
                  let size = attrs[.size] as? NSNumber else { return 0 }
            return size.int64Value
        }()
        let photoBytes: Int64 = {
            guard let dir = photoDirectory,
                  let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
            return files.reduce(0) { acc, url in
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                return acc + Int64(size)
            }
        }()

        func count(_ sql: String) throws -> Int {
            try db.syncDB { db in
                let stmt = try SQLiteDatabase.prepare(db, sql: sql)
                defer { sqlite3_finalize(stmt) }
                if sqlite3_step(stmt) == SQLITE_ROW {
                    return Int(sqlite3_column_int64(stmt, 0))
                }
                return 0
            }
        }

        return StorageStats(
            databaseBytes: dbBytes,
            bodyCompositionCount: try count("SELECT COUNT(*) FROM body_composition_records WHERE deleted_at IS NULL;"),
            metricSampleCount: try count("SELECT COUNT(*) FROM metric_samples WHERE deleted_at IS NULL;"),
            deletedSampleCount: try count("SELECT COUNT(*) FROM metric_samples WHERE deleted_at IS NOT NULL;"),
            workoutSessionCount: try count("SELECT COUNT(*) FROM kv_documents WHERE collection = 'workout_sessions' AND deleted_at IS NULL;"),
            mealLogCount: try count("SELECT COUNT(*) FROM kv_documents WHERE collection = 'meal_logs' AND deleted_at IS NULL;"),
            sleepRecordCount: try count("SELECT COUNT(*) FROM kv_documents WHERE collection = 'sleep_records' AND deleted_at IS NULL;"),
            photoCount: try count("SELECT COUNT(*) FROM kv_documents WHERE collection = 'evolution_photos' AND deleted_at IS NULL;"),
            photoBytes: photoBytes
        )
    }
}
