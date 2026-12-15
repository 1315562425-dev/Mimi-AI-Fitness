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
    @State private var presetPlanStyle: WorkoutPlanStyle = .abSplit
    @State private var showFreeWorkoutSheet = false
    @State private var activePlanDayForWorkout: WorkoutDaySchedule?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(alignment: .center) {
                    Text("训练系统")
                        .font(MimiTheme.pageTitleFont)
                        .tracking(MimiTheme.pageTitleTracking)
                        .foregroundStyle(MimiTheme.heroStart)

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            presetPlanStyle = .abSplit
                            showCreatePlanSheet = true
                        } label: {
                            Image(systemName: "calendar.badge.plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(MimiTheme.heroStart)
                                .frame(width: 34, height: 34)
                                .background(MimiTheme.cardBackground)
                                .clipShape(Circle())
                                .shadow(color: MimiTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)

                        Button {
                            showFreeWorkoutSheet = true
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 11, weight: .bold))
                                Text("开练")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(MimiTheme.trainingOrange)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                            .shadow(color: MimiTheme.trainingOrange.opacity(0.28), radius: 8, x: 0, y: 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)
                .background(MimiTheme.pageBackground)

                Picker("训练模块", selection: $selectedSubTab) {
                    ForEach(TrainingSubTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(MimiTheme.pageBackground)

                ScrollView {
                    VStack(spacing: MimiTheme.cardSpacing) {
                        switch selectedSubTab {
                        case .plans:
                            plansSection
                        case .library:
                            ExerciseLibraryView()
                        case .analytics:
                            TrainingAnalyticsView()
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
            .sheet(isPresented: $showCreatePlanSheet) {
                CreateWorkoutPlanSheet(initialStyle: presetPlanStyle)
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
        VStack(spacing: MimiTheme.cardSpacing) {
            if appState.workoutPlans.isEmpty {
                emptyPlanHeroCard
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
                            .tint(MimiTheme.trainingOrange)

                            ForEach(Array(plan.days.enumerated()), id: \.element.id) { index, day in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Day \(day.dayIndex) · \(day.title)")
                                            .font(.subheadline.bold())
                                            .foregroundStyle(MimiTheme.heroStart)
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
                                        Button {
                                            activePlanDayForWorkout = day
                                        } label: {
                                            Text("开练")
                                                .font(.system(size: 13, weight: .semibold))
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 6)
                                                .background(MimiTheme.trainingOrange)
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4)

                                if index < plan.days.count - 1 {
                                    Rectangle()
                                        .fill(MimiTheme.hairlineDivider)
                                        .frame(height: 0.5)
                                }
                            }
                        }
                    }
                }
            }

            TechCard(title: "最近训练完成记录", subtitle: "\(appState.workoutSessions.count) 次") {
                if appState.workoutSessions.isEmpty {
                    Text("暂无训练记录").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        let recent = Array(appState.workoutSessions.prefix(10))
                        ForEach(Array(recent.enumerated()), id: \.element.id) { index, s in
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(MimiTheme.trainingOrange.opacity(0.12))
                                        .frame(width: 42, height: 42)
                                    Image(systemName: "dumbbell.fill")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(MimiTheme.trainingOrange)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(s.title)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(MimiTheme.heroStart)
                                    Text("\(s.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(s.sets.count)组")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    MetricNumberDisplay(
                                        valueText: "\(Int(s.totalVolumeKg))",
                                        unitText: "kg",
                                        font: .system(size: 17, weight: .bold, design: .rounded),
                                        valueColor: MimiTheme.trainingOrange
                                    )
                                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                                        Text("\(s.durationMinutes)")
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(MimiTheme.heroStart)
                                        Text("分钟")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 10)

                            if index < recent.count - 1 {
                                Rectangle()
                                    .fill(MimiTheme.hairlineDivider)
                                    .frame(height: 0.5)
                            }
                        }
                    }
                }
            }
        }
    }

    private var emptyPlanHeroCard: some View {
        let quickStyles: [(label: String, style: WorkoutPlanStyle)] = [
            ("增肌减脂", .recomp),
            ("AB训练", .abSplit),
            ("上下肢", .upperLower),
            ("全身", .fullBody)
        ]

        return ZStack(alignment: .topTrailing) {
            MimiTheme.heroGradient

            Circle()
                .fill(MimiTheme.trainingOrange.opacity(0.28))
                .frame(width: 170, height: 170)
                .blur(radius: 42)
                .offset(x: 40, y: -45)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(MimiTheme.trainingOrange)
                    Text("训练计划引擎")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(MimiTheme.trainingOrange)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("开始您的训练计划")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                    Text("一键生成专属周期模板，或直接开启自由力量训练。")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                HStack(spacing: 8) {
                    ForEach(quickStyles, id: \.label) { item in
                        Button {
                            presetPlanStyle = item.style
                            showCreatePlanSheet = true
                        } label: {
                            Text(item.label)
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.12))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    presetPlanStyle = .abSplit
                    showCreatePlanSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14, weight: .bold))
                        Text("生成 AI 训练计划")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(MimiTheme.trainingOrange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: MimiTheme.cardCornerRadius, style: .continuous))
        .shadow(color: MimiTheme.heroStart.opacity(0.18), radius: 14, x: 0, y: 6)
    }
}

struct CreateWorkoutPlanSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedStyle: WorkoutPlanStyle
    @State private var customName = ""
    @State private var cycleDays = 7

    init(initialStyle: WorkoutPlanStyle = .abSplit) {
        _selectedStyle = State(initialValue: initialStyle)
    }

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
