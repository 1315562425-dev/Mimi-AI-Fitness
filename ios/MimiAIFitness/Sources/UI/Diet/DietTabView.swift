import SwiftUI
import Charts
import PhotosUI

struct DietTabView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showAddMealSheet = false
    @State private var showTargetSheet = false
    @State private var showAddCustomFoodSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    todayNutritionCard
                    mealsBreakdownCard
                    weeklyCalorieChartCard
                }
                .padding(16)
            }
            .background(MimiTheme.pageBackground)
            .navigationTitle("饮食与营养")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("目标") { showTargetSheet = true }
                    Button("自定义食物") { showAddCustomFoodSheet = true }
                    Button {
                        showAddMealSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddMealSheet) {
                AddMealLogSheet()
            }
            .sheet(isPresented: $showTargetSheet) {
                NutritionTargetSheet()
            }
            .sheet(isPresented: $showAddCustomFoodSheet) {
                AddCustomFoodSheet()
            }
        }
    }

    private var todayNutritionCard: some View {
        let nut = appState.todayNutritionSummary
        let target = appState.nutritionTarget
        return TechCard(title: "今日营养摄入", subtitle: "目标完成率 \(Int(min(100, nut.calorieCompletionRate * 100)))%") {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    MetricTile(
                        title: "总热量",
                        valueText: "\(Int(nut.totalCalories)) kcal",
                        subtitle: "目标 \(Int(target.dailyCalories)) kcal",
                        accent: MimiTheme.accentAmber
                    )
                    MetricTile(
                        title: "蛋白质",
                        valueText: "\(Int(nut.totalProteinG)) g",
                        subtitle: "目标 \(Int(target.proteinGrams)) g",
                        accent: MimiTheme.accentCyan
                    )
                    MetricTile(
                        title: "碳水化合物",
                        valueText: "\(Int(nut.totalCarbsG)) g",
                        subtitle: "目标 \(Int(target.carbsGrams)) g",
                        accent: MimiTheme.accentEmerald
                    )
                    MetricTile(
                        title: "脂肪 / 饮水",
                        valueText: "\(Int(nut.totalFatG))g / \(Int(nut.totalWaterMl))ml",
                        subtitle: "目标 \(Int(target.fatGrams))g / \(Int(target.waterMl))ml",
                        accent: MimiTheme.accentViolet
                    )
                }

                ForEach(nut.safetyNotices, id: \.self) { notice in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.shield.fill").foregroundStyle(MimiTheme.accentCoral)
                        Text(notice).font(.caption).foregroundStyle(MimiTheme.accentCoral)
                    }
                }
            }
        }
    }

    private var mealsBreakdownCard: some View {
        let todayLogs = appState.mealLogs.filter { Calendar.current.isDateInToday($0.eatenAt) }
        return TechCard(title: "今日分餐记录", subtitle: "\(todayLogs.count) 项") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(MealCategory.allCases) { category in
                    let items = todayLogs.filter { $0.mealCategory == category }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(category.rawValue).font(.subheadline.bold())
                            Spacer()
                            Text("\(Int(items.reduce(0) { $0 + $1.calories })) kcal")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if items.isEmpty {
                            Text("未记录").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(items) { entry in
                                HStack {
                                    VStack(alignment: .leading) {
                                        HStack(spacing: 4) {
                                            Text(entry.foodName).font(.subheadline)
                                            if entry.isEstimated {
                                                Text("估算").font(.caption2).padding(.horizontal, 5).background(MimiTheme.accentAmber.opacity(0.2)).clipShape(Capsule())
                                            }
                                        }
                                        Text("\(Int(entry.weightGrams))g · P:\(Int(entry.proteinG)) F:\(Int(entry.fatG)) C:\(Int(entry.carbsG))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(Int(entry.calories)) kcal")
                                        .font(.caption.monospacedDigit())
                                }
                            }
                        }
                        Divider()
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
                .foregroundStyle(MimiTheme.accentEmerald)
            }
            .frame(height: 170)
        }
    }
}

struct AddMealLogSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var category: MealCategory = .lunch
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
