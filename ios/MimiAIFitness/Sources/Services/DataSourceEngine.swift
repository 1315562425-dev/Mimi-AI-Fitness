import Foundation

public enum TrendTimeRange: String, CaseIterable, Identifiable, Sendable {
    case day = "日"
    case week = "周"
    case month = "月"
    case quarter = "季度"
    case year = "年度"

    public var id: String { rawValue }

    public var lookbackDays: Int {
        switch self {
        case .day: return 1
        case .week: return 7
        case .month: return 30
        case .quarter: return 90
        case .year: return 365
        }
    }
}

public struct MetricSummary: Sendable {
    public var metricType: BodyMetricType
    public var currentSample: MetricSample?
    public var previousSample: MetricSample?
    public var todayDelta: Double?
    public var weekDelta: Double?
    public var monthDelta: Double?
    public var allSourceLatest: [String: MetricSample]
    public var history: [MetricSample]
}

/// 模块化数据来源 Provider 协议（未来新增华为手环/小米手环/其他体脂秤只需实现此协议）
public protocol HealthDataProvider: Sendable {
    var sourceID: DataSourceID { get }
    var defaultDeviceName: String { get }
    var supportedMetrics: [BodyMetricType] { get }
    func requestAuthorization() async throws -> (read: PlatformPermissionState, write: PlatformPermissionState)
    func fetchIncrementalSamples(since: Date?) async throws -> [MetricSample]
}

/// 数据优先级与聚合引擎：严格按单项指标独立优先级解析主显示值，绝不重复累加，保留多来源历史
public final class DataSourcePriorityEngine: @unchecked Sendable {
    private let repository: FitnessRepository

    public init(repository: FitnessRepository) {
        self.repository = repository
    }

    /// 获取某项指标的来源优先级列表（若尚未配置，自动按默认优先级初始化）
    public func preferences(for metricType: BodyMetricType) throws -> [MetricSourcePreference] {
        let saved = try repository.fetchSourcePreferences(for: metricType)
        if !saved.isEmpty {
            let existingIDs = Set(saved.map(\.sourceId))
            var merged = saved
            var nextOrder = (saved.map(\.priorityOrder).max() ?? -1) + 1
            for src in DataSourceID.allCases where !existingIDs.contains(src.rawValue) {
                merged.append(MetricSourcePreference(
                    metricType: metricType,
                    sourceId: src.rawValue,
                    priorityOrder: nextOrder,
                    isEnabled: true
                ))
                nextOrder += 1
            }
            return merged.sorted { $0.priorityOrder < $1.priorityOrder }
        }

        let defaults = DataSourceID.allCases.sorted { $0.defaultPriorityOrder < $1.defaultPriorityOrder }
            .enumerated()
            .map { idx, src in
                MetricSourcePreference(
                    metricType: metricType,
                    sourceId: src.rawValue,
                    priorityOrder: idx,
                    isEnabled: true
                )
            }
        try repository.saveSourcePreferences(defaults)
        return defaults
    }

    public func updatePreferences(for metricType: BodyMetricType, orderedSourceIDs: [String], enabledMap: [String: Bool]) throws {
        let prefs = orderedSourceIDs.enumerated().map { idx, sid in
            MetricSourcePreference(
                metricType: metricType,
                sourceId: sid,
                priorityOrder: idx,
                isEnabled: enabledMap[sid] ?? true
            )
        }
        try repository.saveSourcePreferences(prefs)
    }

    public func setSourceEnabled(for metricType: BodyMetricType, sourceId: String, isEnabled: Bool) throws {
        var current = try preferences(for: metricType)
        if let idx = current.firstIndex(where: { $0.sourceId == sourceId }) {
            current[idx].isEnabled = isEnabled
            try repository.saveSourcePreferences(current)
        }
    }

