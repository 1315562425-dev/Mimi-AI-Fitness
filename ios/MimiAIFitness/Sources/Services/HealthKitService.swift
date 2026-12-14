import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

public enum HealthKitAuthPhase: String, Sendable {
    case notRequested = "尚未发起授权请求"
    case requesting = "正在请求授权"
    case authSucceeded = "授权请求执行成功"
    case authFailed = "授权请求执行失败"
    case querySucceededNoData = "查询成功但暂无数据"
    case querySucceededWithData = "查询成功且有数据"
    case unavailable = "HealthKit 不可用"
}

public struct HealthKitMetricDiagnostic: Identifiable, Sendable {
    public var id: String { metricName }
    public var metricName: String
    public var statusText: String
    public var sampleCount: Int
    public var latestValueText: String?
    public var rawError: String?
}

public struct HealthKitDiagnosticReport: Sendable {
    public var isHealthKitAvailable: Bool
    public var isStoreInitialized: Bool
    public var authPhase: HealthKitAuthPhase
    public var authExecuted: Bool
    public var authSuccess: Bool?
    public var authRawError: String?
    public var requestedTypeCount: Int
    public var requestedAt: Date?
    public var metricResults: [HealthKitMetricDiagnostic]

    public static let empty = HealthKitDiagnosticReport(
        isHealthKitAvailable: false,
        isStoreInitialized: false,
        authPhase: .notRequested,
        authExecuted: false,
        authSuccess: nil,
        authRawError: nil,
        requestedTypeCount: 0,
        requestedAt: nil,
        metricResults: []
    )
}

/// HealthKit 来源归因分类器（可独立单元测试，无法确认来源时如实标记为 Apple 健康，绝不伪造米家来源）
public enum HealthKitSourceClassifier {
    public static func classify(
        sourceName: String,
        bundleIdentifier: String,
        deviceModel: String
    ) -> (sourceId: String, sourceName: String, deviceName: String, notes: String?) {
        let lowerName = sourceName.lowercased()
        let lowerBundle = bundleIdentifier.lowercased()
        let lowerDevice = deviceModel.lowercased()

        if lowerBundle.contains("mihome")
            || lowerBundle.contains("xiaomi.smarthome")
            || sourceName.contains("米家")
            || lowerName.contains("mi home") {
            let actualDevice = deviceModel.isEmpty ? "米家健康设备" : deviceModel
            return (
                DataSourceID.miHome.rawValue,
                "米家",
                actualDevice,
                "同步通道：米家 → Apple 健康 → Mimi-AI-Fitness"
            )
        }

        if lowerDevice.contains("watch") || lowerName.contains("watch") {
            return (
                DataSourceID.appleWatch.rawValue,
                "Apple Watch (经 Apple 健康)",
                deviceModel.isEmpty ? "Apple Watch" : deviceModel,
                "同步通道：Apple Watch → Apple 健康 → Mimi-AI-Fitness"
            )
        }

        return (
            DataSourceID.appleHealth.rawValue,
            "Apple 健康 (\(sourceName))",
            deviceModel.isEmpty ? sourceName : deviceModel,
            nil
        )
    }
}

public struct HealthKitSyncResult: Sendable {
    public var connectionState: DataSourceConnectionState
    public var totalReadCount: Int
    public var newlyInsertedCount: Int
    public var watchReadCount: Int
    public var miHomeReadCount: Int
    public var iPhoneReadCount: Int
    public var sleepRecords: [SleepRecord]
    public var dailyActivities: [DailyActivityRecord]
    public var readPermission: PlatformPermissionState
    public var writePermission: PlatformPermissionState
    public var message: String
    public var diagnostic: HealthKitDiagnosticReport
}

