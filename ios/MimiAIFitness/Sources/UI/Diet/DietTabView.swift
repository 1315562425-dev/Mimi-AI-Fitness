import SwiftUI
import Charts
import PhotosUI

struct DietTabView: View {
    @EnvironmentObject private var appState: AppState
    @State private var quickMealCategory: MealCategory?
    @State private var showTargetSheet = false
    @State private var showAddCustomFoodSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: MimiTheme.cardSpacing) {
                    headerBar
                    todayNutritionCard
                    mealsBreakdownCard
                    weeklyCalorieChartCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(MimiTheme.pageBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $quickMealCategory) { category in
                AddMealLogSheet(initialCategory: category)
            }
            .sheet(isPresented: $showTargetSheet) {
                NutritionTargetSheet()
            }
            .sheet(isPresented: $showAddCustomFoodSheet) {
                AddCustomFoodSheet()
            }
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            Text("饮食与营养")
                .font(MimiTheme.pageTitleFont)
                .tracking(MimiTheme.pageTitleTracking)
                .foregroundStyle(MimiTheme.heroStart)

            Spacer()

            HStack(spacing: 8) {
                Button {
                    showTargetSheet = true
                } label: {
                    Text("目标")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(MimiTheme.cardBackground)
                        .foregroundStyle(MimiTheme.heroStart)
                        .clipShape(Capsule())
                        .shadow(color: MimiTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                }
                .buttonStyle(.plain)

                Button {
                    showAddCustomFoodSheet = true
                } label: {
                    Text("食物库")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(MimiTheme.cardBackground)
                        .foregroundStyle(MimiTheme.heroStart)
                        .clipShape(Capsule())
                        .shadow(color: MimiTheme.cardShadowColor, radius: 6, x: 0, y: 2)
                }
                .buttonStyle(.plain)

                Button {
                    quickMealCategory = .lunch
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(MimiTheme.nutritionGreen)
                        .clipShape(Circle())
                        .shadow(color: MimiTheme.nutritionGreen.opacity(0.28), radius: 8, x: 0, y: 3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    private var todayNutritionCard: some View {
        let nut = appState.todayNutritionSummary
        let target = appState.nutritionTarget
        let targetCalories = max(target.dailyCalories, 1)
        let consumed = nut.totalCalories
        let remaining = max(0, target.dailyCalories - consumed)
        let overAmount = max(0, consumed - target.dailyCalories)
        let progress = min(max(consumed / targetCalories, 0), 1)

        return TechCard(title: "今日营养摄入", subtitle: "目标完成率 \(Int(min(100, nut.calorieCompletionRate * 100)))%") {
            VStack(spacing: 18) {
                // 大号弧形热量仪表盘
                ZStack {
                    // 背景弧 (240度)
                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(
                            MimiTheme.nutritionGreen.opacity(0.14),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(140.4))

                    // 进度弧
                    Circle()
                        .trim(from: 0, to: 0.72 * progress)
                        .stroke(
                            overAmount > 0 ? MimiTheme.trainingOrange : MimiTheme.nutritionGreen,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(140.4))
                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)

                    VStack(spacing: 4) {
                        Text(overAmount > 0 ? "已超出目标" : "还可摄入")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        MetricNumberDisplay(
                            valueText: "\(Int(overAmount > 0 ? overAmount : remaining))",
                            unitText: "kcal",
                            font: .system(size: 30, weight: .bold, design: .rounded),
                            valueColor: overAmount > 0 ? MimiTheme.trainingOrange : MimiTheme.heroStart
                        )

                        HStack(spacing: 12) {
                            Text("已摄入 \(Int(consumed))")
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text("目标 \(Int(target.dailyCalories)) kcal")
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    .offset(y: 6)
                }
                .frame(width: 196, height: 164)
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(MimiTheme.hairlineDivider)
                    .frame(height: 0.5)

                // 三色横向进度条（绿 / 蓝 / 橙）
                VStack(spacing: 12) {
                    macroProgressBar(
                        title: "蛋白质",
                        current: nut.totalProteinG,
                        target: target.proteinGrams,
                        unit: "g",
                        color: MimiTheme.nutritionGreen
                    )
                    macroProgressBar(
                        title: "碳水化合物",
                        current: nut.totalCarbsG,
                        target: target.carbsGrams,
                        unit: "g",
                        color: MimiTheme.bodyBlue
                    )
                    macroProgressBar(
                        title: "脂肪",
                        current: nut.totalFatG,
                        target: target.fatGrams,
                        unit: "g",
                        color: MimiTheme.trainingOrange,
                        extraText: "饮水 \(Int(nut.totalWaterMl)) / \(Int(target.waterMl)) ml"
                    )
                }

                if !nut.safetyNotices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(nut.safetyNotices, id: \.self) { notice in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "exclamationmark.shield.fill")
                                    .foregroundStyle(MimiTheme.trainingOrange)
                                    .font(.caption)
                                Text(notice)
                                    .font(.caption)
                                    .foregroundStyle(MimiTheme.trainingOrange)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func macroProgressBar(
        title: String,
        current: Double,
        target: Double,
        unit: String,
        color: Color,
        extraText: String? = nil
    ) -> some View {
        let ratio = target > 0 ? min(max(current / target, 0), 1) : 0

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MimiTheme.heroStart)
                    if let extraText {
                        Text("· \(extraText)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(Int(current))")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(MimiTheme.heroStart)
                    Text("/ \(Int(target)) \(unit)")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(color.opacity(0.14))
                    Capsule()
                        .fill(color)
                        .frame(width: max(6, geo.size.width * ratio))
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: ratio)
                }
            }
            .frame(height: 8)
        }
    }

    private var mealsBreakdownCard: some View {
        let todayLogs = appState.mealLogs.filter { Calendar.current.isDateInToday($0.eatenAt) }
        return TechCard(title: "今日分餐记录", subtitle: "\(todayLogs.count) 项") {
            VStack(alignment: .leading, spacing: 0) {
                let categories = MealCategory.allCases
                ForEach(Array(categories.enumerated()), id: \.element.id) { index, category in
                    let items = todayLogs.filter { $0.mealCategory == category }
                    let mealCalories = Int(items.reduce(0) { $0 + $1.calories })

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Text(category.rawValue)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(MimiTheme.heroStart)

                            Spacer()

                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(mealCalories)")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(mealCalories > 0 ? MimiTheme.heroStart : .secondary)
                                Text("kcal")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }

                            Button {
                                quickMealCategory = category
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(MimiTheme.nutritionGreen)
                                    .frame(width: 28, height: 28)
                                    .background(MimiTheme.nutritionGreen.opacity(0.14))
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        if items.isEmpty {
                            Text("暂未记录")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(items) { entry in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 5) {
                                            Text(entry.foodName)
                                                .font(.subheadline)
                                                .foregroundStyle(MimiTheme.heroStart)
                                            if entry.isEstimated {
                                                Text("估算")
                                                    .font(.system(size: 10, weight: .medium))
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1)
                                                    .background(MimiTheme.warningAmber.opacity(0.16))
                                                    .foregroundStyle(MimiTheme.warningAmber)
                                                    .clipShape(Capsule())
                                            }
                                        }
                                        Text("\(Int(entry.weightGrams))g · P:\(Int(entry.proteinG)) F:\(Int(entry.fatG)) C:\(Int(entry.carbsG))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(Int(entry.calories)) kcal")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 10)

                    if index < categories.count - 1 {
                        Rectangle()
                            .fill(MimiTheme.hairlineDivider)
                            .frame(height: 0.5)
                    }
                }
            }
        }
    }

    private var weeklyCalorieChartCard: some View {
        let cal = Calendar.current
        let dailyPoints: [(date: Date, kcal: Double)] = (0..<7).reversed().map { offset in
            let day = cal.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            let total = appState.mealLogs
                .filter { cal.isDate($0.eatenAt, inSameDayAs: day) }
                .reduce(0) { $0 + $1.calories }
            return (day, total)
        }

        return TechCard(title: "近 7 日热量趋势") {
            Chart(dailyPoints, id: \.date) { item in
                BarMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("热量", item.kcal)
                )
                .foregroundStyle(MimiTheme.nutritionGreen.gradient)
                .cornerRadius(6)
            }
            .frame(height: 170)
        }
    }
}

struct AddMealLogSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var category: MealCategory
    @State private var searchText = ""
    @State private var selectedFood: FoodDatabaseItem?
    @State private var foodName = ""
    @State private var grams = 150.0
    @State private var calories = 200.0
    @State private var proteinG = 20.0
    @State private var fatG = 5.0
    @State private var carbsG = 15.0
    @State private var waterMl = 0.0
    @State private var isEstimated = false
    @State private var showCamera = false

    init(initialCategory: MealCategory = .lunch) {
        _category = State(initialValue: initialCategory)
    }

    private var filteredFoods: [FoodDatabaseItem] {
        if searchText.isEmpty { return appState.foodItems }
        return appState.foodItems.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("餐次与快捷识别") {
                    Picker("餐次", selection: $category) {
                        ForEach(MealCategory.allCases) { c in Text(c.rawValue).tag(c) }
                    }
                    .pickerStyle(.segmented)

                    Button {
                        showCamera = true
                    } label: {
                        Label("拍摄食物照片（估算后可手动修正）", systemImage: "camera.fill")
                    }
                }

                Section("从食物库选择（支持家常菜/外卖/自定义）") {
                    TextField("搜索食物...", text: $searchText)
                    ForEach(filteredFoods.prefix(6)) { item in
                        Button {
                            selectedFood = item
                            foodName = item.name
                            grams = item.defaultServingGrams
                            recalculate(from: item, grams: grams)
                            isEstimated = false
                        } label: {
                            HStack {
                                Text(item.name).foregroundStyle(.primary)
                                Spacer()
                                Text("\(Int(item.caloriesPer100g)) kcal/100g")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("营养明细（支持人工修正）") {
                    TextField("食物名称", text: $foodName)
                    HStack {
                        Text("重量 (g)")
                        Spacer()
                        TextField("150", value: $grams, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .onChange(of: grams) { newVal in
                                if let item = selectedFood {
                                    recalculate(from: item, grams: newVal)
                                }
                            }
                    }
                    numericRow("热量 (kcal)", value: $calories)
                    numericRow("蛋白质 (g)", value: $proteinG)
                    numericRow("脂肪 (g)", value: $fatG)
                    numericRow("碳水 (g)", value: $carbsG)
                    numericRow("饮水补充 (ml)", value: $waterMl)
                }
            }
            .navigationTitle("记录饮食")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let entry = MealLogEntry(
                            mealCategory: category,
                            foodName: foodName.isEmpty ? "自定义餐食" : foodName,
                            weightGrams: grams,
                            calories: calories,
                            proteinG: proteinG,
                            fatG: fatG,
                            carbsG: carbsG,
                            waterMl: waterMl,
                            eatenAt: Date(),
                            sourceId: DataSourceID.manualEntry.rawValue,
                            importMethod: isEstimated ? .aiEstimate : .manual,
                            isEstimated: isEstimated,
                            confidence: isEstimated ? 0.75 : 1.0
                        )
                        try? appState.repository.saveDocument(entry, collection: "meal_logs", id: entry.id, updatedAt: entry.eatenAt)
                        appState.reloadAll()
                        dismiss()
                    }
                    .disabled(foodName.isEmpty && waterMl <= 0)
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePickerView(sourceType: .camera) { _ in
                    // 拍照后标记为待确认估算，用户必须确认或修改食物名称与克重
                    isEstimated = true
                    if foodName.isEmpty { foodName = "拍照餐食（请核对名称与克重）" }
                }
            }
        }
    }

    private func numericRow(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }

    private func recalculate(from item: FoodDatabaseItem, grams: Double) {
        let f = max(0, grams) / 100.0
        calories = item.caloriesPer100g * f
        proteinG = item.proteinPer100g * f
        fatG = item.fatPer100g * f
        carbsG = item.carbsPer100g * f
    }
}

struct NutritionTargetSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var target = NutritionTarget()

    var body: some View {
        NavigationStack {
            Form {
                Section("每日营养目标") {
                    targetField("热量目标 (kcal)", value: $target.dailyCalories)
                    targetField("蛋白质目标 (g)", value: $target.proteinGrams)
                    targetField("脂肪目标 (g)", value: $target.fatGrams)
                    targetField("碳水目标 (g)", value: $target.carbsGrams)
                    targetField("饮水目标 (ml)", value: $target.waterMl)
                }
                if target.dailyCalories < 1200 {
                    Section {
                        Text("提示：不建议设置低于 1200 kcal 的极低热量目标。")
                            .font(.caption)
                            .foregroundStyle(MimiTheme.accentCoral)
                    }
                }
            }
            .navigationTitle("营养目标设置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        target.updatedAt = Date()
                        try? appState.repository.saveDocument(target, collection: "singleton", id: "nutrition_target")
                        appState.reloadAll()
                        dismiss()
                    }
                }
            }
            .onAppear { target = appState.nutritionTarget }
        }
    }

    private func targetField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }
}

struct AddCustomFoodSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var kcal = 150.0
    @State private var protein = 10.0
    @State private var fat = 5.0
    @State private var carbs = 15.0

    var body: some View {
        NavigationStack {
            Form {
                TextField("食物名称", text: $name)
                HStack { Text("每100g 热量(kcal)"); Spacer(); TextField("150", value: $kcal, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80) }
                HStack { Text("每100g 蛋白质(g)"); Spacer(); TextField("10", value: $protein, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80) }
                HStack { Text("每100g 脂肪(g)"); Spacer(); TextField("5", value: $fat, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80) }
                HStack { Text("每100g 碳水(g)"); Spacer(); TextField("15", value: $carbs, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80) }
            }
            .navigationTitle("新增自定义食物")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let item = FoodDatabaseItem(
                            name: name,
                            category: "自定义",
                            caloriesPer100g: kcal,
                            proteinPer100g: protein,
                            fatPer100g: fat,
                            carbsPer100g: carbs,
                            isCustom: true
                        )
                        try? appState.repository.saveDocument(item, collection: "custom_foods", id: item.id)
                        appState.reloadAll()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
