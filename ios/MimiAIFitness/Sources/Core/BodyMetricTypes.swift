import Foundation

/// 身体成分与健康指标分类
public enum MetricCategory: String, Codable, CaseIterable, Sendable {
    case basic = "基础指标"
    case fat = "脂肪指标"
    case muscle = "肌肉指标"
    case composition = "身体成分指标"
    case metabolism = "代谢及其他指标"
    case circumference = "围度指标"
    case activitySleep = "日常活动与睡眠"
}

/// 全部支持的身体与健康指标类型（含小米体脂秤全部 19 项独立指标）
public enum BodyMetricType: String, Codable, CaseIterable, Identifiable, Sendable {
    // 1. 基础指标 (3)
    case weight = "weight"
    case bodyScore = "body_score"
    case bmi = "bmi"

    // 2. 脂肪指标 (4)
    case bodyFatPercent = "body_fat_percent"
    case fatMass = "fat_mass"
    case visceralFatLevel = "visceral_fat_level"
    case waistHipRatio = "waist_hip_ratio"

    // 3. 肌肉指标 (3)
    case muscleMass = "muscle_mass"
    case musclePercent = "muscle_percent"
    case skeletalMuscleMass = "skeletal_muscle_mass"

    // 4. 身体成分指标 (6)
    case bodyWaterMass = "body_water_mass"
    case bodyWaterPercent = "body_water_percent"
    case proteinMass = "protein_mass"
    case proteinPercent = "protein_percent"
    case boneMass = "bone_mass"
    case boneMassPercent = "bone_mass_percent"

    // 5. 代谢及其他指标 (3)
    case bmr = "bmr"
    case bodyAge = "body_age"
    case leanBodyMass = "lean_body_mass"

    // 6. 围度指标
    case waistCircumference = "waist_circumference"
    case chestCircumference = "chest_circumference"
    case armCircumference = "arm_circumference"
    case forearmCircumference = "forearm_circumference"
    case hipCircumference = "hip_circumference"
    case thighCircumference = "thigh_circumference"
    case calfCircumference = "calf_circumference"

    // 7. 日常活动与睡眠
    case steps = "steps"
    case walkingDistance = "walking_distance"
    case activeEnergy = "active_energy"
    case basalEnergy = "basal_energy"
    case exerciseMinutes = "exercise_minutes"
    case heartRate = "heart_rate"
    case restingHeartRate = "resting_heart_rate"
    case sleepDurationMinutes = "sleep_duration_minutes"
    case height = "height"
    case hrv = "hrv"
    case bloodOxygen = "blood_oxygen"
    case bloodPressureSystolic = "blood_pressure_systolic"
    case bloodPressureDiastolic = "blood_pressure_diastolic"
    case bloodGlucose = "blood_glucose"
    case waterMl = "water_ml"

    public var id: String { rawValue }

    /// 小米体脂秤 19 项核心指标
    public static let xiaomi19Metrics: [BodyMetricType] = [
        .weight, .bodyScore, .bmi,
        .bodyFatPercent, .fatMass, .visceralFatLevel, .waistHipRatio,
        .muscleMass, .musclePercent, .skeletalMuscleMass,
        .bodyWaterMass, .bodyWaterPercent, .proteinMass, .proteinPercent, .boneMass, .boneMassPercent,
        .bmr, .bodyAge, .leanBodyMass
    ]

