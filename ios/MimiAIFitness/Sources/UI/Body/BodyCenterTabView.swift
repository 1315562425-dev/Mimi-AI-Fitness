import SwiftUI
import Charts
import PhotosUI

enum BodySubSection: String, CaseIterable, Identifiable {
    case composition19 = "19项成分"
    case profile = "围度档案"
    case sleep = "睡眠恢复"
    case evolution = "进化照片"

    var id: String { rawValue }
}

struct BodyCenterTabView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedSection: BodySubSection = .composition19
    @State private var showImportSheet = false
    @State private var showManual19Sheet = false
    @State private var isBioNoticeExpanded = false

    private let rangeBarMetrics: Set<BodyMetricType> = [.weight, .bodyFatPercent, .bmi]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(alignment: .center) {
                    Text("身体成分与档案")
                        .font(MimiTheme.pageTitleFont)
                        .tracking(MimiTheme.pageTitleTracking)
                        .foregroundStyle(MimiTheme.heroStart)

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            showImportSheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.text.viewfinder")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("OCR")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(MimiTheme.cardBackground)
                            .foregroundStyle(MimiTheme.bodyBlue)
                            .clipShape(Capsule())
                            .shadow(color: MimiTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showManual19Sheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(MimiTheme.bodyBlue)
                                .clipShape(Circle())
                                .shadow(color: MimiTheme.bodyBlue.opacity(0.28), radius: 8, x: 0, y: 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)
                .background(MimiTheme.pageBackground)

                Picker("模块", selection: $selectedSection) {
                    ForEach(BodySubSection.allCases) { sec in
                        Text(sec.rawValue).tag(sec)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(MimiTheme.pageBackground)

                ScrollView {
                    VStack(spacing: MimiTheme.cardSpacing) {
                        NavigationLink {
                            PrivateHealthEntryView(db: appState.repository.db)
                        } label: {
                            privateHealthShieldBanner
                        }
                        .buttonStyle(.plain)

                        switch selectedSection {
                        case .composition19:
                            composition19Section
                        case .profile:
                            circumferenceProfileSection
                        case .sleep:
                            sleepRecoverySection
                        case .evolution:
                            evolutionPhotosSection
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 20)
                }
                .background(MimiTheme.pageBackground)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showImportSheet) {
                XiaomiScaleImportSheet()
            }
            .sheet(isPresented: $showManual19Sheet) {
                Manual19MetricsSheet()
            }
        }
    }

    private var privateHealthShieldBanner: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 42, height: 42)
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("男性私密健康档案")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Text("AES-GCM 本地加密保存 · 面容 ID 隐私保护")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.8))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.85))
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [MimiTheme.bodyBlue, Color(hex: 0x1E40AF)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
        .shadow(color: MimiTheme.bodyBlue.opacity(0.24), radius: 12, x: 0, y: 5)
    }

    private var bioImpedanceNoticePill: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isBioNoticeExpanded.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MimiTheme.warningAmber)
                    Text("体脂秤生物电阻抗估算提示")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MimiTheme.heroStart)
                    Spacer()
                    Image(systemName: isBioNoticeExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                if isBioNoticeExpanded {
                    Text("体脂秤指标属于生物电阻抗估算结果，不得直接作为医学检查结果；不同设备算法不同，系统已完整保留每条数据的设备来源。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(MimiTheme.warningAmber.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: isBioNoticeExpanded ? 16 : 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var composition19Section: some View {
        VStack(spacing: MimiTheme.cardSpacing) {
            bioImpedanceNoticePill

            let categories: [MetricCategory] = [.basic, .fat, .muscle, .composition, .metabolism]
            ForEach(categories, id: \.self) { category in
                let metrics = BodyMetricType.xiaomi19Metrics.filter { $0.category == category }
                TechCard(title: category.rawValue, subtitle: "\(metrics.count) 项") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(metrics) { metric in
                            let summary = appState.metricSummaries[metric]
                            let currentVal = summary?.currentSample?.value
                            let numberText = currentVal.map { String(format: "%.\(metric.decimalPlaces)f", $0) } ?? "--"
                            let deltaText: String = {
                                if let prev = summary?.previousSample, let cur = summary?.currentSample {
                                    let diff = cur.value - prev.value
                                    return String(format: "较上次 %+.2f", diff)
                                }
                                return summary?.currentSample?.sourceName ?? "暂无记录"
                            }()

                            NavigationLink {
                                MetricDetailView(metricType: metric)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(metric.displayName)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    MetricNumberDisplay(
                                        valueText: numberText,
                                        unitText: metric.unit
                                    )

                                    Text(deltaText)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(summary?.currentSample != nil ? MimiTheme.bodyBlue : .secondary)
                                        .lineLimit(1)

                                    if rangeBarMetrics.contains(metric) {
                                        metricRangeStatusBar(metric: metric, value: currentVal)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(MimiTheme.pageBackground.opacity(0.7))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if let latest = appState.bodyCompositions.first {
                TechCard(title: "最近一次体脂秤设备建议", subtitle: latest.measuredAt.formatted(date: .abbreviated, time: .shortened)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("来源：\(latest.sourceName)（\(latest.deviceName)）")
                            .font(.caption.bold())
                            .foregroundStyle(MimiTheme.bodyBlue)
                        if let std = latest.standardWeightKg {
                            Text("标准体重参考：\(String(format: "%.1f kg", std))").font(.subheadline)
                        }
                        if let bt = latest.bodyType {
                            Text("身体类型：\(bt)").font(.subheadline)
                        }
                        if let wc = latest.weightControlAdvice {
                            Text("体重控制建议：\(wc)").font(.caption).foregroundStyle(.secondary)
                        }
                        if let fc = latest.fatControlAdvice {
                            Text("脂肪控制建议：\(fc)").font(.caption).foregroundStyle(.secondary)
                        }
                        if let mc = latest.muscleControlAdvice {
                            Text("肌肉控制建议：\(mc)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func metricRangeStatusBar(metric: BodyMetricType, value: Double?) -> some View {
        let bounds: (low: Double, high: Double) = {
            switch metric {
            case .bmi:
                return (18.5, 24.0)
            case .bodyFatPercent:
                return appState.userProfile.gender == .female ? (18.0, 28.0) : (10.0, 20.0)
            case .weight:
                let heightM = max(appState.userProfile.heightCm / 100.0, 1.4)
                let stdLow = 18.5 * heightM * heightM
                let stdHigh = 24.0 * heightM * heightM
                return (stdLow, stdHigh)
            default:
                return (0, 100)
            }
        }()

        let statusInfo: (label: String, position: Double, color: Color)? = value.map { val in
            if val < bounds.low {
                let ratio = max(0.08, min(0.30, (val / max(bounds.low, 1)) * 0.33))
                return ("偏低", ratio, MimiTheme.bodyBlue)
            } else if val <= bounds.high {
                let span = max(bounds.high - bounds.low, 0.1)
                let ratio = 0.33 + ((val - bounds.low) / span) * 0.34
                return ("标准", ratio, MimiTheme.nutritionGreen)
            } else {
                let over = min(1.0, (val - bounds.high) / max(bounds.high * 0.35, 1))
                let ratio = 0.67 + over * 0.28
                return ("偏高", ratio, MimiTheme.trainingOrange)
            }
        }

        return VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    HStack(spacing: 2) {
                        Capsule().fill(MimiTheme.bodyBlue.opacity(0.35))
                        Capsule().fill(MimiTheme.nutritionGreen.opacity(0.55))
                        Capsule().fill(MimiTheme.trainingOrange.opacity(0.4))
                    }
                    .frame(height: 5)

                    if let statusInfo {
                        Circle()
                            .fill(statusInfo.color)
                            .frame(width: 9, height: 9)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: 1.5)
                            )
                            .offset(x: max(0, min(geo.size.width - 9, geo.size.width * statusInfo.position - 4.5)))
                    }
                }
            }
            .frame(height: 9)

            HStack {
                Text("偏低")
                Spacer()
                Text(statusInfo.map { "标准 · \($0.label)" } ?? "标准")
                    .foregroundStyle(statusInfo?.color ?? .secondary)
                    .fontWeight(statusInfo != nil ? .semibold : .regular)
                Spacer()
                Text("偏高")
            }
            .font(.system(size: 9))
            .foregroundStyle(.secondary)
        }
        .padding(.top, 2)
    }

    private var circumferenceProfileSection: some View {
        BodyProfileCircumferencesView()
    }

    private var sleepRecoverySection: some View {
        SleepRecoveryView()
    }

    private var evolutionPhotosSection: some View {
        BodyEvolutionArchiveView()
    }
}

// MARK: - 单项指标详情（历史记录 + 日/周/月/季度/年度趋势图 + 独立数据来源优先级管理 + AI 分析）

struct MetricDetailView: View {
    @EnvironmentObject private var appState: AppState
    let metricType: BodyMetricType

    @State private var selectedRange: TrendTimeRange = .month
    @State private var filterSourceId: String? = nil
    @State private var showSourcePrioritySheet = false
    @State private var editingSample: MetricSample?
    @State private var editValueText = ""
    @State private var editReason = ""
    @State private var showQuickAdd = false
    @State private var quickAddText = ""
    @State private var aiComment: String?
    @State private var isLoadingAI = false

    private var summary: MetricSummary? {
        try? appState.priorityEngine.summarize(metricType: metricType, filterSourceId: filterSourceId)
    }

    private var chartPoints: [MetricSample] {
        (try? appState.priorityEngine.trendPoints(for: metricType, range: selectedRange, filterSourceId: filterSourceId)) ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                currentOverviewCard
                trendChartCard
                multiSourceComparisonCard
                aiAnalysisCard
                historyListCard
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle(metricType.displayName)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("数据源") { showSourcePrioritySheet = true }
                Button {
                    quickAddText = ""
                    showQuickAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showSourcePrioritySheet) {
            MetricSourcePrioritySheet(metricType: metricType)
        }
        .alert("手动补充 \(metricType.displayName)", isPresented: $showQuickAdd) {
            TextField("输入数值 (\(metricType.unit))", text: $quickAddText)
                .keyboardType(.decimalPad)
            Button("保存") {
                if let val = Double(quickAddText) {
                    let sample = MetricSample(
                        metricType: metricType,
                        value: val,
                        measuredAt: Date(),
                        sourceId: DataSourceID.manualEntry.rawValue,
                        sourceName: "手动录入",
                        deviceName: "iPhone 手动录入",
                        importMethod: .manual,
                        isManual: true,
                        isVerified: true
                    )
                    appState.saveSingleMetricSample(sample)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .alert("修正数值（保留原始来源与修改审计）", isPresented: Binding(
            get: { editingSample != nil },
            set: { if !$0 { editingSample = nil } }
        )) {
            TextField("新数值", text: $editValueText).keyboardType(.decimalPad)
            TextField("修改原因（可选）", text: $editReason)
            Button("确认修改") {
                if let sample = editingSample, let newVal = Double(editValueText) {
                    try? appState.repository.updateSampleValue(sampleId: sample.id, newValue: newVal, reason: editReason.isEmpty ? nil : editReason)
                    appState.reloadAll()
                }
                editingSample = nil
            }
            Button("取消", role: .cancel) { editingSample = nil }
        }
    }

    private var currentOverviewCard: some View {
        let sum = summary
        return TechCard(title: "当前与周期变化", subtitle: sum?.currentSample?.measuredAt.formatted(date: .abbreviated, time: .shortened)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(sum?.currentSample.map { metricType.formatted($0.value) } ?? "--")
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    Spacer()
                    if let cur = sum?.currentSample {
                        SourceBadge(sourceName: cur.sourceName, isEstimate: metricType.isBioImpedanceEstimate)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    deltaBox("上次", value: sum?.previousSample.map { metricType.formatted($0.value) } ?? "--")
                    deltaBox("今日", value: sum?.todayDelta.map { String(format: "%+.2f", $0) } ?? "--")
                    deltaBox("本周", value: sum?.weekDelta.map { String(format: "%+.2f", $0) } ?? "--")
                    deltaBox("本月", value: sum?.monthDelta.map { String(format: "%+.2f", $0) } ?? "--")
                }

                if metricType.isBioImpedanceEstimate {
                    Text("提示：本项属于体脂秤生物电阻抗估算值，仅作趋势参考，不可替代医学检测。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func deltaBox(_ label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.monospacedDigit().bold()).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var trendChartCard: some View {
        TechCard(title: "趋势图表") {
            VStack(spacing: 12) {
                Picker("时间范围", selection: $selectedRange) {
                    ForEach(TrendTimeRange.allCases) { r in
                        Text(r.rawValue).tag(r)
                    }
                }
                .pickerStyle(.segmented)

                if chartPoints.isEmpty {
                    Text("当前时间范围内暂无数据")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(height: 160)
                        .frame(maxWidth: .infinity)
                } else {
                    Chart(chartPoints) { item in
                        LineMark(
                            x: .value("时间", item.measuredAt),
                            y: .value(metricType.displayName, item.value)
                        )
                        .foregroundStyle(MimiTheme.accentCyan)
                        PointMark(
                            x: .value("时间", item.measuredAt),
                            y: .value(metricType.displayName, item.value)
                        )
                        .foregroundStyle(MimiTheme.accentCyan)
                    }
                    .frame(height: 190)
                }
            }
        }
    }

    private var multiSourceComparisonCard: some View {
        let latestMap = summary?.allSourceLatest ?? [:]
        return TechCard(title: "多来源对比与筛选", subtitle: "不同设备互不覆盖") {
            VStack(alignment: .leading, spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        Button("全部启用来源") { filterSourceId = nil }
                            .buttonStyle(.bordered)
                            .tint(filterSourceId == nil ? MimiTheme.accentCyan : .secondary)
                        ForEach(Array(latestMap.keys.sorted()), id: \.self) { sid in
                            if let s = latestMap[sid] {
                                Button("\(s.sourceName): \(metricType.formatted(s.value))") {
                                    filterSourceId = (filterSourceId == sid) ? nil : sid
                                }
                                .buttonStyle(.bordered)
                                .tint(filterSourceId == sid ? MimiTheme.accentCyan : .secondary)
                            }
                        }
                    }
                }
                Text("说明：各来源数值独立保留，首页主显示值由「数据源优先级」决定，绝不直接叠加或覆盖原始记录。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var aiAnalysisCard: some View {
        TechCard(title: "AI 指标分析") {
            VStack(alignment: .leading, spacing: 10) {
                if let aiComment {
                    Text(aiComment).font(.subheadline)
                } else {
                    Text("可基于当前 \(metricType.displayName) 真实历史数据生成趋势解读与改善建议。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await runMetricAIAnalysis() }
                } label: {
                    HStack {
                        if isLoadingAI { ProgressView().padding(.trailing, 4) }
                        Text(isLoadingAI ? "分析中..." : "生成 DeepSeek AI 分析")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoadingAI)
            }
        }
    }

    private var historyListCard: some View {
        let items = summary?.history ?? []
        return TechCard(title: "完整历史记录", subtitle: "\(items.count) 条") {
            if items.isEmpty {
                Text("暂无历史记录").font(.subheadline).foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(items) { sample in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(metricType.formatted(sample.value))
                                    .font(.headline.monospacedDigit())
                                Text("\(sample.sourceName) · \(sample.deviceName)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(sample.measuredAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("修正") {
                                editingSample = sample
                                editValueText = String(sample.value)
                                editReason = ""
                            }
                            .buttonStyle(.bordered)
                            Button(role: .destructive) {
                                try? appState.repository.softDeleteSample(id: sample.id)
                                appState.reloadAll()
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.bordered)
                        }
                        Divider()
                    }
                }
            }
        }
    }

    private func runMetricAIAnalysis() async {
        guard let key = KeychainService.loadDeepSeekAPIKey() else {
            aiComment = "尚未配置 DeepSeek API Key，请前往「我的 → DeepSeek AI 设置」配置。"
            return
        }
        isLoadingAI = true
        defer { isLoadingAI = false }
        let ctx = appState.deepSeekService.buildContextPreview(
            profile: appState.userProfile,
            safety: appState.healthSafety,
            bodySummaries: appState.metricSummaries,
            recentWorkouts: appState.workoutSessions,
            todayNutrition: appState.todayNutritionSummary,
            nutritionTarget: appState.nutritionTarget,
            latestSleep: appState.sleepRecords.first,
            recentActivities: appState.dailyActivities
        )
        do {
            aiComment = try await appState.deepSeekService.askDeepSeek(
                apiKey: key,
                category: .bodyAnalysis,
                userQuestion: "请重点分析我的「\(metricType.displayName)」近期变化趋势、可能原因以及接下来的训练和饮食调整建议。",
                context: ctx
            )
        } catch {
            aiComment = error.localizedDescription
        }
    }
}

// MARK: - 单项指标独立数据来源与访问排序（可拖动排序 + 单独启停）

struct MetricSourcePrioritySheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let metricType: BodyMetricType

    @State private var prefs: [MetricSourcePreference] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("此设置仅针对「\(metricType.displayName)」生效，不会影响其他指标的数据来源优先级。停用来源不会删除其历史记录。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("拖动调整优先级（越靠前优先级越高）") {
                    ForEach($prefs) { $pref in
                        let srcName = DataSourceID(rawValue: pref.sourceId)?.displayName ?? pref.sourceId
                        Toggle(isOn: $pref.isEnabled) {
                            HStack {
                                Image(systemName: DataSourceID(rawValue: pref.sourceId)?.systemIconName ?? "circle")
                                    .foregroundStyle(MimiTheme.accentCyan)
                                VStack(alignment: .leading) {
                                    Text(srcName).font(.subheadline.bold())
                                    Text("优先级 #\(pref.priorityOrder + 1)").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onMove { from, to in
                        prefs.move(fromOffsets: from, toOffset: to)
                        for idx in prefs.indices {
                            prefs[idx].priorityOrder = idx
                        }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("数据来源与访问")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        try? appState.repository.saveSourcePreferences(prefs)
                        appState.reloadAll()
                        dismiss()
                    }
                }
            }
            .onAppear {
                prefs = (try? appState.priorityEngine.preferences(for: metricType)) ?? []
            }
        }
    }
}

// MARK: - 小米体脂秤截图 OCR 导入与 19 项完整确认页

struct XiaomiScaleImportSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var isRecognizing = false
    @State private var draftRecord: BodyCompositionRecord?
    @State private var recognizedLineCount = 0
    @State private var matchedCount = 0
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("选择小米体脂秤报告截图") {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("从相册选择小米体脂秤截图", systemImage: "photo.on.rectangle")
                    }
                    Button {
                        showCamera = true
                    } label: {
                        Label("使用相机拍摄报告", systemImage: "camera")
                    }
                }

                if isRecognizing {
                    Section {
                        HStack {
                            ProgressView()
                            Text("正在使用 Apple Vision OCR 识别 19 项身体指标...")
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red).font(.caption)
                    }
                }

                if let binding = Binding($draftRecord) {
                    Section("识别结果确认（已识别 \(matchedCount)/19 项，可修改任意数值）") {
                        DatePicker("测量时间", selection: binding.measuredAt)
                        ForEach(BodyMetricType.xiaomi19Metrics) { metric in
                            HStack {
                                Text(metric.displayName)
                                Spacer()
                                TextField("未识别", value: Binding(
                                    get: { binding.wrappedValue.value(for: metric) },
                                    set: { binding.wrappedValue.setValue($0, for: metric) }
                                ), format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 90)
                                Text(metric.unit).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
                            }
                        }
                    }

                    if let prev = appState.bodyCompositions.first {
                        Section("与上一次测量对比") {
                            if let curW = binding.wrappedValue.weightKg, let prevW = prev.weightKg {
                                Text(String(format: "体重变化: %+.2f kg (上次 %.2f kg)", curW - prevW, prevW))
                            }
                            if let curBF = binding.wrappedValue.bodyFatPercent, let prevBF = prev.bodyFatPercent {
                                Text(String(format: "体脂率变化: %+.2f%% (上次 %.2f%%)", curBF - prevBF, prevBF))
                            }
                            if let curM = binding.wrappedValue.muscleMassKg, let prevM = prev.muscleMassKg {
                                Text(String(format: "肌肉量变化: %+.2f kg (上次 %.2f kg)", curM - prevM, prevM))
                            }
                        }
                    }
                }
            }
            .navigationTitle("小米体脂秤 OCR 导入")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确认保存") {
                        if let rec = draftRecord {
                            appState.saveBodyComposition(rec)
                            dismiss()
                        }
                    }
                    .disabled(draftRecord == nil)
                }
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await runOCR(on: image)
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePickerView(sourceType: .camera) { image in
                    Task { await runOCR(on: image) }
                }
            }
        }
    }

    private func runOCR(on image: UIImage) async {
        isRecognizing = true
        errorMessage = nil
        defer { isRecognizing = false }
        do {
            let result = try await appState.ocrService.recognizeBodyReport(from: image)
            draftRecord = result.record
            recognizedLineCount = result.recognizedLines.count
            matchedCount = result.matchedMetricCount
            if result.matchedMetricCount == 0 {
                errorMessage = "未在图片中匹配到体脂秤指标文本，请手动核对填写或换用更清晰的截图。"
            }
        } catch {
            errorMessage = "OCR 识别失败: \(error.localizedDescription)"
        }
    }
}

// MARK: - 手动录入全部 19 项小米体脂秤指标（允许部分填写，未填不造假）

struct Manual19MetricsSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var record = BodyCompositionRecord(
        deviceName: "小米体脂秤（手动录入）",
        sourceId: DataSourceID.manualEntry.rawValue,
        sourceName: "手动录入",
        importMethod: .manual
    )

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("支持只填写部分已知指标，未填写的字段将保持为空，绝不自动填入虚假数值。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    DatePicker("测量时间", selection: $record.measuredAt)
                }

                Section("19 项身体成分指标") {
                    ForEach(BodyMetricType.xiaomi19Metrics) { metric in
                        HStack {
                            Text(metric.displayName)
                            Spacer()
                            TextField("选填", value: Binding(
                                get: { record.value(for: metric) },
                                set: { record.setValue($0, for: metric) }
                            ), format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            Text(metric.unit).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
                        }
                    }
                }
            }
            .navigationTitle("手动录入身体成分")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        appState.saveBodyComposition(record)
                        dismiss()
                    }
                }
            }
        }
    }
}
