import XCTest
@testable import MimiFitnessCore

final class DataSourceExpansionTests: XCTestCase {

    private func makeRepo() throws -> (FitnessRepository, DataSourcePriorityEngine) {
        let db = try SQLiteDatabase(path: ":memory:")
        let repo = FitnessRepository(db: db)
        let engine = DataSourcePriorityEngine(repository: repo)
        return (repo, engine)
    }

    func test14ExpandedSourcesAndMiHomeHonestStates() throws {
        let (_, engine) = try makeRepo()
        let sources = try engine.buildAllDataSourcesInfo(isHealthKitAvailable: true)
        XCTAssertEqual(sources.count, 14)
        let map = Dictionary(uniqueKeysWithValues: sources.map { ($0.sourceId, $0) })

        // Apple 生态
        XCTAssertEqual(map[DataSourceID.appleHealth.rawValue]?.connectionState, .awaitingAuthorization)
        XCTAssertEqual(map[DataSourceID.appleWatch.rawValue]?.connectionState, .awaitingAuthorization)

        // 米家：仅支持间接同步，不得伪造直连成功
        XCTAssertEqual(map[DataSourceID.miHome.rawValue]?.connectionState, .indirectOnly)

        // 小米运动健康 / 小米体脂秤 / 华为 / Garmin / Fitbit / 其他设备：无公开直连 API 时显示「仅支持手动导入」
        XCTAssertEqual(map[DataSourceID.xiaomiHealth.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.xiaomiScale.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.huaweiHealth.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.garmin.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.fitbit.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.otherSmartScale.rawValue]?.connectionState, .manualOnly)
        XCTAssertEqual(map[DataSourceID.otherWearables.rawValue]?.connectionState, .manualOnly)

        // 本地来源：永远不显示外部授权失败
        XCTAssertEqual(map[DataSourceID.manualEntry.rawValue]?.connectionState, .connected)
        XCTAssertEqual(map[DataSourceID.visionOCR.rawValue]?.connectionState, .connected)
        XCTAssertEqual(map[DataSourceID.fileImport.rawValue]?.connectionState, .connected)
        XCTAssertEqual(map[DataSourceID.appInternal.rawValue]?.connectionState, .connected)
    }

    func testMiHomeHealthKitSourceClassificationAndNoFakeAttribution() {
        // 1. 明确来自米家的样本标记为米家及实际设备名
        let mi = HealthKitSourceClassifier.classify(
            sourceName: "米家",
            bundleIdentifier: "com.xiaomi.mihome",
            deviceModel: "小米体脂秤 S400 Pro"
        )
        XCTAssertEqual(mi.sourceId, DataSourceID.miHome.rawValue)
        XCTAssertEqual(mi.sourceName, "米家")
        XCTAssertEqual(mi.deviceName, "小米体脂秤 S400 Pro")
        XCTAssertEqual(mi.notes, "同步通道：米家 → Apple 健康 → Mimi-AI-Fitness")

        // 2. 无法确认来源的样本必须如实标记为 Apple 健康，绝不伪造米家
        let unknown = HealthKitSourceClassifier.classify(
            sourceName: "未知健康App",
            bundleIdentifier: "com.example.other",
            deviceModel: "Generic Scale"
        )
        XCTAssertEqual(unknown.sourceId, DataSourceID.appleHealth.rawValue)
        XCTAssertTrue(unknown.sourceName.contains("Apple 健康"))
    }

    func testUniversalCSVImportWithUnitConversionAndDeduplication() throws {
        let (repo, _) = try makeRepo()

        // 宽表 + 单位换算 (lbs -> kg)
        let csv = """
        date,weight(lbs),体脂率,步数
        2026-12-14 08:30:00,165.3467,21.5,8200
        """
        let preview1 = UniversalFileImportService.parseAndPreview(
            text: csv,
            format: .csv,
            sourceId: DataSourceID.fileImport.rawValue,
            sourceName: "文件导入",
            repository: repo
        )
        XCTAssertEqual(preview1.rows.count, 3)
        XCTAssertEqual(preview1.newRowCount, 3)
        XCTAssertEqual(preview1.duplicateCount, 0)

        let weightRow = preview1.rows.first { $0.metricType == .weight }
        XCTAssertNotNil(weightRow)
        XCTAssertEqual(weightRow?.normalizedUnit, "kg")
        XCTAssertEqual(weightRow?.normalizedValue ?? 0, 75.0, accuracy: 0.05)

        let inserted = try UniversalFileImportService.commitPreview(preview1, repository: repo)
        XCTAssertEqual(inserted, 3)

        // 再次导入同一 CSV 必须识别为重复并拦截
        let preview2 = UniversalFileImportService.parseAndPreview(
            text: csv,
            format: .csv,
            sourceId: DataSourceID.fileImport.rawValue,
            sourceName: "文件导入",
            repository: repo
        )
        XCTAssertEqual(preview2.duplicateCount, 3)
        XCTAssertEqual(preview2.newRowCount, 0)
    }

    func testJSONAndTXTImportAndMetricSpecificDefaultPriorities() throws {
        let (repo, engine) = try makeRepo()

        let json = """
        [
          {"metric": "blood_glucose", "value": 99.1, "unit": "mg/dL", "date": "2026-12-14T07:00:00Z"},
          {"metric": "hrv", "value": 62, "unit": "ms", "date": "2026-12-14T07:05:00Z"}
        ]
        """
        let jsonPreview = UniversalFileImportService.parseAndPreview(text: json, format: .json, repository: repo)
        XCTAssertEqual(jsonPreview.newRowCount, 2)
        let glucose = jsonPreview.rows.first { $0.metricType == .bloodGlucose }
        XCTAssertEqual(glucose?.normalizedUnit, "mmol/L")
        XCTAssertEqual(glucose?.normalizedValue ?? 0, 5.5, accuracy: 0.05)
        XCTAssertEqual(try UniversalFileImportService.commitPreview(jsonPreview, repository: repo), 2)

        // 验证各指标默认优先级符合需求：
        // 体重：小米体脂秤优先；步数/睡眠：Apple Watch 优先；腰围：手动录入优先
        XCTAssertEqual(try engine.preferences(for: .weight).first?.sourceId, DataSourceID.xiaomiScale.rawValue)
        XCTAssertEqual(try engine.preferences(for: .steps).first?.sourceId, DataSourceID.appleWatch.rawValue)
        XCTAssertEqual(try engine.preferences(for: .sleepDurationMinutes).first?.sourceId, DataSourceID.appleWatch.rawValue)
        XCTAssertEqual(try engine.preferences(for: .waistCircumference).first?.sourceId, DataSourceID.manualEntry.rawValue)
    }
}