    public var displayName: String {
        switch self {
        case .weight: return "体重"
        case .bodyScore: return "身体得分"
        case .bmi: return "BMI"
        case .bodyFatPercent: return "体脂率"
        case .fatMass: return "脂肪量"
        case .visceralFatLevel: return "内脏脂肪等级"
        case .waistHipRatio: return "推测腰臀比"
        case .muscleMass: return "肌肉量"
        case .musclePercent: return "肌肉率"
        case .skeletalMuscleMass: return "骨骼肌量"
        case .bodyWaterMass: return "体水分量"
        case .bodyWaterPercent: return "身体水分率"
        case .proteinMass: return "蛋白质量"
        case .proteinPercent: return "蛋白质率"
        case .boneMass: return "骨盐量"
        case .boneMassPercent: return "骨盐率"
        case .bmr: return "基础代谢率"
        case .bodyAge: return "身体年龄"
        case .leanBodyMass: return "去脂体重"
        case .waistCircumference: return "腰围"
        case .chestCircumference: return "胸围"
        case .armCircumference: return "臂围"
        case .forearmCircumference: return "前臂围"
        case .hipCircumference: return "臀围"
        case .thighCircumference: return "大腿围"
        case .calfCircumference: return "小腿围"
        case .steps: return "步数"
        case .walkingDistance: return "步行与跑步距离"
        case .activeEnergy: return "活动能量"
        case .basalEnergy: return "静息能量"
        case .exerciseMinutes: return "锻炼时长"
        case .heartRate: return "心率"
        case .restingHeartRate: return "静息心率"
        case .sleepDurationMinutes: return "睡眠时长"
        case .height: return "身高"
        case .hrv: return "心率变异性 (HRV)"
        case .bloodOxygen: return "血氧饱和度"
        case .bloodPressureSystolic: return "收缩压"
        case .bloodPressureDiastolic: return "舒张压"
        case .bloodGlucose: return "血糖"
        case .waterMl: return "饮水量"
        }
    }

    public var unit: String {
        switch self {
        case .weight, .fatMass, .muscleMass, .skeletalMuscleMass,
             .bodyWaterMass, .proteinMass, .boneMass, .leanBodyMass:
            return "kg"
        case .bodyFatPercent, .musclePercent, .bodyWaterPercent,
             .proteinPercent, .boneMassPercent:
            return "%"
        case .bodyScore: return "分"
        case .bmi: return ""
        case .visceralFatLevel: return "级"
        case .waistHipRatio: return ""
        case .bmr: return "kcal"
        case .bodyAge: return "岁"
        case .waistCircumference, .chestCircumference, .armCircumference,
             .forearmCircumference, .hipCircumference, .thighCircumference, .calfCircumference:
            return "cm"
        case .steps: return "步"
        case .walkingDistance: return "km"
        case .activeEnergy, .basalEnergy: return "kcal"
        case .exerciseMinutes, .sleepDurationMinutes: return "分钟"
        case .heartRate, .restingHeartRate: return "bpm"
        case .height: return "cm"
        case .hrv: return "ms"
        case .bloodOxygen: return "%"
        case .bloodPressureSystolic, .bloodPressureDiastolic: return "mmHg"
        case .bloodGlucose: return "mmol/L"
        case .waterMl: return "ml"
        }
    }

    public var category: MetricCategory {
        switch self {
        case .weight, .bodyScore, .bmi:
            return .basic
        case .bodyFatPercent, .fatMass, .visceralFatLevel, .waistHipRatio:
            return .fat
        case .muscleMass, .musclePercent, .skeletalMuscleMass:
            return .muscle
        case .bodyWaterMass, .bodyWaterPercent, .proteinMass, .proteinPercent, .boneMass, .boneMassPercent:
            return .composition
        case .bmr, .bodyAge, .leanBodyMass:
            return .metabolism
        case .waistCircumference, .chestCircumference, .armCircumference,
             .forearmCircumference, .hipCircumference, .thighCircumference, .calfCircumference:
            return .circumference
        case .steps, .walkingDistance, .activeEnergy, .basalEnergy, .exerciseMinutes, .heartRate, .restingHeartRate, .sleepDurationMinutes, .height, .hrv, .bloodOxygen, .bloodPressureSystolic, .bloodPressureDiastolic, .bloodGlucose, .waterMl:
            return .activitySleep
        }
    }

    /// 是否为体脂秤生物电阻抗估算值（非医学直接测量）
    public var isBioImpedanceEstimate: Bool {
        switch self {
        case .bodyScore, .bodyFatPercent, .fatMass, .visceralFatLevel, .waistHipRatio,
             .muscleMass, .musclePercent, .skeletalMuscleMass, .bodyWaterMass, .bodyWaterPercent,
             .proteinMass, .proteinPercent, .boneMass, .boneMassPercent, .bmr, .bodyAge, .leanBodyMass:
            return true
        default:
            return false
        }
    }

