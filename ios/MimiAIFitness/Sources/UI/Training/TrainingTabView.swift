import SwiftUI
import Charts

enum TrainingSubTab: String, CaseIterable, Identifiable {
    case plans = "训练计划"
    case library = "动作库"
    case analytics = "训练统计"

    var id: String { rawValue }
}

struct TrainingTabView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedSubTab: TrainingSubTab = .plans
    @State private var showCreatePlanSheet = false
    @State private var showFreeWorkoutSheet = false
    @State private var activePlanDayForWorkout: WorkoutDaySchedule?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("训练模块", selection: $selectedSubTab) {
                    ForEach(TrainingSubTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedSubTab {
                        case .plans:
                            plansSection
                        case .library:
                            ExerciseLibraryView()
                        case .analytics:
                            TrainingAnalyticsView()
                        }
                    }
                    .padding(16)
                }
                .background(MimiTheme.pageBackground)
            }
            .navigationTitle("训练系统")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showCreatePlanSheet = true
                    } label: {
                        Label("新建计划", systemImage: "calendar.badge.plus")
                    }
                    Button {
                        showFreeWorkoutSheet = true
                    } label: {
                        Label("快速开练", systemImage: "play.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showCreatePlanSheet) {
                CreateWorkoutPlanSheet()
            }
            .sheet(isPresented: $showFreeWorkoutSheet) {
                ActiveWorkoutSessionSheet(initialTitle: "自由力量训练", plannedExercises: [])
            }
            .sheet(item: $activePlanDayForWorkout) { day in
                ActiveWorkoutSessionSheet(initialTitle: day.title, plannedExercises: day.exercises)
            }
        }
    }

    private var plansSection: some View {
        VStack(spacing: 16) {
            if appState.workoutPlans.isEmpty {
                TechCard(title: "开始您的训练计划") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("尚未创建训练计划，可一键生成「增肌减脂」「AB 训练」「上下肢」或「全身训练」模板，也可以随时直接开始自由训练。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("创建训练计划") { showCreatePlanSheet = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            } else {
                ForEach(appState.workoutPlans) { plan in
                    TechCard(title: plan.name, subtitle: "\(plan.style.rawValue) · \(plan.cycleDays)天周期") {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("每日训练提醒 (\(String(format: "%02d:%02d", plan.reminderHour, plan.reminderMinute)))", isOn: Binding(
                                get: { plan.reminderEnabled },
                                set: { enabled in
                                    var updated = plan
                                    updated.reminderEnabled = enabled
                                    try? appState.repository.saveDocument(updated, collection: "workout_plans", id: updated.id, updatedAt: updated.createdAt)
                                    Task {
                                        if enabled {
                                            _ = await NotificationService.scheduleWorkoutReminder(planName: updated.name, hour: updated.reminderHour, minute: updated.reminderMinute)
                                        } else {
                                            NotificationService.cancelWorkoutReminder()
                                        }
                                    }
                                    appState.reloadAll()
                                }
                            ))
                            .font(.subheadline)

                            ForEach(plan.days) { day in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Day \(day.dayIndex) · \(day.title)")
                                            .font(.subheadline.bold())
                                        if day.isRestDay {
                                            Text("主动恢复与拉伸").font(.caption).foregroundStyle(.secondary)
                                        } else {
                                            Text(day.exercises.map(\.exerciseName).joined(separator: "、"))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    Spacer()
                                    if !day.isRestDay {
                                        Button("开练") {
                                            activePlanDayForWorkout = day
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)
                                    }
                                }
                                Divider()
                            }
                        }
                    }
                }
            }

            TechCard(title: "最近训练完成记录", subtitle: "\(appState.workoutSessions.count) 次") {
                if appState.workoutSessions.isEmpty {
                    Text("暂无训练记录").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(appState.workoutSessions.prefix(10)) { s in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.title).font(.subheadline.bold())
                                Text("\(s.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(s.durationMinutes)分钟 · \(s.sets.count)组")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(Int(s.totalVolumeKg)) kg")
                                .font(.subheadline.monospacedDigit().bold())
                                .foregroundStyle(MimiTheme.accentCyan)
                        }
                        Divider()
                    }
                }
            }
        }
    }
}

