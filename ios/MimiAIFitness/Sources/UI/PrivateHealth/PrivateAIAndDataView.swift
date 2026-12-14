import SwiftUI
import Charts
import UniformTypeIdentifiers

// MARK: - 8. AI 私密健康分析中心

struct PrivateAIAnalysisView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var vaultState: PrivateVaultState

    @State private var selectedMode: PrivateAIAnalysisMode = .erectionTrend
    @State private var comprehensiveAuthorized = false
    @State private var questionText = "请根据我近期的真实记录分析变化趋势和观察建议。"
    @State private var showPreview = true
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var preview: PrivateAIPayloadPreview {
        vaultState.aiService.buildPayloadPreview(
            mode: selectedMode,
            userQuestion: questionText,
            measurements: vaultState.measurements,
            photos: vaultState.photos,
            healthLogs: vaultState.healthLogs,
            testicularObservations: vaultState.testicularObservations,
            masturbationLogs: vaultState.masturbationLogs,
            sexualActivityLogs: vaultState.sexualActivityLogs,
            sleepRecords: appState.sleepRecords,
            comprehensiveAuthorized: comprehensiveAuthorized
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled").foregroundStyle(MimiTheme.accentCyan)
                        Text("私密 AI 分析与普通 AI 健身教练彻底隔离；默认绝不上传任何私密照片；手淫与性生活独立分表读取，仅在您主动勾选授权后才会进行分章节综合分析。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                TechCard(title: "选择分析模式与发送前人工确认") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("分析模式", selection: $selectedMode) {
                            ForEach(PrivateAIAnalysisMode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }

                        if selectedMode == .comprehensiveAuthorized {
                            Toggle("我主动授权本次综合分析同时读取「手淫独立表」与「性生活独立表」（分章节呈现，不合并次数）", isOn: $comprehensiveAuthorized)
                                .font(.caption)
                        }

                        TextField("输入您的分析需求或自定义问题...", text: $questionText, axis: .vertical)
                            .textFieldStyle(.roundedBorder)

                        DisclosureGroup("发送前内容预览（\(preview.dataScopeSummary)）", isExpanded: $showPreview) {
                            Text(preview.structuredSummary)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .padding(.top, 4)
                        }
                        .font(.caption)

                        if let errorMessage {
                            Text(errorMessage).font(.caption).foregroundStyle(MimiTheme.accentCoral)
                        }

                        Button {
                            Task { await runAnalysis() }
                        } label: {
                            HStack {
                                if isLoading { ProgressView().padding(.trailing, 4) }
                                Text(isLoading ? "正在请求 DeepSeek..." : "确认无误，发送给 DeepSeek AI 分析")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isLoading || (selectedMode == .comprehensiveAuthorized && !comprehensiveAuthorized))
                    }
                }

                TechCard(title: "私密 AI 历史报告（加密保存）", subtitle: "\(vaultState.reports.count) 份") {
                    if vaultState.reports.isEmpty {
                        Text("暂无私密 AI 报告").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(vaultState.reports) { r in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(r.mode.rawValue).font(.caption.bold()).foregroundStyle(MimiTheme.accentCyan)
                                    Spacer()
                                    Text(r.createdAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Text("范围：\(r.dataScopeSummary)").font(.caption2).foregroundStyle(.secondary)
                                Text(r.reportContent).font(.subheadline)
                            }
                            Divider()
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("AI 私密健康分析")
    }

    private func runAnalysis() async {
        guard let apiKey = KeychainService.loadDeepSeekAPIKey() else {
            errorMessage = DeepSeekError.missingAPIKey.localizedDescription
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let content = try await vaultState.aiService.analyze(
                apiKey: apiKey,
                userQuestion: questionText,
                preview: preview
            )
            let report = PrivateHealthReport(
                mode: selectedMode,
                userPrompt: questionText,
                dataScopeSummary: preview.dataScopeSummary,
                reportContent: content
            )
            try? vaultState.repository.saveReport(report)
            vaultState.reloadDecryptedData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - 9. 私密健康趋势与体型围度（复用现有身体围度档案）

struct PrivateTrendsAndBodyView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var vaultState: PrivateVaultState

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                let mastStats = PrivateStatsService.computeFrequencyStats(dates: vaultState.masturbationLogs.map(\.eventDate))
                let sexStats = PrivateStatsService.computeFrequencyStats(dates: vaultState.sexualActivityLogs.map(\.eventDate))

                TechCard(title: "独立行为近 30 天频次对照（分表统计，不合并）") {
                    HStack {
                        MetricTile(title: "手淫（近30天）", valueText: "\(mastStats.last30DaysCount) 次", accent: MimiTheme.accentCyan)
                        MetricTile(title: "性生活（近30天）", valueText: "\(sexStats.last30DaysCount) 次", accent: MimiTheme.accentCoral)
                    }
                }

                if !appState.sleepRecords.isEmpty {
                    TechCard(title: "近期睡眠时长参考（复用健康数据）") {
                        Chart(appState.sleepRecords.prefix(14).reversed()) { rec in
                            BarMark(x: .value("日期", rec.wakeTime, unit: .day), y: .value("小时", Double(rec.totalMinutes) / 60.0))
                                .foregroundStyle(MimiTheme.accentViolet)
                        }
                        .frame(height: 150)
                    }
                }

                // 直接复用现有身体围度档案组件，绝不重复创建冗余围度数据
                BodyProfileCircumferencesView()
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("私密趋势与围度")
    }
}

// MARK: - 10. 私密数据安全、提醒、加密备份与私密回收站

struct PrivateDataManagementView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState

    @State private var newPasscode = ""
    @State private var backupPassword = ""
    @State private var restorePassword = ""
    @State private var exportedURL: URL?
    @State private var showImporter = false
    @State private var statusMsg: String?

    @State private var deletedMeasurements: [PrivateMeasurement] = []
    @State private var deletedMasturbation: [PrivateMasturbationLog] = []
    @State private var deletedSexual: [PrivateSexualActivityLog] = []

    var body: some View {
        Form {
            Section("保险库安全与自动锁定") {
                Toggle("允许 Face ID / 生物识别解锁", isOn: Binding(
                    get: { vaultState.profile.isFaceIDEnabled },
                    set: { val in
                        var p = vaultState.profile
                        p.isFaceIDEnabled = val
                        try? vaultState.repository.saveProfile(p)
                        vaultState.reloadDecryptedData()
                    }
                ))

                Picker("自动锁定时间", selection: Binding(
                    get: { vaultState.profile.autoLockSeconds },
                    set: { val in
                        var p = vaultState.profile
                        p.autoLockSeconds = val
                        try? vaultState.repository.saveProfile(p)
                        vaultState.reloadDecryptedData()
                    }
                )) {
                    Text("30 秒").tag(30)
                    Text("1 分钟").tag(60)
                    Text("3 分钟").tag(180)
                    Text("5 分钟").tag(300)
                }

                HStack {
                    SecureField("修改独立密码（至少4位）", text: $newPasscode)
                        .keyboardType(.numberPad)
                    Button("更新") {
                        let trimmed = newPasscode.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard trimmed.count >= 4 else {
                            statusMsg = "密码至少需要 4 位"
                            return
                        }
                        try? vaultState.repository.crypto.setPasscode(trimmed)
                        newPasscode = ""
                        statusMsg = "独立密码已更新"
                    }
                }
            }

            Section("独立加密备份（使用独立密码 + SHA256 完整性校验）") {
                SecureField("设置备份加密密码", text: $backupPassword)
                Button("导出全量私密加密备份（含加密照片）") {
                    guard !backupPassword.isEmpty else {
                        statusMsg = "请先填写备份加密密码"
                        return
                    }
                    do {
                        let data = try vaultState.repository.exportEncryptedFullBackup(password: backupPassword)
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MimiPrivateVault_Encrypted.mimivault")
                        try data.write(to: url)
                        exportedURL = url
                        statusMsg = "已生成加密备份（SHA256 校验保护），请点击下方分享保存。"
                    } catch {
                        statusMsg = "备份失败: \(error.localizedDescription)"
                    }
                }

                Button("仅导出「手淫记录」加密备份") {
                    guard !backupPassword.isEmpty else { statusMsg = "请先填写备份加密密码"; return }
                    if let data = try? vaultState.repository.exportMasturbationBackup(password: backupPassword) {
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MimiMasturbation_Encrypted.mimivault")
                        try? data.write(to: url)
                        exportedURL = url
                        statusMsg = "已生成手淫记录独立加密备份。"
                    }
                }

                Button("仅导出「性生活记录」加密备份") {
                    guard !backupPassword.isEmpty else { statusMsg = "请先填写备份加密密码"; return }
                    if let data = try? vaultState.repository.exportSexualActivityBackup(password: backupPassword) {
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MimiSexualActivity_Encrypted.mimivault")
                        try? data.write(to: url)
                        exportedURL = url
                        statusMsg = "已生成性生活记录独立加密备份。"
                    }
                }

                if let exportedURL {
                    ShareLink(item: exportedURL) {
                        Label("导出 / 分享加密备份文件", systemImage: "square.and.arrow.up")
                    }
                }

                SecureField("输入恢复密码", text: $restorePassword)
                Button("从加密备份恢复") {
                    showImporter = true
                }
            }

            if let statusMsg {
                Section {
                    Text(statusMsg).font(.caption).foregroundStyle(MimiTheme.accentCyan)
                }
            }

            Section("私密回收站（支持恢复或彻底删除）") {
                if deletedMeasurements.isEmpty && deletedMasturbation.isEmpty && deletedSexual.isEmpty {
                    Text("回收站为空").foregroundStyle(.secondary)
                } else {
                    ForEach(deletedMeasurements) { m in
                        recycleRow(title: "尺寸测量 · \(m.measuredAt.formatted(date: .abbreviated, time: .omitted))") {
                            try? vaultState.repository.restore(id: m.id, table: .measurements)
                        } onPurge: {
                            try? vaultState.repository.permanentlyDelete(id: m.id, table: .measurements)
                        }
                    }
                    ForEach(deletedMasturbation) { m in
                        recycleRow(title: "手淫记录 · \(m.eventDate.formatted(date: .abbreviated, time: .shortened))") {
                            try? vaultState.repository.restore(id: m.id, table: .masturbationLogs)
                        } onPurge: {
                            try? vaultState.repository.permanentlyDelete(id: m.id, table: .masturbationLogs)
                        }
                    }
                    ForEach(deletedSexual) { s in
                        recycleRow(title: "性生活记录 · \(s.eventDate.formatted(date: .abbreviated, time: .shortened))") {
                            try? vaultState.repository.restore(id: s.id, table: .sexualActivityLogs)
                        } onPurge: {
                            try? vaultState.repository.permanentlyDelete(id: s.id, table: .sexualActivityLogs)
                        }
                    }
                }
            }
        }
        .navigationTitle("私密数据管理")
        .onAppear { reloadTrash() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    do {
                        try vaultState.repository.importEncryptedFullBackup(data, password: restorePassword)
                        vaultState.reloadDecryptedData()
                        reloadTrash()
                        statusMsg = "加密备份完整性校验通过并已恢复！"
                    } catch {
                        statusMsg = "恢复失败: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    private func reloadTrash() {
        deletedMeasurements = (try? vaultState.repository.fetchMeasurements(includeDeleted: true)) ?? []
        deletedMasturbation = (try? vaultState.repository.fetchMasturbationLogs(includeDeleted: true)) ?? []
        deletedSexual = (try? vaultState.repository.fetchSexualActivityLogs(includeDeleted: true)) ?? []
    }

    private func recycleRow(title: String, onRestore: @escaping () -> Void, onPurge: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.caption)
            Spacer()
            Button("恢复") {
                onRestore()
                vaultState.reloadDecryptedData()
                reloadTrash()
            }.buttonStyle(.bordered).controlSize(.small)
            Button("彻底删除", role: .destructive) {
                onPurge()
                reloadTrash()
            }.buttonStyle(.bordered).controlSize(.small)
        }
    }
}
