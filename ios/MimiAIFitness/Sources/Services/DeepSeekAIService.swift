import Foundation

public struct AIPayloadContext: Sendable {
    public var dataTypesIncluded: [String]
    public var structuredSummary: String
}

public enum DeepSeekError: LocalizedError {
    case missingAPIKey
    case invalidResponse
    case httpError(Int, String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "尚未配置 DeepSeek API Key，请前往「我的 → DeepSeek AI 设置」填写。"
        case .invalidResponse:
            return "DeepSeek 返回格式异常，请稍后重试。"
        case .httpError(let code, let body):
            return "DeepSeek 请求失败 (HTTP \(code)): \(body)"
        }
    }
}

/// DeepSeek AI 私人教练服务（严格遵守安全护栏、结构化脱敏摘要、离线智能提醒）
public final class DeepSeekAIService: @unchecked Sendable {
    private let endpoint = URL(string: "https://api.deepseek.com/chat/completions")!

    public init() {}

    /// 在调用 API 前生成透明的数据发送预览（绝不自动上传完整原始记录与身体照片）
    public func buildContextPreview(
        profile: UserProfile,
        safety: HealthSafetyProfile,
        bodySummaries: [BodyMetricType: MetricSummary],
        recentWorkouts: [WorkoutSession],
        todayNutrition: DailyNutritionSummary,
        nutritionTarget: NutritionTarget,
        latestSleep: SleepRecord?,
        recentActivities: [DailyActivityRecord]
    ) -> AIPayloadContext {
        var types: [String] = ["基础档案（性别/年龄/身高）"]
        var lines: [String] = []
        lines.append("【用户基础档案】性别:\(profile.gender.rawValue), 年龄:\(profile.age)岁, 身高:\(String(format: "%.1f", profile.heightCm))cm")

        if !safety.activeRiskSummary.isEmpty || !safety.dietaryRestrictions.isEmpty {
            types.append("健康限制与饮食忌口")
            lines.append("【健康限制（务必遵守）】风险项:\(safety.activeRiskSummary.joined(separator: "、")); 饮食限制:\(safety.dietaryRestrictions)")
        }

        var metricLines: [String] = []
        let keyMetrics: [BodyMetricType] = [.weight, .bodyFatPercent, .muscleMass, .skeletalMuscleMass, .bmi, .waistCircumference, .bmr, .restingHeartRate]
        for m in keyMetrics {
            if let s = bodySummaries[m]?.currentSample {
                let tag = m.isBioImpedanceEstimate ? "[设备生物电阻抗估算]" : "[实测/记录]"
                let deltaStr = bodySummaries[m]?.weekDelta.map { String(format: " (周变化 %+.2f)", $0) } ?? ""
                metricLines.append("- \(m.displayName): \(m.formatted(s.value))\(deltaStr) | 来源:\(s.sourceName) \(tag)")
            }
        }
        if !metricLines.isEmpty {
            types.append("最新身体指标摘要（含来源与估算标注）")
            lines.append("【身体指标】\n" + metricLines.joined(separator: "\n"))
        }

        let completedWorkouts = recentWorkouts.filter(\.isCompleted).prefix(5)
        if !completedWorkouts.isEmpty {
            types.append("最近 \(completedWorkouts.count) 次训练汇总")
            let wLines = completedWorkouts.map {
                "- \($0.title): 总容量 \(Int($0.totalVolumeKg)) kg, 时长 \($0.durationMinutes) 分钟, 组数 \($0.sets.count)"
            }
            lines.append("【近期训练】\n" + wLines.joined(separator: "\n"))
        }

        types.append("今日营养摄入汇总")
        lines.append("【今日饮食】热量 \(Int(todayNutrition.totalCalories))/\(Int(nutritionTarget.dailyCalories)) kcal, 蛋白质 \(Int(todayNutrition.totalProteinG))/\(Int(nutritionTarget.proteinGrams)) g, 碳水 \(Int(todayNutrition.totalCarbsG))/\(Int(nutritionTarget.carbsGrams)) g, 脂肪 \(Int(todayNutrition.totalFatG))/\(Int(nutritionTarget.fatGrams)) g")

        if let sleep = latestSleep {
            types.append("最近睡眠与恢复摘要")
            lines.append("【最近睡眠】总时长 \(sleep.totalMinutes) 分钟 (深睡 \(sleep.deepMinutes)分, REM \(sleep.remMinutes)分), 疲劳 \(sleep.fatigueLevel)/10, 酸痛 \(sleep.sorenessLevel)/10, 恢复评分 \(sleep.recoveryScore)/100 [注: 手表分期非医学监测]")
        }

        if let act = recentActivities.first {
            types.append("今日活动汇总")
            lines.append("【日常活动】步数 \(act.steps), 活动能量 \(Int(act.activeEnergyKcal)) kcal, 锻炼 \(act.activeMinutes) 分钟")
        }

        return AIPayloadContext(
            dataTypesIncluded: types,
            structuredSummary: lines.joined(separator: "\n\n")
        )
    }