struct CreateWorkoutPlanSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedStyle: WorkoutPlanStyle = .abSplit
    @State private var customName = ""
    @State private var cycleDays = 7

    var body: some View {
        NavigationStack {
            Form {
                Picker("计划模板", selection: $selectedStyle) {
                    ForEach(WorkoutPlanStyle.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                TextField("计划名称（留空使用模板默认名）", text: $customName)
                Stepper("周期天数: \(cycleDays) 天", value: $cycleDays, in: 2...14)
            }
            .navigationTitle("新建训练计划")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("生成并启用") {
                        var plan = ExerciseLibraryService.createTemplatePlan(style: selectedStyle)
                        if !customName.trimmingCharacters(in: .whitespaces).isEmpty {
                            plan.name = customName
                        }
                        plan.cycleDays = cycleDays
                        try? appState.repository.saveDocument(plan, collection: "workout_plans", id: plan.id, updatedAt: plan.createdAt)
                        appState.reloadAll()
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - 实时训练记录（自动带入上次成绩 + 个人最佳对比 + 训练总结）

struct ActiveWorkoutSessionSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let initialTitle: String
    let plannedExercises: [PlannedExerciseItem]

    @State private var sessionTitle = ""
    @State private var sessionId = UUID().uuidString
    @State private var startedAt = Date()
    @State private var loggedSets: [WorkoutSetLog] = []

    @State private var selectedExercise: ExerciseDefinition?
    @State private var weightKgText = "20"
    @State private var repsText = "10"
    @State private var rpe: Double = 7.5
    @State private var feeling = "良好"
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("训练信息") {
                    TextField("训练名称", text: $sessionTitle)
                    HStack {
                        Text("总训练量")
                        Spacer()
                        Text("\(Int(loggedSets.reduce(0) { $0 + $1.volumeKg })) kg")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(MimiTheme.accentCyan)
                    }
                }

                Section("录入一组训练成绩") {
                    Picker("选择动作", selection: Binding(
                        get: { selectedExercise?.id ?? "" },
                        set: { newId in
                            if let found = appState.exercises.first(where: { $0.id == newId }) {
                                selectedExercise = found
                                prefillLastPerformance(for: found.name)
                            }
                        }
                    )) {
                        ForEach(appState.exercises) { ex in
                            Text("\(ex.name) (\(ex.primaryMuscle.rawValue))").tag(ex.id)
                        }
                    }

                    if let ex = selectedExercise {
                        let analytics = ExerciseLibraryService.analyzeExercise(ex.name, sessions: appState.workoutSessions)
                        if analytics.bestWeightKg > 0 {
                            Text("历史最佳(PR): \(String(format: "%.1f kg", analytics.bestWeightKg))")
                                .font(.caption)
                                .foregroundStyle(MimiTheme.accentAmber)
                        }
                    }

                    HStack {
                        Text("重量 (kg)")
                        Spacer()
                        TextField("20", text: $weightKgText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    HStack {
                        Text("次数")
                        Spacer()
                        TextField("10", text: $repsText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    Stepper("主观难度 RPE: \(String(format: "%.1f", rpe))", value: $rpe, in: 5...10, step: 0.5)
                    TextField("训练感受（如：泵感足/偏累）", text: $feeling)
                    TextField("备注（可选）", text: $notes)

                    Button("记录本组") {
                        guard let ex = selectedExercise,
                              let w = Double(weightKgText),
                              let r = Int(repsText), r > 0 else { return }
                        let setNum = loggedSets.filter { $0.exerciseId == ex.id }.count + 1
                        let log = WorkoutSetLog(
                            sessionId: sessionId,
                            exerciseId: ex.id,
                            exerciseName: ex.name,
                            muscleGroup: ex.primaryMuscle,
                            setNumber: setNum,
                            weightKg: w,
                            reps: r,
                            rpe: rpe,
                            feeling: feeling,
                            notes: notes.isEmpty ? nil : notes
                        )
                        loggedSets.append(log)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Section("已完成组数 (\(loggedSets.count) 组)") {
                    ForEach(loggedSets) { s in
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(s.exerciseName) · 第\(s.setNumber)组").font(.subheadline.bold())
                                Text("RPE \(String(format: "%.1f", s.rpe)) · \(s.feeling)").font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(String(format: "%.1f", s.weightKg))kg × \(s.reps)")
                                .font(.subheadline.monospacedDigit())
                        }
                    }
                }
            }
            .navigationTitle("训练记录")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("放弃") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成训练") {
                        let session = WorkoutSession(
                            id: sessionId,
                            title: sessionTitle.isEmpty ? "力量训练" : sessionTitle,
                            startedAt: startedAt,
                            endedAt: Date(),
                            isCompleted: true,
                            sets: loggedSets
                        )
                        try? appState.repository.saveDocument(session, collection: "workout_sessions", id: session.id, updatedAt: session.startedAt)
                        appState.reloadAll()
                        dismiss()
                    }
                    .disabled(loggedSets.isEmpty)
                }
            }
            .onAppear {
                sessionTitle = initialTitle
                if let firstPlanned = plannedExercises.first,
                   let match = appState.exercises.first(where: { $0.id == firstPlanned.exerciseId }) {
                    selectedExercise = match
                    weightKgText = String(firstPlanned.targetWeightKg)
                    repsText = String(firstPlanned.targetReps)
                } else if let first = appState.exercises.first {
                    selectedExercise = first
                    prefillLastPerformance(for: first.name)
                }
            }
        }
    }

    private func prefillLastPerformance(for exerciseName: String) {
        for session in appState.workoutSessions {
            if let lastSet = session.sets.last(where: { $0.exerciseName == exerciseName }) {
                weightKgText = String(lastSet.weightKg)
                repsText = String(lastSet.reps)
                return
            }
        }
    }
}

// MARK: - 动作教学库

struct ExerciseLibraryView: View {
    @EnvironmentObject private var appState: AppState
    @State private var searchText = ""
    @State private var selectedMuscle: MuscleGroup? = nil
    @State private var onlyFavorites = false
    @State private var showAddCustomExercise = false

    @State private var customName = ""
    @State private var customMuscle: MuscleGroup = .chest
    @State private var customEquipment: EquipmentType = .dumbbell
    @State private var customInstructions = ""

    private var filtered: [ExerciseDefinition] {
        appState.exercises.filter { ex in
            if onlyFavorites && !ex.isFavorite { return false }
            if let m = selectedMuscle, ex.primaryMuscle != m { return false }
            if !searchText.isEmpty && !ex.name.localizedCaseInsensitiveContains(searchText) { return false }
            return true
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            TechCard {
                VStack(spacing: 10) {
                    TextField("搜索动作名称...", text: $searchText)
                        .textFieldStyle(.roundedBorder)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            Button("全部肌群") { selectedMuscle = nil }
                                .buttonStyle(.bordered)
                                .tint(selectedMuscle == nil ? MimiTheme.accentCyan : .secondary)
                            ForEach(MuscleGroup.allCases) { m in
                                Button(m.rawValue) { selectedMuscle = (selectedMuscle == m) ? nil : m }
                                    .buttonStyle(.bordered)
                                    .tint(selectedMuscle == m ? MimiTheme.accentCyan : .secondary)
                            }
                        }
                    }

                    HStack {
                        Toggle("仅看收藏", isOn: $onlyFavorites).font(.subheadline)
                        Spacer()
                        Button("新增自定义动作") { showAddCustomExercise = true }
                            .buttonStyle(.bordered)
                    }
                }
            }

            ForEach(filtered) { ex in
                NavigationLink {
                    ExerciseDetailView(exercise: ex)
                } label: {
                    TechCard {
                        HStack(spacing: 12) {
                            Image(systemName: ex.imageSymbol)
                                .font(.title2)
                                .foregroundStyle(MimiTheme.accentCyan)
                                .frame(width: 40)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(ex.name).font(.headline).foregroundStyle(.primary)
                                    if ex.isFavorite {
                                        Image(systemName: "star.fill").foregroundStyle(MimiTheme.accentAmber).font(.caption)
                                    }
                                }
                                Text("主肌群: \(ex.primaryMuscle.rawValue) · 器械: \(ex.equipment.rawValue)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showAddCustomExercise) {
            NavigationStack {
                Form {
                    TextField("动作名称", text: $customName)
                    Picker("主要肌群", selection: $customMuscle) {
                        ForEach(MuscleGroup.allCases) { m in Text(m.rawValue).tag(m) }
                    }
                    Picker("所需器械", selection: $customEquipment) {
                        ForEach(EquipmentType.allCases) { e in Text(e.rawValue).tag(e) }
                    }
                    TextField("正确动作要点", text: $customInstructions, axis: .vertical)
                }
                .navigationTitle("新增自定义动作")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { showAddCustomExercise = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            let newEx = ExerciseDefinition(
                                name: customName,
                                primaryMuscle: customMuscle,
                                equipment: customEquipment,
                                instructions: customInstructions.isEmpty ? "控制离心与向心节奏，保持核心稳定。" : customInstructions,
                                commonMistakes: "避免代偿与惯性借力",
                                isCustom: true
                            )
                            try? appState.repository.saveDocument(newEx, collection: "exercises", id: newEx.id)
                            appState.reloadAll()
                            showAddCustomExercise = false
                        }
                        .disabled(customName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
    }
}

struct ExerciseDetailView: View {
    @EnvironmentObject private var appState: AppState
    @State var exercise: ExerciseDefinition

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TechCard(title: exercise.name, subtitle: exercise.equipment.rawValue) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: exercise.imageSymbol)
                                .font(.system(size: 42))
                                .foregroundStyle(MimiTheme.accentCyan)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("主要肌群：\(exercise.primaryMuscle.rawValue)").font(.subheadline.bold())
                                if !exercise.secondaryMuscles.isEmpty {
                                    Text("辅助肌群：\(exercise.secondaryMuscles.map(\.rawValue).joined(separator: "、"))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                TechCard(title: "正确动作说明") {
                    Text(exercise.instructions).font(.subheadline)
                }

                TechCard(title: "常见错误") {
                    Text(exercise.commonMistakes).font(.subheadline).foregroundStyle(MimiTheme.accentCoral)
                }

                if !exercise.alternativeNames.isEmpty {
                    TechCard(title: "替代动作") {
                        Text(exercise.alternativeNames.joined(separator: " / ")).font(.subheadline)
                    }
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .navigationTitle("动作教学")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    exercise.isFavorite.toggle()
                    try? appState.repository.saveDocument(exercise, collection: "exercises", id: exercise.id)
                    appState.reloadAll()
                } label: {
                    Image(systemName: exercise.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(MimiTheme.accentAmber)
                }
            }
        }
    }
}

// MARK: - 训练统计分析

struct TrainingAnalyticsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        let stats = ExerciseLibraryService.computeOverview(sessions: appState.workoutSessions, plans: appState.workoutPlans)
        VStack(spacing: 16) {
            TechCard(title: "训练频率与完成率", subtitle: "基于真实训练记录") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    MetricTile(title: "本周训练", valueText: "\(stats.weeklySessionCount) 次", accent: MimiTheme.accentCyan)
                    MetricTile(title: "本月训练", valueText: "\(stats.monthlySessionCount) 次", accent: MimiTheme.accentEmerald)
                    MetricTile(title: "完成率", valueText: "\(Int(stats.completionRate * 100))%", accent: MimiTheme.accentAmber)
                }
            }

            if !stats.muscleGroupVolume.isEmpty {
                TechCard(title: "各肌群累计训练量 (kg)") {
                    Chart(Array(stats.muscleGroupVolume.keys), id: \.self) { group in
                        BarMark(
                            x: .value("肌群", group.rawValue),
                            y: .value("训练量", stats.muscleGroupVolume[group] ?? 0)
                        )
                        .foregroundStyle(MimiTheme.accentCyan)
                    }
                    .frame(height: 190)
                }
            }

            if !stats.plateauWarnings.isEmpty {
                TechCard(title: "训练停滞提醒") {
                    ForEach(stats.plateauWarnings, id: \.self) { warn in
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(MimiTheme.accentAmber)
                            Text(warn).font(.caption)
                        }
                    }
                }
            }
        }
    }
}
