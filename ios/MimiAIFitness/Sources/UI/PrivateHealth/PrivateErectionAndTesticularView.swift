import SwiftUI
import Charts

// MARK: - 4. 勃起与性健康记录

struct PrivateErectionHealthView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var showAddSheet = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard {
                    Text("说明：主观勃起硬度、维持与满意度评分仅作个人长期健康趋势记录，不可作为医学诊断结论。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !vaultState.healthLogs.isEmpty {
                    let sorted = vaultState.healthLogs.sorted { $0.logDate < $1.logDate }
                    TechCard(title: "硬度与性欲趋势") {
                        Chart {
                            ForEach(sorted) { log in
                                if let h = log.erectionHardnessGrade {
                                    LineMark(x: .value("日期", log.logDate), y: .value("硬度(1-4)", h), series: .value("指标", "勃起硬度"))
                                        .foregroundStyle(MimiTheme.accentCyan)
                                }
                                if let lib = log.libidoScore {
                                    LineMark(x: .value("日期", log.logDate), y: .value("性欲(1-5)", lib), series: .value("指标", "性欲评分"))
                                        .foregroundStyle(MimiTheme.accentAmber)
                                }
                            }
                        }
                        .frame(height: 170)
                    }
                }

                TechCard(title: "每日观察记录", subtitle: "\(vaultState.healthLogs.count) 条") {
                    if vaultState.healthLogs.isEmpty {
                        Text("暂无勃起与性健康记录，点击右上角「+」记录。")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(vaultState.healthLogs) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.logDate.formatted(date: .abbreviated, time: .omitted)).font(.subheadline.bold())
                                    Spacer()
                                    Text("晨勃：\(item.morningErection.rawValue)")
                                        .font(.caption.bold())
                                        .foregroundStyle(item.morningErection == .yes ? MimiTheme.accentEmerald : .secondary)
                                }
                                Text("勃起硬度：\(item.erectionHardnessGrade.map { "\($0)级" } ?? "--") · 性欲：\(item.libidoScore.map { "\($0)/5" } ?? "--") · 满意：\(item.satisfactionScore.map { "\($0)/5" } ?? "--")")
                                    .font(.caption)
                                if item.hasErectionDifficulty || item.hasMaintenanceDifficulty {
                                    Text("困扰标注：\(item.hasErectionDifficulty ? "勃起困难 " : "")\(item.hasMaintenanceDifficulty ? "维持困难" : "")")
                                        .font(.caption2).foregroundStyle(MimiTheme.accentAmber)
                                }
                                if let meds = item.medicationsOrSupplements, !meds.isEmpty {
                                    Text("药物/补剂：\(meds)").font(.caption2).foregroundStyle(.secondary)
                                }
                                HStack {
                                    Button("移入回收站", role: .destructive) {
                                        try? vaultState.repository.softDelete(id: item.id, table: .healthLogs)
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
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("勃起与性健康")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddPrivateHealthLogSheet().environmentObject(vaultState)
        }
    }
}

