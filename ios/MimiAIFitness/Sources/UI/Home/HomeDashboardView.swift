import SwiftUI

struct HomeDashboardView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showMeasureSheet = false
    @State private var showQuickMealSheet = false
    @State private var showQuickWorkoutSheet = false

    private let overviewMetrics: [BodyMetricType] = [
        .weight, .bodyFatPercent, .fatMass, .muscleMass,
        .skeletalMuscleMass, .bmi, .waistCircumference, .bodyScore
    ]

    private let sparklineMetrics: Set<BodyMetricType> = [
        .weight, .bodyFatPercent, .muscleMass, .bmi
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MimiTheme.cardSpacing) {
                    headerBar

                    quickActionsBar

                    bodyMetricsCard

                    todayStatusCard

                    aiCoachCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(MimiTheme.pageBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showMeasureSheet) {
                XiaomiScaleImportSheet()
            }
            .sheet(isPresented: $showQuickMealSheet) {
                AddMealLogSheet()
            }
            .sheet(isPresented: $showQuickWorkoutSheet) {
                ActiveWorkoutSessionSheet(
                    initialTitle: appState.activeWorkoutPlan?.days.first(where: { !$0.isRestDay })?.title ?? "自由力量训练",
                    plannedExercises: appState.activeWorkoutPlan?.days.first(where: { !$0.isRestDay })?.exercises ?? []
                )
            }
        }
    }

    // MARK: - Header
    private var headerBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("咪咪 AI 健身")
                    .font(MimiTheme.pageTitleFont)
                    .tracking(MimiTheme.pageTitleTracking)
                    .foregroundStyle(MimiTheme.heroStart)
            }

            Spacer()

            Button {
                Task { await appState.syncHealthKit() }
            } label: {
                HStack(spacing: 6) {
                    if appState.isSyncingHealthKit {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text(appState.isSyncingHealthKit ? "同步中" : "同步健康")
                        .font(.system(size: 13, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(MimiTheme.cardBackground)
                .foregroundStyle(MimiTheme.bodyBlue)
                .clipShape(Capsule())
                .shadow(color: MimiTheme.cardShadowColor, radius: 8, x: 0, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    // MARK: - Quick Actions
    private var quickActionsBar: some View {
        HStack(spacing: 12) {
            quickTile(
                title: "测量身体",
                subtitle: "上传体脂秤",
                icon: "scalemass.fill",
                accent: MimiTheme.bodyBlue
            ) {
                showMeasureSheet = true
            }

            quickTile(
                title: "记录饮食",
                subtitle: "拍照/录入",
                icon: "camera.viewfinder",
                accent: MimiTheme.nutritionGreen
            ) {
                showQuickMealSheet = true
            }

            startTrainingHeroTile
        }
    }

    private func quickTile(
        title: String,
        subtitle: String,
        icon: String,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.12))
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(MimiTheme.heroStart)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(MimiTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
            .shadow(color: MimiTheme.cardShadowColor, radius: 12, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var startTrainingHeroTile: some View {
        Button {
            showQuickWorkoutSheet = true
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        Circle()
                            .fill(MimiTheme.trainingOrange)
                            .frame(width: 38, height: 38)
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: 1)
                    }
                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("开始训练")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text("今日计划")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.7))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(MimiTheme.heroGradient)
            .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
            .shadow(color: MimiTheme.heroStart.opacity(0.18), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Body Metrics Overview
    private var bodyMetricsCard: some View {
        TechCard(title: "身体数据总览", subtitle: "按指标优先级显示") {
            let rowCount = (overviewMetrics.count + 1) / 2
            VStack(spacing: 0) {
                ForEach(0..<rowCount, id: \.self) { row in
                    let leftIndex = row * 2
                    let rightIndex = leftIndex + 1

                    HStack(spacing: 0) {
                        bodyMetricCell(for: overviewMetrics[leftIndex])
                            .padding(.trailing, 12)

                        Rectangle()
                            .fill(MimiTheme.hairlineDivider)
                            .frame(width: 0.5)
                            .padding(.vertical, 6)

                        if rightIndex < overviewMetrics.count {
                            bodyMetricCell(for: overviewMetrics[rightIndex])
                                .padding(.leading, 12)
                        } else {
                            Spacer()
                                .frame(maxWidth: .infinity)
                                .padding(.leading, 12)
                        }
                    }
                    .padding(.vertical, 10)

                    if row < rowCount - 1 {
                        Rectangle()
                            .fill(MimiTheme.hairlineDivider)
                            .frame(height: 0.5)
                    }
                }
            }
        }
    }

    private func bodyMetricCell(for metric: BodyMetricType) -> some View {
        let summary = appState.metricSummaries[metric]
        let currentSample = summary?.currentSample
        let numberText = currentSample.map { String(format: "%.\(metric.decimalPlaces)f", $0.value) } ?? "--"
        let sourceText = currentSample?.sourceName ?? "暂无记录"
        let delta = summary?.todayDelta ?? summary?.weekDelta
        let historyValues = (summary?.history ?? [])
            .sorted { $0.measuredAt < $1.measuredAt }
            .suffix(10)
            .map(\.value)

        return NavigationLink {
            MetricDetailView(metricType: metric)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(metric.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    CompactSourcePill(sourceName: sourceText, accent: MimiTheme.bodyBlue)
                }

                HStack(alignment: .center, spacing: 6) {
                    MetricNumberDisplay(
                        valueText: numberText,
                        unitText: metric.unit
                    )

                    Spacer(minLength: 2)

                    if sparklineMetrics.contains(metric) {
                        if historyValues.count >= 2 {
                            MiniSparklineView(
                                values: historyValues,
                                color: MimiTheme.bodyBlue
                            )
                            .frame(width: 36, height: 18)
                        } else if let delta {
                            DeltaBadgeView(delta: delta, decimalPlaces: metric.decimalPlaces)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Today Status
    private var todayStatusCard: some View {
        let nut = appState.todayNutritionSummary
        let stepsVal = appState.metricSummaries[.steps]?.currentSample?.value ?? Double(appState.todayActivity?.steps ?? 0)
        let activeCal = appState.metricSummaries[.activeEnergy]?.currentSample?.value ?? (appState.todayActivity?.activeEnergyKcal ?? 0)
        let rhr = appState.metricSummaries[.restingHeartRate]?.currentSample?.value
        let latestSleep = appState.sleepRecords.first
        let todayWorkout = appState.workoutSessions.first { Calendar.current.isDateInToday($0.startedAt) }

        let stepsGoal: Double = 10000
        let activeCalGoal: Double = 500
        let stepsProgress = stepsVal > 0 ? stepsVal / stepsGoal : 0
        let activeCalProgress = activeCal > 0 ? activeCal / activeCalGoal : 0

        let workoutStatusText: String = todayWorkout.map { $0.isCompleted ? "已完成" : "进行中" }
            ?? (appState.activeWorkoutPlan != nil ? "待开始" : "未排期")
        let workoutProgress: Double = {
            if let todayWorkout {
                return todayWorkout.isCompleted ? 1.0 : 0.6
            }
            return appState.activeWorkoutPlan != nil ? 0.2 : 0.0
        }()

        return TechCard(title: "今日状态", subtitle: "实时统计") {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    ringStatTile(
                        title: "今日步数",
                        valueText: stepsVal > 0 ? "\(Int(stepsVal))" : "--",
                        unitText: "步",
                        progress: stepsProgress,
                        color: MimiTheme.nutritionGreen,
                        icon: "figure.walk"
                    )

                    ringStatTile(
                        title: "今日活动量",
                        valueText: activeCal > 0 ? "\(Int(activeCal))" : "--",
                        unitText: "kcal",
                        progress: activeCalProgress,
                        color: MimiTheme.trainingOrange,
                        icon: "flame.fill"
                    )

                    ringStatTile(
                        title: "今日训练",
                        valueText: workoutStatusText,
                        unitText: nil,
                        progress: workoutProgress,
                        color: MimiTheme.aiIndigo,
                        icon: "dumbbell.fill",
                        subtitle: todayWorkout?.title ?? appState.activeWorkoutPlan?.name
                    )
                }

                Rectangle()
                    .fill(MimiTheme.hairlineDivider)
                    .frame(height: 0.5)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    compactSubStat(
                        title: "饮食热量",
                        value: nut.totalCalories > 0 ? "\(Int(nut.totalCalories))" : "0",
                        unit: "kcal",
                        detail: "目标 \(Int(appState.nutritionTarget.dailyCalories))"
                    )
                    compactSubStat(
                        title: "蛋白质",
                        value: "\(Int(nut.totalProteinG))",
                        unit: "g",
                        detail: "目标 \(Int(appState.nutritionTarget.proteinGrams))g"
                    )
                    compactSubStat(
                        title: "碳水 / 脂肪",
                        value: "\(Int(nut.totalCarbsG))/\(Int(nut.totalFatG))",
                        unit: "g",
                        detail: "C / F"
                    )
                    compactSubStat(
                        title: "昨晚睡眠",
                        value: latestSleep.map { String(format: "%.1f", Double($0.totalMinutes) / 60.0) } ?? "--",
                        unit: "h",
                        detail: latestSleep.map { "恢复 \($0.recoveryScore)分" } ?? "暂无睡眠"
                    )
                    compactSubStat(
                        title: "静息心率",
                        value: rhr.map { "\(Int($0))" } ?? "--",
                        unit: "bpm",
                        detail: rhr == nil ? "待同步" : "HealthKit"
                    )
                    compactSubStat(
                        title: "目标完成",
                        value: "\(Int(min(100, nut.calorieCompletionRate * 100)))",
                        unit: "%",
                        detail: "热量进度"
                    )
                }
            }
        }
    }

    private func ringStatTile(
        title: String,
        valueText: String,
        unitText: String?,
        progress: Double,
        color: Color,
        icon: String,
        subtitle: String? = nil
    ) -> some View {
        VStack(spacing: 8) {
            ZStack {
                RingProgressView(progress: progress, lineWidth: 5.5, color: color)
                    .frame(width: 48, height: 48)

                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(color)
            }

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                MetricNumberDisplay(
                    valueText: valueText,
                    unitText: unitText,
                    font: .system(size: 16, weight: .bold, design: .rounded)
                )

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(MimiTheme.pageBackground.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func compactSubStat(title: String, value: String, unit: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            MetricNumberDisplay(
                valueText: value,
                unitText: unit,
                font: .system(size: 16, weight: .bold, design: .rounded)
            )

            Text(detail)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - AI Coach Card
    private var aiCoachCard: some View {
        TechCard(title: "AI 智能建议与提醒", subtitle: "基于真实本地数据") {
            VStack(alignment: .leading, spacing: 12) {
                if let latestInsight = appState.aiInsights.first {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(MimiTheme.aiIndigo)
                                .frame(width: 6, height: 6)
                            Text("最新 DeepSeek 分析 · \(latestInsight.category.rawValue)")
                                .font(.caption.bold())
                                .foregroundStyle(MimiTheme.aiIndigo)
                        }
                        Text(latestInsight.responseContent)
                            .font(.subheadline)
                            .foregroundStyle(MimiTheme.heroStart)
                            .lineLimit(4)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MimiTheme.aiIndigo.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if !appState.offlineAlerts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(appState.offlineAlerts, id: \.self) { alert in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(MimiTheme.warningAmber)
                                    .font(.caption)
                                    .padding(.top, 2)
                                Text(alert)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                NavigationLink {
                    AICoachView()
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 32, height: 32)
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text("进入 DeepSeek AI 私人教练")
                                .font(.system(size: 14, weight: .bold))
                            Text("分析 / 训练计划 / 营养问答")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.white.opacity(0.8))
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                    }
                    .padding(12)
                    .background(
                        LinearGradient(
                            colors: [MimiTheme.aiIndigo, MimiTheme.aiIndigo.opacity(0.85)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
