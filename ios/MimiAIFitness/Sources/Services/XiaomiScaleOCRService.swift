import Foundation
#if canImport(Vision)
import Vision
#endif
#if canImport(UIKit)
import UIKit
#endif

public struct XiaomiOCRParseResult: Sendable {
    public var record: BodyCompositionRecord
    public var recognizedLines: [String]
    public var matchedMetricCount: Int
    public var averageConfidence: Double
}

/// 小米体脂秤截图文本解析器（纯 Swift 实现，支持 macOS/iOS 单元测试）
public enum XiaomiReportTextParser {
    private struct KeywordRule {
        let metric: BodyMetricType
        let keywords: [String]
        let minValue: Double
        let maxValue: Double
    }

    private static let rules: [KeywordRule] = [
        KeywordRule(metric: .weight, keywords: ["体重", "Weight"], minValue: 20, maxValue: 300),
        KeywordRule(metric: .bodyScore, keywords: ["身体得分", "健康评分", "得分", "Body Score"], minValue: 1, maxValue: 100),
        KeywordRule(metric: .bmi, keywords: ["BMI"], minValue: 10, maxValue: 60),
        KeywordRule(metric: .bodyFatPercent, keywords: ["体脂率", "体脂", "Body Fat"], minValue: 3, maxValue: 70),
        KeywordRule(metric: .fatMass, keywords: ["脂肪量", "脂肪重", "Fat Mass"], minValue: 1, maxValue: 150),
        KeywordRule(metric: .visceralFatLevel, keywords: ["内脏脂肪等级", "内脏脂肪", "Visceral Fat"], minValue: 1, maxValue: 50),
        KeywordRule(metric: .waistHipRatio, keywords: ["腰臀比", "推测腰臀比", "WHR"], minValue: 0.4, maxValue: 1.5),
        KeywordRule(metric: .muscleMass, keywords: ["肌肉量", "肌肉重", "Muscle Mass"], minValue: 10, maxValue: 120),
        KeywordRule(metric: .musclePercent, keywords: ["肌肉率", "Muscle Rate"], minValue: 10, maxValue: 80),
        KeywordRule(metric: .skeletalMuscleMass, keywords: ["骨骼肌量", "骨骼肌", "Skeletal Muscle"], minValue: 5, maxValue: 80),
        KeywordRule(metric: .bodyWaterMass, keywords: ["体水分量", "水分量", "总水分"], minValue: 10, maxValue: 100),
        KeywordRule(metric: .bodyWaterPercent, keywords: ["身体水分率", "水分率", "体水分率", "Water"], minValue: 20, maxValue: 85),
        KeywordRule(metric: .proteinMass, keywords: ["蛋白质量", "Protein Mass"], minValue: 2, maxValue: 35),
        KeywordRule(metric: .proteinPercent, keywords: ["蛋白质率", "蛋白质", "Protein"], minValue: 5, maxValue: 40),
        KeywordRule(metric: .boneMass, keywords: ["骨盐量", "骨量", "Bone Mass"], minValue: 0.5, maxValue: 10),
        KeywordRule(metric: .boneMassPercent, keywords: ["骨盐率", "骨量率"], minValue: 1, maxValue: 15),
        KeywordRule(metric: .bmr, keywords: ["基础代谢率", "基础代谢", "BMR"], minValue: 500, maxValue: 5000),
        KeywordRule(metric: .bodyAge, keywords: ["身体年龄", "体年龄", "Body Age"], minValue: 10, maxValue: 100),
        KeywordRule(metric: .leanBodyMass, keywords: ["去脂体重", "瘦体重", "Lean Body Mass"], minValue: 15, maxValue: 150)
    ]

    public static func parse(lines: [String], confidence: Double = 0.9) -> XiaomiOCRParseResult {
        var record = BodyCompositionRecord(
            measuredAt: Date(),
            recordedAt: Date(),
            deviceName: "小米体脂秤",
            sourceId: DataSourceID.visionOCR.rawValue,
            sourceName: "图片 OCR 识别（小米体脂秤）",
            importMethod: .ocr,
            confidence: confidence
        )

        var matchedCount = 0
        // 将相邻两行也组合起来匹配（因为部分截图指标名和数值分在上下两行）
        var candidateWindows: [String] = []
        for i in lines.indices {
            candidateWindows.append(lines[i])
            if i + 1 < lines.count {
                candidateWindows.append("\(lines[i]) \(lines[i + 1])")
            }
        }

        for rule in rules {
            if record.value(for: rule.metric) != nil { continue }
            for window in candidateWindows {
                let matchedKeyword = rule.keywords.first { kw in
                    window.localizedCaseInsensitiveContains(kw)
                }
                guard let kw = matchedKeyword else { continue }
                // 避免“蛋白质率”误匹配“蛋白质量”或“肌肉率”误匹配“肌肉量”
                if rule.metric == .proteinMass && window.contains("蛋白质率") { continue }
                if rule.metric == .muscleMass && window.contains("肌肉率") && !window.contains("肌肉量") { continue }
                if rule.metric == .bodyWaterMass && window.contains("水分率") && !window.contains("水分量") { continue }
                if rule.metric == .boneMass && window.contains("骨盐率") && !window.contains("骨盐量") { continue }
                if rule.metric == .weight && window.contains("去脂体重") && !window.hasPrefix("体重") { continue }

                if let number = extractNumber(after: kw, in: window),
                   number >= rule.minValue && number <= rule.maxValue {
                    record.setValue(number, for: rule.metric)
                    matchedCount += 1
                    break
                }
            }
        }

        // 解析额外文本建议
        for line in lines {
            if line.contains("标准体重"), let val = extractFirstNumber(in: line) {
                record.standardWeightKg = val
            }
            if line.contains("体型") || line.contains("偏胖") || line.contains("标准") || line.contains("肌肉型") {
                if record.bodyType == nil && line.count <= 24 {
                    record.bodyType = line.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        return XiaomiOCRParseResult(
            record: record,
            recognizedLines: lines,
            matchedMetricCount: matchedCount,
            averageConfidence: confidence
        )
    }

    private static func extractNumber(after keyword: String, in text: String) -> Double? {
        if let range = text.range(of: keyword, options: .caseInsensitive) {
            let suffix = String(text[range.upperBound...])
            if let num = extractFirstNumber(in: suffix) {
                return num
            }
        }
        return extractFirstNumber(in: text)
    }

    private static func extractFirstNumber(in text: String) -> Double? {
        let pattern = #"[-+]?\d+(?:\.\d+)?"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else {
            return nil
        }
        return Double(text[range])
    }
}

/// Apple Vision OCR 识别服务
public final class XiaomiScaleOCRService: @unchecked Sendable {
    public init() {}

    #if canImport(UIKit) && canImport(Vision)
    public func recognizeBodyReport(from image: UIImage) async throws -> XiaomiOCRParseResult {
        guard let cgImage = image.cgImage else {
            return XiaomiReportTextParser.parse(lines: [], confidence: 0)
        }
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                var lines: [String] = []
                var confSum: Double = 0
                for obs in observations {
                    if let top = obs.topCandidates(1).first {
                        lines.append(top.string)
                        confSum += Double(top.confidence)
                    }
                }
                let avgConf = lines.isEmpty ? 0.0 : confSum / Double(lines.count)
                let parsed = XiaomiReportTextParser.parse(lines: lines, confidence: avgConf)
                continuation.resume(returning: parsed)
            }
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    #endif
}
