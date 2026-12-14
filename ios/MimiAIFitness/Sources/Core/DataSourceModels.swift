import Foundation

public enum DataSourceCategory: String, CaseIterable, Identifiable, Sendable {
    case appleEcosystem = "Apple 生态"
    case xiaomiEcosystem = "小米生态"
    case otherSmartDevices = "其他智能设备"
    case manualAndLocal = "手动及本地来源"

    public var id: String { rawValue }
}

/// 系统支持的数据来源标识（注意：DeepSeek AI 为分析服务，严禁作为原始健康数据来源）
public enum DataSourceID: String, Codable, CaseIterable, Identifiable, Sendable {
    case appleHealth = "apple_health"
    case appleWatch = "apple_watch"
    case miHome = "mi_home"
    case xiaomiHealth = "xiaomi_health"
    case xiaomiScale = "xiaomi_scale"
    case huaweiHealth = "huawei_health"
    case garmin = "garmin"
    case fitbit = "fitbit"
    case otherSmartScale = "other_smart_scale"
    case otherWearables = "other_wearables"
    case manualEntry = "manual_entry"
    case visionOCR = "vision_ocr"
    case fileImport = "file_import"
    case appInternal = "app_internal"
    // 历史兼容枚举
    case iPhone = "iphone"
    case otherDevice = "other_device"
    case otherFitnessApp = "other_fitness_app"

    public var id: String { rawValue }

    /// 数据来源中心展示的全部 14 个分类来源
    public static let activeCenterSources: [DataSourceID] = [
        .appleHealth, .appleWatch,
        .miHome, .xiaomiHealth, .xiaomiScale,
        .huaweiHealth, .garmin, .fitbit, .otherSmartScale, .otherWearables,
        .manualEntry, .visionOCR, .fileImport, .appInternal
    ]

    /// 指标级来源优先级可选项
    public static let activePrioritySources: [DataSourceID] = activeCenterSources

    public var category: DataSourceCategory {
        switch self {
        case .appleHealth, .appleWatch, .iPhone:
            return .appleEcosystem
        case .miHome, .xiaomiHealth, .xiaomiScale:
            return .xiaomiEcosystem
        case .huaweiHealth, .garmin, .fitbit, .otherSmartScale, .otherWearables, .otherDevice, .otherFitnessApp:
            return .otherSmartDevices
        case .manualEntry, .visionOCR, .fileImport, .appInternal:
            return .manualAndLocal
        }
    }

    public var isLocalSource: Bool {
        switch self {
        case .manualEntry, .visionOCR, .fileImport, .appInternal:
            return true
        default:
            return false
        }
    }

    public var displayName: String {
        switch self {
        case .appleHealth: return "Apple 健康"
        case .appleWatch: return "Apple Watch"
        case .miHome: return "米家（Mi Home）"
        case .xiaomiHealth: return "小米运动健康"
        case .xiaomiScale: return "小米体脂秤"
        case .huaweiHealth: return "华为运动健康"
        case .garmin: return "Garmin"
        case .fitbit: return "Fitbit"
        case .otherSmartScale: return "其他智能体脂秤"
        case .otherWearables: return "其他运动手环和智能手表"
        case .manualEntry: return "手动录入"
        case .visionOCR: return "图片 OCR"
        case .fileImport: return "文件导入"
        case .appInternal: return "App 内部数据"
        case .iPhone: return "iPhone (历史)"
        case .otherDevice: return "其他健康设备 (历史)"
        case .otherFitnessApp: return "其他健身 App (历史)"
        }
    }

    public var systemIconName: String {
        switch self {
        case .appleHealth: return "heart.text.square.fill"
        case .appleWatch: return "applewatch"
        case .miHome: return "house.circle.fill"
        case .xiaomiHealth: return "figure.run.circle.fill"
        case .xiaomiScale: return "scalemass.fill"
        case .huaweiHealth: return "heart.circle.fill"
        case .garmin: return "applewatch.radiowaves.left.and.right"
        case .fitbit: return "waveform.path.ecg.rectangle.fill"
        case .otherSmartScale: return "scalemass"
        case .otherWearables: return "sensor.tag.radiowaves.forward.fill"
        case .manualEntry: return "square.and.pencil"
        case .visionOCR: return "doc.text.viewfinder"
        case .fileImport: return "doc.badge.plus"
        case .appInternal: return "app.badge.checkmark.fill"
        case .iPhone: return "iphone"
        case .otherDevice: return "sensor.tag.radiowaves.forward.fill"
        case .otherFitnessApp: return "figure.run.square.stack.fill"
        }
    }

    public var defaultPriorityOrder: Int {
        switch self {
        case .xiaomiScale: return 0
        case .miHome: return 1
        case .appleWatch: return 2
        case .appleHealth: return 3
        case .visionOCR: return 4
        case .manualEntry: return 5
        case .fileImport: return 6
        case .appInternal: return 7
        case .xiaomiHealth: return 8
        case .huaweiHealth: return 9
        case .garmin: return 10
        case .fitbit: return 11
        case .otherSmartScale: return 12
        case .otherWearables: return 13
        case .iPhone: return 14
        case .otherDevice: return 15
        case .otherFitnessApp: return 16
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
    case manualOnly = "manual_only"
    case indirectOnly = "indirect_only"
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
        case .manualOnly: return "仅支持手动导入"
        case .indirectOnly: return "仅支持间接同步"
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