    public func askDeepSeek(
        apiKey: String,
        category: AIInsightCategory,
        userQuestion: String,
        context: AIPayloadContext
    ) async throws -> String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DeepSeekError.missingAPIKey }

        let systemPrompt = """
        你是「咪咪 AI 健身管理系统」的私人健身与营养教练。请使用清晰、专业、克制的中文回答。
        必须严格遵守以下原则：
        1. 明确区分【实测记录】、【设备生物电阻抗/手表估算】与【AI 推测】，绝不将 AI 推测说成真实测量值。
        2. 严禁进行疾病诊断。若出现心率异常、睡眠呼吸问题、血糖异常、肾脏相关问题或用户标注的健康限制，严禁推荐极端训练、极低热量节食或盲目高蛋白饮食，并提醒用户咨询医生。
        3. 若用户数据不足，请如实指出缺失项，严禁编造历史数据。
        4. 给出可执行、分步骤的训练、饮食或恢复建议。
        """

        let userMessage = """
        【分析类型】\(category.rawValue)
        【用户需求】\(userQuestion)

        【已授权发送的结构化个人数据摘要】
        \(context.structuredSummary)
        """

        let body: [String: Any] = [
            "model": "deepseek-chat",
            "temperature": 0.4,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userMessage]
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
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw DeepSeekError.invalidResponse
        }
        return content
    }

    /// 本地离线智能提醒引擎（无需联网，完全基于真实本地记录）
    public static func generateOfflineSmartAlerts(
        weightSample: MetricSample?,
        sessions: [WorkoutSession],
        latestSleep: SleepRecord?,
        todayNutrition: DailyNutritionSummary,
        nutritionTarget: NutritionTarget,
        safety: HealthSafetyProfile
    ) -> [String] {
        var alerts: [String] = []
        let now = Date()

        if let w = weightSample {
            let daysSince = Calendar.current.dateComponents([.day], from: w.measuredAt, to: now).day ?? 0
            if daysSince >= 7 {
                alerts.append("已连续 \(daysSince) 天未记录体重，建议本周至少测量 2-3 次以保持趋势连续。")
            }
        } else {
            alerts.append("暂无体重记录，可通过「测量身体」上传小米体脂秤截图或手动录入。")
        }

        let recentWorkouts = sessions.filter {
            $0.isCompleted && ($0.startedAt >= (Calendar.current.date(byAdding: .day, value: -7, to: now) ?? now))
        }
        if recentWorkouts.isEmpty {
            alerts.append("最近 7 天尚未完成训练记录，建议从轻中等负荷开始恢复训练节奏。")
        }

        if let sleep = latestSleep, sleep.totalMinutes < 360 {
            alerts.append("最近一次睡眠时长仅 \(sleep.totalMinutes / 60) 小时 \(sleep.totalMinutes % 60) 分钟，今日建议适当降低大重量极限训练强度。")
        }

        if todayNutrition.totalCalories > 0 && todayNutrition.proteinCompletionRate < 0.6 && !safety.hasKidneyIssue {
            let remain = max(0, Int(nutritionTarget.proteinGrams - todayNutrition.totalProteinG))
            alerts.append("今日蛋白质尚差约 \(remain)g，可优先从鸡胸肉、鱼类、鸡蛋或酸奶补充。")
        }

        if !safety.activeRiskSummary.isEmpty {
            alerts.append("健康安全提示：您已启用「\(safety.activeRiskSummary.joined(separator: "、"))」保护限制，如有明显不适请及时就医咨询。")
        }

        return alerts
    }

    /// 校验目标合理性（防止不科学地要求体重/脂肪/肌肉同时大幅下降）
    public static func validateGoalCombination(goals: [FitnessGoal], currentSummaries: [BodyMetricType: MetricSummary]) -> String? {
        let weightGoal = goals.first { $0.metricType == .weight }
        let muscleGoal = goals.first { $0.metricType == .muscleMass }
        if let wg = weightGoal, let mg = muscleGoal,
           let curW = currentSummaries[.weight]?.currentSample?.value,
           let curM = currentSummaries[.muscleMass]?.currentSample?.value {
            if wg.targetValue < curW - 5 && mg.targetValue < curM {
                return "提示：不建议同时设定体重和肌肉量大幅下降目标，减脂期应尽量维持或缓慢提升肌肉量。"
            }
        }
        return nil
    }
}
