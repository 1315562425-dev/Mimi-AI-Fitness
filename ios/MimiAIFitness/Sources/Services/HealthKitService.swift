import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

public struct HealthKitSyncResult: Sendable {
    public var connectionState: DataSourceConnectionState
    public var totalReadCount: Int
    public var newlyInsertedCount: Int
    public var watchReadCount: Int
    public var iPhoneReadCount: Int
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
            .activeEnergyBurned, .basalEnergyBurned, .appleExerciseTime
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
        // iOS 隐私规定：无法通过 API 直接判断读取权限是否被拒绝，仅可确认写入权限状态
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
                connectionState: .unconfigured,
                totalReadCount: 0,
                newlyInsertedCount: 0,
                watchReadCount: 0,
                iPhoneReadCount: 0,
                sleepRecords: [],
                dailyActivities: [],
                readPermission: .unavailable,
                writePermission: .unavailable,
                message: "当前设备不支持 HealthKit（例如模拟器未开启健康数据或非 iPhone 设备）。"
            )
        }

        let perms: (read: PlatformPermissionState, write: PlatformPermissionState)
        do {
            perms = try await requestAuthorization()
        } catch {
            return HealthKitSyncResult(
                connectionState: .syncFailed,
                totalReadCount: 0,
                newlyInsertedCount: 0,
                watchReadCount: 0,
                iPhoneReadCount: 0,
                sleepRecords: [],
                dailyActivities: [],
                readPermission: .notDetermined,
                writePermission: .notDetermined,
                message: "HealthKit 授权请求失败: \(error.localizedDescription)"
            )
        }

        let startDate = since ?? Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        var samplesToInsert: [MetricSample] = []
        var failedTypes: [String] = []
        var succeededTypeCount = 0

        let quantityConfigs: [(HKQuantityTypeIdentifier, BodyMetricType, HKUnit, Double, Int)] = [
            (.bodyMass, .weight, .gramUnit(with: .kilo), 1.0, 200),
            (.bodyFatPercentage, .bodyFatPercent, .percent(), 100.0, 200),
            (.bodyMassIndex, .bmi, .count(), 1.0, 200),
            (.leanBodyMass, .leanBodyMass, .gramUnit(with: .kilo), 1.0, 200),
            (.height, .height, .meterUnit(with: .centi), 1.0, 20),
            (.heartRate, .heartRate, HKUnit.count().unitDivided(by: .minute()), 1.0, 120),
            (.restingHeartRate, .restingHeartRate, HKUnit.count().unitDivided(by: .minute()), 1.0, 90)
        ]

        for cfg in quantityConfigs {
            do {
                let items = try await queryQuantity(cfg.0, metric: cfg.1, unit: cfg.2, scale: cfg.3, start: startDate, limit: cfg.4)
                samplesToInsert.append(contentsOf: items)
                succeededTypeCount += 1
            } catch {
                failedTypes.append("\(cfg.1.displayName): \(error.localizedDescription)")
            }
        }

        // 今日活动与能量汇总（步数、距离、活动能量、静息能量、锻炼时长）
        let todayStart = Calendar.current.startOfDay(for: Date())
        let dayKey = ISO8601DateFormatter().string(from: todayStart)

        let stepsResult = await queryDailySumSafe(.stepCount, unit: .count(), start: todayStart)
        let distResult = await queryDailySumSafe(.distanceWalkingRunning, unit: .meter(), start: todayStart)
        let activeCalResult = await queryDailySumSafe(.activeEnergyBurned, unit: .kilocalorie(), start: todayStart)
        let basalCalResult = await queryDailySumSafe(.basalEnergyBurned, unit: .kilocalorie(), start: todayStart)
        let exerciseMinResult = await queryDailySumSafe(.appleExerciseTime, unit: .minute(), start: todayStart)

        let steps = stepsResult.value
        let distanceMeters = distResult.value
        let activeEnergy = activeCalResult.value
        let basalEnergy = basalCalResult.value
        let exerciseMin = exerciseMinResult.value

        if let err = stepsResult.error { failedTypes.append("步数: \(err)") } else { succeededTypeCount += 1 }
        if let err = distResult.error { failedTypes.append("距离: \(err)") } else { succeededTypeCount += 1 }
        if let err = activeCalResult.error { failedTypes.append("活动能量: \(err)") } else { succeededTypeCount += 1 }
        if let err = basalCalResult.error { failedTypes.append("静息能量: \(err)") } else { succeededTypeCount += 1 }
        if let err = exerciseMinResult.error { failedTypes.append("锻炼时长: \(err)") } else { succeededTypeCount += 1 }

        if steps > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_steps_\(dayKey)",
                metricType: .steps,
                value: steps,
                measuredAt: Date(),
                sourceId: DataSourceID.iPhone.rawValue,
                sourceName: "iPhone / Apple Health",
                deviceName: "通过 iPhone HealthKit 获取",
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
                sourceId: DataSourceID.iPhone.rawValue,
                sourceName: "iPhone / Apple Health",
                deviceName: "通过 iPhone HealthKit 获取",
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
        if basalEnergy > 0 {
            samplesToInsert.append(MetricSample(
                id: "hk_basal_\(dayKey)",
                metricType: .basalEnergy,
                value: basalEnergy,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple Health",
                deviceName: "iPhone / Apple Watch",
                sourceRecordId: "hk_basal_\(dayKey)",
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

        // 睡眠记录读取（最近 7 天）
        let sleepRecords = await queryRecentSleepSafe(days: 7)
        for sr in sleepRecords {
            try repository.saveDocument(sr, collection: "sleep_records", id: sr.id, updatedAt: sr.wakeTime)
            samplesToInsert.append(MetricSample(
                id: "hk_sleep_min_\(sr.id)",
                metricType: .sleepDurationMinutes,
                value: Double(sr.totalMinutes),
                measuredAt: sr.wakeTime,
                sourceId: sr.sourceId,
                sourceName: "Apple Watch / HealthKit",
                deviceName: "通过 iPhone HealthKit 获取",
                sourceRecordId: "hk_sleep_min_\(sr.id)",
                importMethod: .healthKit
            ))
        }

        let inserted = try repository.insertMetricSamples(samplesToInsert)

        var activities: [DailyActivityRecord] = []
        if steps > 0 || activeEnergy > 0 || exerciseMin > 0 || distanceMeters > 0 {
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

        let watchReadCount = samplesToInsert.filter { $0.sourceId == DataSourceID.appleWatch.rawValue }.count
        let iPhoneReadCount = samplesToInsert.filter { $0.sourceId == DataSourceID.iPhone.rawValue }.count
        let totalRead = samplesToInsert.count

        // 严格区分：同步成功 / 暂无数据 / 部分可用 / 同步失败
        let state: DataSourceConnectionState
        let msg: String
        if !failedTypes.isEmpty && succeededTypeCount == 0 {
            state = .syncFailed
            msg = "HealthKit 读取失败: \(failedTypes.joined(separator: "; "))"
        } else if !failedTypes.isEmpty {
            state = .partiallyAvailable
            msg = "部分数据类型同步成功（共读取 \(totalRead) 条，新增 \(inserted) 条），部分受限或失败: \(failedTypes.prefix(2).joined(separator: "; "))"
        } else if totalRead > 0 {
            state = .syncSucceeded
            msg = "同步成功：共读取 \(totalRead) 条健康记录，其中新增入库 \(inserted) 条（含 Apple Watch \(watchReadCount) 条）。"
        } else {
            state = .noData
            msg = "已连接 HealthKit，但当前暂无可读健康数据（可能是健康 App 尚未产生记录，或系统设置中尚未开启对应类别读取权限）。"
        }

        return HealthKitSyncResult(
            connectionState: state,
            totalReadCount: totalRead,
            newlyInsertedCount: inserted,
            watchReadCount: watchReadCount,
            iPhoneReadCount: iPhoneReadCount,
            sleepRecords: sleepRecords,
            dailyActivities: activities,
            readPermission: perms.read,
            writePermission: perms.write,
            message: msg
        )
        #else
        return HealthKitSyncResult(
            connectionState: .unconfigured,
            totalReadCount: 0,
            newlyInsertedCount: 0,
            watchReadCount: 0,
            iPhoneReadCount: 0,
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
        start: Date,
        limit: Int
    ) async throws -> [MetricSample] {
        guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: qType, predicate: predicate, limit: limit, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    let nsErr = error as NSError
                    if nsErr.domain == HKErrorDomain && nsErr.code == HKError.errorNoData.rawValue {
                        continuation.resume(returning: [])
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                let samples = (results as? [HKQuantitySample] ?? []).map { hkSample -> MetricSample in
                    let rawSourceName = hkSample.sourceRevision.source.name
                    let deviceModel = hkSample.device?.name ?? rawSourceName
                    let isWatch = deviceModel.localizedCaseInsensitiveContains("Watch") || rawSourceName.localizedCaseInsensitiveContains("Watch")
                    let isPhone = !isWatch && (deviceModel.localizedCaseInsensitiveContains("iPhone") || rawSourceName.localizedCaseInsensitiveContains("iPhone"))
                    let sourceId = isWatch ? DataSourceID.appleWatch.rawValue : (isPhone ? DataSourceID.iPhone.rawValue : DataSourceID.appleHealth.rawValue)
                    let displaySource = isWatch ? "Apple Watch (\(rawSourceName))" : (isPhone ? "iPhone (\(rawSourceName))" : "Apple Health (\(rawSourceName))")
                    return MetricSample(
                        id: "hk_\(metric.rawValue)_\(hkSample.uuid.uuidString)",
                        metricType: metric,
                        value: hkSample.quantity.doubleValue(for: unit) * scale,
                        measuredAt: hkSample.startDate,
                        recordedAt: Date(),
                        sourceId: sourceId,
                        sourceName: displaySource,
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

    private func queryDailySumSafe(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, start: Date) async -> (value: Double, error: String?) {
        guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else { return (0, nil) }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: qType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
                if let error {
                    let nsErr = error as NSError
                    if nsErr.domain == HKErrorDomain && nsErr.code == HKError.errorNoData.rawValue {
                        continuation.resume(returning: (0, nil))
                    } else {
                        continuation.resume(returning: (0, error.localizedDescription))
                    }
                    return
                }
                let val = stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: (val, nil))
            }
            store.execute(query)
        }
    }

    private func queryRecentSleepSafe(days: Int) async -> [SleepRecord] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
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