    public var decimalPlaces: Int {
        switch self {
        case .bodyScore, .visceralFatLevel, .bmr, .bodyAge, .steps, .exerciseMinutes, .heartRate, .restingHeartRate, .activeEnergy, .basalEnergy, .hrv, .bloodPressureSystolic, .bloodPressureDiastolic, .waterMl:
            return 0
        case .waistHipRatio, .walkingDistance:
            return 2
        default:
            return 1
        }
    }

    public func formatted(_ value: Double) -> String {
        let formattedNumber = String(format: "%.\(decimalPlaces)f", value)
        return unit.isEmpty ? formattedNumber : "\(formattedNumber) \(unit)"
    }
}

/// 小米体脂秤 19 项独立字段完整记录（严禁拼接为单段文本）
public struct BodyCompositionRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var measuredAt: Date
    public var recordedAt: Date

    // 1. 基础指标 (3)
    public var weightKg: Double?
    public var bodyScore: Double?
    public var bmi: Double?

    // 2. 脂肪指标 (4)
    public var bodyFatPercent: Double?
    public var fatMassKg: Double?
    public var visceralFatLevel: Double?
    public var waistHipRatio: Double?

    // 3. 肌肉指标 (3)
    public var muscleMassKg: Double?
    public var musclePercent: Double?
    public var skeletalMuscleMassKg: Double?

    // 4. 身体成分指标 (6)
    public var bodyWaterKg: Double?
    public var bodyWaterPercent: Double?
    public var proteinKg: Double?
    public var proteinPercent: Double?
    public var boneMassKg: Double?
    public var boneMassPercent: Double?

    // 5. 代谢及其他指标 (3)
    public var bmrKcal: Double?
    public var bodyAge: Double?
    public var leanBodyMassKg: Double?

    // 设备建议与来源元数据
    public var standardWeightKg: Double?
    public var weightControlAdvice: String?
    public var fatControlAdvice: String?
    public var muscleControlAdvice: String?
    public var bodyType: String?
    public var deviceName: String
    public var sourceId: String
    public var sourceName: String
    public var importMethod: ImportMethod
    public var confidence: Double
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        measuredAt: Date = Date(),
        recordedAt: Date = Date(),
        weightKg: Double? = nil,
        bodyScore: Double? = nil,
        bmi: Double? = nil,
        bodyFatPercent: Double? = nil,
        fatMassKg: Double? = nil,
        visceralFatLevel: Double? = nil,
        waistHipRatio: Double? = nil,
        muscleMassKg: Double? = nil,
        musclePercent: Double? = nil,
        skeletalMuscleMassKg: Double? = nil,
        bodyWaterKg: Double? = nil,
        bodyWaterPercent: Double? = nil,
        proteinKg: Double? = nil,
        proteinPercent: Double? = nil,
        boneMassKg: Double? = nil,
        boneMassPercent: Double? = nil,
        bmrKcal: Double? = nil,
        bodyAge: Double? = nil,
        leanBodyMassKg: Double? = nil,
        standardWeightKg: Double? = nil,
        weightControlAdvice: String? = nil,
        fatControlAdvice: String? = nil,
        muscleControlAdvice: String? = nil,
        bodyType: String? = nil,
        deviceName: String = "小米体脂秤",
        sourceId: String = DataSourceID.xiaomiScale.rawValue,
        sourceName: String = "小米体脂秤",
        importMethod: ImportMethod = .manual,
        confidence: Double = 1.0,
        notes: String? = nil
    ) {
        self.id = id
        self.measuredAt = measuredAt
        self.recordedAt = recordedAt
        self.weightKg = weightKg
        self.bodyScore = bodyScore
        self.bmi = bmi
        self.bodyFatPercent = bodyFatPercent
        self.fatMassKg = fatMassKg
        self.visceralFatLevel = visceralFatLevel
        self.waistHipRatio = waistHipRatio
        self.muscleMassKg = muscleMassKg
        self.musclePercent = musclePercent
        self.skeletalMuscleMassKg = skeletalMuscleMassKg
        self.bodyWaterKg = bodyWaterKg
        self.bodyWaterPercent = bodyWaterPercent
        self.proteinKg = proteinKg
        self.proteinPercent = proteinPercent
        self.boneMassKg = boneMassKg
        self.boneMassPercent = boneMassPercent
        self.bmrKcal = bmrKcal
        self.bodyAge = bodyAge
        self.leanBodyMassKg = leanBodyMassKg
        self.standardWeightKg = standardWeightKg
        self.weightControlAdvice = weightControlAdvice
        self.fatControlAdvice = fatControlAdvice
        self.muscleControlAdvice = muscleControlAdvice
        self.bodyType = bodyType
        self.deviceName = deviceName
        self.sourceId = sourceId
        self.sourceName = sourceName
        self.importMethod = importMethod
        self.confidence = confidence
        self.notes = notes
    }

    /// 读取指定指标的独立数值
    public func value(for metric: BodyMetricType) -> Double? {
        switch metric {
        case .weight: return weightKg
        case .bodyScore: return bodyScore
        case .bmi: return bmi
        case .bodyFatPercent: return bodyFatPercent
        case .fatMass: return fatMassKg
        case .visceralFatLevel: return visceralFatLevel
        case .waistHipRatio: return waistHipRatio
        case .muscleMass: return muscleMassKg
        case .musclePercent: return musclePercent
        case .skeletalMuscleMass: return skeletalMuscleMassKg
        case .bodyWaterMass: return bodyWaterKg
        case .bodyWaterPercent: return bodyWaterPercent
        case .proteinMass: return proteinKg
        case .proteinPercent: return proteinPercent
        case .boneMass: return boneMassKg
        case .boneMassPercent: return boneMassPercent
        case .bmr: return bmrKcal
        case .bodyAge: return bodyAge
        case .leanBodyMass: return leanBodyMassKg
        default: return nil
        }
    }

    /// 更新指定指标的独立数值
    public mutating func setValue(_ value: Double?, for metric: BodyMetricType) {
        switch metric {
        case .weight: weightKg = value
        case .bodyScore: bodyScore = value
        case .bmi: bmi = value
        case .bodyFatPercent: bodyFatPercent = value
        case .fatMass: fatMassKg = value
        case .visceralFatLevel: visceralFatLevel = value
        case .waistHipRatio: waistHipRatio = value
        case .muscleMass: muscleMassKg = value
        case .musclePercent: musclePercent = value
        case .skeletalMuscleMass: skeletalMuscleMassKg = value
        case .bodyWaterMass: bodyWaterKg = value
        case .bodyWaterPercent: bodyWaterPercent = value
        case .proteinMass: proteinKg = value
        case .proteinPercent: proteinPercent = value
        case .boneMass: boneMassKg = value
        case .boneMassPercent: boneMassPercent = value
        case .bmr: bmrKcal = value
        case .bodyAge: bodyAge = value
        case .leanBodyMass: leanBodyMassKg = value
        default: break
        }
    }

    /// 转换为带完整来源溯源的 MetricSample 数组（仅转换非空字段）
    public func toMetricSamples(sourceRecordPrefix: String? = nil) -> [MetricSample] {
        let prefix = sourceRecordPrefix ?? id
        var samples: [MetricSample] = []
        for metric in BodyMetricType.xiaomi19Metrics {
            if let val = value(for: metric) {
                samples.append(
                    MetricSample(
                        id: "\(prefix)_\(metric.rawValue)",
                        metricType: metric,
                        value: val,
                        unit: metric.unit,
                        measuredAt: measuredAt,
                        recordedAt: recordedAt,
                        sourceId: sourceId,
                        sourceName: sourceName,
                        deviceName: deviceName,
                        sourceRecordId: "\(prefix)_\(metric.rawValue)",
                        importMethod: importMethod,
                        confidence: confidence,
                        isManual: importMethod == .manual,
                        isVerified: importMethod != .ocr && importMethod != .aiEstimate,
                        syncStatus: .synced,
                        notes: notes
                    )
                )
            }
        }
        return samples
    }
}
