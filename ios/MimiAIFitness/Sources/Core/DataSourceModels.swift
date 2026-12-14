import Foundation

/// 系统支持的数据来源标识（注意：DeepSeek AI 为分析服务，严禁作为原始健康数据来源）
public enum DataSourceID: String, Codable, CaseIterable, Identifiable, Sendable {
    case appleHealth = "apple_health"
    case manualEntry = "manual_entry"
    case visionOCR = "vision_ocr"
    case appInternal = "app_internal"
    // 历史兼容枚举（保留用于读取旧记录，不再作为独立外部连接入口展示）
    case appleWatch = "apple_watch"
    case iPhone = "iphone"
    case xiaomiScale = "xiaomi_scale"
    case otherDevice = "other_device"
    case otherFitnessApp = "other_fitness_app"

    public var id: String { rawValue }

    /// 精简后的 4 个核心来源（1 个唯一外部健康数据源 + 3 个本地来源）
    public static let activePrioritySources: [DataSourceID] = [
        .appleHealth, .manualEntry, .visionOCR, .appInternal
    ]

    public var isLocalSource: Bool {
        switch self {
        case .manualEntry, .visionOCR, .appInternal:
            return true
        default:
            return false
        }
    }

    public var displayName: String {
        switch self {
        case .appleHealth: return "Apple 健康"
        case .manualEntry: return "本地手动录入"
        case .visionOCR: return "图片 OCR"
        case .appInternal: return "App 自身记录"
        case .appleWatch: return "Apple Watch (历史)"
        case .iPhone: return "iPhone (历史)"
        case .xiaomiScale: return "小米体脂秤 (历史)"
        case .otherDevice: return "其他健康设备 (历史)"
        case .otherFitnessApp: return "其他健身 App (历史)"
        }
    }

    public var systemIconName: String {
        switch self {
        case .appleHealth: return "heart.text.square.fill"
        case .manualEntry: return "square.and.pencil"
        case .visionOCR: return "doc.text.viewfinder"
        case .appInternal: return "app.badge.checkmark.fill"
        case .appleWatch: return "applewatch"
        case .iPhone: return "iphone"
        case .xiaomiScale: return "scalemass.fill"
        case .otherDevice: return "sensor.tag.radiowaves.forward.fill"
        case .otherFitnessApp: return "figure.run.square.stack.fill"
        }
    }

    public var defaultPriorityOrder: Int {
        switch self {
        case .appleHealth: return 0
        case .visionOCR: return 1
        case .manualEntry: return 2
        case .appInternal: return 3
        case .xiaomiScale: return 4
        case .appleWatch: return 5
        case .iPhone: return 6
        case .otherDevice: return 7
        case .otherFitnessApp: return 8
        }
    }
}

public enum ImportMethod: String, Codable, CaseIterable, Sendable {
    case healthKit = "healthkit"
    case ocr = "vision_ocr"
    case manual = "manual"
    case fileImport = "file_import"
    case aiEstimate = "ai_estimate"
    case deviceSync = "device_sync"

    public var displayName: String {
        switch self {
        case .healthKit: return "HealthKit 同步"
        case .ocr: return "Vision OCR 识别"
        case .manual: return "手动录入"
        case .fileImport: return "文件导入"
        case .aiEstimate: return "AI 估算"
        case .deviceSync: return "设备同步"
        }
    }
}

public enum SyncStatus: String, Codable, Sendable {
    case synced = "synced"
    case pending = "pending"
    case conflict = "conflict"
    case failed = "failed"
    case localOnly = "local_only"

    public var displayName: String {
        switch self {
        case .synced: return "已同步"
        case .pending: return "待同步"
        case .conflict: return "存在冲突"
        case .failed: return "同步失败"
        case .localOnly: return "仅本地"
        }
    }
}

/// 数据来源真实连接与同步状态
public enum DataSourceConnectionState: String, Codable, CaseIterable, Sendable {
    case unconfigured = "unconfigured"
    case disconnected = "disconnected"
    case awaitingAuthorization = "awaiting_authorization"
    case connected = "connected"
    case syncing = "syncing"
    case syncSucceeded = "sync_succeeded"
    case noData = "no_data"
    case syncFailed = "sync_failed"
    case partiallyAvailable = "partially_available"
    case disabled = "disabled"

    public var displayName: String {
        switch self {
        case .unconfigured: return "未配置"
        case .disconnected: return "未连接"
        case .awaitingAuthorization: return "等待授权"
        case .connected: return "已连接"
        case .syncing: return "同步中"
        case .syncSucceeded: return "同步成功"
        case .noData: return "暂无数据"
        case .syncFailed: return "同步失败"
        case .partiallyAvailable: return "部分可用"
        case .disabled: return "已停用"
        }
    }
}

/// 平台可真实确认的权限状态（严禁通过查询结果为空就断言用户拒绝读取权限）
public enum PlatformPermissionState: String, Codable, Sendable {
    case authorized = "authorized"
    case notDetermined = "not_determined"
    case denied = "denied"
    case readStatusPrivate = "read_status_private"
    case unavailable = "unavailable"
    case localReady = "local_ready"