/// Apple Health HealthKit 真实接入与诊断服务（仅读取，不写入）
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
            .bodyMass, .height, .bodyFatPercentage,
            .stepCount, .distanceWalkingRunning, .activeEnergyBurned,
            .heartRate, .restingHeartRate, .heartRateVariabilitySDNN,
            .basalEnergyBurned, .bodyMassIndex, .leanBodyMass, .appleExerciseTime,
            .oxygenSaturation, .bloodPressureSystolic, .bloodPressureDiastolic, .bloodGlucose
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
    #endif

    /// 使用 completion 回调显式捕获 success 与原始 error，并在授权完成后才允许查询
    public func requestAuthorizationWithDiagnostics() async -> (
        read: PlatformPermissionState,
        write: PlatformPermissionState,
        authSuccess: Bool,
        rawError: String?,
        requestedCount: Int
    ) {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            return (.unavailable, .unavailable, false, "HKHealthStore.isHealthDataAvailable() 返回 false", 0)
        }
        let types = readTypes
        return await withCheckedContinuation { continuation in
            store.requestAuthorization(toShare: Set<HKSampleType>(), read: types) { success, error in
                let errDesc: String? = error.map { err in
                    let ns = err as NSError
                    return "[\(ns.domain) code=\(ns.code)] \(ns.localizedDescription)"
                }
                // iOS 隐私保护：无法直接获知读取权限是否被拒绝，仅确认授权请求是否执行成功
                continuation.resume(returning: (.readStatusPrivate, .unavailable, success, errDesc, types.count))
            }
        }
        #else
        return (.unavailable, .unavailable, false, "当前编译环境不支持 HealthKit", 0)
        #endif
    }

    public func syncAll(since: Date? = nil, repository: FitnessRepository) async throws -> HealthKitSyncResult {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            let diag = HealthKitDiagnosticReport(
                isHealthKitAvailable: false,
                isStoreInitialized: false,
                authPhase: .unavailable,
                authExecuted: false,
                authSuccess: nil,
                authRawError: "当前设备不支持 HealthKit。",
                requestedTypeCount: 0,
                requestedAt: Date(),
                metricResults: []
            )
            return HealthKitSyncResult(
                connectionState: .unconfigured,
                totalReadCount: 0,
                newlyInsertedCount: 0,
                watchReadCount: 0,
                miHomeReadCount: 0,
                iPhoneReadCount: 0,
                sleepRecords: [],
                dailyActivities: [],
                readPermission: .unavailable,
                writePermission: .unavailable,
                message: "当前设备不支持 HealthKit。",
                diagnostic: diag
            )
        }

        let requestTime = Date()
        let authResult = await requestAuthorizationWithDiagnostics()

        if !authResult.authSuccess || authResult.rawError != nil {
            let errText = authResult.rawError ?? "requestAuthorization 返回 success=false"
            let diag = HealthKitDiagnosticReport(
                isHealthKitAvailable: true,
                isStoreInitialized: true,
                authPhase: .authFailed,
                authExecuted: true,
                authSuccess: authResult.authSuccess,
                authRawError: errText,
                requestedTypeCount: authResult.requestedCount,
                requestedAt: requestTime,
                metricResults: []
            )
            return HealthKitSyncResult(
                connectionState: .syncFailed,
                totalReadCount: 0,
                newlyInsertedCount: 0,
                watchReadCount: 0,
                miHomeReadCount: 0,
                iPhoneReadCount: 0,
                sleepRecords: [],
                dailyActivities: [],
                readPermission: .notDetermined,
                writePermission: .unavailable,
                message: "授权请求失败：\(errText)",
                diagnostic: diag
            )
        }

        // 授权请求完成后，按顺序执行最小化 5 项诊断查询：1.步数 2.体重 3.心率 4.睡眠 5.体脂率
        let startDate = since ?? Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        let todayStart = Calendar.current.startOfDay(for: Date())
        let dayKey = ISO8601DateFormatter().string(from: todayStart)
        var samplesToInsert: [MetricSample] = []
        var metricDiagnostics: [HealthKitMetricDiagnostic] = []
        var queryErrorCount = 0

        // 1. 步数
        let stepsRes = await queryDailySumSafe(.stepCount, unit: .count(), start: todayStart)
        if let err = stepsRes.error {
            queryErrorCount += 1
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "1. 步数", statusText: "查询失败", sampleCount: 0, latestValueText: nil, rawError: err))
        } else if stepsRes.value > 0 {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "1. 步数", statusText: "查询成功且有数据", sampleCount: 1, latestValueText: "\(Int(stepsRes.value)) 步", rawError: nil))
            samplesToInsert.append(MetricSample(
                id: "hk_steps_\(dayKey)", metricType: .steps, value: stepsRes.value, measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康 (iPhone)",
                deviceName: "通过 Apple 健康获取", sourceRecordId: "hk_steps_\(dayKey)", importMethod: .healthKit
            ))
        } else {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "1. 步数", statusText: "查询成功但暂无数据", sampleCount: 0, latestValueText: nil, rawError: nil))
        }

        // 2. 体重
        let weightRes = await queryQuantitySafe(.bodyMass, metric: .weight, unit: .gramUnit(with: .kilo), scale: 1.0, start: startDate, limit: 200)
        if let err = weightRes.error {
            queryErrorCount += 1
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "2. 体重", statusText: "查询失败", sampleCount: 0, latestValueText: nil, rawError: err))
        } else if !weightRes.samples.isEmpty {
            samplesToInsert.append(contentsOf: weightRes.samples)
            let latest = weightRes.samples.first!.value
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "2. 体重", statusText: "查询成功且有数据", sampleCount: weightRes.samples.count, latestValueText: String(format: "%.1f kg", latest), rawError: nil))
        } else {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "2. 体重", statusText: "查询成功但暂无数据", sampleCount: 0, latestValueText: nil, rawError: nil))
        }

        // 3. 心率
        let hrRes = await queryQuantitySafe(.heartRate, metric: .heartRate, unit: HKUnit.count().unitDivided(by: .minute()), scale: 1.0, start: startDate, limit: 120)
        if let err = hrRes.error {
            queryErrorCount += 1
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "3. 心率", statusText: "查询失败", sampleCount: 0, latestValueText: nil, rawError: err))
        } else if !hrRes.samples.isEmpty {
            samplesToInsert.append(contentsOf: hrRes.samples)
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "3. 心率", statusText: "查询成功且有数据", sampleCount: hrRes.samples.count, latestValueText: "\(Int(hrRes.samples.first!.value)) bpm", rawError: nil))
        } else {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "3. 心率", statusText: "查询成功但暂无数据", sampleCount: 0, latestValueText: nil, rawError: nil))
        }

        // 4. 睡眠
        let sleepRes = await queryRecentSleepSafe(days: 7)
        if let err = sleepRes.error {
            queryErrorCount += 1
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "4. 睡眠", statusText: "查询失败", sampleCount: 0, latestValueText: nil, rawError: err))
        } else if !sleepRes.records.isEmpty {
            for sr in sleepRes.records {
                try repository.saveDocument(sr, collection: "sleep_records", id: sr.id, updatedAt: sr.wakeTime)
                samplesToInsert.append(MetricSample(
                    id: "hk_sleep_min_\(sr.id)", metricType: .sleepDurationMinutes, value: Double(sr.totalMinutes),
                    measuredAt: sr.wakeTime, sourceId: DataSourceID.appleHealth.rawValue,
                    sourceName: "Apple 健康 (睡眠)", deviceName: "通过 Apple 健康获取",
                    sourceRecordId: "hk_sleep_min_\(sr.id)", importMethod: .healthKit
                ))
            }
            let latestMin = sleepRes.records.first!.totalMinutes
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "4. 睡眠", statusText: "查询成功且有数据", sampleCount: sleepRes.records.count, latestValueText: String(format: "%.1f 小时", Double(latestMin) / 60.0), rawError: nil))
        } else {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "4. 睡眠", statusText: "查询成功但暂无数据", sampleCount: 0, latestValueText: nil, rawError: nil))
        }

        // 5. 体脂率
        let bfRes = await queryQuantitySafe(.bodyFatPercentage, metric: .bodyFatPercent, unit: .percent(), scale: 100.0, start: startDate, limit: 200)
        if let err = bfRes.error {
            queryErrorCount += 1
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "5. 体脂率", statusText: "查询失败", sampleCount: 0, latestValueText: nil, rawError: err))
        } else if !bfRes.samples.isEmpty {
            samplesToInsert.append(contentsOf: bfRes.samples)
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "5. 体脂率", statusText: "查询成功且有数据", sampleCount: bfRes.samples.count, latestValueText: String(format: "%.1f%%", bfRes.samples.first!.value), rawError: nil))
        } else {
            metricDiagnostics.append(HealthKitMetricDiagnostic(metricName: "5. 体脂率", statusText: "查询成功但暂无数据", sampleCount: 0, latestValueText: nil, rawError: nil))
        }

        // 其余辅助指标（距离、活动能量、静息能量、锻炼时长、静息心率、身高、BMI、去脂体重）
        let distRes = await queryDailySumSafe(.distanceWalkingRunning, unit: .meter(), start: todayStart)
        let activeCalRes = await queryDailySumSafe(.activeEnergyBurned, unit: .kilocalorie(), start: todayStart)
        let basalCalRes = await queryDailySumSafe(.basalEnergyBurned, unit: .kilocalorie(), start: todayStart)
        let exMinRes = await queryDailySumSafe(.appleExerciseTime, unit: .minute(), start: todayStart)

        if distRes.value > 0 {
            samplesToInsert.append(MetricSample(id: "hk_dist_\(dayKey)", metricType: .walkingDistance, value: distRes.value / 1000.0, measuredAt: Date(), sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康", deviceName: "通过 Apple 健康获取", sourceRecordId: "hk_dist_\(dayKey)", importMethod: .healthKit))
        }
        if activeCalRes.value > 0 {
            samplesToInsert.append(MetricSample(id: "hk_energy_\(dayKey)", metricType: .activeEnergy, value: activeCalRes.value, measuredAt: Date(), sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康", deviceName: "通过 Apple 健康获取", sourceRecordId: "hk_energy_\(dayKey)", importMethod: .healthKit))
        }
        if basalCalRes.value > 0 {
            samplesToInsert.append(MetricSample(id: "hk_basal_\(dayKey)", metricType: .basalEnergy, value: basalCalRes.value, measuredAt: Date(), sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康", deviceName: "通过 Apple 健康获取", sourceRecordId: "hk_basal_\(dayKey)", importMethod: .healthKit))
        }
        if exMinRes.value > 0 {
            samplesToInsert.append(MetricSample(id: "hk_exmin_\(dayKey)", metricType: .exerciseMinutes, value: exMinRes.value, measuredAt: Date(), sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康", deviceName: "通过 Apple 健康获取", sourceRecordId: "hk_exmin_\(dayKey)", importMethod: .healthKit))
        }

        for extra in [
            (HKQuantityTypeIdentifier.restingHeartRate, BodyMetricType.restingHeartRate, HKUnit.count().unitDivided(by: .minute()), 1.0, 90),
            (.heartRateVariabilitySDNN, .hrv, .secondUnit(with: .milli), 1.0, 90),
            (.oxygenSaturation, .bloodOxygen, .percent(), 100.0, 60),
            (.bloodPressureSystolic, .bloodPressureSystolic, .millimeterOfMercury(), 1.0, 60),
            (.bloodPressureDiastolic, .bloodPressureDiastolic, .millimeterOfMercury(), 1.0, 60),
            (.bloodGlucose, .bloodGlucose, HKUnit.moleUnit(with: .milli, molarMass: HKUnitMolarMassBloodGlucose).unitDivided(by: .liter()), 1.0, 60),
            (.height, .height, .meterUnit(with: .centi), 1.0, 10),
            (.bodyMassIndex, .bmi, .count(), 1.0, 100),
            (.leanBodyMass, .leanBodyMass, .gramUnit(with: .kilo), 1.0, 100)
        ] {
            let res = await queryQuantitySafe(extra.0, metric: extra.1, unit: extra.2, scale: extra.3, start: startDate, limit: extra.4)
            samplesToInsert.append(contentsOf: res.samples)
        }

        // 若 HealthKit 中无直接 BMI 记录，但存在体重与身高，则自动计算一条参考 BMI
        let hasBMI = samplesToInsert.contains { $0.metricType == .bmi }
        if !hasBMI,
           let w = samplesToInsert.first(where: { $0.metricType == .weight })?.value,
           let hCm = samplesToInsert.first(where: { $0.metricType == .height })?.value,
           hCm > 50 {
            let hM = hCm / 100.0
            let calcBMI = w / (hM * hM)
            samplesToInsert.append(MetricSample(
                id: "hk_calc_bmi_\(dayKey)",
                metricType: .bmi,
                value: calcBMI,
                measuredAt: Date(),
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceName: "Apple 健康 (身高体重推算)",
                deviceName: "HealthKit 推算",
                sourceRecordId: "hk_calc_bmi_\(dayKey)",
                importMethod: .healthKit
            ))
        }

        // 读取最近锻炼记录（HKWorkout）
        let hkWorkouts = await queryRecentWorkoutsSafe(start: startDate)
        for wk in hkWorkouts {
            try repository.saveDocument(wk, collection: "workout_sessions", id: wk.id, updatedAt: wk.startedAt)
        }

        let inserted = try repository.insertMetricSamples(samplesToInsert)

        var activities: [DailyActivityRecord] = []
        if stepsRes.value > 0 || activeCalRes.value > 0 || exMinRes.value > 0 || distRes.value > 0 {
            let act = DailyActivityRecord(
                id: "hk_activity_\(dayKey)",
                activityDate: todayStart,
                steps: Int(stepsRes.value),
                walkingDistanceKm: distRes.value / 1000.0,
                activeMinutes: Int(exMinRes.value),
                activeEnergyKcal: activeCalRes.value,
                sourceId: DataSourceID.appleHealth.rawValue,
                sourceRecordId: "hk_activity_\(dayKey)"
            )
            try repository.saveDocument(act, collection: "daily_activities", id: act.id, updatedAt: act.activityDate)
            activities.append(act)
        }

        let totalRead = samplesToInsert.count
        let phase: HealthKitAuthPhase
        let connState: DataSourceConnectionState
        let msg: String

        if queryErrorCount == 5 {
            phase = .authFailed
            connState = .syncFailed
            let firstErr = metricDiagnostics.compactMap(\.rawError).first ?? "未知查询错误"
            msg = "授权已调用但查询全部失败：\(firstErr)"
        } else if queryErrorCount > 0 {
            phase = totalRead > 0 ? .querySucceededWithData : .querySucceededNoData
            connState = .partiallyAvailable
            msg = "部分指标读取完成（读取 \(totalRead) 条，新增 \(inserted) 条），部分项报错，请查看下方诊断明细。"
        } else if totalRead > 0 {
            phase = .querySucceededWithData
            connState = .syncSucceeded
            msg = "授权与查询成功：读取 \(totalRead) 条记录，新增入库 \(inserted) 条。"
        } else {
            phase = .querySucceededNoData
            connState = .noData
            msg = "授权请求成功，但系统健康 App 当前暂无可读数据（或未在设置中开启对应项读取权限）。"
        }

        let report = HealthKitDiagnosticReport(
            isHealthKitAvailable: true,
            isStoreInitialized: true,
            authPhase: phase,
            authExecuted: true,
            authSuccess: true,
            authRawError: nil,
            requestedTypeCount: authResult.requestedCount,
            requestedAt: requestTime,
            metricResults: metricDiagnostics
        )

        let watchReadCount = samplesToInsert.filter { $0.sourceId == DataSourceID.appleWatch.rawValue }.count
        let miHomeReadCount = samplesToInsert.filter { $0.sourceId == DataSourceID.miHome.rawValue }.count
        return HealthKitSyncResult(
            connectionState: connState,
            totalReadCount: totalRead,
            newlyInsertedCount: inserted,
            watchReadCount: watchReadCount,
            miHomeReadCount: miHomeReadCount,
            iPhoneReadCount: 0,
            sleepRecords: sleepRes.records,
            dailyActivities: activities,
            readPermission: authResult.read,
            writePermission: .unavailable,
            message: msg,
            diagnostic: report
        )
        #else
        return HealthKitSyncResult(
            connectionState: .unconfigured,
            totalReadCount: 0,
            newlyInsertedCount: 0,
            watchReadCount: 0,
            miHomeReadCount: 0,
            iPhoneReadCount: 0,
            sleepRecords: [],
            dailyActivities: [],
            readPermission: .unavailable,
            writePermission: .unavailable,
            message: "当前编译环境不支持 HealthKit。",
            diagnostic: .empty
        )
        #endif
    }

    #if canImport(HealthKit)
    private func queryQuantitySafe(
        _ identifier: HKQuantityTypeIdentifier,
        metric: BodyMetricType,
        unit: HKUnit,
        scale: Double,
        start: Date,
        limit: Int
    ) async -> (samples: [MetricSample], error: String?) {
        guard let qType = HKObjectType.quantityType(forIdentifier: identifier) else { return ([], nil) }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: qType, predicate: predicate, limit: limit, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    let nsErr = error as NSError
                    if nsErr.domain == HKErrorDomain && nsErr.code == HKError.errorNoData.rawValue {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], "[\(nsErr.domain) code=\(nsErr.code)] \(nsErr.localizedDescription)"))
                    }
                    return
                }
                let samples = (results as? [HKQuantitySample] ?? []).map { hkSample -> MetricSample in
                    let rawSourceName = hkSample.sourceRevision.source.name
                    let bundleId = hkSample.sourceRevision.source.bundleIdentifier
                    let deviceModel = hkSample.device?.name ?? rawSourceName
                    let classified = HealthKitSourceClassifier.classify(
                        sourceName: rawSourceName,
                        bundleIdentifier: bundleId,
                        deviceModel: deviceModel
                    )
                    return MetricSample(
                        id: "hk_\(metric.rawValue)_\(hkSample.uuid.uuidString)",
                        metricType: metric,
                        value: hkSample.quantity.doubleValue(for: unit) * scale,
                        measuredAt: hkSample.startDate,
                        recordedAt: Date(),
                        sourceId: classified.sourceId,
                        sourceName: classified.sourceName,
                        deviceName: classified.deviceName,
                        sourceRecordId: hkSample.uuid.uuidString,
                        importMethod: .healthKit,
                        confidence: 1.0,
                        isManual: false,
                        isVerified: true,
                        syncStatus: .synced,
                        notes: classified.notes
                    )
                }
                continuation.resume(returning: (samples, nil))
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
                        continuation.resume(returning: (0, "[\(nsErr.domain) code=\(nsErr.code)] \(nsErr.localizedDescription)"))
                    }
                    return
                }
                let val = stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: (val, nil))
            }
            store.execute(query)
        }
    }

    private func queryRecentSleepSafe(days: Int) async -> (records: [SleepRecord], error: String?) {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return ([], nil) }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 300, sortDescriptors: [sort]) { _, results, error in
                if let error {
                    let nsErr = error as NSError
                    if nsErr.domain == HKErrorDomain && nsErr.code == HKError.errorNoData.rawValue {
                        continuation.resume(returning: ([], nil))
                    } else {
                        continuation.resume(returning: ([], "[\(nsErr.domain) code=\(nsErr.code)] \(nsErr.localizedDescription)"))
                    }
                    return
                }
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
                        sourceId: DataSourceID.appleHealth.rawValue,
                        sourceRecordId: "hk_sleep_\(dayStr)",
                        isManual: false,
                        notes: "来自 Apple 健康睡眠阶段记录（非医学诊断）"
                    ))
                }
                continuation.resume(returning: (records.sorted { $0.wakeTime > $1.wakeTime }, nil))
            }
            store.execute(query)
        }
    }

    private func queryRecentWorkoutsSafe(start: Date) async -> [WorkoutSession] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate, limit: 30, sortDescriptors: [sort]) { _, results, _ in
                let workouts = (results as? [HKWorkout] ?? []).map { wk in
                    let isWatch = (wk.device?.name ?? "").localizedCaseInsensitiveContains("Watch")
                        || wk.sourceRevision.source.name.localizedCaseInsensitiveContains("Watch")
                    return WorkoutSession(
                        id: "hk_workout_\(wk.uuid.uuidString)",
                        title: "HealthKit 运动记录",
                        startedAt: wk.startDate,
                        endedAt: wk.endDate,
                        isCompleted: true,
                        summaryNotes: "时长 \(Int(wk.duration / 60)) 分钟 · 来源: \(wk.sourceRevision.source.name)",
                        sourceId: isWatch ? DataSourceID.appleWatch.rawValue : DataSourceID.appleHealth.rawValue
                    )
                }
                continuation.resume(returning: workouts)
            }
            store.execute(query)
        }
    }
    #endif
}
