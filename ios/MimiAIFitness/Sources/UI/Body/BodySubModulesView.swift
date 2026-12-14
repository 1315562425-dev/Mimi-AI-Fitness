import SwiftUI
import Charts
import PhotosUI

// MARK: - 身体档案与围度管理

struct BodyProfileCircumferencesView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showEditProfile = false
    @State private var showAddCircumference = false
    @State private var showAddCustomPart = false

    @State private var selectedCircumference: BodyMetricType = .waistCircumference
    @State private var inputCmText = ""
    @State private var customPartName = ""
    @State private var customPartValue = ""

    private let standardCircumferences: [BodyMetricType] = [
        .waistCircumference, .chestCircumference, .armCircumference,
        .forearmCircumference, .hipCircumference, .thighCircumference, .calfCircumference
    ]

    var body: some View {
        VStack(spacing: 16) {
            TechCard(title: "个人基础档案", subtitle: "用于热量与体成分评估") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        MetricTile(title: "性别", valueText: appState.userProfile.gender.rawValue)
                        MetricTile(title: "年龄", valueText: "\(appState.userProfile.age) 岁")
                        MetricTile(title: "身高", valueText: String(format: "%.1f cm", appState.userProfile.heightCm))
                    }
                    Button("编辑基础档案") { showEditProfile = true }
                        .buttonStyle(.bordered)
                }
            }

            TechCard(title: "身体围度记录", subtitle: "支持历史曲线与目标") {
                VStack(spacing: 10) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(standardCircumferences) { m in
                            let val = appState.metricSummaries[m]?.currentSample?.value
                            NavigationLink {
                                MetricDetailView(metricType: m)
                            } label: {
                                MetricTile(
                                    title: m.displayName,
                                    valueText: val.map { m.formatted($0) } ?? "--",
                                    subtitle: appState.metricSummaries[m]?.currentSample?.measuredAt.formatted(date: .abbreviated, time: .omitted) ?? "点击查看/录入",
                                    accent: MimiTheme.accentEmerald
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        Button("记录标准围度") {
                            inputCmText = ""
                            showAddCircumference = true
                        }
                        .buttonStyle(.borderedProminent)
                        Button("自定义围度") {
                            customPartName = ""
                            customPartValue = ""
                            showAddCustomPart = true
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            if !appState.customCircumferences.isEmpty {
                TechCard(title: "自定义围度记录") {
                    ForEach(appState.customCircumferences) { item in
                        HStack {
                            Text(item.partName).font(.subheadline.bold())
                            Spacer()
                            Text(String(format: "%.1f cm", item.valueCm)).font(.subheadline.monospacedDigit())
                            Text(item.measuredAt.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Divider()
                    }
                }
            }
        }
        .sheet(isPresented: $showEditProfile) {
            EditUserProfileSheet()
        }
        .sheet(isPresented: $showAddCircumference) {
            NavigationStack {
                Form {
                    Picker("围度部位", selection: $selectedCircumference) {
                        ForEach(standardCircumferences) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    TextField("数值 (cm)", text: $inputCmText)
                        .keyboardType(.decimalPad)
                }
                .navigationTitle("记录身体围度")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddCircumference = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            if let v = Double(inputCmText) {
                                let sample = MetricSample(
                                    metricType: selectedCircumference,
                                    value: v,
                                    measuredAt: Date(),
                                    sourceId: DataSourceID.manualEntry.rawValue,
                                    sourceName: "手动录入",
                                    deviceName: "皮尺手动测量",
                                    importMethod: .manual,
                                    isManual: true
                                )
                                appState.saveSingleMetricSample(sample)
                            }
                            showAddCircumference = false
                        }
                    }
                }
            }
        }
        .alert("新增自定义围度", isPresented: $showAddCustomPart) {
            TextField("部位名称（如：颈围、肩围）", text: $customPartName)
            TextField("数值 (cm)", text: $customPartValue).keyboardType(.decimalPad)
            Button("保存") {
                if !customPartName.isEmpty, let v = Double(customPartValue) {
                    let rec = CustomCircumferenceRecord(partName: customPartName, valueCm: v)
                    try? appState.repository.saveDocument(rec, collection: "custom_circumferences", id: rec.id, updatedAt: rec.measuredAt)
                    appState.reloadAll()
                }
            }
            Button("取消", role: .cancel) {}
        }
    }
}

struct EditUserProfileSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var draft = UserProfile()

    var body: some View {
        NavigationStack {
            Form {
                TextField("昵称", text: $draft.name)
                Picker("性别", selection: $draft.gender) {
                    ForEach(BiologicalGender.allCases, id: \.self) { g in
                        Text(g.rawValue).tag(g)
                    }
                }
                Stepper("年龄: \(draft.age) 岁", value: $draft.age, in: 12...100)
                HStack {
                    Text("身高 (cm)")
                    Spacer()
                    TextField("175.0", value: $draft.heightCm, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
            }
            .navigationTitle("编辑基础档案")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        draft.updatedAt = Date()
                        try? appState.repository.saveDocument(draft, collection: "singleton", id: "user_profile")
                        appState.reloadAll()
                        dismiss()
                    }
                }
            }
            .onAppear { draft = appState.userProfile }
        }
    }
}

