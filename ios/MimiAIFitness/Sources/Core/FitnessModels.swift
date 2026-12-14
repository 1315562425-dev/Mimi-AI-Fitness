import Foundation

// MARK: - 用户档案与健康安全限制

public enum BiologicalGender: String, Codable, CaseIterable, Sendable {
    case male = "男"
    case female = "女"
    case other = "其他"
}

public struct UserProfile: Codable, Equatable, Sendable {
    public var name: String
    public var gender: BiologicalGender
    public var age: Int
    public var heightCm: Double
    public var updatedAt: Date

    public init(
        name: String = "健身用户",
        gender: BiologicalGender = .male,
        age: Int = 28,
        heightCm: Double = 175.0,
        updatedAt: Date = Date()
    ) {
        self.name = name
        self.gender = gender
        self.age = age
        self.heightCm = heightCm
        self.updatedAt = updatedAt
    }
}

public struct HealthSafetyProfile: Codable, Equatable, Sendable {
    public var hasHeartRateAbnormality: Bool
    public var hasSleepApnea: Bool
    public var hasBloodSugarAbnormality: Bool
    public var hasKidneyIssue: Bool
    public var hasJointOrSpineInjury: Bool
    public var dietaryRestrictions: String
    public var medicalNotes: String
    public var updatedAt: Date

    public init(
        hasHeartRateAbnormality: Bool = false,
        hasSleepApnea: Bool = false,
        hasBloodSugarAbnormality: Bool = false,
        hasKidneyIssue: Bool = false,
        hasJointOrSpineInjury: Bool = false,
        dietaryRestrictions: String = "",
        medicalNotes: String = "",
        updatedAt: Date = Date()
    ) {
        self.hasHeartRateAbnormality = hasHeartRateAbnormality
        self.hasSleepApnea = hasSleepApnea
        self.hasBloodSugarAbnormality = hasBloodSugarAbnormality
        self.hasKidneyIssue = hasKidneyIssue
        self.hasJointOrSpineInjury = hasJointOrSpineInjury
        self.dietaryRestrictions = dietaryRestrictions
        self.medicalNotes = medicalNotes
        self.updatedAt = updatedAt
    }

    public var activeRiskSummary: [String] {
        var list: [String] = []
        if hasHeartRateAbnormality { list.append("心率异常") }
        if hasSleepApnea { list.append("睡眠呼吸问题") }
        if hasBloodSugarAbnormality { list.append("血糖异常") }
        if hasKidneyIssue { list.append("肾脏相关问题") }
        if hasJointOrSpineInjury { list.append("关节或脊柱损伤") }
        if !medicalNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            list.append(medicalNotes)
        }
        return list
    }
}

// MARK: - 自定义围度记录

public struct CustomCircumferenceRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var partName: String
    public var valueCm: Double
    public var measuredAt: Date
    public var sourceId: String
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        partName: String,
        valueCm: Double,
        measuredAt: Date = Date(),
        sourceId: String = DataSourceID.manualEntry.rawValue,
        notes: String? = nil
    ) {
        self.id = id
        self.partName = partName
        self.valueCm = valueCm
        self.measuredAt = measuredAt
        self.sourceId = sourceId
        self.notes = notes
    }
}

// MARK: - 动作教学库与训练计划

public enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest = "胸"
    case back = "背"
    case shoulders = "肩"
    case biceps = "二头肌"
    case triceps = "三头肌"
    case forearms = "前臂"
    case legs = "腿"
    case glutes = "臀"
    case abs = "腹部"

    public var id: String { rawValue }
}

public enum EquipmentType: String, Codable, CaseIterable, Identifiable, Sendable {
    case dumbbell = "哑铃"
    case barbell = "杠铃"
    case bodyweight = "徒手"
    case machine = "健身器械"
    case cable = "龙门架/绳索"

    public var id: String { rawValue }
}

public struct ExerciseDefinition: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var primaryMuscle: MuscleGroup
    public var secondaryMuscles: [MuscleGroup]
    public var equipment: EquipmentType
    public var instructions: String
    public var commonMistakes: String
    public var alternativeNames: [String]
    public var imageSymbol: String
    public var videoReferenceURL: String?
    public var isFavorite: Bool
    public var isCustom: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        primaryMuscle: MuscleGroup,
        secondaryMuscles: [MuscleGroup] = [],
        equipment: EquipmentType,
        instructions: String,
        commonMistakes: String,
        alternativeNames: [String] = [],
        imageSymbol: String = "figure.strengthtraining.traditional",
        videoReferenceURL: String? = nil,
        isFavorite: Bool = false,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.primaryMuscle = primaryMuscle
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.instructions = instructions
        self.commonMistakes = commonMistakes
        self.alternativeNames = alternativeNames
        self.imageSymbol = imageSymbol
        self.videoReferenceURL = videoReferenceURL
        self.isFavorite = isFavorite
        self.isCustom = isCustom
    }
}

