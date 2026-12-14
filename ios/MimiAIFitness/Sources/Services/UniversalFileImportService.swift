import Foundation

public enum ImportFileFormat: String, CaseIterable, Identifiable, Sendable {
    case csv = "CSV"
    case json = "JSON"
    case txt = "TXT"

    public var id: String { rawValue }
}

public struct FileImportPreviewRow: Identifiable, Sendable {
    public let id: String
    public var metricType: BodyMetricType
    public var rawValue: Double
    public var rawUnit: String
    public var normalizedValue: Double
    public var normalizedUnit: String
    public var measuredAt: Date
    public var sourceRecordId: String
    public var isDuplicate: Bool
    public var isIncluded: Bool
}

public struct FileImportPreviewResult: Sendable {
    public var format: ImportFileFormat
    public var sourceId: String
    public var sourceName: String
    public var rows: [FileImportPreviewRow]
    public var skippedLineCount: Int

    public var newRowCount: Int { rows.filter { $0.isIncluded && !$0.isDuplicate }.count }
    public var duplicateCount: Int { rows.filter(\.isDuplicate).count }
}

/// 通用文件导入引擎（支持 CSV / JSON / TXT、字段映射、日期识别、单位换算、重复检测与导入前预览）
public enum UniversalFileImportService {

    public static func parseAndPreview(
        text: String,
        format: ImportFileFormat,
        sourceId: String = DataSourceID.fileImport.rawValue,
        sourceName: String = "文件导入",
        repository: FitnessRepository? = nil
    ) -> FileImportPreviewResult {
        let existingKeys: Set<String> = {
            guard let repo = repository,
                  let existing = try? repo.fetchMetricSamples(sourceId: sourceId, includeDeleted: false, limit: 50000) else {
                return []
            }
            return Set(existing.map { "\($0.sourceId)|\($0.sourceRecordId)|\($0.metricType.rawValue)" })
        }()

        var parsedRows: [FileImportPreviewRow] = []
        var skipped = 0

        switch format {
        case .csv:
            (parsedRows, skipped) = parseCSV(text: text, sourceId: sourceId, existingKeys: existingKeys)
        case .json:
            (parsedRows, skipped) = parseJSON(text: text, sourceId: sourceId, existingKeys: existingKeys)
        case .txt:
            (parsedRows, skipped) = parseTXT(text: text, sourceId: sourceId, existingKeys: existingKeys)
        }

        return FileImportPreviewResult(
            format: format,
            sourceId: sourceId,
            sourceName: sourceName,
            rows: parsedRows,
            skippedLineCount: skipped
        )
    }

    @discardableResult
    public static func commitPreview(
        _ preview: FileImportPreviewResult,
        deviceName: String = "文件导入",
        repository: FitnessRepository
    ) throws -> Int {
        let samples: [MetricSample] = preview.rows
            .filter { $0.isIncluded && !$0.isDuplicate }
            .map { row in
                MetricSample(
                    metricType: row.metricType,
                    value: row.normalizedValue,
                    unit: row.normalizedUnit,
                    measuredAt: row.measuredAt,
                    recordedAt: Date(),
                    sourceId: preview.sourceId,
                    sourceName: preview.sourceName,
                    deviceName: deviceName,
                    sourceRecordId: row.sourceRecordId,
                    importMethod: .fileImport,
                    confidence: 1.0,
                    isManual: false,
                    isVerified: true,
                    syncStatus: .localOnly
                )
            }
        return try repository.insertMetricSamples(samples)
    }

    // MARK: - CSV 解析

    private static func parseCSV(text: String, sourceId: String, existingKeys: Set<String>) -> ([FileImportPreviewRow], Int) {
        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard lines.count >= 2 else { return ([], lines.count) }

        let headers = lines[0].split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }
        let dateCol = headers.firstIndex { h in
            let l = h.lowercased()
            return l.contains("date") || l.contains("time") || l.contains("日期") || l.contains("时间")
        }
        let metricCol = headers.firstIndex { h in
            let l = h.lowercased()
            return l.contains("metric") || l.contains("type") || l.contains("指标") || l.contains("项目")
        }
        let valueCol = headers.firstIndex { h in
            let l = h.lowercased()
            return l.contains("value") || l.contains("数值") || l == "val"
        }
        let unitCol = headers.firstIndex { h in
            let l = h.lowercased()
            return l.contains("unit") || l.contains("单位")
        }

        var rows: [FileImportPreviewRow] = []
        var skipped = 0

