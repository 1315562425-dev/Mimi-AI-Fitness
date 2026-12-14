import XCTest
@testable import MimiFitnessCore

final class MimiFitnessCoreTests: XCTestCase {

    private func makeInMemoryRepo() throws -> FitnessRepository {
        let db = try SQLiteDatabase(path: ":memory:")
        return FitnessRepository(db: db)
    }

    func test19BodyCompositionFieldsIndependentPersistence() throws {
        let repo = try makeInMemoryRepo()
        var rec = BodyCompositionRecord(
            weightKg: 87.7,
            bodyScore: 76,
            bmi: 27.1,
            bodyFatPercent: 25.4,
            fatMassKg: 22.3,
            visceralFatLevel: 11,
            waistHipRatio: 0.91,
            muscleMassKg: 61.8,
            musclePercent: 70.5,
            skeletalMuscleMassKg: 35.2,
            bodyWaterKg: 45.1,
            bodyWaterPercent: 51.4,
            proteinKg: 13.2,
            proteinPercent: 15.0,
            boneMassKg: 3.4,
            boneMassPercent: 3.9,
            bmrKcal: 1790,
            bodyAge: 31,
            leanBodyMassKg: 65.4,
            standardWeightKg: 70.0,
            bodyType: "隐性肥胖型"
        )
        try repo.saveBodyComposition(rec)

        let fetched = try repo.fetchBodyCompositions()
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched[0].weightKg, 87.7)
        XCTAssertEqual(fetched[0].skeletalMuscleMassKg, 35.2)
        XCTAssertEqual(fetched[0].visceralFatLevel, 11)
        XCTAssertEqual(fetched[0].leanBodyMassKg, 65.4)
        XCTAssertEqual(fetched[0].bodyType, "隐性肥胖型")