struct AddPrivateHealthLogSheet: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PrivateHealthLog()
    @State private var durationText = ""
    @State private var concernText = ""
    @State private var medsText = ""
    @State private var sleepText = ""
    @State private var noteText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("晨勃情况") {
                    DatePicker("记录日期", selection: $draft.logDate, displayedComponents: .date)
                    Picker("晨勃", selection: $draft.morningErection) {
                        ForEach(MorningErectionStatus.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    .pickerStyle(.segmented)
                    Stepper("晨勃硬度: \(draft.morningHardnessGrade ?? 3) 级", value: Binding(
                        get: { draft.morningHardnessGrade ?? 3 },
                        set: { draft.morningHardnessGrade = $0 }
                    ), in: 1...4)
                    TextField("晨勃持续时间（分钟，选填）", text: $durationText).keyboardType(.numberPad)
                }

                Section("日间与整体状态") {
                    Stepper("勃起硬度自评: \(draft.erectionHardnessGrade ?? 3) 级", value: Binding(
                        get: { draft.erectionHardnessGrade ?? 3 },
                        set: { draft.erectionHardnessGrade = $0 }
                    ), in: 1...4)
                    Stepper("勃起维持情况: \(draft.erectionMaintenanceScore ?? 4)/5", value: Binding(
                        get: { draft.erectionMaintenanceScore ?? 4 },
                        set: { draft.erectionMaintenanceScore = $0 }
                    ), in: 1...5)
                    Stepper("性欲评分: \(draft.libidoScore ?? 4)/5", value: Binding(
                        get: { draft.libidoScore ?? 4 },
                        set: { draft.libidoScore = $0 }
                    ), in: 1...5)
                    Stepper("主观满意度: \(draft.satisfactionScore ?? 4)/5", value: Binding(
                        get: { draft.satisfactionScore ?? 4 },
                        set: { draft.satisfactionScore = $0 }
                    ), in: 1...5)
                    Toggle("存在勃起困难", isOn: $draft.hasErectionDifficulty)
                    Toggle("存在维持困难", isOn: $draft.hasMaintenanceDifficulty)
                }

                Section("补充信息（选填）") {
                    TextField("射精相关困扰（选填）", text: $concernText)
                    TextField("药物及补充剂记录（选填）", text: $medsText)
                    TextField("睡眠情况（选填）", text: $sleepText)
                    TextField("备注（选填）", text: $noteText, axis: .vertical)
                }
            }
            .navigationTitle("新增性健康记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加密保存") {
                        draft.morningDurationMinutes = Int(durationText)
                        draft.ejaculationConcern = concernText.isEmpty ? nil : concernText
                        draft.medicationsOrSupplements = medsText.isEmpty ? nil : medsText
                        draft.sleepQualityNote = sleepText.isEmpty ? nil : sleepText
                        draft.note = noteText.isEmpty ? nil : noteText
                        draft.updatedAt = Date()
                        try? vaultState.repository.saveHealthLog(draft)
                        vaultState.reloadDecryptedData()
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - 5. 睾丸及生殖健康观察（突发剧烈疼痛或明显肿胀立即提示就医）

struct PrivateTesticularView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var showAddSheet = false

    private var hasUrgentLatest: Bool {
        vaultState.testicularObservations.first?.requiresImmediateMedicalAttention ?? false
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if hasUrgentLatest {
                    TechCard {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.octagon.fill")
                                .font(.title2)
                                .foregroundStyle(MimiTheme.accentCoral)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("重要就医提示")
                                    .font(.headline)
                                    .foregroundStyle(MimiTheme.accentCoral)
                                Text("您最近记录了突发剧烈睾丸疼痛或明显肿胀。此类症状需要及时排查，请立即前往正规医院泌尿外科或急诊就医检查，切勿等待 AI 分析。")
                                    .font(.caption)
                            }
                        }
                    }
                }

                TechCard(title: "生殖健康观察档案", subtitle: "\(vaultState.testicularObservations.count) 条") {
                    if vaultState.testicularObservations.isEmpty {
                        Text("暂无观察记录，点击右上角「+」记录。").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(vaultState.testicularObservations) { obs in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("发现日期：\(obs.discoveredAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.subheadline.bold())
                                    Spacer()
                                    if obs.requiresImmediateMedicalAttention {
                                        Text("建议立即就医")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(MimiTheme.accentCoral.opacity(0.2))
                                            .foregroundStyle(MimiTheme.accentCoral)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("疼痛:\(obs.hasPain ? "是" : "否") · 肿胀:\(obs.hasSwelling ? "是" : "否") · 坠胀:\(obs.hasHeaviness ? "是" : "否") · 异常肿块:\(obs.hasAbnormalLumpOrChange ? "是" : "否")")
                                    .font(.caption)
                                if let left = obs.leftObservation { Text("左侧：\(left)").font(.caption2).foregroundStyle(.secondary) }
                                if let right = obs.rightObservation { Text("右侧：\(right)").font(.caption2).foregroundStyle(.secondary) }
                                if let result = obs.examResult { Text("检查结果：\(result)").font(.caption2).foregroundStyle(.secondary) }
                                if let advice = obs.doctorAdvice { Text("医生建议：\(advice)").font(.caption2).foregroundStyle(.secondary) }
                                Button("移入回收站", role: .destructive) {
                                    try? vaultState.repository.softDelete(id: obs.id, table: .testicularObservations)
                                    vaultState.reloadDecryptedData()
                                }
                                .buttonStyle(.bordered).controlSize(.small)
                            }
                            Divider()
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("睾丸及生殖观察")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddTesticularObservationSheet().environmentObject(vaultState)
        }
    }
}

struct AddTesticularObservationSheet: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PrivateTesticularObservation()
    @State private var leftText = ""
    @State private var rightText = ""
    @State private var skinText = ""
    @State private var hasDoctorVisit = false
    @State private var visitDate = Date()
    @State private var examText = ""
    @State private var adviceText = ""

    var body: some View {
        NavigationStack {
            Form {
                if draft.requiresImmediateMedicalAttention {
                    Section {
                        Text("⚠️ 突发剧烈睾丸疼痛或明显肿胀属于需立即排查的症状，请立即前往医院泌尿外科/急诊就医，不要等待 AI 分析。")
                            .font(.caption.bold())
                            .foregroundStyle(MimiTheme.accentCoral)
                    }
                }

                Section("观察日期与症状") {
                    DatePicker("发现日期", selection: $draft.discoveredAt, displayedComponents: .date)
                    Toggle("出现疼痛", isOn: $draft.hasPain)
                    Toggle("突发剧烈疼痛", isOn: $draft.isSevereSuddenPain)
                    Toggle("明显肿胀", isOn: $draft.hasSwelling)
                    Toggle("存在坠胀感", isOn: $draft.hasHeaviness)
                    Toggle("发现异常肿块或变化", isOn: $draft.hasAbnormalLumpOrChange)
                }

                Section("两侧观察与外观（选填）") {
                    TextField("左侧睾丸观察", text: $leftText)
                    TextField("右侧睾丸观察", text: $rightText)
                    TextField("皮肤外观备注", text: $skinText)
                }

                Section("就诊记录（选填）") {
                    Toggle("已就诊检查", isOn: $hasDoctorVisit)
                    if hasDoctorVisit {
                        DatePicker("就诊日期", selection: $visitDate, displayedComponents: .date)
                        TextField("检查结果", text: $examText, axis: .vertical)
                        TextField("医生建议", text: $adviceText, axis: .vertical)
                    }
                }
            }
            .navigationTitle("新增生殖健康观察")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加密保存") {
                        draft.leftObservation = leftText.isEmpty ? nil : leftText
                        draft.rightObservation = rightText.isEmpty ? nil : rightText
                        draft.skinAppearanceNote = skinText.isEmpty ? nil : skinText
                        draft.doctorVisitDate = hasDoctorVisit ? visitDate : nil
                        draft.examResult = examText.isEmpty ? nil : examText
                        draft.doctorAdvice = adviceText.isEmpty ? nil : adviceText
                        draft.updatedAt = Date()
                        try? vaultState.repository.saveTesticularObservation(draft)
                        vaultState.reloadDecryptedData()
                        dismiss()
                    }
                }
            }
        }
    }
}
