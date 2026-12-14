import SwiftUI
import Charts
import PhotosUI

// MARK: - 2. 阴茎尺寸记录

struct PrivateMeasurementView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var showAddSheet = false
    @State private var editingItem: PrivateMeasurement?
    @State private var filterState: MeasurementState? = nil
    @State private var useDateFilter = false
    @State private var filterStartDate = Calendar.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
    @State private var filterEndDate = Date()

    private var filteredRecords: [PrivateMeasurement] {
        vaultState.measurements.filter { item in
            if let st = filterState, item.state != st { return false }
            if useDateFilter {
                let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: filterEndDate)) ?? filterEndDate
                if item.measuredAt < Calendar.current.startOfDay(for: filterStartDate) || item.measuredAt > endOfDay {
                    return false
                }
            }
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(MimiTheme.accentAmber)
                        Text("测量状态（疲软/半勃起/充分勃起）、方法（抵骨/非抵骨）及温度环境不同会显著影响读数，切勿将不同状态的数据直接作为精确尺寸变化比较。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                TechCard(title: "状态与日期筛选") {
                    VStack(spacing: 10) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                Button("全部状态") { filterState = nil }
                                    .buttonStyle(.bordered)
                                    .tint(filterState == nil ? MimiTheme.accentCyan : .secondary)
                                ForEach(MeasurementState.allCases) { st in
                                    Button(st.rawValue) { filterState = (filterState == st) ? nil : st }
                                        .buttonStyle(.bordered)
                                        .tint(filterState == st ? MimiTheme.accentCyan : .secondary)
                                }
                            }
                        }
                        Toggle("按自定义日期筛选", isOn: $useDateFilter).font(.subheadline)
                        if useDateFilter {
                            DatePicker("开始", selection: $filterStartDate, displayedComponents: .date)
                            DatePicker("结束", selection: $filterEndDate, displayedComponents: .date)
                        }
                    }
                }

                if !filteredRecords.isEmpty {
                    let sorted = filteredRecords.sorted { $0.measuredAt < $1.measuredAt }
                    TechCard(title: "长度与周长变化曲线", subtitle: filterState?.rawValue ?? "全部状态") {
                        Chart {
                            ForEach(sorted) { m in
                                if let el = m.erectLengthCm {
                                    LineMark(x: .value("日期", m.measuredAt), y: .value("勃起长(cm)", el), series: .value("类型", "勃起长度"))
                                        .foregroundStyle(MimiTheme.accentCyan)
                                }
                                if let fl = m.flaccidLengthCm {
                                    LineMark(x: .value("日期", m.measuredAt), y: .value("疲软长(cm)", fl), series: .value("类型", "疲软长度"))
                                        .foregroundStyle(MimiTheme.accentEmerald)
                                }
                                if let eg = m.erectGirthCm {
                                    LineMark(x: .value("日期", m.measuredAt), y: .value("勃起周(cm)", eg), series: .value("类型", "勃起周长"))
                                        .foregroundStyle(MimiTheme.accentViolet)
                                }
                            }
                        }
                        .frame(height: 190)
                    }
                }

                TechCard(title: "历史测量时间轴", subtitle: "\(filteredRecords.count) 条") {
                    if filteredRecords.isEmpty {
                        Text("暂无测量记录，点击右上角「+」新增。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(filteredRecords) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item.measuredAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.subheadline.bold())
                                    Spacer()
                                    Text(item.state.rawValue)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(MimiTheme.accentCyan.opacity(0.15))
                                        .foregroundStyle(MimiTheme.accentCyan)
                                        .clipShape(Capsule())
                                }
                                Text("疲软：长 \(item.flaccidLengthCm.map { String(format: "%.1fcm", $0) } ?? "--") / 周 \(item.flaccidGirthCm.map { String(format: "%.1fcm", $0) } ?? "--")")
                                    .font(.caption)
                                Text("勃起：长 \(item.erectLengthCm.map { String(format: "%.1fcm", $0) } ?? "--") / 周 \(item.erectGirthCm.map { String(format: "%.1fcm", $0) } ?? "--") · 硬度 \(item.hardnessGrade.map { "\($0)级" } ?? "--")")
                                    .font(.caption)
                                Text("方法：\(item.method.rawValue)\(item.environment.map { " · 环境：\($0)" } ?? "")")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                if let note = item.note, !note.isEmpty {
                                    Text("备注：\(note)").font(.caption2).foregroundStyle(.secondary)
                                }
                                HStack {
                                    Button("编辑") { editingItem = item }.buttonStyle(.bordered).controlSize(.small)
                                    Button("移入回收站", role: .destructive) {
                                        try? vaultState.repository.softDelete(id: item.id, table: .measurements)
                                        vaultState.reloadDecryptedData()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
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
        .navigationTitle("阴茎尺寸记录")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAddSheet = true } label: { Image(systemName: "plus.circle.fill") }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            PrivateMeasurementEditorSheet(existing: nil)
                .environmentObject(vaultState)
        }
        .sheet(item: $editingItem) { item in
            PrivateMeasurementEditorSheet(existing: item)
                .environmentObject(vaultState)
        }
    }
}

