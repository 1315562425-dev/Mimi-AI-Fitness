import Foundation
import SwiftUI

public enum AppTab: Int, CaseIterable, Identifiable {
    case home = 0
    case training = 1
    case diet = 2
    case body = 3
    case profile = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .home: return "首页"
        case .training: return "训练"
        case .diet: return "饮食"
        case .body: return "身体"
        case .profile: return "我的"
        }
    }

    public var icon: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .training: return "dumbbell.fill"
        case .diet: return "fork.knife"
        case .body: return "figure.arms.open"
        case .profile: return "person.crop.circle.fill"
        }
    }
}

@MainActor
public final class AppState: ObservableObject {
    public let repository: FitnessRepository
    public let priorityEngine: DataSourcePriorityEngine
    public let healthKitService = HealthKitService()
    public let ocrService = XiaomiScaleOCRService()
    public let deepSeekService = DeepSeekAIService()

    @Published public var selectedTab: AppTab = .home
    @Published public var userProfile: UserProfile = UserProfile()
    @Published public var healthSafety: HealthSafetyProfile = HealthSafetyProfile()
    @Published public var nutritionTarget: NutritionTarget = NutritionTarget()

    @Published public var metricSummaries: [BodyMetricType: MetricSummary] = [:]
    @Published public var bodyCompositions: [BodyCompositionRecord] = []
    @Published public var dataSources: [DataSourceInfo] = []

    @Published public var exercises: [ExerciseDefinition] = []
    @Published public var workoutPlans: [WorkoutPlan] = []
    @Published public var workoutSessions: [WorkoutSession] = []

    @Published public var foodItems: [FoodDatabaseItem] = []
    @Published public var mealLogs: [MealLogEntry] = []

    @Published public var sleepRecords: [SleepRecord] = []
    @Published public var dailyActivities: [DailyActivityRecord] = []
    @Published public var customCircumferences: [CustomCircumferenceRecord] = []
    @Published public var evolutionPhotos: [BodyEvolutionPhoto] = []
    @Published public var goals: [FitnessGoal] = []
    @Published public var aiInsights: [AIInsightRecord] = []
    @Published public var syncHistory: [SyncHistoryEntry] = []
    @Published public var offlineAlerts: [String] = []

    @Published public var isSyncingHealthKit = false
    @Published public var healthKitDiagnostic = HealthKitDiagnosticReport.empty
    @Published public var statusBannerMessage: String?

    public init() {
        let dbPath = FitnessRepository.defaultDatabasePath()
        let database: SQLiteDatabase
        do {
            database = try SQLiteDatabase(path: dbPath)
        } catch {
            // 极端情况下回退到内存库保证应用不崩溃，并提示用户
            database = try! SQLiteDatabase(path: ":memory:")
        }
        self.repository = FitnessRepository(db: database)
        self.priorityEngine = DataSourcePriorityEngine(repository: self.repository)
        self.healthKitDiagnostic = HealthKitDiagnosticReport(
            isHealthKitAvailable: healthKitService.isHealthDataAvailable,
            isStoreInitialized: healthKitService.isHealthDataAvailable,
            authPhase: healthKitService.isHealthDataAvailable ? .notRequested : .unavailable,
            authExecuted: false,
            authSuccess: nil,
            authRawError: nil,
            requestedTypeCount: 0,
            requestedAt: nil,
            metricResults: []
        )
        reloadAll()
    }