public enum WorkoutPlanStyle: String, Codable, CaseIterable, Sendable {
    case recomp = "增肌减脂"
    case abSplit = "AB 训练"
    case upperLower = "上下肢训练"
    case fullBody = "全身训练"
    case custom = "自定义计划"
}

public struct PlannedExerciseItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var exerciseId: String
    public var exerciseName: String
    public var muscleGroup: MuscleGroup
    public var equipment: EquipmentType
    public var targetSets: Int
    public var targetReps: Int
    public var targetWeightKg: Double
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        exerciseId: String,
        exerciseName: String,
        muscleGroup: MuscleGroup,
        equipment: EquipmentType,
        targetSets: Int = 4,
        targetReps: Int = 10,
        targetWeightKg: Double = 20,
        notes: String? = nil
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.muscleGroup = muscleGroup
        self.equipment = equipment
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.targetWeightKg = targetWeightKg
        self.notes = notes
    }
}

public struct WorkoutDaySchedule: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var dayIndex: Int
    public var title: String
    public var isRestDay: Bool
    public var exercises: [PlannedExerciseItem]

    public init(
        id: String = UUID().uuidString,
        dayIndex: Int,
        title: String,
        isRestDay: Bool = false,
        exercises: [PlannedExerciseItem] = []
    ) {
        self.id = id
        self.dayIndex = dayIndex
        self.title = title
        self.isRestDay = isRestDay
        self.exercises = exercises
    }
}

public struct WorkoutPlan: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var style: WorkoutPlanStyle
    public var cycleDays: Int
    public var reminderEnabled: Bool
    public var reminderHour: Int
    public var reminderMinute: Int
    public var isActive: Bool
    public var days: [WorkoutDaySchedule]
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        name: String,
        style: WorkoutPlanStyle,
        cycleDays: Int = 7,
        reminderEnabled: Bool = false,
        reminderHour: Int = 19,
        reminderMinute: Int = 0,
        isActive: Bool = true,
        days: [WorkoutDaySchedule] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.style = style
        self.cycleDays = cycleDays
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.isActive = isActive
        self.days = days
        self.createdAt = createdAt
    }
}

public struct WorkoutSetLog: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var sessionId: String
    public var exerciseId: String
    public var exerciseName: String
    public var muscleGroup: MuscleGroup
    public var setNumber: Int
    public var weightKg: Double
    public var reps: Int
    public var rpe: Double
    public var feeling: String
    public var notes: String?
    public var loggedAt: Date

    public var volumeKg: Double { weightKg * Double(reps) }

    public init(
        id: String = UUID().uuidString,
        sessionId: String,
        exerciseId: String,
        exerciseName: String,
        muscleGroup: MuscleGroup,
        setNumber: Int,
        weightKg: Double,
        reps: Int,
        rpe: Double = 7.5,
        feeling: String = "良好",
        notes: String? = nil,
        loggedAt: Date = Date()
    ) {
        self.id = id
        self.sessionId = sessionId
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.muscleGroup = muscleGroup
        self.setNumber = setNumber
        self.weightKg = weightKg
        self.reps = reps
        self.rpe = rpe
        self.feeling = feeling
        self.notes = notes
        self.loggedAt = loggedAt
    }
}

public struct WorkoutSession: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var planId: String?
    public var title: String
    public var startedAt: Date
    public var endedAt: Date?
    public var isCompleted: Bool
    public var sets: [WorkoutSetLog]
    public var summaryNotes: String?
    public var sourceId: String

    public var totalVolumeKg: Double {
        sets.reduce(0) { $0 + $1.volumeKg }
    }

    public var durationMinutes: Int {
        let end = endedAt ?? Date()
        return max(1, Int(end.timeIntervalSince(startedAt) / 60))
    }

    public init(
        id: String = UUID().uuidString,
        planId: String? = nil,
        title: String,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        isCompleted: Bool = false,
        sets: [WorkoutSetLog] = [],
        summaryNotes: String? = nil,
        sourceId: String = DataSourceID.manualEntry.rawValue
    ) {
        self.id = id
        self.planId = planId
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.isCompleted = isCompleted
        self.sets = sets
        self.summaryNotes = summaryNotes
        self.sourceId = sourceId
    }
}

