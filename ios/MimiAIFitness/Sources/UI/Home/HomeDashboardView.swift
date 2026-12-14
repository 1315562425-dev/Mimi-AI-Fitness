import SwiftUI

struct HomeDashboardView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showMeasureSheet = false
    @State private var showQuickMealSheet = false
    @State private var showQuickWorkoutSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    quickActionsBar

                    bodyMetricsCard

                    todayStatusCard

                    aiCoachCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("咪咪 AI 健身")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await appState.syncHealthKit() }
                    } label: {
                        if appState.isSyncingHealthKit {
                            ProgressView()
                        } else {
                            Label("同步健康", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                }
            }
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

    private var quickActionsBar: some View {
        HStack(spacing: 10) {
            quickButton(title: "测量身体", subtitle: "上传体脂秤", icon: "scalemass.fill", color: MimiTheme.accentCyan) {
                showMeasureSheet = true
            }
            quickButton(title: "记录饮食", subtitle: "拍照/录入", icon: "camera.viewfinder", color: MimiTheme.accentEmerald) {
                showQuickMealSheet = true
            }
            quickButton(title: "开始训练", subtitle: "今日计划", icon: "play.fill", color: MimiTheme.accentAmber) {
                showQuickWorkoutSheet = true
            }
        }
    }

    private func quickButton(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(MimiTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var bodyMetricsCard: some View {
        TechCard(title: "身体数据总览", subtitle: "按指标优先级显示") {
            let metrics: [BodyMetricType] = [
                .weight, .bodyFatPercent, .fatMass, .muscleMass,
                .skeletalMuscleMass, .bmi, .waistCircumference, .bodyScore
            ]
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(metrics) { metric in
                    let summary = appState.metricSummaries[metric]
                    let valText = summary?.currentSample.map { metric.formatted($0.value) } ?? "--"
                    let sourceText = summary?.currentSample?.sourceName ?? "暂无记录"
                    NavigationLink {
                        MetricDetailView(metricType: metric)
                    } label: {
                        MetricTile(
                            title: metric.displayName,
                            valueText: valText,
                            subtitle: sourceText,
                            accent: MimiTheme.accentCyan
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var todayStatusCard: some View {
        let nut = appState.todayNutritionSummary
        let stepsVal = appState.metricSummaries[.steps]?.currentSample?.value ?? Double(appState.todayActivity?.steps ?? 0)
        let activeCal = appState.metricSummaries[.activeEnergy]?.currentSample?.value ?? (appState.todayActivity?.activeEnergyKcal ?? 0)
        let rhr = appState.metricSummaries[.restingHeartRate]?.currentSample?.value
        let latestSleep = appState.sleepRecords.first
        let todayWorkout = appState.workoutSessions.first { Calendar.current.isDateInToday($0.startedAt) }

        return TechCard(title: "今日状态", subtitle: "实时统计") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                MetricTile(title: "今日步数", valueText: stepsVal > 0 ? "\(Int(stepsVal))" : "--", subtitle: "步", accent: MimiTheme.accentEmerald)
                MetricTile(title: "今日活动量", valueText: activeCal > 0 ? "\(Int(activeCal))" : "--", subtitle: "kcal", accent: MimiTheme.accentAmber)
                MetricTile(
                    title: "今日训练",
                    valueText: todayWorkout.map { $0.isCompleted ? "已完成" : "进行中" } ?? (appState.activeWorkoutPlan != nil ? "待开始" : "未排期"),
                    subtitle: todayWorkout?.title ?? appState.activeWorkoutPlan?.name,
                    accent: MimiTheme.accentViolet
                )
                MetricTile(title: "饮食热量", valueText: nut.totalCalories > 0 ? "\(Int(nut.totalCalories))" : "0", subtitle: "目标 \(Int(appState.nutritionTarget.dailyCalories))", accent: MimiTheme.accentEmerald)
                MetricTile(title: "蛋白质", valueText: "\(Int(nut.totalProteinG))g", subtitle: "目标 \(Int(appState.nutritionTarget.proteinGrams))g", accent: MimiTheme.accentCyan)
                MetricTile(title: "碳水 / 脂肪", valueText: "\(Int(nut.totalCarbsG))/\(Int(nut.totalFatG))g", subtitle: "C / F", accent: MimiTheme.accentAmber)
                MetricTile(
                    title: "昨晚睡眠",
                    valueText: latestSleep.map { String(format: "%.1fh", Double($0.totalMinutes) / 60.0) } ?? "--",
                    subtitle: latestSleep.map { "恢复 \($0.recoveryScore)分" } ?? "暂无睡眠",
                    accent: MimiTheme.accentViolet
                )
                MetricTile(
                    title: "静息心率",
                    valueText: rhr.map { "\(Int($0)) bpm" } ?? "--",
                    subtitle: rhr == nil ? "待同步" : "HealthKit",
                    accent: MimiTheme.accentCoral
                )
                MetricTile(
                    title: "目标完成",
                    valueText: "\(Int(min(100, nut.calorieCompletionRate * 100)))%",
                    subtitle: "热量进度",
                    accent: MimiTheme.accentEmerald
                )
            }
        }
    }

    private var aiCoachCard: some View {
        TechCard(title: "AI 智能建议与提醒", subtitle: "基于真实本地数据") {
            VStack(alignment: .leading, spacing: 10) {
                if let latestInsight = appState.aiInsights.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("最新 DeepSeek 分析（\(latestInsight.category.rawValue)）")
                            .font(.caption.bold())
                            .foregroundStyle(MimiTheme.accentCyan)
                        Text(latestInsight.responseContent)
                            .font(.subheadline)
                            .lineLimit(4)
                    }
                    .padding(10)
                    .background(MimiTheme.accentCyan.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                ForEach(appState.offlineAlerts, id: \.self) { alert in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(MimiTheme.accentAmber)
                            .font(.caption)
                            .padding(.top, 2)
                        Text(alert)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                NavigationLink {
                    AICoachView()
                } label: {
                    HStack {
                        Image(systemName: "brain.head.profile")
                        Text("进入 DeepSeek AI 私人教练（分析 / 计划 / 问答）")
                            .font(.subheadline.bold())
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .padding(12)
                    .background(MimiTheme.accentCyan.opacity(0.15))
                    .foregroundStyle(MimiTheme.accentCyan)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}