        // 部分录入：未填字段必须保持 nil，绝不造假
        rec = BodyCompositionRecord(weightKg: 87.2)
        try repo.saveBodyComposition(rec)
        let latest = try repo.fetchBodyCompositions().first
        XCTAssertEqual(latest?.weightKg, 87.2)
        XCTAssertNil(latest?.bodyFatPercent)
        XCTAssertNil(latest?.bmrKcal)
    }

    func testDeduplicationAndPerMetricIndependentSourcePriority() throws {
        let repo = try makeInMemoryRepo()
        let engine = DataSourcePriorityEngine(repository: repo)

        let now = Date()
        let ocrSample = MetricSample(
            metricType: .weight, value: 87.7, measuredAt: now,
            sourceId: DataSourceID.visionOCR.rawValue, sourceName: "图片 OCR",
            deviceName: "Mi Scale 2", sourceRecordId: "ocr_001", importMethod: .ocr
        )
        let hkSample = MetricSample(
            metricType: .weight, value: 87.9, measuredAt: now,
            sourceId: DataSourceID.appleHealth.rawValue, sourceName: "Apple 健康",
            deviceName: "Health", sourceRecordId: "hk_001", importMethod: .healthKit
        )
        let manualSample = MetricSample(
            metricType: .weight, value: 88.0, measuredAt: now,
            sourceId: DataSourceID.manualEntry.rawValue, sourceName: "本地手动录入",
            deviceName: "iPhone", sourceRecordId: "man_001", importMethod: .manual, isManual: true
        )

        let inserted1 = try repo.insertMetricSamples([ocrSample, hkSample, manualSample])
        XCTAssertEqual(inserted1, 3)

        // 重复同步同一 sourceRecordId 不得重复插入
        let inserted2 = try repo.insertMetricSamples([ocrSample, hkSample])
        XCTAssertEqual(inserted2, 0)

        // 默认体重优先级：小米体脂秤 > Apple Watch > Apple 健康 > 图片 OCR > 手动录入
        let summary1 = try engine.summarize(metricType: .weight)
        XCTAssertEqual(summary1.currentSample?.value, 87.9)
        XCTAssertEqual(summary1.allSourceLatest.count, 3)

        // 调整体重优先级：本地手动录入置顶
        try engine.updatePreferences(
            for: .weight,
            orderedSourceIDs: [DataSourceID.manualEntry.rawValue, DataSourceID.appleHealth.rawValue, DataSourceID.visionOCR.rawValue, DataSourceID.appInternal.rawValue],
            enabledMap: [DataSourceID.manualEntry.rawValue: true, DataSourceID.appleHealth.rawValue: true, DataSourceID.visionOCR.rawValue: true, DataSourceID.appInternal.rawValue: true]
        )
        let summary2 = try engine.summarize(metricType: .weight)
        XCTAssertEqual(summary2.currentSample?.value, 88.0)

        // 独立性验证：修改体重优先级不得影响体脂率优先级
        let bfPrefs = try engine.preferences(for: .bodyFatPercent)
        XCTAssertEqual(bfPrefs.first?.sourceId, DataSourceID.xiaomiScale.rawValue)

        // 停用来源不删除历史数据
        try engine.setSourceEnabled(for: .weight, sourceId: DataSourceID.manualEntry.rawValue, isEnabled: false)
        let summary3 = try engine.summarize(metricType: .weight)
        XCTAssertEqual(summary3.currentSample?.value, 87.9)
        XCTAssertEqual(try repo.countSamples(bySourceId: DataSourceID.manualEntry.rawValue), 1)
    }

    func testEditAuditAndRecycleBinAndBackupRoundtrip() throws {
        let repo = try makeInMemoryRepo()
        let sample = MetricSample(
            id: "s_1", metricType: .weight, value: 80.0,
            sourceId: DataSourceID.visionOCR.rawValue, sourceName: "OCR",
            deviceName: "iPhone", sourceRecordId: "ocr_1", importMethod: .ocr
        )
        try repo.insertMetricSamples([sample])
        try repo.updateSampleValue(sampleId: "s_1", newValue: 79.5, reason: "OCR 小数点修正")

        let audits = try repo.fetchEditAudits(sampleId: "s_1")
        XCTAssertEqual(audits.count, 1)
        XCTAssertEqual(audits[0].previousValue, 80.0)
        XCTAssertEqual(audits[0].newValue, 79.5)
        XCTAssertEqual(audits[0].originalSourceId, DataSourceID.visionOCR.rawValue)

        // 软删除与恢复
        try repo.softDeleteSample(id: "s_1")
        XCTAssertEqual(try repo.fetchMetricSamples(metricType: .weight).count, 0)
        XCTAssertEqual(try repo.fetchDeletedSamples().count, 1)
        try repo.restoreSample(id: "s_1")
        XCTAssertEqual(try repo.fetchMetricSamples(metricType: .weight).count, 1)

        // 备份与恢复
        let json = try repo.exportFullBackupJSON()
        let csv = try repo.exportMetricsCSV()
        XCTAssertTrue(csv.contains("79.5"))

        let repo2 = try makeInMemoryRepo()
        try repo2.importFullBackupJSON(json)
        XCTAssertEqual(try repo2.fetchMetricSamples(metricType: .weight).first?.value, 79.5)
    }

    func testXiaomiOCRTextParser19Metrics() {
        let lines = [
            "体重 78.4 kg",
            "身体得分 83 分",
            "BMI 24.8",
            "体脂率 21.6%",
            "脂肪量 16.9 kg",
            "内脏脂肪等级 9",
            "推测腰臀比 0.87",
            "肌肉量 58.1 kg",
            "肌肉率 74.1%",
            "骨骼肌量 33.4 kg",
            "体水分量 42.6 kg",
            "身体水分率 54.3%",
            "蛋白质量 12.1 kg",
            "蛋白质率 15.4%",
            "骨盐量 3.3 kg",
            "骨盐率 4.2%",
            "基础代谢率 1720 kcal",
            "身体年龄 28 岁",
            "去脂体重 61.5 kg"
        ]
        let parsed = XiaomiReportTextParser.parse(lines: lines, confidence: 0.95)
        XCTAssertEqual(parsed.matchedMetricCount, 19)
        XCTAssertEqual(parsed.record.weightKg, 78.4)
        XCTAssertEqual(parsed.record.bodyScore, 83)
        XCTAssertEqual(parsed.record.visceralFatLevel, 9)
        XCTAssertEqual(parsed.record.skeletalMuscleMassKg, 33.4)
        XCTAssertEqual(parsed.record.leanBodyMassKg, 61.5)
    }

    func testTrainingPlateauAndNutritionSafety() {
        let now = Date()
        let sessions = (0..<3).map { i -> WorkoutSession in
            let day = Calendar.current.date(byAdding: .day, value: -(3 - i) * 3, to: now)!
            return WorkoutSession(
                title: "胸",
                startedAt: day,
                endedAt: day.addingTimeInterval(3600),
                isCompleted: true,
                sets: [
                    WorkoutSetLog(sessionId: "\(i)", exerciseId: "ex_bench_barbell", exerciseName: "杠铃平板卧推", muscleGroup: .chest, setNumber: 1, weightKg: 60, reps: 8)
                ]
            )
        }
        let analysis = ExerciseLibraryService.analyzeExercise("杠铃平板卧推", sessions: sessions)
        XCTAssertTrue(analysis.isPlateaued)
        XCTAssertEqual(analysis.bestWeightKg, 60)

        let safety = HealthSafetyProfile(hasKidneyIssue: true)
        let logs = [
            MealLogEntry(mealCategory: .lunch, foodName: "鸡胸肉", weightGrams: 600, calories: 800, proteinG: 150, fatG: 18, carbsG: 8)
        ]
        let nutSummary = NutritionService.summarizeDay(date: now, logs: logs, target: NutritionTarget(), safety: safety)
        XCTAssertFalse(nutSummary.safetyNotices.isEmpty)
    }

    func testDataSourceCenterHonestStates() throws {
        let repo = try makeInMemoryRepo()
        let engine = DataSourcePriorityEngine(repository: repo)

        // 1. 扩展后保留 14 个核心来源
        let initialSources = try engine.buildAllDataSourcesInfo(isHealthKitAvailable: true)
        XCTAssertEqual(initialSources.count, 14)
        let byId = Dictionary(uniqueKeysWithValues: initialSources.map { ($0.sourceId, $0) })
        XCTAssertEqual(byId[DataSourceID.appleHealth.rawValue]?.connectionState, .awaitingAuthorization)
        XCTAssertEqual(byId[DataSourceID.appleWatch.rawValue]?.connectionState, .awaitingAuthorization)
        XCTAssertEqual(byId[DataSourceID.miHome.rawValue]?.connectionState, .indirectOnly)
        XCTAssertEqual(byId[DataSourceID.xiaomiScale.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(byId[DataSourceID.manualEntry.rawValue]?.connectionState, .connected)
        XCTAssertEqual(byId[DataSourceID.visionOCR.rawValue]?.connectionState, .connected)
        XCTAssertEqual(byId[DataSourceID.fileImport.rawValue]?.connectionState, .connected)
        XCTAssertEqual(byId[DataSourceID.appInternal.rawValue]?.connectionState, .connected)

        // 2. 暂无数据（noData）持久化后不能被误判为 syncFailed
        let noDataInfo = DataSourceInfo(
            sourceId: DataSourceID.appleHealth.rawValue,
            sourceName: "Apple Health",
            deviceName: "Apple 健康 App (HealthKit)",
            iconName: "heart.text.square.fill",
            connectionState: .noData,
            supportedMetrics: [.weight, .steps],
            lastSyncAt: Date(),
            readPermission: .readStatusPrivate,
            writePermission: .notDetermined,
            lastSyncMessage: "暂无数据"
        )
        try repo.saveDataSourceState(noDataInfo)

        // 3. 手动录入写入真实记录后状态自动体现为 syncSucceeded
        try repo.insertMetricSamples([
            MetricSample(
                metricType: .weight,
                value: 75.0,
                sourceId: DataSourceID.manualEntry.rawValue,
                sourceName: "手动录入",
                deviceName: "iPhone",
                importMethod: .manual,
                isManual: true
            )
        ])

        let updatedSources = try engine.buildAllDataSourcesInfo(isHealthKitAvailable: true)
        let updatedById = Dictionary(uniqueKeysWithValues: updatedSources.map { ($0.sourceId, $0) })
        XCTAssertEqual(updatedById[DataSourceID.appleHealth.rawValue]?.connectionState, .noData)
        XCTAssertEqual(updatedById[DataSourceID.manualEntry.rawValue]?.connectionState, .syncSucceeded)
        XCTAssertEqual(updatedById[DataSourceID.manualEntry.rawValue]?.recordCount, 1)
    }
}