struct PrivateMeasurementEditorSheet: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @Environment(\.dismiss) private var dismiss
    let existing: PrivateMeasurement?

    @State private var draft = PrivateMeasurement()
    @State private var envText = ""
    @State private var noteText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("测量条件（所有尺寸字段均可按实际情况选填）") {
                    DatePicker("测量日期与时间", selection: $draft.measuredAt)
                    Picker("测量状态", selection: $draft.state) {
                        ForEach(MeasurementState.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    Picker("测量方法", selection: $draft.method) {
                        ForEach(MeasurementMethod.allCases) { m in Text(m.rawValue).tag(m) }
                    }
                    TextField("测量环境（如：室温/晨起/温水后）", text: $envText)
                }

                Section("尺寸与硬度（选填）") {
                    optField("疲软长度 (cm)", value: $draft.flaccidLengthCm)
                    optField("疲软周长 (cm)", value: $draft.flaccidGirthCm)
                    optField("勃起长度 (cm)", value: $draft.erectLengthCm)
                    optField("勃起周长 (cm)", value: $draft.erectGirthCm)
                    Picker("勃起硬度自评", selection: Binding(
                        get: { draft.hardnessGrade ?? 0 },
                        set: { draft.hardnessGrade = $0 == 0 ? nil : $0 }
                    )) {
                        Text("不填写").tag(0)
                        Text("1级（增大但无明显硬度）").tag(1)
                        Text("2级（微硬但不足以插入）").tag(2)
                        Text("3级（较硬可插入但未完全坚硬）").tag(3)
                        Text("4级（完全坚硬）").tag(4)
                    }
                }

                Section("备注") {
                    TextField("备注（可选）", text: $noteText, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "新增尺寸测量" : "编辑尺寸测量")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加密保存") {
                        draft.environment = envText.isEmpty ? nil : envText
                        draft.note = noteText.isEmpty ? nil : noteText
                        draft.updatedAt = Date()
                        try? vaultState.repository.saveMeasurement(draft)
                        vaultState.reloadDecryptedData()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let existing {
                    draft = existing
                    envText = existing.environment ?? ""
                    noteText = existing.note ?? ""
                }
            }
        }
    }

    private func optField(_ title: String, value: Binding<Double?>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("选填", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }
}

// MARK: - 3. 私密照片档案（CryptoKit AES-GCM 加密 + 并排对比 + 左右滑动对比）

struct PrivatePhotoVaultView: View {
    @EnvironmentObject private var vaultState: PrivateVaultState
    @State private var selectedAngle: PrivatePhotoAngle = .front
    @State private var customAngleName = ""
    @State private var photoNote = ""
    @State private var selectedPickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var compareMode = 0 // 0: 并排对比, 1: 左右滑动对比
    @State private var sliderRatio: Double = 0.5
    @State private var reminderDays = 30
    @State private var reminderEnabled = true