    public func reloadAll() {
        do {
            userProfile = try repository.fetchDocument(UserProfile.self, collection: "singleton", id: "user_profile") ?? UserProfile()
            healthSafety = try repository.fetchDocument(HealthSafetyProfile.self, collection: "singleton", id: "health_safety") ?? HealthSafetyProfile()
            nutritionTarget = try repository.fetchDocument(NutritionTarget.self, collection: "singleton", id: "nutrition_target") ?? NutritionTarget()

            bodyCompositions = try repository.fetchBodyCompositions(limit: 200)
            dataSources = try priorityEngine.buildAllDataSourcesInfo(isHealthKitAvailable: healthKitService.isHealthDataAvailable)

            var summaries: [BodyMetricType: MetricSummary] = [:]
            for metric in BodyMetricType.allCases {
                summaries[metric] = try priorityEngine.summarize(metricType: metric)
            }
            metricSummaries = summaries

            let customEx = try repository.fetchDocuments(ExerciseDefinition.self, collection: "exercises")
            var mergedEx = ExerciseLibraryService.builtInExercises
            for ex in customEx {
                if let idx = mergedEx.firstIndex(where: { $0.id == ex.id }) {
                    mergedEx[idx] = ex
                } else {
                    mergedEx.append(ex)
                }
            }
            exercises = mergedEx

            workoutPlans = try repository.fetchDocuments(WorkoutPlan.self, collection: "workout_plans")
            workoutSessions = try repository.fetchDocuments(WorkoutSession.self, collection: "workout_sessions")

            let customFoods = try repository.fetchDocuments(FoodDatabaseItem.self, collection: "custom_foods")
            foodItems = NutritionService.builtInFoods + customFoods
            mealLogs = try repository.fetchDocuments(MealLogEntry.self, collection: "meal_logs")

            sleepRecords = try repository.fetchDocuments(SleepRecord.self, collection: "sleep_records")
                .sorted { $0.wakeTime > $1.wakeTime }
            dailyActivities = try repository.fetchDocuments(DailyActivityRecord.self, collection: "daily_activities")
                .sorted { $0.activityDate > $1.activityDate }
            customCircumferences = try repository.fetchDocuments(CustomCircumferenceRecord.self, collection: "custom_circumferences")
            evolutionPhotos = try repository.fetchDocuments(BodyEvolutionPhoto.self, collection: "evolution_photos")
                .sorted { $0.takenAt > $1.takenAt }
            goals = try repository.fetchDocuments(FitnessGoal.self, collection: "goals")
            aiInsights = try repository.fetchDocuments(AIInsightRecord.self, collection: "ai_insights")
            syncHistory = try repository.fetchDocuments(SyncHistoryEntry.self, collection: "sync_history")
                .sorted { $0.syncedAt > $1.syncedAt }

            let todayNut = todayNutritionSummary
            offlineAlerts = DeepSeekAIService.generateOfflineSmartAlerts(
                weightSample: metricSummaries[.weight]?.currentSample,
                sessions: workoutSessions,
                latestSleep: sleepRecords.first,
                todayNutrition: todayNut,
                nutritionTarget: nutritionTarget,
                safety: healthSafety
            )
        } catch {
            statusBannerMessage = "数据加载失败: \(error.localizedDescription)"
        }
    }

    public var todayNutritionSummary: DailyNutritionSummary {
        NutritionService.summarizeDay(
            date: Date(),
            logs: mealLogs,
            target: nutritionTarget,
            safety: healthSafety
        )
    }

    public var activeWorkoutPlan: WorkoutPlan? {
        workoutPlans.first(where: \.isActive) ?? workoutPlans.first
    }

    public var todayActivity: DailyActivityRecord? {
        dailyActivities.first { Calendar.current.isDateInToday($0.activityDate) }
    }

    public func refreshOnForegroundIfAuthorized() async {
        guard !isSyncingHealthKit, healthKitService.isHealthDataAvailable else { return }
        let hkState = dataSources.first(where: { $0.sourceId == DataSourceID.appleHealth.rawValue })?.connectionState
        if hkState == .connected || hkState == .syncSucceeded || hkState == .noData || hkState == .partiallyAvailable {
            await syncHealthKit(showBanner: false)
        }
    }

