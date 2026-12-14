import Foundation

// MARK: - 私密档案配置与统计

public struct PrivateProfile: Codable, Equatable, Sendable {
    public var isPasswordEnabled: Bool
    public var isFaceIDEnabled: Bool
    public var autoLockSeconds: Int
    public var photoReminderDays: Int
    public var photoReminderEnabled: Bool
    public var updatedAt: Date

    public init(
        isPasswordEnabled: Bool = false,
        isFaceIDEnabled: Bool = true,
        autoLockSeconds: Int = 60,
        photoReminderDays: Int = 30,
        photoReminderEnabled: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.isPasswordEnabled = isPasswordEnabled
        self.isFaceIDEnabled = isFaceIDEnabled
        self.autoLockSeconds = autoLockSeconds
        self.photoReminderDays = photoReminderDays
        self.photoReminderEnabled = photoReminderEnabled
        self.updatedAt = updatedAt
    }
}

// MARK: - 1. 阴茎尺寸记录 (PrivateMeasurement)

public enum MeasurementState: String, Codable, CaseIterable, Identifiable, Sendable {
    case flaccid = "疲软"
    case semiErect = "半勃起"
    case fullyErect = "充分勃起"
    case morning = "晨间自然"

    public var id: String { rawValue }
}

public enum MeasurementMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case rulerBonePressed = "硬尺抵骨测量(BPEL)"
    case rulerNonPressed = "硬尺非抵骨(NBPEL)"
    case softTape = "软尺测量"
    case other = "其他"

    public var id: String { rawValue }
}

public struct PrivateMeasurement: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var measuredAt: Date
    public var flaccidLengthCm: Double?
    public var flaccidGirthCm: Double?
    public var erectLengthCm: Double?
    public var erectGirthCm: Double?
    public var hardnessGrade: Int? // 1~4级
    public var state: MeasurementState
    public var method: MeasurementMethod
    public var environment: String?
    public var note: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: String = UUID().uuidString,
        measuredAt: Date = Date(),
        flaccidLengthCm: Double? = nil,
        flaccidGirthCm: Double? = nil,
        erectLengthCm: Double? = nil,
        erectGirthCm: Double? = nil,
        hardnessGrade: Int? = nil,
        state: MeasurementState = .fullyErect,
        method: MeasurementMethod = .rulerBonePressed,
        environment: String? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.measuredAt = measuredAt
        self.flaccidLengthCm = flaccidLengthCm
        self.flaccidGirthCm = flaccidGirthCm
        self.erectLengthCm = erectLengthCm
        self.erectGirthCm = erectGirthCm
        self.hardnessGrade = hardnessGrade
        self.state = state
        self.method = method
        self.environment = environment
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 2. 私密照片档案 (PrivatePhoto)

public enum PrivatePhotoAngle: String, Codable, CaseIterable, Identifiable, Sendable {
    case front = "正面"
    case side = "侧面"
    case custom = "自定义角度"

    public var id: String { rawValue }
}

public struct PrivatePhoto: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var takenAt: Date
    public var angle: PrivatePhotoAngle
    public var customAngleName: String?
    public var encryptedFilename: String
    public var note: String?
    public var createdAt: Date
    public var deletedAt: Date?

    public var displayAngle: String {
        if angle == .custom, let custom = customAngleName, !custom.isEmpty {
            return custom
        }
        return angle.rawValue
    }

    public init(
        id: String = UUID().uuidString,
        takenAt: Date = Date(),
        angle: PrivatePhotoAngle = .front,
        customAngleName: String? = nil,
        encryptedFilename: String,
        note: String? = nil,
        createdAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.takenAt = takenAt
        self.angle = angle
        self.customAngleName = customAngleName
        self.encryptedFilename = encryptedFilename
        self.note = note
        self.createdAt = createdAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 3. 勃起与性健康记录 (PrivateHealthLog)

public enum MorningErectionStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case yes = "有"
    case no = "无"
    case uncertain = "不确定"

    public var id: String { rawValue }
}

