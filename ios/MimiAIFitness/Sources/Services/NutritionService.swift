import Foundation

public struct DailyNutritionSummary: Sendable {
    public var date: Date
    public var totalCalories: Double
    public var totalProteinG: Double
    public var totalFatG: Double
    public var totalCarbsG: Double
    public var totalWaterMl: Double
    public var calorieCompletionRate: Double
    public var proteinCompletionRate: Double
    public var safetyNotices: [String]
}

/// 饮食与营养数据库服务（内置中国家常菜、外卖、预制食品 + 营养安全护栏）
public enum NutritionService {
    public static let builtInFoods: [FoodDatabaseItem] = [
        FoodDatabaseItem(id: "food_chicken_breast", name: "水煮/香煎鸡胸肉", category: "高蛋白肉类", caloriesPer100g: 133, proteinPer100g: 24.6, fatPer100g: 3.0, carbsPer100g: 1.2, defaultServingGrams: 150),
        FoodDatabaseItem(id: "food_rice", name: "熟米饭", category: "主食", caloriesPer100g: 116, proteinPer100g: 2.6, fatPer100g: 0.3, carbsPer100g: 25.9, defaultServingGrams: 180),
        FoodDatabaseItem(id: "food_egg", name: "水煮鸡蛋", category: "蛋奶", caloriesPer100g: 144, proteinPer100g: 13.3, fatPer100g: 8.8, carbsPer100g: 2.8, defaultServingGrams: 60),
        FoodDatabaseItem(id: "food_tomato_egg", name: "番茄炒蛋（家常）", category: "中国家常菜", caloriesPer100g: 108, proteinPer100g: 6.2, fatPer100g: 7.1, carbsPer100g: 4.8, defaultServingGrams: 220),
        FoodDatabaseItem(id: "food_beef_noodle", name: "红烧牛肉面（外卖）", category: "外卖/面食", caloriesPer100g: 145, proteinPer100g: 6.8, fatPer100g: 4.5, carbsPer100g: 19.2, defaultServingGrams: 450),
        FoodDatabaseItem(id: "food_steamed_fish", name: "清蒸鲈鱼", category: "中国家常菜", caloriesPer100g: 105, proteinPer100g: 18.6, fatPer100g: 3.4, carbsPer100g: 0.5, defaultServingGrams: 200),
        FoodDatabaseItem(id: "food_broccoli", name: "白灼西兰花", category: "蔬菜", caloriesPer100g: 36, proteinPer100g: 4.1, fatPer100g: 0.6, carbsPer100g: 4.3, defaultServingGrams: 150),
        FoodDatabaseItem(id: "food_sweet_potato", name: "蒸红薯", category: "主食", caloriesPer100g: 86, proteinPer100g: 1.6, fatPer100g: 0.1, carbsPer100g: 20.1, defaultServingGrams: 150),
        FoodDatabaseItem(id: "food_malatang", name: "轻油麻辣烫（综合）", category: "外卖/预制", caloriesPer100g: 98, proteinPer100g: 5.5, fatPer100g: 4.2, carbsPer100g: 9.5, defaultServingGrams: 500),
        FoodDatabaseItem(id: "food_greek_yogurt", name: "无糖酸奶/希腊酸奶", category: "蛋奶", caloriesPer100g: 72, proteinPer100g: 7.5, fatPer100g: 2.0, carbsPer100g: 5.8, defaultServingGrams: 150),
        FoodDatabaseItem(id: "food_protein_shake", name: "乳清蛋白粉（冲泡）", category: "补剂", caloriesPer100g: 380, proteinPer100g: 78.0, fatPer100g: 4.5, carbsPer100g: 6.5, defaultServingGrams: 30),
        FoodDatabaseItem(id: "food_beef_lean", name: "卤牛腱子", category: "中国家常菜", caloriesPer100g: 142, proteinPer100g: 26.0, fatPer100g: 3.2, carbsPer100g: 1.8, defaultServingGrams: 120)
    ]

    public static func summarizeDay(
        date: Date,
        logs: [MealLogEntry],
        target: NutritionTarget,
        safety: HealthSafetyProfile
    ) -> DailyNutritionSummary {
        let cal = Calendar.current
        let dayLogs = logs.filter { cal.isDate($0.eatenAt, inSameDayAs: date) }
        let totalCal = dayLogs.reduce(0) { $0 + $1.calories }
        let totalP = dayLogs.reduce(0) { $0 + $1.proteinG }
        let totalF = dayLogs.reduce(0) { $0 + $1.fatG }
        let totalC = dayLogs.reduce(0) { $0 + $1.carbsG }
        let totalW = dayLogs.reduce(0) { $0 + $1.waterMl }

        var notices: [String] = []
        if target.dailyCalories < 1200 {
            notices.append("当前热量目标低于 1200 kcal，不建议长期极低热量饮食，请注意基础代谢与营养均衡。")
        }
        if safety.hasKidneyIssue && totalP > 140 {
            notices.append("您已标注肾脏相关注意事项，今日蛋白质已达 \(Int(totalP))g，请勿盲目追求高蛋白饮食并遵医嘱。")
        }
        if safety.hasBloodSugarAbnormality && totalC > target.carbsGrams {
            notices.append("您已标注血糖异常注意事项，建议关注精制碳水比例并分餐摄入。")
        }

        return DailyNutritionSummary(
            date: date,
            totalCalories: totalCal,
            totalProteinG: totalP,
            totalFatG: totalF,
            totalCarbsG: totalC,
            totalWaterMl: totalW,
            calorieCompletionRate: target.dailyCalories > 0 ? totalCal / target.dailyCalories : 0,
            proteinCompletionRate: target.proteinGrams > 0 ? totalP / target.proteinGrams : 0,
            safetyNotices: notices
        )
    }

    public static func makeMealEntry(
        from item: FoodDatabaseItem,
        grams: Double,
        category: MealCategory,
        eatenAt: Date = Date()
    ) -> MealLogEntry {
        let factor = max(0, grams) / 100.0
        return MealLogEntry(
            mealCategory: category,
            foodName: item.name,
            weightGrams: grams,
            calories: item.caloriesPer100g * factor,
            proteinG: item.proteinPer100g * factor,
            fatG: item.fatPer100g * factor,
            carbsG: item.carbsPer100g * factor,
            eatenAt: eatenAt,
            sourceId: DataSourceID.manualEntry.rawValue,
            importMethod: .manual,
            isEstimated: false,
            confidence: 1.0
        )
    }
}