    private var angleFiltered: [PrivatePhoto] {
        vaultState.photos.filter { $0.angle == selectedAngle }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lock.shield.fill").foregroundStyle(MimiTheme.accentEmerald)
                        Text("私密照片经 AES-GCM 加密后仅保存在本地隔离目录，绝不进入系统照片图库，绝不自动上传至任何云端或 AI。请保持拍摄距离、光线、角度与状态一致，勿根据透视推算精确尺寸。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                TechCard(title: "拍摄或导入加密照片") {
                    VStack(spacing: 10) {
                        Picker("角度", selection: $selectedAngle) {
                            ForEach(PrivatePhotoAngle.allCases) { a in Text(a.rawValue).tag(a) }
                        }
                        .pickerStyle(.segmented)

                        if selectedAngle == .custom {
                            TextField("自定义角度名称（如：俯视/45度）", text: $customAngleName)
                                .textFieldStyle(.roundedBorder)
                        }
                        TextField("备注（如：光线/状态说明）", text: $photoNote)
                            .textFieldStyle(.roundedBorder)

                        HStack {
                            Button {
                                showCamera = true
                            } label: {
                                Label("原生相机拍摄", systemImage: "camera.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            PhotosPicker(selection: $selectedPickerItem, matching: .images) {
                                Label("导入照片", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                if angleFiltered.count >= 2 {
                    TechCard(title: "同角度对比（\(selectedAngle.rawValue) · 保持原始比例）") {
                        VStack(spacing: 12) {
                            Picker("对比方式", selection: $compareMode) {
                                Text("并排对比").tag(0)
                                Text("左右滑动对比").tag(1)
                            }
                            .pickerStyle(.segmented)

                            let leftPhoto = angleFiltered.last!
                            let rightPhoto = angleFiltered.first!

                            if compareMode == 0 {
                                HStack(spacing: 10) {
                                    VStack {
                                        decryptedImage(filename: leftPhoto.encryptedFilename)
                                            .frame(height: 190)
                                        Text("早期: \(leftPhoto.takenAt.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    VStack {
                                        decryptedImage(filename: rightPhoto.encryptedFilename)
                                            .frame(height: 190)
                                        Text("最新: \(rightPhoto.takenAt.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            } else {
                                VStack(spacing: 8) {
                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            decryptedImage(filename: rightPhoto.encryptedFilename)
                                                .frame(width: geo.size.width, height: 220)
                                            decryptedImage(filename: leftPhoto.encryptedFilename)
                                                .frame(width: geo.size.width, height: 220)
                                                .mask(
                                                    HStack(spacing: 0) {
                                                        Rectangle().frame(width: geo.size.width * sliderRatio)
                                                        Spacer(minLength: 0)
                                                    }
                                                )
                                            Rectangle()
                                                .fill(MimiTheme.accentCyan)
                                                .frame(width: 2, height: 220)
                                                .offset(x: geo.size.width * sliderRatio)
                                        }
                                    }
                                    .frame(height: 220)
                                    Slider(value: $sliderRatio, in: 0...1)
                                    HStack {
                                        Text("左: \(leftPhoto.takenAt.formatted(date: .abbreviated, time: .omitted))")
                                        Spacer()
                                        Text("右: \(rightPhoto.takenAt.formatted(date: .abbreviated, time: .omitted))")
                                    }
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                TechCard(title: "定期拍摄提醒（中性通知）") {
                    VStack(spacing: 8) {
                        Toggle("启用定期拍摄提醒", isOn: $reminderEnabled)
                        Picker("提醒周期", selection: $reminderDays) {
                            Text("每 7 天").tag(7)
                            Text("每 15 天").tag(15)
                            Text("每 30 天（默认）").tag(30)
                            Text("每 60 天").tag(60)
                        }
                        Button("保存提醒设置") {
                            let rem = PrivateReminder(kind: .photo, intervalDays: reminderDays, isEnabled: reminderEnabled)
                            try? vaultState.repository.saveReminder(rem)
                            Task { _ = await PrivateNotificationService.scheduleNeutralReminder(rem) }
                        }
                        .buttonStyle(.bordered)
                    }
                }

                TechCard(title: "加密照片时间轴", subtitle: "\(vaultState.photos.count) 张") {
                    if vaultState.photos.isEmpty {
                        Text("暂无私密照片").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(vaultState.photos) { photo in
                            HStack(spacing: 12) {
                                decryptedImage(filename: photo.encryptedFilename)
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("\(photo.displayAngle) · \(photo.takenAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.subheadline.bold())
                                    if let note = photo.note, !note.isEmpty {
                                        Text(note).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    try? vaultState.repository.softDelete(id: photo.id, table: .photos)
                                    vaultState.reloadDecryptedData()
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
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("私密照片档案")
        .sheet(isPresented: $showCamera) {
            ImagePickerView(sourceType: .camera) { img in
                savePhoto(img)
            }
        }
        .onChange(of: selectedPickerItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    savePhoto(img)
                }
            }
        }
    }

    private func savePhoto(_ image: UIImage) {
        guard let jpeg = image.jpegData(compressionQuality: 0.88) else { return }
        let id = UUID().uuidString
        if let filename = try? vaultState.repository.crypto.saveEncryptedPhoto(jpeg, id: id) {
            let meta = PrivatePhoto(
                id: id,
                takenAt: Date(),
                angle: selectedAngle,
                customAngleName: selectedAngle == .custom ? customAngleName : nil,
                encryptedFilename: filename,
                note: photoNote.isEmpty ? nil : photoNote
            )
            try? vaultState.repository.savePhotoMeta(meta)
            photoNote = ""
            vaultState.reloadDecryptedData()
        }
    }

    @ViewBuilder
    private func decryptedImage(filename: String) -> some View {
        if let data = try? vaultState.repository.crypto.loadDecryptedPhoto(filename: filename),
           let uiImg = UIImage(data: data) {
            Image(uiImage: uiImg)
                .resizable()
                .scaledToFit()
        } else {
            Rectangle().fill(Color.secondary.opacity(0.2))
        }
    }
}