public struct PrivateHealthLog: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var logDate: Date
    public var morningErection: MorningErectionStatus
    public var morningHardnessGrade: Int? // 1~4
    public var morningDurationMinutes: Int?
    public var erectionHardnessGrade: Int? // 1~4
    public var erectionMaintenanceScore: Int? // 1~5
    public var libidoScore: Int? // 1~5
    public var satisfactionScore: Int? // 1~5
    public var hasErectionDifficulty: Bool
    public var hasMaintenanceDifficulty: Bool
    public var ejaculationConcern: String?
    public var medicationsOrSupplements: String?
    public var sleepQualityNote: String?
    public var note: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: String = UUID().uuidString,
        logDate: Date = Date(),
        morningErection: MorningErectionStatus = .uncertain,
        morningHardnessGrade: Int? = nil,
        morningDurationMinutes: Int? = nil,
        erectionHardnessGrade: Int? = nil,
        erectionMaintenanceScore: Int? = nil,
        libidoScore: Int? = nil,
        satisfactionScore: Int? = nil,
        hasErectionDifficulty: Bool = false,
        hasMaintenanceDifficulty: Bool = false,
        ejaculationConcern: String? = nil,
        medicationsOrSupplements: String? = nil,
        sleepQualityNote: String? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.logDate = logDate
        self.morningErection = morningErection
        self.morningHardnessGrade = morningHardnessGrade
        self.morningDurationMinutes = morningDurationMinutes
        self.erectionHardnessGrade = erectionHardnessGrade
        self.erectionMaintenanceScore = erectionMaintenanceScore
        self.libidoScore = libidoScore
        self.satisfactionScore = satisfactionScore
        self.hasErectionDifficulty = hasErectionDifficulty
        self.hasMaintenanceDifficulty = hasMaintenanceDifficulty
        self.ejaculationConcern = ejaculationConcern
        self.medicationsOrSupplements = medicationsOrSupplements
        self.sleepQualityNote = sleepQualityNote
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 4. 睾丸及生殖健康观察 (PrivateTesticularObservation)

