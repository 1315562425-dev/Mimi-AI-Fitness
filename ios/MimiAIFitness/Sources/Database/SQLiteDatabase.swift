import Foundation
import SQLite3

public enum SQLiteError: LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case bindFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "数据库打开失败: \(msg)"
        case .prepareFailed(let msg): return "SQL 预处理失败: \(msg)"
        case .stepFailed(let msg): return "SQL 执行失败: \(msg)"
        case .bindFailed(let msg): return "SQL 参数绑定失败: \(msg)"
        }
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// 线程安全的原生 SQLite3 封装，支持本地持久化与版本迁移
public final class SQLiteDatabase: @unchecked Sendable {
    public let dbPath: String
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.mimifitness.sqlite.queue")

    public init(path: String) throws {
        self.dbPath = path
        if path != ":memory:" {
            let url = URL(fileURLWithPath: path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        }
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(path, &handle, flags, nil) != SQLITE_OK {
            let err = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown"
            if let handle { sqlite3_close(handle) }
            throw SQLiteError.openFailed(err)
        }
        self.db = handle
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA journal_mode = WAL;")
        try runMigrations()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    public func execute(_ sql: String) throws {
        try queue.sync {
            try executeUnlocked(sql)
        }
    }

    private func executeUnlocked(_ sql: String) throws {
        guard let db else { throw SQLiteError.openFailed("Database closed") }
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let message = errMsg.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(errMsg)
            throw SQLiteError.stepFailed(message)
        }
    }

    public func withTransaction(_ block: (OpaquePointer) throws -> Void) throws {
        try queue.sync {
            guard let db else { throw SQLiteError.openFailed("Database closed") }
            try executeUnlocked("BEGIN IMMEDIATE TRANSACTION;")
            do {
                try block(db)
                try executeUnlocked("COMMIT;")
            } catch {
                try? executeUnlocked("ROLLBACK;")
                throw error
            }
        }
    }

    public func syncDB<T>(_ block: (OpaquePointer) throws -> T) throws -> T {
        try queue.sync {
            guard let db else { throw SQLiteError.openFailed("Database closed") }
            return try block(db)
        }
    }

    // MARK: - 静态绑定与读取工具

    public static func prepare(_ db: OpaquePointer, sql: String) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            throw SQLiteError.prepareFailed(String(cString: sqlite3_errmsg(db)))
        }
        guard let stmt else { throw SQLiteError.prepareFailed("nil statement") }
        return stmt
    }

    public static func step(_ stmt: OpaquePointer, db: OpaquePointer) throws {
        let rc = sqlite3_step(stmt)
        if rc != SQLITE_DONE && rc != SQLITE_ROW {
            throw SQLiteError.stepFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    public static func bindText(_ stmt: OpaquePointer, index: Int32, value: String?) {
        if let value {
            sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    public static func bindDouble(_ stmt: OpaquePointer, index: Int32, value: Double?) {
        if let value {
            sqlite3_bind_double(stmt, index, value)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    public static func bindInt(_ stmt: OpaquePointer, index: Int32, value: Int?) {
        if let value {
            sqlite3_bind_int64(stmt, index, Int64(value))
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    public static func bindBool(_ stmt: OpaquePointer, index: Int32, value: Bool) {
        sqlite3_bind_int(stmt, index, value ? 1 : 0)
    }

    public static func bindDate(_ stmt: OpaquePointer, index: Int32, value: Date?) {
        if let value {
            sqlite3_bind_double(stmt, index, value.timeIntervalSince1970)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    public static func columnString(_ stmt: OpaquePointer, index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let ptr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: ptr)
    }

    public static func columnDouble(_ stmt: OpaquePointer, index: Int32) -> Double? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(stmt, index)
    }

    public static func columnInt(_ stmt: OpaquePointer, index: Int32) -> Int? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(stmt, index))
    }

    public static func columnBool(_ stmt: OpaquePointer, index: Int32) -> Bool {
        sqlite3_column_int(stmt, index) != 0
    }

    public static func columnDate(_ stmt: OpaquePointer, index: Int32) -> Date? {
        guard let ts = columnDouble(stmt, index: index) else { return nil }
        return Date(timeIntervalSince1970: ts)
    }

    // MARK: - 版本化数据库迁移（确保升级不丢历史数据，预留 iCloud 同步字段）

    private func runMigrations() throws {
        try execute("""
        CREATE TABLE IF NOT EXISTS schema_migrations (
            version INTEGER PRIMARY KEY,
            applied_at REAL NOT NULL,
            description TEXT NOT NULL
        );
        """)

        let currentVersion: Int = try syncDB { db in
            let stmt = try Self.prepare(db, sql: "SELECT COALESCE(MAX(version), 0) FROM schema_migrations;")
            defer { sqlite3_finalize(stmt) }
            if sqlite3_step(stmt) == SQLITE_ROW {
                return Int(sqlite3_column_int64(stmt, 0))
            }
            return 0
        }

        if currentVersion < 1 {
            try applyMigrationV1()
        }
        if currentVersion < 2 {
            try applyMigrationV2()
        }
    }

    private func applyMigrationV1() throws {
        try withTransaction { db in
            let ddlStatements = [
                // 1. 小米体脂秤 19 项独立字段完整表
                """
                CREATE TABLE IF NOT EXISTS body_composition_records (
                    id TEXT PRIMARY KEY,
                    measured_at REAL NOT NULL,
                    recorded_at REAL NOT NULL,
                    weight_kg REAL,
                    body_score REAL,
                    bmi REAL,
                    body_fat_percent REAL,
                    fat_mass_kg REAL,
                    visceral_fat_level REAL,
                    waist_hip_ratio REAL,
                    muscle_mass_kg REAL,
                    muscle_percent REAL,
                    skeletal_muscle_mass_kg REAL,
                    body_water_kg REAL,
                    body_water_percent REAL,
                    protein_kg REAL,
                    protein_percent REAL,
                    bone_mass_kg REAL,
                    bone_mass_percent REAL,
                    bmr_kcal REAL,
                    body_age REAL,
                    lean_body_mass_kg REAL,
                    standard_weight_kg REAL,
                    weight_control_advice TEXT,
                    fat_control_advice TEXT,
                    muscle_control_advice TEXT,
                    body_type TEXT,
                    device_name TEXT NOT NULL,
                    source_id TEXT NOT NULL,
                    source_name TEXT NOT NULL,
                    import_method TEXT NOT NULL,
                    confidence REAL NOT NULL DEFAULT 1.0,
                    notes TEXT,
                    deleted_at REAL
                );
                """,
                // 2. 统一指标时间序列表（含完整溯源与唯一去重约束）
                """
                CREATE TABLE IF NOT EXISTS metric_samples (
                    id TEXT PRIMARY KEY,
                    metric_type TEXT NOT NULL,
                    value REAL NOT NULL,
                    unit TEXT NOT NULL,
                    measured_at REAL NOT NULL,
                    recorded_at REAL NOT NULL,
                    source_id TEXT NOT NULL,
                    source_name TEXT NOT NULL,
                    device_name TEXT NOT NULL,
                    source_record_id TEXT NOT NULL,
                    import_method TEXT NOT NULL,
                    confidence REAL NOT NULL DEFAULT 1.0,
                    is_manual INTEGER NOT NULL DEFAULT 0,
                    is_verified INTEGER NOT NULL DEFAULT 1,
                    sync_status TEXT NOT NULL DEFAULT 'local_only',
                    deleted_at REAL,
                    notes TEXT,
                    UNIQUE(source_id, source_record_id, metric_type)
                );
                """,
                "CREATE INDEX IF NOT EXISTS idx_samples_metric_time ON metric_samples(metric_type, measured_at DESC);",
                "CREATE INDEX IF NOT EXISTS idx_samples_source ON metric_samples(source_id, metric_type);",
                // 3. 每项指标独立的数据来源优先级配置
                """
                CREATE TABLE IF NOT EXISTS metric_source_preferences (
                    metric_type TEXT NOT NULL,
                    source_id TEXT NOT NULL,
                    priority_order INTEGER NOT NULL,
                    is_enabled INTEGER NOT NULL DEFAULT 1,
                    PRIMARY KEY (metric_type, source_id)
                );
                """,
                // 4. 数据来源状态表
                """
                CREATE TABLE IF NOT EXISTS data_sources (
                    source_id TEXT PRIMARY KEY,
                    source_name TEXT NOT NULL,
                    device_name TEXT NOT NULL,
                    icon_name TEXT NOT NULL,
                    connection_state TEXT NOT NULL,
                    last_sync_at REAL,
                    read_permission TEXT NOT NULL,
                    write_permission TEXT NOT NULL,
                    last_sync_message TEXT
                );
                """,
                // 5. 数据修改审计表
                """
                CREATE TABLE IF NOT EXISTS data_edit_audits (
                    id TEXT PRIMARY KEY,
                    sample_id TEXT NOT NULL,
                    metric_type TEXT NOT NULL,
                    previous_value REAL NOT NULL,
                    new_value REAL NOT NULL,
                    original_source_id TEXT NOT NULL,
                    edited_at REAL NOT NULL,
                    reason TEXT
                );
                """,
                // 6. 用户档案、安全限制、目标与通用 JSON 文档表（支持训练/饮食/睡眠/活动/照片/AI）
                """
                CREATE TABLE IF NOT EXISTS kv_documents (
                    collection TEXT NOT NULL,
                    doc_id TEXT NOT NULL,
                    updated_at REAL NOT NULL,
                    deleted_at REAL,
                    payload_json TEXT NOT NULL,
                    PRIMARY KEY (collection, doc_id)
                );
                """,
                "CREATE INDEX IF NOT EXISTS idx_kv_collection ON kv_documents(collection, updated_at DESC);"
            ]

            for sql in ddlStatements {
                var errMsg: UnsafeMutablePointer<CChar>?
                if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
                    let msg = errMsg.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
                    sqlite3_free(errMsg)
                    throw SQLiteError.stepFailed(msg)
                }
            }

            let stmt = try Self.prepare(db, sql: "INSERT INTO schema_migrations (version, applied_at, description) VALUES (?, ?, ?);")
            defer { sqlite3_finalize(stmt) }
            Self.bindInt(stmt, index: 1, value: 1)
            Self.bindDate(stmt, index: 2, value: Date())
            Self.bindText(stmt, index: 3, value: "Initial schema with 19 independent body composition columns, metric_samples provenance, per-metric source priority, edit audit, and kv_documents.")
            try Self.step(stmt, db: db)
        }
    }

    /// V2 迁移：新增男性私密健康档案 9 张独立加密表（绝不清空或影响 V1 已有用户数据）
    private func applyMigrationV2() throws {
        try withTransaction { db in
            let privateTables = [
                "private_profile_config",
                "private_measurements",
                "private_photos",
                "private_health_logs",
                "private_testicular_observations",
                "private_masturbation_logs",
                "private_sexual_activity_logs",
                "private_reminders",
                "private_health_reports"
            ]

            for table in privateTables {
                let createSQL = """
                CREATE TABLE IF NOT EXISTS \(table) (
                    id TEXT PRIMARY KEY,
                    event_date REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    deleted_at REAL,
                    payload_cipher TEXT NOT NULL
                );
                """
                let indexSQL = "CREATE INDEX IF NOT EXISTS idx_\(table)_date ON \(table)(event_date DESC);"
                for sql in [createSQL, indexSQL] {
                    var errMsg: UnsafeMutablePointer<CChar>?
                    if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
                        let msg = errMsg.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
                        sqlite3_free(errMsg)
                        throw SQLiteError.stepFailed(msg)
                    }
                }
            }

            let stmt = try Self.prepare(db, sql: "INSERT INTO schema_migrations (version, applied_at, description) VALUES (?, ?, ?);")
            defer { sqlite3_finalize(stmt) }
            Self.bindInt(stmt, index: 1, value: 2)
            Self.bindDate(stmt, index: 2, value: Date())
            Self.bindText(stmt, index: 3, value: "Add encrypted male private health vault tables with strict separation between private_masturbation_logs and private_sexual_activity_logs.")
            try Self.step(stmt, db: db)
        }
    }
}
