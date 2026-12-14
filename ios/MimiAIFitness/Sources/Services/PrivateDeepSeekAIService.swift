import Foundation

public struct PrivateAIPayloadPreview: Sendable {
    public var mode: PrivateAIAnalysisMode
    public var dataScopeSummary: String
    public var structuredSummary: String
    public var containsMasturbationData: Bool
    public var containsSexualActivityData: Bool
}

/// 男性私密健康档案专用 DeepSeek AI 分析服务（与普通 AI 健身教练彻底隔离）
public final class PrivateDeepSeekAIService: @unchecked Sendable {
    private let endpoint = URL(string: "https://api.deepseek.com/chat/completions")!

    public init() {}

    /// 严格按分析模式构建最小化结构化摘要，绝不混合读取无关表，绝不上传私密照片
    public func buildPayloadPreview(
        mode: PrivateAIAnalysisMode,
        userQuestion: String,
        measurements: [PrivateMeasurement],
        photos: [PrivatePhoto],
        healthLogs: [PrivateHealthLog],
        testicularObservations: [PrivateTesticularObservation],
        masturbationLogs: [PrivateMasturbationLog],
        sexualActivityLogs: [PrivateSexualActivityLog],
        sleepRecords: [SleepRecord],
        comprehensiveAuthorized: Bool
    ) -> PrivateAIPayloadPreview {
        var scopes: [String] = []
        var sections: [String] = []
        var usedMasturbation = false
        var usedSexual = false

        switch mode {
        case .measurementTrend:
            scopes.append("阴茎尺寸记录（共 \(measurements.count) 条，按测量状态区分）")
            if measurements.isEmpty {
                sections.append("【阴茎尺寸记录】暂无测量记录。")
            } else {
                let lines = measurements.prefix(15).map { m in
                    "- \(m.measuredAt.formatted(date: .abbreviated, time: .shortened)) | 状态:\(m.state.rawValue) | 方法:\(m.method.rawValue) | 疲软长:\(m.flaccidLengthCm.map { String(format: "%.1fcm", $0) } ?? "--") 疲软周:\(m.flaccidGirthCm.map { String(format: "%.1fcm", $0) } ?? "--") | 勃起长:\(m.erectLengthCm.map { String(format: "%.1fcm", $0) } ?? "--") 勃起周:\(m.erectGirthCm.map { String(format: "%.1fcm", $0) } ?? "--") | 硬度:\(m.hardnessGrade.map { "\($0)级" } ?? "--")"
                }
                sections.append("【阴茎尺寸记录】\n" + lines.joined(separator: "\n"))
            }

        case .photoComparisonAssist:
            scopes.append("私密照片元数据（仅日期与角度，共 \(photos.count) 张，绝不上传图片文件）")
            let lines = photos.prefix(10).map { p in
                "- \(p.takenAt.formatted(date: .abbreviated, time: .omitted)) | 角度:\(p.displayAngle) | 备注:\(p.note ?? "无")"
            }
            sections.append("【私密照片拍摄记录（不含图片）】\n" + (lines.isEmpty ? "暂无记录" : lines.joined(separator: "\n")))

        case .erectionTrend:
            scopes.append("勃起与晨勃记录（共 \(healthLogs.count) 条）")
            sections.append(formatHealthLogsSection(healthLogs))

        case .sleepCorrelation:
            scopes.append("勃起与性健康记录（\(healthLogs.count) 条）+ 睡眠记录（\(sleepRecords.count) 条）")
            sections.append(formatHealthLogsSection(healthLogs))
            sections.append(formatSleepSection(sleepRecords))

        case .masturbationOnly:
            // 严禁读取 sexualActivityLogs
            usedMasturbation = true
            scopes.append("仅手淫独立记录表（共 \(masturbationLogs.count) 条，未读取性生活记录）")
            sections.append(formatMasturbationSection(masturbationLogs))
            if !sleepRecords.isEmpty {
                scopes.append("睡眠时长参考（\(min(14, sleepRecords.count)) 条）")
                sections.append(formatSleepSection(sleepRecords))
            }

        case .sexualActivityOnly:
            // 严禁读取 masturbationLogs
            usedSexual = true
            scopes.append("仅性生活独立记录表（共 \(sexualActivityLogs.count) 条，未读取手淫记录）")
            sections.append(formatSexualActivitySection(sexualActivityLogs))
            if !sleepRecords.isEmpty {
                scopes.append("睡眠时长参考（\(min(14, sleepRecords.count)) 条）")
                sections.append(formatSleepSection(sleepRecords))
            }

        case .comprehensiveAuthorized:
            if comprehensiveAuthorized {
                usedMasturbation = true
                usedSexual = true
                scopes.append("已授权综合分析：手淫独立表(\(masturbationLogs.count)条) + 性生活独立表(\(sexualActivityLogs.count)条) + 勃起健康(\(healthLogs.count)条) + 睡眠(\(sleepRecords.count)条) + 生殖观察(\(testicularObservations.count)条)")
                sections.append(formatMasturbationSection(masturbationLogs))
                sections.append(formatSexualActivitySection(sexualActivityLogs))
                sections.append(formatHealthLogsSection(healthLogs))
                sections.append(formatSleepSection(sleepRecords))
                if !testicularObservations.isEmpty {
                    let obsLines = testicularObservations.prefix(5).map { t in
                        "- \(t.discoveredAt.formatted(date: .abbreviated, time: .omitted)) | 疼痛:\(t.hasPain ? "是" : "否") 肿胀:\(t.hasSwelling ? "是" : "否") 坠胀:\(t.hasHeaviness ? "是" : "否")"
                    }
                    sections.append("【生殖健康观察】\n" + obsLines.joined(separator: "\n"))
                }
            } else {
                scopes.append("尚未授权综合读取两类行为数据")
                sections.append("用户尚未开启「综合私密健康分析」授权，当前未读取手淫与性生活数据。")
            }

        case .customQuestion:
            scopes.append("自定义提问（已授权：尺寸\(measurements.count)条、勃起\(healthLogs.count)条、睡眠\(sleepRecords.count)条；不含两类行为明细）")
            sections.append(formatHealthLogsSection(healthLogs))
            sections.append(formatSleepSection(sleepRecords))
        }

        return PrivateAIPayloadPreview(
            mode: mode,
            dataScopeSummary: scopes.joined(separator: "；"),
            structuredSummary: sections.joined(separator: "\n\n"),
            containsMasturbationData: usedMasturbation,
            containsSexualActivityData: usedSexual
        )
    }