    public var displayName: String {
        switch self {
        case .authorized: return "已授权"
        case .notDetermined: return "未请求"
        case .denied: return "已拒绝"
        case .readStatusPrivate: return "受 iOS 隐私保护（以实际可读数据为准）"
        case .unavailable: return "设备不支持"
        case .localReady: return "本地可用"
        }
    }
}

/// 单条健康指标记录（含完整溯源字段）
public struct MetricSample: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var metricType: BodyMetricType
    public var value: Double
    public var unit: String
    public var measuredAt: Date
    public var recordedAt: Date
    public var sourceId: String
    public var sourceName: String
    public var deviceName: String
    public var sourceRecordId: String
    public var importMethod: ImportMethod
    public var confidence: Double
    public var isManual: Bool
    public var isVerified: Bool
    public var syncStatus: SyncStatus
    public var deletedAt: Date?
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        metricType: BodyMetricType,
        value: Double,
        unit: String? = nil,
        measuredAt: Date = Date(),
        recordedAt: Date = Date(),
        sourceId: String,
        sourceName: String,
        deviceName: String,
        sourceRecordId: String? = nil,
        importMethod: ImportMethod,
        confidence: Double = 1.0,
        isManual: Bool = false,
        isVerified: Bool = true,
        syncStatus: SyncStatus = .localOnly,
        deletedAt: Date? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.metricType = metricType
        self.value = value
        self.unit = unit ?? metricType.unit
        self.measuredAt = measuredAt
        self.recordedAt = recordedAt
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.deviceName = deviceName
        self.sourceRecordId = sourceRecordId ?? id
        self.importMethod = importMethod
        self.confidence = confidence
        self.isManual = isManual
        self.isVerified = isVerified
        self.syncStatus = syncStatus
        self.deletedAt = deletedAt
        self.notes = notes
    }
}

/// 数据来源详情（用于“我的 → 数据来源与权限”）
public struct DataSourceInfo: Identifiable, Codable, Equatable, Sendable {
    public var id: String { sourceId }
    public var sourceId: String
    public var sourceName: String
    public var deviceName: String
    public var iconName: String
    public var connectionState: DataSourceConnectionState
    public var supportedMetrics: [BodyMetricType]
    public var lastSyncAt: Date?
    public var readPermission: PlatformPermissionState
    public var writePermission: PlatformPermissionState
    public var recordCount: Int
    public var lastSyncMessage: String?

    public init(
        sourceId: String,
        sourceName: String,
        deviceName: String,
        iconName: String,
        connectionState: DataSourceConnectionState,
        supportedMetrics: [BodyMetricType],
        lastSyncAt: Date? = nil,
        readPermission: PlatformPermissionState = .localReady,
        writePermission: PlatformPermissionState = .unavailable,
        recordCount: Int = 0,
        lastSyncMessage: String? = nil
    ) {
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.deviceName = deviceName
        self.iconName = iconName
        self.connectionState = connectionState
        self.supportedMetrics = supportedMetrics
        self.lastSyncAt = lastSyncAt
        self.readPermission = readPermission
        self.writePermission = writePermission
        self.recordCount = recordCount
        self.lastSyncMessage = lastSyncMessage
    }
}

/// 单项指标独立的来源优先级配置
public struct MetricSourcePreference: Identifiable, Codable, Equatable, Sendable {
    public var id: String { "\(metricType.rawValue)_\(sourceId)" }
    public var metricType: BodyMetricType
    public var sourceId: String
    public var priorityOrder: Int
    public var isEnabled: Bool

    public init(
        metricType: BodyMetricType,
        sourceId: String,
        priorityOrder: Int,
        isEnabled: Bool = true
    ) {
        self.metricType = metricType
        self.sourceId = sourceId
        self.priorityOrder = priorityOrder
        self.isEnabled = isEnabled
    }
}

/// 数据同步历史记录（用于「数据来源与权限 → 数据同步历史」）
public struct SyncHistoryEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var sourceId: String
    public var sourceName: String
    public var syncedAt: Date
    public var state: DataSourceConnectionState
    public var readCount: Int
    public var insertedCount: Int
    public var message: String

    public init(
        id: String = UUID().uuidString,
        sourceId: String,
        sourceName: String,
        syncedAt: Date = Date(),
        state: DataSourceConnectionState,
        readCount: Int,
        insertedCount: Int,
        message: String
    ) {
        self.id = id
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.syncedAt = syncedAt
        self.state = state
        self.readCount = readCount
        self.insertedCount = insertedCount
        self.message = message
    }
}

/// 数据修改审计记录（保留原始来源，记录人工修正）
public struct DataEditAuditRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var sampleId: String
    public var metricType: BodyMetricType
    public var previousValue: Double
    public var newValue: Double
    public var originalSourceId: String
    public var editedAt: Date
    public var reason: String?

    public init(
        id: String = UUID().uuidString,
        sampleId: String,
        metricType: BodyMetricType,
        previousValue: Double,
        newValue: Double,
        originalSourceId: String,
        editedAt: Date = Date(),
        reason: String? = nil
    ) {
        self.id = id
        self.sampleId = sampleId
        self.metricType = metricType
        self.previousValue = previousValue
        self.newValue = newValue
        self.originalSourceId = originalSourceId
        self.editedAt = editedAt
        self.reason = reason
    }
}
