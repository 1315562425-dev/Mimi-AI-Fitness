import SwiftUI
import UniformTypeIdentifiers

struct ProfileTabView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isDeepSeekConnected = false

    private var currentStageGoalText: String {
        if let activeGoal = appState.goals.first(where: { !$0.isCompleted }) ?? appState.goals.first {
            return "\(activeGoal.metricType.displayName)目标 \(activeGoal.metricType.formatted(activeGoal.targetValue))"
        }
        if let activePlan = appState.activeWorkoutPlan {
            return activePlan.style.rawValue
        }
        return "健康体魄管理"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MimiTheme.cardSpacing) {
                    HStack {
                        Text("我的")
                            .font(MimiTheme.pageTitleFont)
                            .tracking(MimiTheme.pageTitleTracking)
                            .foregroundStyle(MimiTheme.heroStart)
                        Spacer()
                    }
                    .padding(.top, 4)

                    sportsProfileCard

                    managementCenterCard

                    privacyNoticeCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(MimiTheme.pageBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                isDeepSeekConnected = KeychainService.loadDeepSeekAPIKey() != nil
            }
        }
    }

    private var sportsProfileCard: some View {
        ZStack(alignment: .topTrailing) {
            MimiTheme.heroGradient

            Circle()
                .fill(MimiTheme.aiIndigo.opacity(0.24))
                .frame(width: 140, height: 140)
                .blur(radius: 36)
                .offset(x: 30, y: -30)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [MimiTheme.aiIndigo, MimiTheme.bodyBlue],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)
                        Image(systemName: "person.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(appState.userProfile.name)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)

                        HStack(spacing: 6) {
                            profileTagPill(appState.userProfile.gender.rawValue)
                            profileTagPill("\(appState.userProfile.age)岁")
                            profileTagPill("\(String(format: "%.0f", appState.userProfile.heightCm))cm")
                        }
                    }

                    Spacer()
                }

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 0.5)

                HStack(spacing: 8) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MimiTheme.nutritionGreen)
                    Text("当前阶段目标：\(currentStageGoalText)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                    Spacer()
                }
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
        .shadow(color: MimiTheme.heroStart.opacity(0.16), radius: 12, x: 0, y: 6)
    }

    private func profileTagPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.14))
            .foregroundStyle(Color.white.opacity(0.92))
            .clipShape(Capsule())
    }

    private var managementCenterCard: some View {
        TechCard(title: "核心管理中心") {
            VStack(spacing: 0) {
                NavigationLink {
                    DataSourceCenterView()
                } label: {
                    managementRow(
                        title: "数据来源与权限",
                        subtitle: "Apple 健康 · 体脂秤 · OCR",
                        icon: "externaldrive.connected.to.line.below.fill",
                        iconBg: MimiTheme.bodyBlue
                    )
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    AICoachView()
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [MimiTheme.aiIndigo, Color(hex: 0x818CF8)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 36, height: 36)
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("DeepSeek AI 私人教练")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(MimiTheme.heroStart)
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(isDeepSeekConnected ? MimiTheme.nutritionGreen : Color.secondary.opacity(0.5))
                                    .frame(width: 6, height: 6)
                                Text(isDeepSeekConnected ? "已连接 · Keychain 加密" : "未配置 API Key")
                                    .font(.caption)
                                    .foregroundStyle(isDeepSeekConnected ? MimiTheme.nutritionGreen : .secondary)
                            }
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary.opacity(0.7))
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    GoalsManagementView()
                } label: {
                    managementRow(
                        title: "目标管理",
                        subtitle: "体重 / 体脂 / 热量目标",
                        icon: "target",
                        iconBg: MimiTheme.trainingOrange
                    )
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    HealthSafetyView()
                } label: {
                    managementRow(
                        title: "健康安全与个性化限制",
                        subtitle: "伤病禁忌与安全阈值",
                        icon: "cross.case.fill",
                        iconBg: MimiTheme.nutritionGreen
                    )
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    DataManagementView()
                } label: {
                    managementRow(
                        title: "数据管理中心",
                        subtitle: "本地备份 / 导出 / 回收站",
                        icon: "archivebox.fill",
                        iconBg: Color(hex: 0x64748B)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func managementRow(
        title: String,
        subtitle: String,
        icon: String,
        iconBg: Color
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(iconBg)
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(MimiTheme.heroStart)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary.opacity(0.7))
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(MimiTheme.hairlineDivider)
            .frame(height: 0.5)
            .padding(.leading, 48)
    }

    private var privacyNoticeCard: some View {
        TechCard(title: "架构与隐私说明") {
            VStack(alignment: .leading, spacing: 6) {
                Text("• 基础功能完全离线可用，所有健康数据默认保存在本机 SQLite 数据库。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("• DeepSeek AI 仅作为分析服务，绝不伪装为原始健康数据来源；调用前可预览发送摘要。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 全面扩展版数据来源与权限中心（7 大分类 + 10 个来源 + HealthKit 诊断 + 同步历史 + 指标级优先级）

struct DataSourceCenterView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedPriorityMetric: BodyMetricType = .weight
    @State private var showPrioritySheet = false
    @State private var importTargetSource: DataSourceInfo?
    @State private var showGeneralOCR = false
    @State private var showManual19 = false

    private let priorityConfigurableMetrics: [BodyMetricType] = [
        .weight, .bodyFatPercent, .bmi, .leanBodyMass,
        .muscleMass, .skeletalMuscleMass, .steps, .walkingDistance,
        .activeEnergy, .restingHeartRate, .hrv, .bloodOxygen,
        .bloodGlucose, .sleepDurationMinutes, .waistCircumference
    ]

    private func sources(in category: DataSourceCategory) -> [DataSourceInfo] {
        appState.dataSources.filter { DataSourceID(rawValue: $0.sourceId)?.category == category }
    }

    var body: some View {
        List {
            // 顶部数据概览区域（现代 iOS 原生设计风格）
            Section {
                topOverviewCard
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            ForEach(DataSourceCategory.allCases) { category in
                let items = sources(in: category)
                if !items.isEmpty {
                    Section(category.rawValue) {
                        ForEach(items) { src in
                            sourceRow(src)
                        }
                    }
                }
            }

            // HealthKit 授权与顺序查询诊断
            Section("HealthKit 授权与读取诊断（仅读取）") {
                let diag = appState.healthKitDiagnostic
                LabeledContent("HealthKit 是否可用", value: diag.isHealthKitAvailable ? "是" : "否")
                LabeledContent("HKHealthStore 初始化", value: diag.isStoreInitialized ? "成功" : "未初始化")
                LabeledContent("当前阶段状态", value: diag.authPhase.rawValue)
                LabeledContent("授权请求是否执行", value: diag.authExecuted ? "已执行" : "未执行")
                if let authSuccess = diag.authSuccess {
                    LabeledContent("授权 completion 成功", value: authSuccess ? "是" : "否")
                }
                if diag.requestedTypeCount > 0 {
                    LabeledContent("请求数据类型数量", value: "\(diag.requestedTypeCount) 类")
                }
                if let reqAt = diag.requestedAt {
                    LabeledContent("请求时间", value: reqAt.formatted(date: .abbreviated, time: .standard))
                }
                if let rawErr = diag.authRawError {
                    Text("授权原始错误：\(rawErr)")
                        .font(.caption)
                        .foregroundStyle(MimiTheme.accentCoral)
                }

                if !diag.metricResults.isEmpty {
                    ForEach(diag.metricResults) { m in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(m.metricName).font(.caption.bold())
                                Spacer()
                                Text(m.statusText)
                                    .font(.caption2.bold())
                                    .foregroundStyle(m.rawError != nil ? MimiTheme.accentCoral : (m.sampleCount > 0 ? MimiTheme.accentEmerald : .secondary))
                            }
                            Text("条数: \(m.sampleCount)\(m.latestValueText.map { " · 最新: \($0)" } ?? "")")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if let err = m.rawError {
                                Text("错误: \(err)").font(.caption2).foregroundStyle(MimiTheme.accentCoral)
                            }
                        }
                    }
                }
            }

            // 3. 数据同步历史
            Section("3. 数据同步历史") {
                if appState.syncHistory.isEmpty {
                    Text("暂无 Apple 健康同步记录，请在真实 iPhone 上点击上方「授权并同步」。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.syncHistory.prefix(10)) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(item.state.displayName)
                                    .font(.caption.bold())
                                    .foregroundStyle(colorForState(item.state))
                                Spacer()
                                Text(item.syncedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text("读取 \(item.readCount) 条，新增入库 \(item.insertedCount) 条")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(item.message)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }

            // 4. 各指标数据来源优先级
            Section("4. 各指标数据来源优先级（切换不删历史）") {
                Picker("选择身体指标", selection: $selectedPriorityMetric) {
                    ForEach(priorityConfigurableMetrics) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                Button {
                    showPrioritySheet = true
                } label: {
                    Label("调整「\(selectedPriorityMetric.displayName)」来源优先级", systemImage: "arrow.up.arrow.down")
                }
            }
        }
        .navigationTitle("数据来源与权限")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("刷新") { appState.reloadAll() }
            }
        }
        .sheet(isPresented: $showPrioritySheet) {
            MetricSourcePrioritySheet(metricType: selectedPriorityMetric)
        }
        .sheet(item: $importTargetSource) { src in
            UniversalFileImportSheet(targetSourceId: src.sourceId, targetSourceName: src.sourceName)
        }
        .sheet(isPresented: $showGeneralOCR) {
            GeneralOCRImportSheet()
        }
        .sheet(isPresented: $showManual19) {
            Manual19MetricsSheet()
        }
        .task {
            if appState.healthKitDiagnostic.authPhase == .notRequested && appState.healthKitService.isHealthDataAvailable {
                await appState.syncHealthKit(showBanner: false)
            } else {
                await appState.refreshOnForegroundIfAuthorized()
            }
        }
    }

    private var topOverviewCard: some View {
        let connectedCount = appState.dataSources.filter {
            $0.connectionState == .connected || $0.connectionState == .syncSucceeded || $0.connectionState == .noData || $0.connectionState == .partiallyAvailable
        }.count
        let availableCount = appState.dataSources.filter { $0.connectionState != .disabled && $0.connectionState != .unconfigured }.count
        let totalRecords = appState.dataSources.reduce(0) { $0 + $1.recordCount }
        let latestSync = appState.syncHistory.first

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("健康数据汇总中心")
                        .font(.title3.bold())
                    Text("多设备与本地记录统一去重聚合")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await appState.syncHealthKit() }
                } label: {
                    HStack(spacing: 4) {
                        if appState.isSyncingHealthKit {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(appState.isSyncingHealthKit ? "同步中" : "立即同步")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(appState.isSyncingHealthKit)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                MetricTile(title: "已连接 / 可用来源", valueText: "\(connectedCount) / \(availableCount)", subtitle: "共 \(appState.dataSources.count) 类来源", accent: MimiTheme.accentEmerald)
                MetricTile(title: "已汇总记录数", valueText: "\(totalRecords) 条", subtitle: "保留原始设备溯源", accent: MimiTheme.accentCyan)
                MetricTile(
                    title: "最近同步时间",
                    valueText: latestSync?.syncedAt.formatted(date: .omitted, time: .shortened) ?? "尚未同步",
                    subtitle: latestSync?.syncedAt.formatted(date: .abbreviated, time: .omitted) ?? "点击立即同步",
                    accent: MimiTheme.accentViolet
                )
                MetricTile(
                    title: "最近同步条数",
                    valueText: latestSync.map { "\($0.readCount) 条" } ?? "--",
                    subtitle: latestSync.map { "新增入库 \($0.insertedCount) 条" } ?? "等待首次同步",
                    accent: MimiTheme.accentAmber
                )
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [MimiTheme.accentCyan.opacity(0.14), MimiTheme.cardBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(MimiTheme.accentCyan.opacity(0.25), lineWidth: 1)
        )
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func sourceRow(_ src: DataSourceInfo) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink {
                if src.sourceId == DataSourceID.miHome.rawValue {
                    MiHomeDetailView(source: src)
                } else {
                    DataSourceDetailView(source: src)
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(iconTint(for: src.sourceId).opacity(0.16))
                            .frame(width: 38, height: 38)
                        Image(systemName: src.iconName)
                            .font(.title3)
                            .foregroundStyle(iconTint(for: src.sourceId))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(src.sourceName).font(.subheadline.bold())
                        Text(src.deviceName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Text("支持：\(src.supportedMetrics.prefix(4).map(\.displayName).joined(separator: "、"))等 · \(src.recordCount) 条")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if let lastSync = src.lastSyncAt {
                            Text("最近同步：\(lastSync.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(src.connectionState.displayName)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(colorForState(src.connectionState).opacity(0.15))
                        .foregroundStyle(colorForState(src.connectionState))
                        .clipShape(Capsule())
                }
            }

            if src.sourceId == DataSourceID.miHome.rawValue {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("官方直连").font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        Text("未具备开放资格（仅生态链/合作企业）").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Apple 健康中转").font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        Text(src.connectionState.displayName).font(.caption2.bold()).foregroundStyle(colorForState(src.connectionState))
                    }
                    HStack {
                        Text("文件导入 / OCR").font(.caption2).foregroundStyle(.secondary)
                        Spacer()
                        Text("本地可用").font(.caption2.bold()).foregroundStyle(MimiTheme.accentEmerald)
                    }
                }
                .padding(8)
                .background(Color.primary.opacity(0.035))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            // 快捷连接 / 导入入口
            HStack(spacing: 8) {
                if src.sourceId == DataSourceID.appleHealth.rawValue || src.sourceId == DataSourceID.appleWatch.rawValue || src.sourceId == DataSourceID.miHome.rawValue {
                    Button {
                        Task { await appState.syncHealthKit() }
                    } label: {
                        Label(src.connectionState == .awaitingAuthorization ? "授权并同步" : "立即同步", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(appState.isSyncingHealthKit || src.connectionState == .disabled)
                }
                if src.sourceId == DataSourceID.miHome.rawValue {
                    Button {
                        importTargetSource = src
                    } label: {
                        Label("文件导入", systemImage: "doc.badge.plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else if src.sourceId == DataSourceID.xiaomiHealth.rawValue
                            || src.sourceId == DataSourceID.huaweiHealth.rawValue
                            || src.sourceId == DataSourceID.garmin.rawValue
                            || src.sourceId == DataSourceID.fitbit.rawValue
                            || src.sourceId == DataSourceID.otherSmartScale.rawValue
                            || src.sourceId == DataSourceID.otherWearables.rawValue
                            || src.sourceId == DataSourceID.fileImport.rawValue {
                    Button {
                        importTargetSource = src
                    } label: {
                        Label("导入 CSV / JSON / TXT", systemImage: "doc.badge.plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else if src.sourceId == DataSourceID.xiaomiScale.rawValue || src.sourceId == DataSourceID.visionOCR.rawValue {
                    Button {
                        showGeneralOCR = true
                    } label: {
                        Label("图片 OCR 识别", systemImage: "doc.text.viewfinder")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else if src.sourceId == DataSourceID.manualEntry.rawValue {
                    Button {
                        showManual19 = true
                    } label: {
                        Label("手动录入", systemImage: "square.and.pencil")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func iconTint(for sourceId: String) -> Color {
        switch sourceId {
        case DataSourceID.appleHealth.rawValue: return MimiTheme.accentCoral
        case DataSourceID.appleWatch.rawValue: return MimiTheme.accentCyan
        case DataSourceID.miHome.rawValue: return MimiTheme.accentEmerald
        case DataSourceID.xiaomiHealth.rawValue, DataSourceID.xiaomiScale.rawValue: return MimiTheme.accentAmber
        case DataSourceID.visionOCR.rawValue, DataSourceID.fileImport.rawValue: return MimiTheme.accentViolet
        default: return MimiTheme.accentCyan
        }
    }

    private func colorForState(_ state: DataSourceConnectionState) -> Color {
        switch state {
        case .connected, .syncSucceeded: return MimiTheme.accentEmerald
        case .unconfigured, .disconnected: return .secondary
        case .awaitingAuthorization, .partiallyAvailable, .manualOnly, .indirectOnly: return MimiTheme.accentAmber
        case .syncing: return MimiTheme.accentCyan
        case .noData: return MimiTheme.accentViolet
        case .syncFailed: return MimiTheme.accentCoral
        case .disabled: return .gray
        }
    }
}

// MARK: - 米家（Mi Home）专属详情与间接同步页面

struct MiHomeDetailView: View {
    @EnvironmentObject private var appState: AppState
    @State var source: DataSourceInfo
    @State private var showFileImport = false
    @State private var showOCR = false
    @State private var showManual = false

    private let supportedDevices = [
        "小米体重秤 S200",
        "小米体脂秤 S400",
        "小米体脂秤 S400 Pro",
        "小米八电极体脂秤 S800",
        "其他兼容米家健康设备"
    ]

    var body: some View {
        Form {
            Section("米家三通道状态（如实展示）") {
                LabeledContent("官方直连", value: "未具备资格（仅对小米生态链/合作伙伴开放）")
                LabeledContent("Apple 健康中转", value: source.connectionState.displayName)
                LabeledContent("文件导入 / OCR", value: "本地可用（CSV / JSON / TXT / 图片）")
                LabeledContent("已读取米家记录", value: "\(source.recordCount) 条")
                LabeledContent("最近同步时间", value: source.lastSyncAt?.formatted(date: .abbreviated, time: .shortened) ?? "尚未同步")
            }

            Section("支持设备型号（按实际设备支持读取）") {
                ForEach(supportedDevices, id: \.self) { dev in
                    HStack {
                        Image(systemName: "scalemass.fill").foregroundStyle(MimiTheme.accentEmerald)
                        Text(dev).font(.subheadline)
                    }
                }
                Text("支持指标：体重、BMI、体脂率、肌肉量、骨骼肌量、水分率、内脏脂肪等级、基础代谢率及其他设备实际写入的指标。型号不支持的指标不会显示为已同步。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Section("授权设置说明（无需输入小米账号密码）") {
                Text("1. 打开 iPhone 上的「米家」App，完成体脂秤/体重秤测量并同步。\n2. 在米家 App「我的 → 设置/隐私权限」中开启「Apple 健康」数据写入权限。\n3. 回到 Mimi-AI-Fitness 点击下方「立即同步」，系统将自动识别米家写入的记录并标记为「米家」。\n注：若 HealthKit 未提供原始米家来源标识，系统将如实标记为「Apple 健康」，绝不伪造米家来源。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("同步与替代导入方式") {
                Button {
                    Task {
                        await appState.syncHealthKit()
                        if let updated = appState.dataSources.first(where: { $0.sourceId == DataSourceID.miHome.rawValue }) {
                            source = updated
                        }
                    }
                } label: {
                    HStack {
                        Label("立即通过 Apple 健康同步", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if appState.isSyncingHealthKit { ProgressView() }
                    }
                }
                .disabled(appState.isSyncingHealthKit)

                Button { showOCR = true } label: {
                    Label("上传体脂秤报告截图（Vision OCR）", systemImage: "doc.text.viewfinder")
                }
                Button { showFileImport = true } label: {
                    Label("导入 CSV / JSON / TXT 文件", systemImage: "doc.badge.plus")
                }
                Button { showManual = true } label: {
                    Label("手动录入 19 项身体成分", systemImage: "square.and.pencil")
                }
            }

            Section("连接问题诊断与历史") {
                Text(source.lastSyncMessage ?? "米家暂无官方第三方 iOS 开放直连 API，当前通过 Apple 健康间接同步。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                NavigationLink {
                    SourceHistoryView(sourceId: DataSourceID.miHome.rawValue, sourceName: "米家")
                } label: {
                    Label("查看已读取的米家历史记录（\(source.recordCount) 条）", systemImage: "clock.arrow.circlepath")
                }
            }
        }
        .navigationTitle("米家（Mi Home）")
        .sheet(isPresented: $showFileImport) {
            UniversalFileImportSheet(targetSourceId: DataSourceID.miHome.rawValue, targetSourceName: "米家")
        }
        .sheet(isPresented: $showOCR) {
            XiaomiScaleImportSheet()
        }
        .sheet(isPresented: $showManual) {
            Manual19MetricsSheet()
        }
    }
}

struct DataSourceDetailView: View {
    @EnvironmentObject private var appState: AppState
    @State var source: DataSourceInfo
    @State private var showFileImport = false
    @State private var showOCR = false
    @State private var showManual = false

    private var isAppleHealthBacked: Bool {
        source.sourceId == DataSourceID.appleHealth.rawValue || source.sourceId == DataSourceID.appleWatch.rawValue
    }

    var body: some View {
        Form {
            Section("来源概览") {
                LabeledContent("来源名称", value: source.sourceName)
                LabeledContent("说明", value: source.deviceName)
                LabeledContent("当前状态", value: source.connectionState.displayName)
                LabeledContent("已记录条数", value: "\(source.recordCount) 条")
                LabeledContent("最近同步时间", value: source.lastSyncAt?.formatted(date: .abbreviated, time: .shortened) ?? "尚未同步")
            }

            Section("权限与状态说明") {
                LabeledContent("读取权限", value: source.readPermission.displayName)
                LabeledContent("写入权限", value: source.writePermission.displayName)
                if let msg = source.lastSyncMessage {
                    Text(msg).font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("支持的数据类型") {
                Text(source.supportedMetrics.map(\.displayName).joined(separator: "、"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("历史数据") {
                NavigationLink {
                    SourceHistoryView(sourceId: source.sourceId, sourceName: source.sourceName)
                } label: {
                    Label("查看该来源历史数据（\(source.recordCount) 条）", systemImage: "clock.arrow.circlepath")
                }
            }

            Section("操作入口") {
                if isAppleHealthBacked {
                    Button {
                        Task {
                            await appState.syncHealthKit()
                            if let updated = appState.dataSources.first(where: { $0.sourceId == source.sourceId }) {
                                source = updated
                            }
                        }
                    } label: {
                        HStack {
                            Label(source.connectionState == .awaitingAuthorization ? "授权并同步 HealthKit" : "手动立即同步 / 重试", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if appState.isSyncingHealthKit { ProgressView() }
                        }
                    }
                    .disabled(appState.isSyncingHealthKit || source.connectionState == .disabled)
                }

                if source.sourceId == DataSourceID.xiaomiHealth.rawValue
                    || source.sourceId == DataSourceID.xiaomiScale.rawValue
                    || source.sourceId == DataSourceID.otherSmartScale.rawValue
                    || source.sourceId == DataSourceID.otherWearables.rawValue
                    || source.sourceId == DataSourceID.fileImport.rawValue {
                    Button { showFileImport = true } label: {
                        Label("导入 CSV / JSON / TXT 文件", systemImage: "doc.badge.plus")
                    }
                }

                if source.sourceId == DataSourceID.xiaomiScale.rawValue
                    || source.sourceId == DataSourceID.otherSmartScale.rawValue
                    || source.sourceId == DataSourceID.visionOCR.rawValue {
                    Button { showOCR = true } label: {
                        Label("上传报告图片 OCR 识别", systemImage: "doc.text.viewfinder")
                    }
                }

                if source.sourceId == DataSourceID.manualEntry.rawValue || source.sourceId == DataSourceID.xiaomiScale.rawValue {
                    Button { showManual = true } label: {
                        Label("手动录入身体数据", systemImage: "square.and.pencil")
                    }
                }

                if source.sourceId != DataSourceID.manualEntry.rawValue && source.sourceId != DataSourceID.appInternal.rawValue {
                    Button(source.connectionState == .disabled ? "重新启用此来源" : "停用此来源（保留历史数据）") {
                        var updated = source
                        updated.connectionState = (source.connectionState == .disabled)
                            ? (isAppleHealthBacked ? .awaitingAuthorization : .manualOnly)
                            : .disabled
                        try? appState.repository.saveDataSourceState(updated)
                        source = updated
                        appState.reloadAll()
                    }
                    .foregroundStyle(source.connectionState == .disabled ? MimiTheme.accentEmerald : MimiTheme.accentCoral)
                }
            }
        }
        .navigationTitle(source.sourceName)
        .sheet(isPresented: $showFileImport) {
            UniversalFileImportSheet(targetSourceId: source.sourceId, targetSourceName: source.sourceName)
        }
        .sheet(isPresented: $showOCR) {
            GeneralOCRImportSheet()
        }
        .sheet(isPresented: $showManual) {
            Manual19MetricsSheet()
        }
    }
}

struct SourceHistoryView: View {
    @EnvironmentObject private var appState: AppState
    let sourceId: String
    let sourceName: String
    @State private var samples: [MetricSample] = []

    var body: some View {
        List {
            if samples.isEmpty {
                Text("暂无来自「\(sourceName)」的本地历史记录。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(samples) { s in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(s.metricType.displayName).font(.headline)
                            Spacer()
                            Text(s.metricType.formatted(s.value))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(MimiTheme.accentCyan)
                        }
                        Text("\(s.deviceName) · \(s.importMethod.displayName)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(s.measuredAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("\(sourceName) 历史")
        .onAppear {
            samples = (try? appState.repository.fetchMetricSamples(sourceId: sourceId, includeDeleted: false, limit: 500)) ?? []
        }
    }
}

// MARK: - DeepSeek AI 私人教练

struct AICoachView: View {
    @EnvironmentObject private var appState: AppState
    @State private var apiKeyInput = ""
    @State private var hasSavedKey = false
    @State private var selectedCategory: AIInsightCategory = .bodyAnalysis
    @State private var questionText = "今天应该练什么？"
    @State private var showPayloadPreview = false
    @State private var isLoading = false
    @State private var latestError: String?

    private let quickPrompts = [
        "今天应该练什么？",
        "我最近体脂下降了吗？",
        "最近肌肉量有什么变化？",
        "今天蛋白质还差多少？",
        "最近训练有没有进步？",
        "帮我调整下周计划。"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard(title: "DeepSeek API Key（Keychain 加密保存）") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SecureField("sk-...", text: $apiKeyInput)
                                .textFieldStyle(.roundedBorder)
                            Button("保存") {
                                try? KeychainService.saveDeepSeekAPIKey(apiKeyInput)
                                hasSavedKey = KeychainService.loadDeepSeekAPIKey() != nil
                                apiKeyInput = ""
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        HStack {
                            Text(hasSavedKey ? "状态：已安全保存在系统 Keychain" : "状态：未配置（配置后可使用在线 AI 分析）")
                                .font(.caption)
                                .foregroundStyle(hasSavedKey ? MimiTheme.accentEmerald : .secondary)
                            Spacer()
                            if hasSavedKey {
                                Button("清除 Key", role: .destructive) {
                                    KeychainService.deleteDeepSeekAPIKey()
                                    hasSavedKey = false
                                }
                                .font(.caption)
                            }
                        }
                    }
                }

                TechCard(title: "提问与报告生成") {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("分析类型", selection: $selectedCategory) {
                            ForEach(AIInsightCategory.allCases, id: \.self) { c in
                                Text(c.rawValue).tag(c)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(quickPrompts, id: \.self) { prompt in
                                    Button(prompt) { questionText = prompt }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                }
                            }
                        }

                        TextField("输入您的问题或分析需求...", text: $questionText, axis: .vertical)
                            .textFieldStyle(.roundedBorder)

                        let preview = buildPreview()
                        DisclosureGroup("发送前数据预览（共 \(preview.dataTypesIncluded.count) 类结构化摘要）", isExpanded: $showPayloadPreview) {
                            Text(preview.structuredSummary)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .padding(.top, 4)
                        }
                        .font(.caption)

                        if let latestError {
                            Text(latestError).font(.caption).foregroundStyle(MimiTheme.accentCoral)
                        }

                        Button {
                            Task { await sendRequest(preview: preview) }
                        } label: {
                            HStack {
                                if isLoading { ProgressView().padding(.trailing, 4) }
                                Text(isLoading ? "DeepSeek 分析中..." : "发送给 DeepSeek AI 分析")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isLoading || questionText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                TechCard(title: "历史 AI 分析报告", subtitle: "\(appState.aiInsights.count) 条") {
                    if appState.aiInsights.isEmpty {
                        Text("暂无 AI 分析记录").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.aiInsights.prefix(10)) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item.category.rawValue).font(.caption.bold()).foregroundStyle(MimiTheme.accentCyan)
                                    Spacer()
                                    Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Text("问：\(item.userPrompt)").font(.caption.bold())
                                Text(item.responseContent).font(.subheadline)
                            }
                            Divider()
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("DeepSeek AI 教练")
        .onAppear {
            hasSavedKey = KeychainService.loadDeepSeekAPIKey() != nil
        }
    }

    private func buildPreview() -> AIPayloadContext {
        appState.deepSeekService.buildContextPreview(
            profile: appState.userProfile,
            safety: appState.healthSafety,
            bodySummaries: appState.metricSummaries,
            recentWorkouts: appState.workoutSessions,
            todayNutrition: appState.todayNutritionSummary,
            nutritionTarget: appState.nutritionTarget,
            latestSleep: appState.sleepRecords.first,
            recentActivities: appState.dailyActivities
        )
    }

    private func sendRequest(preview: AIPayloadContext) async {
        guard let key = KeychainService.loadDeepSeekAPIKey() else {
            latestError = DeepSeekError.missingAPIKey.localizedDescription
            return
        }
        isLoading = true
        latestError = nil
        defer { isLoading = false }
        do {
            let reply = try await appState.deepSeekService.askDeepSeek(
                apiKey: key,
                category: selectedCategory,
                userQuestion: questionText,
                context: preview
            )
            let record = AIInsightRecord(
                category: selectedCategory,
                userPrompt: questionText,
                payloadSummary: preview.dataTypesIncluded.joined(separator: "、"),
                responseContent: reply
            )
            try? appState.repository.saveDocument(record, collection: "ai_insights", id: record.id, updatedAt: record.createdAt)
            appState.reloadAll()
        } catch {
            latestError = error.localizedDescription
        }
    }
}

// MARK: - 目标管理

struct GoalsManagementView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddGoal = false
    @State private var selectedMetric: BodyMetricType = .weight
    @State private var targetValueText = ""
    @State private var stageValueText = ""

    private let goalMetrics: [BodyMetricType] = [.weight, .bodyFatPercent, .waistCircumference, .skeletalMuscleMass, .muscleMass]

    var body: some View {
        List {
            if let warning = DeepSeekAIService.validateGoalCombination(goals: appState.goals, currentSummaries: appState.metricSummaries) {
                Section {
                    Text(warning).font(.caption).foregroundStyle(MimiTheme.accentCoral)
                }
            }

            Section("当前目标") {
                if appState.goals.isEmpty {
                    Text("暂未设置目标").foregroundStyle(.secondary)
                } else {
                    ForEach(appState.goals) { g in
                        let cur = appState.metricSummaries[g.metricType]?.currentSample?.value
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(g.metricType.displayName).font(.headline)
                                Spacer()
                                Text("目标: \(g.metricType.formatted(g.targetValue))")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(MimiTheme.accentCyan)
                            }
                            Text("当前: \(cur.map { g.metricType.formatted($0) } ?? "--")\(g.stageTargetValue.map { " · 阶段目标: \(g.metricType.formatted($0))" } ?? "")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            let g = appState.goals[idx]
                            try? appState.repository.deleteDocument(collection: "goals", id: g.id)
                        }
                        appState.reloadAll()
                    }
                }
            }
        }
        .navigationTitle("目标管理")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("添加目标") { showAddGoal = true }
            }
        }
        .alert("设定新目标", isPresented: $showAddGoal) {
            TextField("最终目标数值", text: $targetValueText).keyboardType(.decimalPad)
            TextField("阶段目标数值（选填）", text: $stageValueText).keyboardType(.decimalPad)
            Button("保存") {
                if let target = Double(targetValueText) {
                    let g = FitnessGoal(
                        metricType: selectedMetric,
                        startValue: appState.metricSummaries[selectedMetric]?.currentSample?.value,
                        stageTargetValue: Double(stageValueText),
                        targetValue: target
                    )
                    try? appState.repository.saveDocument(g, collection: "goals", id: g.id, updatedAt: g.createdAt)
                    appState.reloadAll()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("当前将设置「\(selectedMetric.displayName)」目标（可在列表外切换或先选择指标）。")
        }
    }
}

// MARK: - 健康安全与个性化限制

struct HealthSafetyView: View {
    @EnvironmentObject private var appState: AppState
    @State private var draft = HealthSafetyProfile()
    @State private var savedNotice = false

    var body: some View {
        Form {
            Section {
                Text("AI 生成训练、饮食和恢复建议时将强制遵守以下健康限制。软件不进行任何疾病诊断，如存在明确症状请及时就医。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("健康风险标注") {
                Toggle("心率异常", isOn: $draft.hasHeartRateAbnormality)
                Toggle("睡眠呼吸问题", isOn: $draft.hasSleepApnea)
                Toggle("血糖异常", isOn: $draft.hasBloodSugarAbnormality)
                Toggle("肾脏相关问题", isOn: $draft.hasKidneyIssue)
                Toggle("关节或脊柱损伤", isOn: $draft.hasJointOrSpineInjury)
            }

            Section("特殊饮食限制与补充说明") {
                TextField("饮食忌口（如：乳糖不耐受、低嘌呤等）", text: $draft.dietaryRestrictions, axis: .vertical)
                TextField("其他健康注意事项", text: $draft.medicalNotes, axis: .vertical)
            }

            Section {
                Button("保存健康安全设置") {
                    draft.updatedAt = Date()
                    try? appState.repository.saveDocument(draft, collection: "singleton", id: "health_safety")
                    appState.reloadAll()
                    savedNotice = true
                }
                if savedNotice {
                    Text("已保存，AI 教练已同步最新安全限制。").font(.caption).foregroundStyle(MimiTheme.accentEmerald)
                }
            }
        }
        .navigationTitle("健康安全限制")
        .onAppear { draft = appState.healthSafety }
    }
}

// MARK: - 数据管理中心（存储统计 / JSON 备份恢复 / CSV 导出 / 回收站）

struct DataManagementView: View {
    @EnvironmentObject private var appState: AppState
    @State private var stats: StorageStats?
    @State private var deletedSamples: [MetricSample] = []
    @State private var jsonExportURL: URL?
    @State private var csvExportURL: URL?
    @State private var showJSONImporter = false
    @State private var statusMessage: String?

    var body: some View {
        List {
            if let stats {
                Section("本地存储统计") {
                    LabeledContent("SQLite 数据库", value: ByteCountFormatter.string(fromByteCount: stats.databaseBytes, countStyle: .file))
                    LabeledContent("进化照片占用", value: ByteCountFormatter.string(fromByteCount: stats.photoBytes, countStyle: .file))
                    LabeledContent("体脂秤完整记录", value: "\(stats.bodyCompositionCount) 条")
                    LabeledContent("指标时间序列样本", value: "\(stats.metricSampleCount) 条")
                    LabeledContent("训练 / 饮食 / 睡眠", value: "\(stats.workoutSessionCount) / \(stats.mealLogCount) / \(stats.sleepRecordCount)")
                    LabeledContent("回收站待恢复", value: "\(stats.deletedSampleCount) 条")
                }
            }

            Section("备份与导出") {
                Button("生成完整 JSON 备份") {
                    do {
                        let data = try appState.repository.exportFullBackupJSON()
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MimiAIFitness_Backup.json")
                        try data.write(to: url)
                        jsonExportURL = url
                        statusMessage = "已生成 JSON 完整备份，可点击下方分享保存。"
                    } catch {
                        statusMessage = "备份失败: \(error.localizedDescription)"
                    }
                }
                if let jsonExportURL {
                    ShareLink(item: jsonExportURL) {
                        Label("导出 / 分享 JSON 备份文件", systemImage: "square.and.arrow.up")
                    }
                }

                Button("生成指标 CSV 表格") {
                    do {
                        let csv = try appState.repository.exportMetricsCSV()
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MimiAIFitness_Metrics.csv")
                        try csv.write(to: url, atomically: true, encoding: .utf8)
                        csvExportURL = url
                        statusMessage = "已生成 CSV 文件。"
                    } catch {
                        statusMessage = "CSV 导出失败: \(error.localizedDescription)"
                    }
                }
                if let csvExportURL {
                    ShareLink(item: csvExportURL) {
                        Label("导出 / 分享 CSV 文件", systemImage: "tablecells")
                    }
                }

                Button("从 JSON 备份恢复数据") {
                    showJSONImporter = true
                }
            }

            if let statusMessage {
                Section {
                    Text(statusMessage).font(.caption).foregroundStyle(MimiTheme.accentCyan)
                }
            }

            Section("回收站（支持恢复或彻底删除）") {
                if deletedSamples.isEmpty {
                    Text("回收站为空").foregroundStyle(.secondary)
                } else {
                    ForEach(deletedSamples) { sample in
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(sample.metricType.displayName): \(sample.metricType.formatted(sample.value))")
                                    .font(.subheadline.bold())
                                Text("\(sample.sourceName) · \(sample.measuredAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("恢复") {
                                try? appState.repository.restoreSample(id: sample.id)
                                refresh()
                                appState.reloadAll()
                            }
                            .buttonStyle(.bordered)
                            Button("彻底删除", role: .destructive) {
                                try? appState.repository.permanentlyDeleteSample(id: sample.id)
                                refresh()
                                appState.reloadAll()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
        .navigationTitle("数据管理中心")
        .onAppear { refresh() }
        .fileImporter(isPresented: $showJSONImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    do {
                        try appState.repository.importFullBackupJSON(data)
                        appState.reloadAll()
                        refresh()
                        statusMessage = "JSON 备份恢复成功！"
                    } catch {
                        statusMessage = "恢复失败: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    private func refresh() {
        stats = try? appState.repository.storageStats(photoDirectory: EvolutionPhotoStore.directoryURL())
        deletedSamples = (try? appState.repository.fetchDeletedSamples()) ?? []
    }
}