        for line in lines.dropFirst() {
            let cols = line.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\"", with: "") }
            let rowDate = dateCol.flatMap { idx in idx < cols.count ? parseDate(cols[idx]) : nil } ?? Date()

            // 模式 A：长表（metric, value, unit, date）
            if let mIdx = metricCol, let vIdx = valueCol, mIdx < cols.count, vIdx < cols.count,
               let metric = mapMetricName(cols[mIdx]),
               let rawVal = Double(cols[vIdx]) {
                let rawUnit = (unitCol != nil && unitCol! < cols.count) ? cols[unitCol!] : metric.unit
                let (normVal, normUnit) = normalizeUnit(value: rawVal, rawUnit: rawUnit, metric: metric)
                let recId = deterministicRecordId(metric: metric, value: normVal, date: rowDate)
                let isDup = existingKeys.contains("\(sourceId)|\(recId)|\(metric.rawValue)")
                rows.append(FileImportPreviewRow(
                    id: UUID().uuidString,
                    metricType: metric,
                    rawValue: rawVal,
                    rawUnit: rawUnit,
                    normalizedValue: normVal,
                    normalizedUnit: normUnit,
                    measuredAt: rowDate,
                    sourceRecordId: recId,
                    isDuplicate: isDup,
                    isIncluded: !isDup
                ))
                continue
            }

            // 模式 B：宽表（date, weight, body_fat, steps, ...）
            var matchedAny = false
            for (idx, header) in headers.enumerated() where idx != dateCol && idx < cols.count {
                if let metric = mapMetricName(header), let rawVal = Double(cols[idx]) {
                    let (normVal, normUnit) = normalizeUnit(value: rawVal, rawUnit: header, metric: metric)
                    let recId = deterministicRecordId(metric: metric, value: normVal, date: rowDate)
                    let isDup = existingKeys.contains("\(sourceId)|\(recId)|\(metric.rawValue)")
                    rows.append(FileImportPreviewRow(
                        id: UUID().uuidString,
                        metricType: metric,
                        rawValue: rawVal,
                        rawUnit: metric.unit,
                        normalizedValue: normVal,
                        normalizedUnit: normUnit,
                        measuredAt: rowDate,
                        sourceRecordId: recId,
                        isDuplicate: isDup,
                        isIncluded: !isDup
                    ))
                    matchedAny = true
                }
            }
            if !matchedAny { skipped += 1 }
        }
        return (rows, skipped)
    }

    // MARK: - JSON 解析

    private static func parseJSON(text: String, sourceId: String, existingKeys: Set<String>) -> ([FileImportPreviewRow], Int) {
        guard let data = text.data(using: .utf8),
              let rawObj = try? JSONSerialization.jsonObject(with: data) else {
            return ([], 1)
        }
        let array: [[String: Any]]
        if let arr = rawObj as? [[String: Any]] {
            array = arr
        } else if let dict = rawObj as? [String: Any], let inner = dict["records"] as? [[String: Any]] {
            array = inner
        } else if let dict = rawObj as? [String: Any] {
            array = [dict]
        } else {
            return ([], 1)
        }

        var rows: [FileImportPreviewRow] = []
        var skipped = 0

        for item in array {
            let dateStr = (item["date"] as? String) ?? (item["measured_at"] as? String) ?? (item["time"] as? String) ?? ""
            let rowDate = parseDate(dateStr) ?? Date()

            if let mName = (item["metric"] as? String) ?? (item["metric_type"] as? String),
               let metric = mapMetricName(mName),
               let rawVal = (item["value"] as? Double) ?? (item["value"] as? Int).map(Double.init) {
                let rawUnit = (item["unit"] as? String) ?? metric.unit
                let (normVal, normUnit) = normalizeUnit(value: rawVal, rawUnit: rawUnit, metric: metric)
                let recId = (item["id"] as? String) ?? deterministicRecordId(metric: metric, value: normVal, date: rowDate)
                let isDup = existingKeys.contains("\(sourceId)|\(recId)|\(metric.rawValue)")
                rows.append(FileImportPreviewRow(
                    id: UUID().uuidString,
                    metricType: metric,
                    rawValue: rawVal,
                    rawUnit: rawUnit,
                    normalizedValue: normVal,
                    normalizedUnit: normUnit,
                    measuredAt: rowDate,
                    sourceRecordId: recId,
                    isDuplicate: isDup,
                    isIncluded: !isDup
                ))
            } else {
                var matched = false
                for (k, v) in item {
                    if let metric = mapMetricName(k),
                       let rawVal = (v as? Double) ?? (v as? Int).map(Double.init) {
                        let (normVal, normUnit) = normalizeUnit(value: rawVal, rawUnit: k, metric: metric)
                        let recId = deterministicRecordId(metric: metric, value: normVal, date: rowDate)
                        let isDup = existingKeys.contains("\(sourceId)|\(recId)|\(metric.rawValue)")
                        rows.append(FileImportPreviewRow(
                            id: UUID().uuidString,
                            metricType: metric,
                            rawValue: rawVal,
                            rawUnit: metric.unit,
                            normalizedValue: normVal,
                            normalizedUnit: normUnit,
                            measuredAt: rowDate,
                            sourceRecordId: recId,
                            isDuplicate: isDup,
                            isIncluded: !isDup
                        ))
                        matched = true
                    }
                }
                if !matched { skipped += 1 }
            }
        }
        return (rows, skipped)
    }

    // MARK: - TXT 解析（按行键值对，如 "体重: 75.2 kg"）

    private static func parseTXT(text: String, sourceId: String, existingKeys: Set<String>) -> ([FileImportPreviewRow], Int) {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var rows: [FileImportPreviewRow] = []
        var skipped = 0
        let regex = try? NSRegularExpression(pattern: #"[-+]?\d+(?:\.\d+)?"#)

        for line in lines {
            guard let metric = BodyMetricType.allCases.first(where: { line.localizedCaseInsensitiveContains($0.displayName) || line.localizedCaseInsensitiveContains($0.rawValue) }),
                  let regex,
                  let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let range = Range(match.range, in: line),
                  let rawVal = Double(line[range]) else {
                skipped += 1
                continue
            }
            let (normVal, normUnit) = normalizeUnit(value: rawVal, rawUnit: line, metric: metric)
            let recId = deterministicRecordId(metric: metric, value: normVal, date: Date())
            let isDup = existingKeys.contains("\(sourceId)|\(recId)|\(metric.rawValue)")
            rows.append(FileImportPreviewRow(
                id: UUID().uuidString,
                metricType: metric,
                rawValue: rawVal,
                rawUnit: metric.unit,
                normalizedValue: normVal,
                normalizedUnit: normUnit,
                measuredAt: Date(),
                sourceRecordId: recId,
                isDuplicate: isDup,
                isIncluded: !isDup
            ))
        }
        return (rows, skipped)
    }

    // MARK: - 字段映射、单位换算与日期识别

    public static func mapMetricName(_ name: String) -> BodyMetricType? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let exact = BodyMetricType(rawValue: n) { return exact }
        if n.contains("体重") || n.contains("weight") { return .weight }
        if n.contains("体脂") || n.contains("body_fat") || n.contains("fat_rate") { return .bodyFatPercent }
        if n == "bmi" { return .bmi }
        if n.contains("肌肉量") || n.contains("muscle_mass") { return .muscleMass }
        if n.contains("骨骼肌") || n.contains("skeletal") { return .skeletalMuscleMass }
        if n.contains("内脏脂肪") || n.contains("visceral") { return .visceralFatLevel }
        if n.contains("水分率") || n.contains("water_percent") { return .bodyWaterPercent }
        if n.contains("基础代谢") || n.contains("bmr") { return .bmr }
        if n.contains("步数") || n.contains("step") { return .steps }
        if n.contains("距离") || n.contains("distance") { return .walkingDistance }
        if n.contains("静息心率") || n.contains("resting_hr") { return .restingHeartRate }
        if n.contains("心率") || n.contains("heart_rate") { return .heartRate }
        if n.contains("hrv") { return .hrv }
        if n.contains("血氧") || n.contains("spo2") { return .bloodOxygen }
        if n.contains("收缩压") || n.contains("systolic") { return .bloodPressureSystolic }
        if n.contains("舒张压") || n.contains("diastolic") { return .bloodPressureDiastolic }
        if n.contains("血糖") || n.contains("glucose") { return .bloodGlucose }
        if n.contains("腰围") || n.contains("waist") { return .waistCircumference }
        if n.contains("臀围") || n.contains("hip") { return .hipCircumference }
        if n.contains("睡眠") || n.contains("sleep") { return .sleepDurationMinutes }
        if n.contains("身高") || n.contains("height") { return .height }
        return nil
    }

    public static func normalizeUnit(value: Double, rawUnit: String, metric: BodyMetricType) -> (Double, String) {
        let u = rawUnit.lowercased()
        if metric == .weight && (u.contains("lb") || u.contains("磅")) {
            return (value * 0.45359237, "kg")
        }
        if metric == .walkingDistance && (u == "m" || u.contains("(m)") || u.contains("米")) && !u.contains("km") {
            return (value / 1000.0, "km")
        }
        if metric == .bloodGlucose && u.contains("mg/dl") {
            return (value / 18.0182, "mmol/L")
        }
        return (value, metric.unit)
    }

    private static func parseDate(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: trimmed) { return d }
        let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd"]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        for f in formats {
            df.dateFormat = f
            if let d = df.date(from: trimmed) { return d }
        }
        return nil
    }

    private static func deterministicRecordId(metric: BodyMetricType, value: Double, date: Date) -> String {
        let bucket = Int(date.timeIntervalSince1970 / 60) // 分钟级对齐以识别重复导入
        return String(format: "imp_%@_%d_%.2f", metric.rawValue, bucket, value)
    }
}
