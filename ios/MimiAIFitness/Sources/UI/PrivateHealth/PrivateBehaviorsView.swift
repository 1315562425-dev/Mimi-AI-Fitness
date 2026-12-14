import SwiftUI
import Charts

// MARK: - 6. 手淫记录（完全独立页面与独立统计）

struct PrivateMasturbationView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var showEditor = false
    @State private var editingItem: PrivateMasturbationLog?
    @State private var useDateFilter = false
    @State private var selectedDate = Date()

    private var stats: BehaviorFrequencyStats {
        PrivateStatsService.computeFrequencyStats(dates: vaultState.masturbationLogs.map(\.eventDate))
    }

    private var displayedLogs: [PrivateMasturbationLog] {
        guard useDateFilter else { return vaultState.masturbationLogs }
        return vaultState.masturbationLogs.filter { Calendar.current.isDate($0.eventDate, inSameDayAs: selectedDate) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard(title: "独立频率统计（仅手淫记录）", subtitle: "客观记录，不作评判") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        MetricTile(title: "今日", valueText: "\(stats.todayCount) 次", accent: MimiTheme.accentCyan)
                        MetricTile(title: "本周", valueText: "\(stats.thisWeekCount) 次", accent: MimiTheme.accentCyan)
                        MetricTile(title: "本月", valueText: "\(stats.thisMonthCount) 次", accent: MimiTheme.accentCyan)
                        MetricTile(title: "近 7 天", valueText: "\(stats.last7DaysCount) 次", accent: MimiTheme.accentEmerald)
                        MetricTile(title: "近 30 天", valueText: "\(stats.last30DaysCount) 次", accent: MimiTheme.accentEmerald)
                        MetricTile(title: "近 90 天", valueText: "\(stats.last90DaysCount) 次", accent: MimiTheme.accentEmerald)
                    }
                    HStack {
                        Text("平均记录间隔：\(stats.averageIntervalDays.map { String(format: "%.1f 天", $0) } ?? "记录不足 2 次")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("一键新增此刻") {
                            let quick = PrivateMasturbationLog(eventDate: Date())
                            try? vaultState.repository.saveMasturbationLog(quick)
                            vaultState.reloadDecryptedData()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                TechCard(title: "每周频率趋势图") {
                    Chart(stats.weeklyTrend) { pt in
                        BarMark(
                            x: .value("周", pt.weekStart, unit: .weekOfYear),
                            y: .value("次数", pt.count)
                        )
                        .foregroundStyle(MimiTheme.accentCyan)
                    }
                    .frame(height: 160)
                }

                TechCard(title: "日历筛选与历史时间轴", subtitle: "\(displayedLogs.count) 条") {
                    VStack(spacing: 10) {
                        Toggle("按日历日期筛选", isOn: $useDateFilter).font(.subheadline)
                        if useDateFilter {
                            DatePicker("选择日期", selection: $selectedDate, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                        }

                        if displayedLogs.isEmpty {
                            Text("暂无手淫记录").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            ForEach(displayedLogs) { log in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(log.eventDate.formatted(date: .abbreviated, time: .shortened))
                                            .font(.subheadline.bold())
                                        Spacer()
                                        Text("射精：\(log.ejaculationStatus.rawValue)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text("时长：\(log.durationMinutes.map { "\($0) 分钟" } ?? "--") · 辅助用品：\(log.accessoryUsage.rawValue) · 影响睡眠：\(log.sleepImpact.rawValue)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                    if let feeling = log.subjectiveFeeling, !feeling.isEmpty {
                                        Text("感受：\(feeling)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                    if let nextDay = log.nextDayImpact, !nextDay.isEmpty {
                                        Text("次日状态：\(nextDay)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                    HStack {
                                        Button("编辑") { editingItem = log }.buttonStyle(.bordered).controlSize(.small)
                                        Button("移入回收站", role: .destructive) {
                                            try? vaultState.repository.softDelete(id: log.id, table: .masturbationLogs)
                                            vaultState.reloadDecryptedData()
                                        }
                                        .buttonStyle(.bordered).controlSize(.small)
                                    }
                                }
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("手淫记录")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showEditor = true } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(isPresented: $showEditor) {
            MasturbationEditorSheet(existing: nil).environmentObject(vaultState)
        }
        .sheet(item: $editingItem) { item in
            MasturbationEditorSheet(existing: item).environmentObject(vaultState)
        }
    }
}

struct MasturbationEditorSheet: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @Environment(\.dismiss) private var dismiss
    let existing: PrivateMasturbationLog?

    @State private var draft = PrivateMasturbationLog()
    @State private var durationText = ""
    @State private var feelingText = ""
    @State private var nextDayText = ""
    @State private var noteText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("时间与基本记录（支持补录过去记录）") {
                    DatePicker("日期与时间", selection: $draft.eventDate)
                    Picker("是否射精", selection: $draft.ejaculationStatus) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    TextField("持续时间（分钟，选填）", text: $durationText).keyboardType(.numberPad)
                }

                Section("感受与影响（全部选填）") {
                    Picker("是否使用辅助用品", selection: $draft.accessoryUsage) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    TextField("主观感受（选填）", text: $feelingText)
                    Picker("是否影响当晚睡眠", selection: $draft.sleepImpact) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    TextField("次日精神状态（选填）", text: $nextDayText)
                    TextField("备注（选填）", text: $noteText, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "新增手淫记录" : "编辑手淫记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加密保存") {
                        draft.durationMinutes = Int(durationText)
                        draft.subjectiveFeeling = feelingText.isEmpty ? nil : feelingText
                        draft.nextDayImpact = nextDayText.isEmpty ? nil : nextDayText
                        draft.note = noteText.isEmpty ? nil : noteText
                        draft.updatedAt = Date()
                        try? vaultState.repository.saveMasturbationLog(draft)
                        vaultState.reloadDecryptedData()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let existing {
                    draft = existing
                    durationText = existing.durationMinutes.map(String.init) ?? ""
                    feelingText = existing.subjectiveFeeling ?? ""
                    nextDayText = existing.nextDayImpact ?? ""
                    noteText = existing.note ?? ""
                }
            }
        }
    }
}

// MARK: - 7. 性生活记录（完全独立页面与独立统计）

struct PrivateSexualActivityView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var showEditor = false
    @State private var editingItem: PrivateSexualActivityLog?
    @State private var useDateFilter = false
    @State private var selectedDate = Date()

    private var stats: BehaviorFrequencyStats {
        PrivateStatsService.computeFrequencyStats(dates: vaultState.sexualActivityLogs.map(\.eventDate))
    }

    private var displayedLogs: [PrivateSexualActivityLog] {
        guard useDateFilter else { return vaultState.sexualActivityLogs }
        return vaultState.sexualActivityLogs.filter { Calendar.current.isDate($0.eventDate, inSameDayAs: selectedDate) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard(title: "独立频率统计（仅性生活记录）", subtitle: "所有字段均选填") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        MetricTile(title: "今日", valueText: "\(stats.todayCount) 次", accent: MimiTheme.accentCoral)
                        MetricTile(title: "本周", valueText: "\(stats.thisWeekCount) 次", accent: MimiTheme.accentCoral)
                        MetricTile(title: "本月", valueText: "\(stats.thisMonthCount) 次", accent: MimiTheme.accentCoral)
                        MetricTile(title: "近 7 天", valueText: "\(stats.last7DaysCount) 次", accent: MimiTheme.accentAmber)
                        MetricTile(title: "近 30 天", valueText: "\(stats.last30DaysCount) 次", accent: MimiTheme.accentAmber)
                        MetricTile(title: "近 90 天", valueText: "\(stats.last90DaysCount) 次", accent: MimiTheme.accentAmber)
                    }
                    HStack {
                        Text("平均记录间隔：\(stats.averageIntervalDays.map { String(format: "%.1f 天", $0) } ?? "记录不足 2 次")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("一键新增此刻") {
                            let quick = PrivateSexualActivityLog(eventDate: Date())
                            try? vaultState.repository.saveSexualActivityLog(quick)
                            vaultState.reloadDecryptedData()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                TechCard(title: "每周频率趋势图") {
                    Chart(stats.weeklyTrend) { pt in
                        BarMark(
                            x: .value("周", pt.weekStart, unit: .weekOfYear),
                            y: .value("次数", pt.count)
                        )
                        .foregroundStyle(MimiTheme.accentCoral)
                    }
                    .frame(height: 160)
                }

                TechCard(title: "日历筛选与历史时间轴", subtitle: "\(displayedLogs.count) 条") {
                    VStack(spacing: 10) {
                        Toggle("按日历日期筛选", isOn: $useDateFilter).font(.subheadline)
                        if useDateFilter {
                            DatePicker("选择日期", selection: $selectedDate, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                        }

                        if displayedLogs.isEmpty {
                            Text("暂无性生活记录").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            ForEach(displayedLogs) { log in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(log.eventDate.formatted(date: .abbreviated, time: .shortened))
                                            .font(.subheadline.bold())
                                        Spacer()
                                        if let sat = log.satisfaction {
                                            Text("满意度：\(sat)/5").font(.caption).foregroundStyle(MimiTheme.accentAmber)
                                        }
                                    }
                                    Text("安全套：\(log.condomUsage.rawValue) · 射精：\(log.ejaculationStatus.rawValue) · 时长：\(log.durationMinutes.map { "\($0)分钟" } ?? "--") · 影响睡眠：\(log.sleepImpact.rawValue)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                    if let feeling = log.physicalFeeling, !feeling.isEmpty {
                                        Text("身体感受：\(feeling)").font(.caption2).foregroundStyle(.secondary)
                                    }
                                    HStack {
                                        Button("编辑") { editingItem = log }.buttonStyle(.bordered).controlSize(.small)
                                        Button("移入回收站", role: .destructive) {
                                            try? vaultState.repository.softDelete(id: log.id, table: .sexualActivityLogs)
                                            vaultState.reloadDecryptedData()
                                        }
                                        .buttonStyle(.bordered).controlSize(.small)
                                    }
                                }
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("性生活记录")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showEditor = true } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(isPresented: $showEditor) {
            SexualActivityEditorSheet(existing: nil).environmentObject(vaultState)
        }
        .sheet(item: $editingItem) { item in
            SexualActivityEditorSheet(existing: item).environmentObject(vaultState)
        }
    }
}

struct SexualActivityEditorSheet: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @Environment(\.dismiss) private var dismiss
    let existing: PrivateSexualActivityLog?

    @State private var draft = PrivateSexualActivityLog()
    @State private var durationText = ""
    @State private var feelingText = ""
    @State private var noteText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("时间与基本记录（全部选填）") {
                    DatePicker("日期与时间", selection: $draft.eventDate)
                    Picker("是否使用安全套", selection: $draft.condomUsage) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    Picker("是否射精", selection: $draft.ejaculationStatus) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    TextField("持续时间（分钟，选填）", text: $durationText).keyboardType(.numberPad)
                }

                Section("体验与感受（选填）") {
                    Picker("主观满意度", selection: Binding(
                        get: { draft.satisfaction ?? 0 },
                        set: { draft.satisfaction = $0 == 0 ? nil : $0 }
                    )) {
                        Text("不填写").tag(0)
                        ForEach(1...5, id: \.self) { n in Text("\(n) 分").tag(n) }
                    }
                    TextField("身体感受（选填）", text: $feelingText)
                    Picker("是否影响睡眠", selection: $draft.sleepImpact) {
                        ForEach(OptionalTriState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    TextField("备注（选填）", text: $noteText, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "新增性生活记录" : "编辑性生活记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加密保存") {
                        draft.durationMinutes = Int(durationText)
                        draft.physicalFeeling = feelingText.isEmpty ? nil : feelingText
                        draft.note = noteText.isEmpty ? nil : noteText
                        draft.updatedAt = Date()
                        try? vaultState.repository.saveSexualActivityLog(draft)
                        vaultState.reloadDecryptedData()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let existing {
                    draft = existing
                    durationText = existing.durationMinutes.map(String.init) ?? ""
                    feelingText = existing.physicalFeeling ?? ""
                    noteText = existing.note ?? ""
                }
            }
        }
    }
}