// MARK: - 睡眠与恢复模块

struct SleepRecoveryView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddSleep = false

    @State private var bedtime = Calendar.current.date(byAdding: .hour, value: -8, to: Date()) ?? Date()
    @State private var wakeTime = Date()
    @State private var deepMinutes = 90
    @State private var lightMinutes = 270
    @State private var remMinutes = 90
    @State private var fatigue = 4
    @State private var soreness = 3

    var body: some View {
        VStack(spacing: 16) {
            TechCard {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(MimiTheme.accentViolet)
                    Text("优先从 Apple Health 读取睡眠阶段；Apple Watch 睡眠分期为可穿戴设备估算，不可作为医学睡眠监测诊断结果。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !appState.sleepRecords.isEmpty {
                TechCard(title: "睡眠时长趋势") {
                    Chart(appState.sleepRecords.prefix(14).reversed()) { rec in
                        BarMark(
                            x: .value("日期", rec.wakeTime, unit: .day),
                            y: .value("小时", Double(rec.totalMinutes) / 60.0)
                        )
                        .foregroundStyle(MimiTheme.accentViolet)
                    }
                    .frame(height: 170)
                }
            }

            TechCard(title: "睡眠与恢复记录", subtitle: "\(appState.sleepRecords.count) 条") {
                VStack(alignment: .leading, spacing: 10) {
                    Button("手动补充睡眠与恢复评分") { showAddSleep = true }
                        .buttonStyle(.borderedProminent)

                    if appState.sleepRecords.isEmpty {
                        Text("暂无睡眠记录，可点击右上角或首页「同步健康」，或手动补充。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.sleepRecords.prefix(10)) { rec in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(String(format: "%.1f 小时", Double(rec.totalMinutes) / 60.0))
                                        .font(.headline.monospacedDigit())
                                    Spacer()
                                    Text("恢复评分 \(rec.recoveryScore)/100")
                                        .font(.caption.bold())
                                        .foregroundStyle(MimiTheme.accentEmerald)
                                }
                                Text("深睡 \(rec.deepMinutes)m · 浅睡 \(rec.lightMinutes)m · REM \(rec.remMinutes)m | 疲劳 \(rec.fatigueLevel)/10 · 酸痛 \(rec.sorenessLevel)/10")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("\(rec.wakeTime.formatted(date: .abbreviated, time: .shortened)) · 来源: \(rec.isManual ? "手动录入" : "Apple Health / Watch")")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Divider()
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showAddSleep) {
            NavigationStack {
                Form {
                    DatePicker("入睡时间", selection: $bedtime)
                    DatePicker("起床时间", selection: $wakeTime)
                    Stepper("深睡: \(deepMinutes) 分钟", value: $deepMinutes, in: 0...400, step: 10)
                    Stepper("浅睡: \(lightMinutes) 分钟", value: $lightMinutes, in: 0...600, step: 10)
                    Stepper("REM: \(remMinutes) 分钟", value: $remMinutes, in: 0...300, step: 10)
                    Stepper("疲劳程度: \(fatigue)/10", value: $fatigue, in: 1...10)
                    Stepper("肌肉酸痛: \(soreness)/10", value: $soreness, in: 1...10)
                }
                .navigationTitle("记录睡眠与恢复")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddSleep = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            let total = max(1, Int(wakeTime.timeIntervalSince(bedtime) / 60))
                            let score = max(20, min(100, Int(Double(total) / 480.0 * 80.0) + (10 - fatigue) * 2))
                            let rec = SleepRecord(
                                bedtime: bedtime,
                                wakeTime: wakeTime,
                                totalMinutes: total,
                                deepMinutes: deepMinutes,
                                lightMinutes: lightMinutes,
                                remMinutes: remMinutes,
                                fatigueLevel: fatigue,
                                sorenessLevel: soreness,
                                recoveryScore: score,
                                sourceId: DataSourceID.manualEntry.rawValue,
                                isManual: true
                            )
                            try? appState.repository.saveDocument(rec, collection: "sleep_records", id: rec.id, updatedAt: rec.wakeTime)
                            appState.reloadAll()
                            showAddSleep = false
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 身体进化档案（本地私有存储 + 同角度并排对比）

struct BodyEvolutionArchiveView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedAngle: PhotoAngle = .front
    @State private var selectedItem: PhotosPickerItem?
    @State private var compareLeftId: String?
    @State private var compareRightId: String?

    var filteredPhotos: [BodyEvolutionPhoto] {
        appState.evolutionPhotos.filter { $0.angle == selectedAngle }
    }

    var body: some View {
        VStack(spacing: 16) {
            TechCard {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill").foregroundStyle(MimiTheme.accentEmerald)
                    Text("所有身体照片默认仅加密保存在 iPhone 本地，绝不自动上传至任何云端或 AI 接口。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            TechCard(title: "拍摄/上传进化照片") {
                VStack(spacing: 10) {
                    Picker("角度", selection: $selectedAngle) {
                        ForEach(PhotoAngle.allCases) { angle in
                            Text(angle.rawValue).tag(angle)
                        }
                    }
                    .pickerStyle(.segmented)

                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Label("上传「\(selectedAngle.rawValue)」照片（自动关联当前体成分）", systemImage: "photo.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            if filteredPhotos.count >= 2 {
                TechCard(title: "同角度并排对比（\(selectedAngle.rawValue)）") {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            photoCompareColumn(
                                photo: filteredPhotos.first(where: { $0.id == compareLeftId }) ?? filteredPhotos.last!,
                                title: "早期"
                            )
                            photoCompareColumn(
                                photo: filteredPhotos.first(where: { $0.id == compareRightId }) ?? filteredPhotos.first!,
                                title: "最新"
                            )
                        }
                    }
                }
            }

            TechCard(title: "历史档案（\(filteredPhotos.count) 张）") {
                if filteredPhotos.isEmpty {
                    Text("暂无「\(selectedAngle.rawValue)」进化照片").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(filteredPhotos) { p in
                        HStack(spacing: 12) {
                            localPhotoThumbnail(filename: p.localFilename)
                                .frame(width: 64, height: 80)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.takenAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline.bold())
                                Text("体重: \(p.linkedWeightKg.map { String(format: "%.1fkg", $0) } ?? "--") | 体脂: \(p.linkedBodyFatPercent.map { String(format: "%.1f%%", $0) } ?? "--")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("肌肉: \(p.linkedMuscleMassKg.map { String(format: "%.1fkg", $0) } ?? "--") | 腰围: \(p.linkedWaistCm.map { String(format: "%.1fcm", $0) } ?? "--")")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        Divider()
                    }
                }
            }
        }
        .onChange(of: selectedItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data),
                   let jpeg = img.jpegData(compressionQuality: 0.85) {
                    let id = UUID().uuidString
                    if let filename = try? EvolutionPhotoStore.saveJPEGData(jpeg, id: id) {
                        let photo = BodyEvolutionPhoto(
                            id: id,
                            angle: selectedAngle,
                            localFilename: filename,
                            takenAt: Date(),
                            linkedWeightKg: appState.metricSummaries[.weight]?.currentSample?.value,
                            linkedBodyFatPercent: appState.metricSummaries[.bodyFatPercent]?.currentSample?.value,
                            linkedWaistCm: appState.metricSummaries[.waistCircumference]?.currentSample?.value,
                            linkedMuscleMassKg: appState.metricSummaries[.muscleMass]?.currentSample?.value
                        )
                        try? appState.repository.saveDocument(photo, collection: "evolution_photos", id: photo.id, updatedAt: photo.takenAt)
                        appState.reloadAll()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func localPhotoThumbnail(filename: String) -> some View {
        let url = EvolutionPhotoStore.fileURL(for: filename)
        if let uiImage = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            Rectangle().fill(Color.secondary.opacity(0.2))
        }
    }

    private func photoCompareColumn(photo: BodyEvolutionPhoto, title: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption.bold()).foregroundStyle(MimiTheme.accentCyan)
            localPhotoThumbnail(filename: photo.localFilename)
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(photo.takenAt.formatted(date: .abbreviated, time: .omitted))
                .font(.caption2)
                .foregroundStyle(.secondary)
            if let w = photo.linkedWeightKg {
                Text(String(format: "%.1f kg", w)).font(.caption2.monospacedDigit())
            }
        }
        .frame(maxWidth: .infinity)
    }
}
