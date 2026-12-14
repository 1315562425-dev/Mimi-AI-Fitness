import Foundation

public struct WeeklyFrequencyPoint: Identifiable, Sendable {
    public var id: Date { weekStart }
    public var weekStart: Date
    public var count: Int
}

public struct BehaviorFrequencyStats: Sendable {
    public var totalCount: Int
    public var todayCount: Int
    public var thisWeekCount: Int
    public var thisMonthCount: Int
    public var last7DaysCount: Int
    public var last30DaysCount: Int
    public var last90DaysCount: Int
    public var averageIntervalDays: Double?
    public var weeklyTrend: [WeeklyFrequencyPoint]
}

/// 独立频率统计引擎（手淫记录与性生活记录分别调用，绝不合并统计）
public enum PrivateStatsService {
    public static func computeFrequencyStats(dates: [Date], referenceDate: Date = Date()) -> BehaviorFrequencyStats {
        let cal = Calendar.current
        let sortedDesc = dates.sorted(by: >)
        let todayStart = cal.startOfDay(for: referenceDate)
        let weekInterval = cal.dateInterval(of: .weekOfYear, for: referenceDate)
        let monthInterval = cal.dateInterval(of: .month, for: referenceDate)

        let day7Cutoff = cal.date(byAdding: .day, value: -7, to: referenceDate) ?? referenceDate
        let day30Cutoff = cal.date(byAdding: .day, value: -30, to: referenceDate) ?? referenceDate
        let day90Cutoff = cal.date(byAdding: .day, value: -90, to: referenceDate) ?? referenceDate

        let todayCount = sortedDesc.filter { $0 >= todayStart }.count
        let thisWeekCount = weekInterval.map { iv in sortedDesc.filter { $0 >= iv.start && $0 < iv.end }.count } ?? 0
        let thisMonthCount = monthInterval.map { iv in sortedDesc.filter { $0 >= iv.start && $0 < iv.end }.count } ?? 0

        let last7 = sortedDesc.filter { $0 >= day7Cutoff }.count
        let last30 = sortedDesc.filter { $0 >= day30Cutoff }.count
        let last90 = sortedDesc.filter { $0 >= day90Cutoff }.count

        let avgIntervalDays: Double? = {
            guard sortedDesc.count >= 2 else { return nil }
            let totalSpan = sortedDesc.first!.timeIntervalSince(sortedDesc.last!)
            return (totalSpan / 86400.0) / Double(sortedDesc.count - 1)
        }()

        // 最近 8 周每周趋势
        var weeklyPoints: [WeeklyFrequencyPoint] = []
        for offset in (0..<8).reversed() {
            if let targetDay = cal.date(byAdding: .weekOfYear, value: -offset, to: referenceDate),
               let iv = cal.dateInterval(of: .weekOfYear, for: targetDay) {
                let c = sortedDesc.filter { $0 >= iv.start && $0 < iv.end }.count
                weeklyPoints.append(WeeklyFrequencyPoint(weekStart: iv.start, count: c))
            }
        }

        return BehaviorFrequencyStats(
            totalCount: sortedDesc.count,
            todayCount: todayCount,
            thisWeekCount: thisWeekCount,
            thisMonthCount: thisMonthCount,
            last7DaysCount: last7,
            last30DaysCount: last30,
            last90DaysCount: last90,
            averageIntervalDays: avgIntervalDays,
            weeklyTrend: weeklyPoints
        )
    }
}