// MARK: - 饮食与营养

public enum MealCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast = "早餐"
    case lunch = "午餐"
    case dinner = "晚餐"
    case snack = "加餐"

    public var id: String { rawValue }
}

public struct FoodDatabaseItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var category: String
    public var caloriesPer100g: Double
    public var proteinPer100g: Double
    public var fatPer100g: Double
    public var carbsPer100g: Double
    public var defaultServingGrams: Double
    public var isCustom: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        category: String = "家常菜",
        caloriesPer100g: Double,
        proteinPer100g: Double,
        fatPer100g: Double,
        carbsPer100g: Double,
        defaultServingGrams: Double = 100,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.caloriesPer100g = caloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.fatPer100g = fatPer100g
        self.carbsPer100g = carbsPer100g
        self.defaultServingGrams = defaultServingGrams
        self.isCustom = isCustom
    }
}

public struct MealLogEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var mealCategory: MealCategory
    public var foodName: String
    public var weightGrams: Double
    public var calories: Double
    public var proteinG: Double
    public var fatG: Double
    public var carbsG: Double
    public var waterMl: Double
    public var eatenAt: Date
    public var sourceId: String
    public var importMethod: ImportMethod
    public var isEstimated: Bool
    public var confidence: Double
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        mealCategory: MealCategory,
        foodName: String,
        weightGrams: Double,
        calories: Double,
        proteinG: Double,
        fatG: Double,
        carbsG: Double,
        waterMl: Double = 0,
        eatenAt: Date = Date(),
        sourceId: String = DataSourceID.manualEntry.rawValue,
        importMethod: ImportMethod = .manual,
        isEstimated: Bool = false,
        confidence: Double = 1.0,
        notes: String? = nil
    ) {
        self.id = id
        self.mealCategory = mealCategory
        self.foodName = foodName
        self.weightGrams = weightGrams
        self.calories = calories
        self.proteinG = proteinG
        self.fatG = fatG
        self.carbsG = carbsG
        self.waterMl = waterMl
        self.eatenAt = eatenAt
        self.sourceId = sourceId
        self.importMethod = importMethod
        self.isEstimated = isEstimated
        self.confidence = confidence
        self.notes = notes
    }
}

public struct NutritionTarget: Codable, Equatable, Sendable {
    public var dailyCalories: Double
    public var proteinGrams: Double
    public var fatGrams: Double
    public var carbsGrams: Double
    public var waterMl: Double
    public var updatedAt: Date

    public init(
        dailyCalories: Double = 2100,
        proteinGrams: Double = 140,
        fatGrams: Double = 60,
        carbsGrams: Double = 240,
        waterMl: Double = 2200,
        updatedAt: Date = Date()
    ) {
        self.dailyCalories = dailyCalories
        self.proteinGrams = proteinGrams
        self.fatGrams = fatGrams
        self.carbsGrams = carbsGrams
        self.waterMl = waterMl
        self.updatedAt = updatedAt
    }
}

// MARK: - 睡眠与恢复

public struct SleepRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var bedtime: Date
    public var wakeTime: Date
    public var totalMinutes: Int
    public var deepMinutes: Int
    public var lightMinutes: Int
    public var remMinutes: Int
    public var restingHeartRate: Double?
    public var fatigueLevel: Int // 1-10
    public var sorenessLevel: Int // 1-10
    public var recoveryScore: Int // 0-100
    public var sourceId: String
    public var sourceRecordId: String
    public var isManual: Bool
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        bedtime: Date,
        wakeTime: Date,
        totalMinutes: Int,
        deepMinutes: Int = 0,
        lightMinutes: Int = 0,
        remMinutes: Int = 0,
        restingHeartRate: Double? = nil,
        fatigueLevel: Int = 4,
        sorenessLevel: Int = 3,
        recoveryScore: Int = 78,
        sourceId: String = DataSourceID.manualEntry.rawValue,
        sourceRecordId: String? = nil,
        isManual: Bool = true,
        notes: String? = nil
    ) {
        self.id = id
        self.bedtime = bedtime
        self.wakeTime = wakeTime
        self.totalMinutes = totalMinutes
        self.deepMinutes = deepMinutes
        self.lightMinutes = lightMinutes
        self.remMinutes = remMinutes
        self.restingHeartRate = restingHeartRate
        self.fatigueLevel = fatigueLevel
        self.sorenessLevel = sorenessLevel
        self.recoveryScore = recoveryScore
        self.sourceId = sourceId
        self.sourceRecordId = sourceRecordId ?? id
        self.isManual = isManual
        self.notes = notes
    }
}