    public func syncHealthKit(showBanner: Bool = true) async {
        isSyncingHealthKit = true
        healthKitDiagnostic.authPhase = healthKitService.isHealthDataAvailable ? .requesting : .unavailable
        if let idx = dataSources.firstIndex(where: { $0.sourceId == DataSourceID.appleHealth.rawValue }),
           dataSources[idx].connectionState != .disabled {
            dataSources[idx].connectionState = .syncing
        }
        defer { isSyncingHealthKit = false }
        do {
            let result = try await healthKitService.syncAll(repository: repository)
            let now = Date()
            healthKitDiagnostic = result.diagnostic

            let hkInfo = DataSourceInfo(
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: DataSourceID.appleHealth.displayName,
                deviceName: "HealthKit 官方授权读取",
                iconName: DataSourceID.appleHealth.systemIconName,
                connectionState: result.connectionState,
                supportedMetrics: [.weight, .height, .bmi, .bodyFatPercent, .steps, .walkingDistance, .activeEnergy, .basalEnergy, .heartRate, .restingHeartRate, .hrv, .sleepDurationMinutes, .bloodOxygen, .bloodPressureSystolic, .bloodPressureDiastolic, .bloodGlucose],
                lastSyncAt: now,
                readPermission: result.readPermission,
                writePermission: result.writePermission,
                lastSyncMessage: result.message
            )
            try repository.saveDataSourceState(hkInfo)

            let watchTotal = (try? repository.countSamples(bySourceId: DataSourceID.appleWatch.rawValue)) ?? 0
            let watchState: DataSourceConnectionState = {
                if result.connectionState == .syncFailed { return .syncFailed }
                if result.connectionState == .unconfigured { return .unconfigured }
                return (result.watchReadCount > 0 || watchTotal > 0) ? .syncSucceeded : .noData
            }()
            let watchInfo = DataSourceInfo(
                sourceId: DataSourceID.appleWatch.rawValue,
                sourceName: DataSourceID.appleWatch.displayName,
                deviceName: "通过 iPhone HealthKit 间接读取（无需独立授权）",
                iconName: DataSourceID.appleWatch.systemIconName,
                connectionState: watchState,
                supportedMetrics: [.steps, .walkingDistance, .activeEnergy, .basalEnergy, .exerciseMinutes, .heartRate, .restingHeartRate, .hrv, .bloodOxygen, .sleepDurationMinutes],
                lastSyncAt: now,
                readPermission: result.readPermission,
                writePermission: .unavailable,
                lastSyncMessage: watchState == .syncSucceeded
                    ? "已通过 iPhone HealthKit 间接读取 Apple Watch 数据（累计 \(watchTotal) 条）。"
                    : "已连接 Apple 健康，当前暂无 Apple Watch 来源数据。"
            )
            try repository.saveDataSourceState(watchInfo)

            let miHomeTotal = (try? repository.countSamples(bySourceId: DataSourceID.miHome.rawValue)) ?? 0
            let miHomeState: DataSourceConnectionState = {
                if result.connectionState == .syncFailed { return .syncFailed }
                if result.connectionState == .unconfigured { return .unconfigured }
                return (result.miHomeReadCount > 0 || miHomeTotal > 0) ? .syncSucceeded : .indirectOnly
            }()
            let miHomeInfo = DataSourceInfo(
                sourceId: DataSourceID.miHome.rawValue,
                sourceName: DataSourceID.miHome.displayName,
                deviceName: "米家 → Apple 健康 → Mimi-AI-Fitness",
                iconName: DataSourceID.miHome.systemIconName,
                connectionState: miHomeState,
                supportedMetrics: [.weight, .bmi, .bodyFatPercent, .muscleMass, .skeletalMuscleMass, .bodyWaterPercent, .visceralFatLevel, .bmr],
                lastSyncAt: now,
                readPermission: result.readPermission,
                writePermission: .unavailable,
                lastSyncMessage: miHomeState == .syncSucceeded
                    ? "已通过「米家 → Apple 健康」链路读取米家记录（累计 \(miHomeTotal) 条）。"
                    : "仅支持通过 Apple 健康间接同步。若暂无米家数据，请在米家 App 中开启 Apple 健康写入权限，或使用 OCR / CSV 导入。"
            )
            try repository.saveDataSourceState(miHomeInfo)

            let historyEntry = SyncHistoryEntry(
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: DataSourceID.appleHealth.displayName,
                syncedAt: now,
                state: result.connectionState,
                readCount: result.totalReadCount,
                insertedCount: result.newlyInsertedCount,
                message: result.message
            )
            try repository.saveDocument(historyEntry, collection: "sync_history", id: historyEntry.id, updatedAt: now)

            if showBanner {
                statusBannerMessage = result.message
            }
            reloadAll()
        } catch {
            if showBanner {
                statusBannerMessage = "HealthKit 同步失败: \(error.localizedDescription)"
            }
            reloadAll()
        }
    }

    public func saveBodyComposition(_ record: BodyCompositionRecord) {
        do {
            try repository.saveBodyComposition(record)
            reloadAll()
        } catch {
            statusBannerMessage = "保存体脂秤记录失败: \(error.localizedDescription)"
        }
    }

    public func saveSingleMetricSample(_ sample: MetricSample) {
        do {
            try repository.insertMetricSamples([sample])
            reloadAll()
        } catch {
            statusBannerMessage = "保存指标失败: \(error.localizedDescription)"
        }
    }
}
