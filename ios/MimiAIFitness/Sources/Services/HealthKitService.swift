import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

public struct HealthKitSyncResult: Sendable {
    public var importedCount: Int
    public var sleepRecords: [SleepRecord]
    public var dailyActivities: [DailyActivityRecord]
    public var readPermission: PlatformPermissionState
    public var writePermission: PlatformPermissionState
    public var message: String
}

/// Apple Health & Apple Watch HealthKit 真实接入服务
public final class HealthKitService: @unchecked Sendable {
    public init() {}

    public var isHealthDataAvailable: Bool {
        #if canImport(HealthKit)
        return HKHealthStore.isHealthDataAvailable()
        #else
        return false
        #endif
    }

    #if canImport(HealthKit)
    private let store = HKHealthStore()

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = []
        let quantityIDs: [HKQuantityTypeIdentifier] = [
            .bodyMass, .bodyFatPercentage, .bodyMassIndex, .leanBodyMass, .height,
            .stepCount, .distanceWalkingRunning, .heartRate, .restingHeartRate,
            .activeEnergyBurned, .appleExerciseTime
        ]
        for id in quantityIDs {
            if let t = HKObjectType.quantityType(forIdentifier: id) {
                types.insert(t)
            }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleep)
        }
        types.insert(HKObjectType.workoutType())
        return types
    }

    private var shareTypes: Set<HKSampleType> {
        var types: Set<HKSampleType> = []
        if let w = HKObjectType.quantityType(forIdentifier: .bodyMass) { types.insert(w) }
        if let bf = HKObjectType.quantityType(forIdentifier: .bodyFatPercentage) { types.insert(bf) }
        types.insert(HKObjectType.workoutType())
        return types
    }
    #endif

    public func requestAuthorization() async throws -> (read: PlatformPermissionState, write: PlatformPermissionState) {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            return (.unavailable, .unavailable)
        }
        try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
        // iOS 隐私规定：无法直接获知读取权限是否被拒绝，仅可确认写入权限状态
        let writeAuth: PlatformPermissionState = {
            guard let w = HKObjectType.quantityType(forIdentifier: .bodyMass) else { return .unavailable }
            switch store.authorizationStatus(for: w) {
            case .sharingAuthorized: return .authorized
            case .sharingDenied: return .denied
            case .notDetermined: return .notDetermined
            @unknown default: return .notDetermined
            }
        }()
        return (.readStatusPrivate, writeAuth)
        #else
        return (.unavailable, .unavailable)
        #endif
    }

    public func syncAll(since: Date? = nil, repository: FitnessRepository) async throws -> HealthKitSyncResult {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            return HealthKitSyncResult(
                importedCount: 0,
                sleepRecords: [],
                dailyActivities: [],
                readPermission: .unavailable,
                writePermission: .unavailable,
                message: "当前设备不支持 HealthKit（如模拟器未开启健康数据或非 iPhone 设备）。"
            )
        }

        let perms = try await requestAuthorization()
        let startDate = since ?? Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        var samplesToInsert: [MetricSample] = []

        // 1. 身体指标
        samplesToInsert.append(contentsOf: try await queryQuantity(.bodyMass, metric: .weight, unit: .gramUnit(with: .kilo), scale: 1.0, start: startDate))
        samplesToInsert.append(contentsOf: try await queryQuantity(.bodyFatPercentage, metric: .bodyFatPercent, unit: .percent(), scale: 100.0, start: startDate))
        samplesToInsert.append(contentsOf: try await queryQuantity(.bodyMassIndex, metric: .bmi, unit: .count(), scale: 1.0, start: startDate))
        samplesToInsert.append(contentsOf: try await queryQuantity(.leanBodyMass, metric: .leanBodyMass, unit: .gramUnit(with: .kilo), scale: 1.0, start: startDate))
        samplesToInsert.append(contentsOf: try await queryQuantity(.restingHeartRate, metric: .restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()), scale: 1.0, start: startDate))

        // 2. 今日活动汇总（步数、距离、活动能量、锻炼时长）
        let todayStart = Calendar.current.startOfDay(for: Date())
        let steps = try await queryDailySum(.stepCount, unit: .count(), start: todayStart)
        let distanceMeters = try await queryDailySum(.distanceWalkingRunning, unit: .meter(), start: todayStart)
        let activeEnergy = try await queryDailySum(.activeEnergyBurned, unit: .kilocalorie(), start: todayStart)
        let exerciseMin = try await queryDailySum(.appleExerciseTime, unit: .minute(), start: todayStart)

        let dayKey = ISO8601DateFormatter().string(from: todayStart)
        if steps > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_steps_\(dayKey)",
                metricType: .steps,
                value: steps,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple Health",
                deviceName: "iPhone / Apple Watch",
                sourceRecordId: "hk_steps_\(dayKey)",
                importMethod: .healthKit
            ))
        }
        if distanceMeters > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_dist_\(dayKey)",
                metricType: .walkingDistance,
                value: distanceMeters / 1000.0,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple Health",
                deviceName: "iPhone / Apple Watch",
                sourceRecordId: "hk_dist_\(dayKey)",
                importMethod: .healthKit
            ))
        }
        if activeEnergy > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_energy_\(dayKey)",
                metricType: .activeEnergy,
                value: activeEnergy,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple Health",
                deviceName: "iPhone / Apple Watch",
                sourceRecordId: "hk_energy_\(dayKey)",
                importMethod: .healthKit
            ))
        }
        if exerciseMin > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_exmin_\(dayKey)",
                metricType: .exerciseMinutes,
                value: exerciseMin,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple Health",
                deviceName: "iPhone / Apple Watch",
                sourceRecordId: "hk_exmin_\(dayKey)",
                importMethod: .healthKit
            ))
        }

        let inserted = try repository.insertMetricSamples(samplesToInsert)
        var activities: [DailyActivityRecord] = []
        if steps > 0 || activeEnergy > 0 || exerciseMin > 0 {
            let act = DailyActivityRecord(
                id: "hk_activity_\(dayKey)",
                activityDate: todayStart,
                steps: Int(steps),
                walkingDistanceKm: distanceMeters / 1000.0,
                activeMinutes: Int(exerciseMin),
                activeEnergyKcal: activeEnergy,
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceRecordId: "hk_activity_\(dayKey)"
            )
            try repository.saveDocument(act, collection: "daily_activities", id: act.id, updatedAt: act.activityDate)
            activities.append(act)
        }

        // 3. 睡眠记录读取（最近 7 天）
        let sleepRecords = try await queryRecentSleep(days: 7)
        for sr in sleepRecords {
            try repository.saveDocument(sr, collection: "sleep_records", id: sr.id, updatedAt: sr.wakeTime)
        }

        let msg = inserted > 0 || !sleepRecords.isEmpty
            ? "同步成功，新增 \(inserted) 条指标样本，读取 \(sleepRecords.count) 条睡眠记录。"
            : "已完成同步。若数值为空，可能是健康 App 中暂无对应记录或未在系统设置中开启读取授权。"
        return HealthKitSyncResult(
            importedCount: inserted,
            sleepRecords: sleepRecords,
            dailyActivities: activities,
            readPermission: perms.read,
            writePermission: perms.write,
            message: msg
        )
        #else
        return HealthKitSyncResult(
            importedCount: 0,
            sleepRecords: [],
            dailyActivities: [],
            readPermission: .unavailable,
            writePermission: .unavailable,
            message: "当前编译环境不支持 HealthKit。"
        )
        #endif
    }

    #if canImport(HealthKit)
    private func queryQuantity(
        _ identifier: HKQuantityTypeIdentifier,
        metric: BodyMetricType,
        unit: HKUnit,
        scale: Double,
        start: Date
    ) async throws -> [MetricSample] {
        guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: qType, predicate: predicate, limit: 200, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let samples = (results as? [HKQuantitySample] ?? []).map { hkSample -> MetricSample in
                    let rawSourceName = hkSample.sourceRevision.source.name
                    let deviceModel = hkSample.device?.name ?? rawSourceName
                    let isWatch = deviceModel.localizedCaseInsensitiveContains("Watch") || rawSourceName.localizedCaseInsensitiveContains("Watch")
                    let sourceId = isWatch ? DataSourceID.appleWatch.rawValue : DataSourceID.appleHealth.rawValue
                    return MetricSample(
                        id: "hk_\(hkSample.uuid.uuidString)",
                        metricType: metric,
                        value: hkSample.quantity.doubleValue(for: unit) * scale,
                        measuredAt: hkSample.startDate,
                        recordedAt: Date(),
                        sourceId: sourceId,
                        sourceName: isWatch ? "Apple Watch (\(rawSourceName))" : "Apple Health (\(rawSourceName))",
                        deviceName: deviceModel,
                        sourceRecordId: hkSample.uuid.uuidString,
                        importMethod: .healthKit,
                        confidence: 1.0,
                        isManual: false,
                        isVerified: true,
                        syncStatus: .synced
                    )
                }
                continuation.resume(returning: samples)
            }
            store.execute(query)
        }
    }

    private func queryDailySum(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, start: Date) async throws -> Double {
        guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: qType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
                if let error {
                    // 无数据在 HealthKit 中有时返回错误码 11 (noData)，视为 0 而不是拒绝授权
                    let nsErr = error as NSError
                    if nsErr.domain == HKErrorDomain && nsErr.code == HKError.errorNoData.rawValue {
                        continuation.resume(returning: 0)
                    } else {
                        continuation.resume(returning: 0)
                    }
                    return
                }
                let val = stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: val)
            }
            store.execute(query)
        }
    }

    private func queryRecentSleep(days: Int) async throws -> [SleepRecord] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 300, sortDescriptors: [sort]) { _, results, _ in
                let categorySamples = results as? [HKCategorySample] ?? []
                let cal = Calendar.current
                var grouped: [Date: [HKCategorySample]] = [:]
                for sample in categorySamples {
                    let day = cal.startOfDay(for: sample.endDate)
                    grouped[day, default: []].append(sample)
                }
                var records: [SleepRecord] = []
                for (day, list) in grouped {
                    var deepSec: TimeInterval = 0
                    var remSec: TimeInterval = 0
                    var lightSec: TimeInterval = 0
                    var asleepSec: TimeInterval = 0
                    var earliest: Date = list.first?.startDate ?? day
                    var latest: Date = list.first?.endDate ?? day

                    for item in list {
                        earliest = min(earliest, item.startDate)
                        latest = max(latest, item.endDate)
                        let dur = item.endDate.timeIntervalSince(item.startDate)
                        switch item.value {
                        case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
                            deepSec += dur
                        case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
                            remSec += dur
                        case HKCategoryValueSleepAnalysis.asleepCore.rawValue:
                            lightSec += dur
                        case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                            asleepSec += dur
                        default:
                            break
                        }
                    }
                    let totalMin = Int((deepSec + remSec + lightSec + asleepSec) / 60)
                    guard totalMin > 0 else { continue }
                    let dayStr = ISO8601DateFormatter().string(from: day)
                    records.append(SleepRecord(
                        id: "hk_sleep_\(dayStr)",
                        bedtime: earliest,
                        wakeTime: latest,
                        totalMinutes: totalMin,
                        deepMinutes: Int(deepSec / 60),
                        lightMinutes: Int(lightSec / 60),
                        remMinutes: Int(remSec / 60),
                        recoveryScore: min(100, max(40, Int(Double(totalMin) / 480.0 * 85.0))),
                        sourceId: DataSourceID.appleWatch.rawValue,
                        sourceRecordId: "hk_sleep_\(dayStr)",
                        isManual: false,
                        notes: "来自 Apple Health 睡眠阶段记录（非医学诊断）"
                    ))
                }
                continuation.resume(returning: records.sorted { $0.wakeTime > $1.wakeTime })
            }
            store.execute(query)
        }
    }
    #endif
}