// MARK: - 日常活动

public struct DailyActivityRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var activityDate: Date
    public var steps: Int
    public var walkingDistanceKm: Double
    public var runningKm: Double
    public var cyclingKm: Double
    public var cardioMinutes: Int
    public var activeMinutes: Int
    public var activeEnergyKcal: Double
    public var sourceId: String
    public var sourceRecordId: String

    public init(
        id: String = UUID().uuidString,
        activityDate: Date = Date(),
        steps: Int = 0,
        walkingDistanceKm: Double = 0,
        runningKm: Double = 0,
        cyclingKm: Double = 0,
        cardioMinutes: Int = 0,
        activeMinutes: Int = 0,
        activeEnergyKcal: Double = 0,
        sourceId: String = DataSourceID.iPhone.rawValue,
        sourceRecordId: String? = nil
    ) {
        self.id = id
        self.activityDate = activityDate
        self.steps = steps
        self.walkingDistanceKm = walkingDistanceKm
        self.runningKm = runningKm
        self.cyclingKm = cyclingKm
        self.cardioMinutes = cardioMinutes
        self.activeMinutes = activeMinutes
        self.activeEnergyKcal = activeEnergyKcal
        self.sourceId = sourceId
        self.sourceRecordId = sourceRecordId ?? id
    }
}

// MARK: - 身体进化档案

public enum PhotoAngle: String, Codable, CaseIterable, Identifiable, Sendable {
    case front = "正面"
    case side = "侧面"
    case back = "背面"

    public var id: String { rawValue }
}

public struct BodyEvolutionPhoto: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var angle: PhotoAngle
    public var localFilename: String
    public var takenAt: Date
    public var linkedWeightKg: Double?
    public var linkedBodyFatPercent: Double?
    public var linkedWaistCm: Double?
    public var linkedMuscleMassKg: Double?
    public var notes: String?

    public init(
        id: String = UUID().uuidString,
        angle: PhotoAngle,
        localFilename: String,
        takenAt: Date = Date(),
        linkedWeightKg: Double? = nil,
        linkedBodyFatPercent: Double? = nil,
        linkedWaistCm: Double? = nil,
        linkedMuscleMassKg: Double? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.angle = angle
        self.localFilename = localFilename
        self.takenAt = takenAt
        self.linkedWeightKg = linkedWeightKg
        self.linkedBodyFatPercent = linkedBodyFatPercent
        self.linkedWaistCm = linkedWaistCm
        self.linkedMuscleMassKg = linkedMuscleMassKg
        self.notes = notes
    }
}

// MARK: - 目标管理与 AI 洞察

public struct FitnessGoal: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var metricType: BodyMetricType
    public var startValue: Double?
    public var stageTargetValue: Double?
    public var targetValue: Double
    public var stageDeadline: Date?
    public var finalDeadline: Date?
    public var isCompleted: Bool
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        metricType: BodyMetricType,
        startValue: Double? = nil,
        stageTargetValue: Double? = nil,
        targetValue: Double,
        stageDeadline: Date? = nil,
        finalDeadline: Date? = nil,
        isCompleted: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.metricType = metricType
        self.startValue = startValue
        self.stageTargetValue = stageTargetValue
        self.targetValue = targetValue
        self.stageDeadline = stageDeadline
        self.finalDeadline = finalDeadline
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}

public enum AIInsightCategory: String, Codable, CaseIterable, Sendable {
    case bodyAnalysis = "身体综合分析"
    case trainingPlan = "AI 训练计划"
    case workoutReview = "AI 训练复盘"
    case dietAnalysis = "AI 饮食分析"
    case plateauAnalysis = "训练停滞分析"
    case weeklyReport = "AI 每周报告"
    case monthlyReport = "AI 每月报告"
    case chat = "AI 对话问答"
}

public struct AIInsightRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var category: AIInsightCategory
    public var userPrompt: String
    public var payloadSummary: String
    public var responseContent: String
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        category: AIInsightCategory,
        userPrompt: String,
        payloadSummary: String,
        responseContent: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.category = category
        self.userPrompt = userPrompt
        self.payloadSummary = payloadSummary
        self.responseContent = responseContent
        self.createdAt = createdAt
    }
}