    /// 汇总某项指标的当前主显示值、上一次数值、日/周/月变化及多来源对比
    public func summarize(metricType: BodyMetricType, filterSourceId: String? = nil, referenceDate: Date = Date()) throws -> MetricSummary {
        let prefs = try preferences(for: metricType)
        let enabledSet = Set(prefs.filter(\.isEnabled).map(\.sourceId))
        let priorityRank = Dictionary(uniqueKeysWithValues: prefs.map { ($0.sourceId, $0.priorityOrder) })

        let allSamples = try repository.fetchMetricSamples(metricType: metricType, sourceId: filterSourceId, includeDeleted: false, limit: 1000)

        // 按来源分别保留最新一条记录（用于多来源对比）
        var latestPerSource: [String: MetricSample] = [:]
        for s in allSamples {
            if latestPerSource[s.sourceId] == nil {
                latestPerSource[s.sourceId] = s
            }
        }

        // 仅在启用来源中筛选（当用户主动筛选单个来源时以该来源为准）
        let activeSamples: [MetricSample]
        if filterSourceId != nil {
            activeSamples = allSamples
        } else {
            activeSamples = allSamples.filter { enabledSet.contains($0.sourceId) }
        }

        // 主显示值：优先取最高优先级且有数据的来源的最新值；同来源按时间倒序
        let currentSample: MetricSample? = {
            if filterSourceId != nil {
                return activeSamples.first
            }
            let orderedEnabledSources = prefs.filter(\.isEnabled).sorted { $0.priorityOrder < $1.priorityOrder }
            for pref in orderedEnabledSources {
                if let match = latestPerSource[pref.sourceId] {
                    return match
                }
            }
            return activeSamples.first
        }()

        // 历史对比序列：优先与主显示来源一致，若无则按时间与优先级排序
        let primarySourceSamples: [MetricSample] = {
            guard let cur = currentSample else { return [] }
            let sameSource = activeSamples.filter { $0.sourceId == cur.sourceId }
            if sameSource.count >= 2 { return sameSource }
            return activeSamples.sorted { lhs, rhs in
                if lhs.measuredAt != rhs.measuredAt { return lhs.measuredAt > rhs.measuredAt }
                return (priorityRank[lhs.sourceId] ?? 99) < (priorityRank[rhs.sourceId] ?? 99)
            }
        }()

        let previousSample = primarySourceSamples.dropFirst().first

        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: referenceDate)
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: referenceDate) ?? referenceDate
        let monthAgo = calendar.date(byAdding: .day, value: -30, to: referenceDate) ?? referenceDate

        let todayDelta: Double? = {
            guard let cur = currentSample else { return nil }
            let baseline = primarySourceSamples.first { $0.measuredAt < startOfToday }
            return baseline.map { cur.value - $0.value }
        }()

        let weekDelta: Double? = {
            guard let cur = currentSample else { return nil }
            let baseline = primarySourceSamples.last { $0.measuredAt >= weekAgo } ?? primarySourceSamples.first { $0.measuredAt < weekAgo }
            guard let base = baseline, base.id != cur.id else { return nil }
            return cur.value - base.value
        }()

        let monthDelta: Double? = {
            guard let cur = currentSample else { return nil }
            let baseline = primarySourceSamples.last { $0.measuredAt >= monthAgo } ?? primarySourceSamples.first { $0.measuredAt < monthAgo }
            guard let base = baseline, base.id != cur.id else { return nil }
            return cur.value - base.value
        }()

        return MetricSummary(
            metricType: metricType,
            currentSample: currentSample,
            previousSample: previousSample,
            todayDelta: todayDelta,
            weekDelta: weekDelta,
            monthDelta: monthDelta,
            allSourceLatest: latestPerSource,
            history: activeSamples
        )
    }

    public func trendPoints(for metricType: BodyMetricType, range: TrendTimeRange, filterSourceId: String? = nil, referenceDate: Date = Date()) throws -> [MetricSample] {
        let summary = try summarize(metricType: metricType, filterSourceId: filterSourceId, referenceDate: referenceDate)
        let cutoff = Calendar.current.date(byAdding: .day, value: -range.lookbackDays, to: referenceDate) ?? referenceDate
        return summary.history
            .filter { $0.measuredAt >= cutoff }
            .sorted { $0.measuredAt < $1.measuredAt }
    }

    /// 构建“我的 → 数据来源与权限”列表（不含 DeepSeek AI）
    public func buildAllDataSourcesInfo() throws -> [DataSourceInfo] {
        let savedStates = try repository.fetchSavedDataSourceStates()
        var list: [DataSourceInfo] = []
        for src in DataSourceID.allCases {
            let count = try repository.countSamples(bySourceId: src.rawValue)
            let saved = savedStates[src.rawValue]
            let defaultRead: PlatformPermissionState = (src == .appleHealth || src == .appleWatch) ? .notDetermined : .localReady
            let defaultWrite: PlatformPermissionState = (src == .appleHealth) ? .notDetermined : .unavailable
            let defaultConn: DataSourceConnectionState = (src == .manualEntry || src == .visionOCR) ? .connected : .disconnected
            let defaultDevice: String = {
                switch src {
                case .appleHealth: return "Apple 健康 App"
                case .appleWatch: return "Apple Watch"
                case .iPhone: return "iPhone 传感器"
                case .xiaomiScale: return "小米体脂秤"
                case .manualEntry: return "本机手动录入"
                case .visionOCR: return "Apple Vision OCR"
                case .otherDevice: return "外部蓝牙/导出设备"
                case .otherFitnessApp: return "第三方健身导入"
                }
            }()

            let supported: [BodyMetricType] = {
                switch src {
                case .xiaomiScale, .visionOCR:
                    return BodyMetricType.xiaomi19Metrics
                case .appleHealth:
                    return [.weight, .bodyFatPercent, .bmi, .leanBodyMass, .steps, .walkingDistance, .activeEnergy, .exerciseMinutes, .restingHeartRate, .sleepDurationMinutes]
                case .appleWatch:
                    return [.steps, .walkingDistance, .activeEnergy, .exerciseMinutes, .restingHeartRate, .sleepDurationMinutes]
                case .iPhone:
                    return [.steps, .walkingDistance]
                case .manualEntry, .otherDevice, .otherFitnessApp:
                    return BodyMetricType.allCases
                }
            }()

            list.append(DataSourceInfo(
                sourceId: src.rawValue,
                sourceName: src.displayName,
                deviceName: defaultDevice,
                iconName: src.systemIconName,
                connectionState: saved?.0 ?? defaultConn,
                supportedMetrics: supported,
                lastSyncAt: saved?.1,
                readPermission: saved?.2 ?? defaultRead,
                writePermission: saved?.3 ?? defaultWrite,
                recordCount: count,
                lastSyncMessage: saved?.4
            ))
        }
        return list
    }
}