    public func analyze(apiKey: String, userQuestion: String, preview: PrivateAIPayloadPreview) async throws -> String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DeepSeekError.missingAPIKey }

        let comprehensiveInstruction = preview.mode == .comprehensiveAuthorized
            ? """
              本次为综合分析，输出必须严格分为以下六个独立章节（严禁将手淫次数与性生活次数合并为总次数）：
              A. 手淫记录分析
              B. 性生活记录分析
              C. 勃起及晨勃记录
              D. 睡眠与身体状态关联
              E. 近期变化与值得关注的情况
              F. 后续观察建议
              """
            : ""

        let systemPrompt = """
        你是客观、尊重隐私、严谨的男性健康数据辅助分析助手。请使用中文回答。
        必须严格遵守：
        1. 只能依据提供给你的真实记录进行分析，严禁编造数据或推算缺失记录。
        2. 必须区分「事实记录」「统计结果」「可能相关性」与「未知因素」，不得将相关性解释为因果关系。
        3. 数据不足时明确提示数据量不足，不能仅凭次数判断疾病，不进行医学诊断。
        4. 不对用户行为进行道德评价、羞辱或制定所谓正常次数标准。
        5. 测量条件或状态不同时，提醒不可直接当作精确尺寸变化比较。
        \(comprehensiveInstruction)
        """

        let userContent = """
        【分析模式】\(preview.mode.rawValue)
        【用户需求】\(userQuestion)

        【用户已确认发送的数据摘要】
        \(preview.structuredSummary)
        """

        let body: [String: Any] = [
            "model": "deepseek-chat",
            "temperature": 0.3,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userContent]
            ]
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(trimmed)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw DeepSeekError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let errText = String(data: data, encoding: .utf8) ?? ""
            throw DeepSeekError.httpError(http.statusCode, errText)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw DeepSeekError.invalidResponse
        }
        return content
    }

    // MARK: - 独立格式化辅助

    private func formatHealthLogsSection(_ logs: [PrivateHealthLog]) -> String {
        guard !logs.isEmpty else { return "【勃起与性健康记录】暂无记录。" }
        let lines = logs.prefix(15).map { h in
            "- \(h.logDate.formatted(date: .abbreviated, time: .omitted)) | 晨勃:\(h.morningErection.rawValue) 硬度:\(h.erectionHardnessGrade.map { "\($0)级" } ?? "--") 性欲:\(h.libidoScore.map { "\($0)/5" } ?? "--") 满意:\(h.satisfactionScore.map { "\($0)/5" } ?? "--") 勃起困难:\(h.hasErectionDifficulty ? "是" : "否") 维持困难:\(h.hasMaintenanceDifficulty ? "是" : "否")"
        }
        return "【勃起与性健康记录】\n" + lines.joined(separator: "\n")
    }

    private func formatSleepSection(_ sleepRecords: [SleepRecord]) -> String {
        guard !sleepRecords.isEmpty else { return "【睡眠记录】暂无睡眠记录。" }
        let lines = sleepRecords.prefix(14).map { s in
            "- \(s.wakeTime.formatted(date: .abbreviated, time: .omitted)) | 时长:\(String(format: "%.1fh", Double(s.totalMinutes) / 60.0)) | 恢复:\(s.recoveryScore)/100"
        }
        return "【睡眠参考记录】\n" + lines.joined(separator: "\n")
    }

    private func formatMasturbationSection(_ logs: [PrivateMasturbationLog]) -> String {
        let stats = PrivateStatsService.computeFrequencyStats(dates: logs.map(\.eventDate))
        let avgStr = stats.averageIntervalDays.map { String(format: "%.1f天", $0) } ?? "--"
        let header = "【手淫独立统计】7天:\(stats.last7DaysCount)次, 30天:\(stats.last30DaysCount)次, 90天:\(stats.last90DaysCount)次, 平均间隔:\(avgStr)"
        let lines = logs.prefix(15).map { l in
            "- \(l.eventDate.formatted(date: .abbreviated, time: .shortened)) | 射精:\(l.ejaculationStatus.rawValue) 时长:\(l.durationMinutes.map { "\($0)m" } ?? "--") 影响睡眠:\(l.sleepImpact.rawValue) 感受:\(l.subjectiveFeeling ?? "--") 次日:\(l.nextDayImpact ?? "--")"
        }
        return header + "\n" + (lines.isEmpty ? "暂无明细记录。" : lines.joined(separator: "\n"))
    }

    private func formatSexualActivitySection(_ logs: [PrivateSexualActivityLog]) -> String {
        let stats = PrivateStatsService.computeFrequencyStats(dates: logs.map(\.eventDate))
        let avgStr = stats.averageIntervalDays.map { String(format: "%.1f天", $0) } ?? "--"
        let header = "【性生活独立统计】7天:\(stats.last7DaysCount)次, 30天:\(stats.last30DaysCount)次, 90天:\(stats.last90DaysCount)次, 平均间隔:\(avgStr)"
        let lines = logs.prefix(15).map { l in
            "- \(l.eventDate.formatted(date: .abbreviated, time: .shortened)) | 安全套:\(l.condomUsage.rawValue) 射精:\(l.ejaculationStatus.rawValue) 时长:\(l.durationMinutes.map { "\($0)m" } ?? "--") 满意度:\(l.satisfaction.map { "\($0)/5" } ?? "--") 影响睡眠:\(l.sleepImpact.rawValue)"
        }
        return header + "\n" + (lines.isEmpty ? "暂无明细记录。" : lines.joined(separator: "\n"))
    }
}