public struct PrivateTesticularObservation: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var discoveredAt: Date
    public var leftObservation: String?
    public var rightObservation: String?
    public var hasPain: Bool
    public var isSevereSuddenPain: Bool
    public var hasSwelling: Bool
    public var hasHeaviness: Bool
    public var hasAbnormalLumpOrChange: Bool
    public var skinAppearanceNote: String?
    public var doctorVisitDate: Date?
    public var examResult: String?
    public var doctorAdvice: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    /// 突发剧烈疼痛或明显肿胀必须立即提示就医
    public var requiresImmediateMedicalAttention: Bool {
        isSevereSuddenPain || hasSwelling
    }

    public init(
        id: String = UUID().uuidString,
        discoveredAt: Date = Date(),
        leftObservation: String? = nil,
        rightObservation: String? = nil,
        hasPain: Bool = false,
        isSevereSuddenPain: Bool = false,
        hasSwelling: Bool = false,
        hasHeaviness: Bool = false,
        hasAbnormalLumpOrChange: Bool = false,
        skinAppearanceNote: String? = nil,
        doctorVisitDate: Date? = nil,
        examResult: String? = nil,
        doctorAdvice: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.discoveredAt = discoveredAt
        self.leftObservation = leftObservation
        self.rightObservation = rightObservation
        self.hasPain = hasPain
        self.isSevereSuddenPain = isSevereSuddenPain
        self.hasSwelling = hasSwelling
        self.hasHeaviness = hasHeaviness
        self.hasAbnormalLumpOrChange = hasAbnormalLumpOrChange
        self.skinAppearanceNote = skinAppearanceNote
        self.doctorVisitDate = doctorVisitDate
        self.examResult = examResult
        self.doctorAdvice = doctorAdvice
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 5. 手淫记录（与性生活彻底分离的独立模型）

public enum OptionalTriState: String, Codable, CaseIterable, Identifiable, Sendable {
    case unspecified = "不记录"
    case yes = "是"
    case no = "否"

    public var id: String { rawValue }
}

public struct PrivateMasturbationLog: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var eventDate: Date
    public var ejaculationStatus: OptionalTriState
    public var durationMinutes: Int?
    public var accessoryUsage: OptionalTriState
    public var subjectiveFeeling: String?
    public var sleepImpact: OptionalTriState
    public var nextDayImpact: String?
    public var note: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: String = UUID().uuidString,
        eventDate: Date = Date(),
        ejaculationStatus: OptionalTriState = .yes,
        durationMinutes: Int? = nil,
        accessoryUsage: OptionalTriState = .unspecified,
        subjectiveFeeling: String? = nil,
        sleepImpact: OptionalTriState = .unspecified,
        nextDayImpact: String? = nil,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.eventDate = eventDate
        self.ejaculationStatus = ejaculationStatus
        self.durationMinutes = durationMinutes
        self.accessoryUsage = accessoryUsage
        self.subjectiveFeeling = subjectiveFeeling
        self.sleepImpact = sleepImpact
        self.nextDayImpact = nextDayImpact
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 6. 性生活记录（与手淫彻底分离的独立模型）

public struct PrivateSexualActivityLog: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var eventDate: Date
    public var condomUsage: OptionalTriState
    public var ejaculationStatus: OptionalTriState
    public var durationMinutes: Int?
    public var satisfaction: Int? // 1~5
    public var physicalFeeling: String?
    public var sleepImpact: OptionalTriState
    public var note: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: String = UUID().uuidString,
        eventDate: Date = Date(),
        condomUsage: OptionalTriState = .unspecified,
        ejaculationStatus: OptionalTriState = .unspecified,
        durationMinutes: Int? = nil,
        satisfaction: Int? = nil,
        physicalFeeling: String? = nil,
        sleepImpact: OptionalTriState = .unspecified,
        note: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.eventDate = eventDate
        self.condomUsage = condomUsage
        self.ejaculationStatus = ejaculationStatus
        self.durationMinutes = durationMinutes
        self.satisfaction = satisfaction
        self.physicalFeeling = physicalFeeling
        self.sleepImpact = sleepImpact
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

// MARK: - 7. 私密提醒与 AI 报告

public enum PrivateReminderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case photo = "私密照片定期拍摄"
    case measurement = "身体尺寸测量"
    case healthObservation = "健康观察记录"

    public var id: String { rawValue }
}

public struct PrivateReminder: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var kind: PrivateReminderKind
    public var intervalDays: Int
    public var isEnabled: Bool
    public var hour: Int
    public var minute: Int
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        kind: PrivateReminderKind,
        intervalDays: Int = 30,
        isEnabled: Bool = true,
        hour: Int = 21,
        minute: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.intervalDays = intervalDays
        self.isEnabled = isEnabled
        self.hour = hour
        self.minute = minute
        self.updatedAt = updatedAt
    }
}

public enum PrivateAIAnalysisMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case measurementTrend = "阴茎尺寸趋势分析"
    case photoComparisonAssist = "私密照片对比辅助"
    case erectionTrend = "勃起与晨勃趋势分析"
    case sleepCorrelation = "睡眠与性健康关联"
    case masturbationOnly = "手淫行为独立分析"
    case sexualActivityOnly = "性生活记录独立分析"
    case comprehensiveAuthorized = "综合私密健康分析（需授权）"
    case customQuestion = "自定义问题分析"

    public var id: String { rawValue }
}

public struct PrivateHealthReport: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var mode: PrivateAIAnalysisMode
    public var userPrompt: String
    public var dataScopeSummary: String
    public var reportContent: String
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        mode: PrivateAIAnalysisMode,
        userPrompt: String,
        dataScopeSummary: String,
        reportContent: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.mode = mode
        self.userPrompt = userPrompt
        self.dataScopeSummary = dataScopeSummary
        self.reportContent = reportContent
        self.createdAt = createdAt
    }
}
