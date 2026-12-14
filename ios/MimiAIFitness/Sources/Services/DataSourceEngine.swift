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

    /// 获取某项指标的来源优先级列表（精简为 4 个核心来源：Apple 健康 / 本地手动录入 / 图片 OCR / App 自身记录）
    public func preferences(for metricType: BodyMetricType) throws -> [MetricSourcePreference] {
        let activeIDs = Set(DataSourceID.activePrioritySources.map(\.rawValue))
        let saved = try repository.fetchSourcePreferences(for: metricType)
            .filter { activeIDs.contains($0.sourceId) }
        if !saved.isEmpty {
            let existingIDs = Set(saved.map(\.sourceId))
            var merged = saved
            var nextOrder = (saved.map(\.priorityOrder).max() ?? -1) + 1
            for src in DataSourceID.activePrioritySources where !existingIDs.contains(src.rawValue) {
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

        let defaults = DataSourceID.activePrioritySources
            .sorted { $0.defaultPriorityOrder < $1.defaultPriorityOrder }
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

    /// 构建“我的 → 数据来源与权限”列表（仅保留 1 个外部健康源：Apple 健康 + 3 个本地来源）
    public func buildAllDataSourcesInfo(isHealthKitAvailable: Bool = false) throws -> [DataSourceInfo] {
        let savedStates = try repository.fetchSavedDataSourceStates()
        let workoutCount = (try? repository.fetchDocuments(WorkoutSession.self, collection: "workout_sessions").count) ?? 0
        let mealCount = (try? repository.fetchDocuments(MealLogEntry.self, collection: "meal_logs").count) ?? 0
        let bodyCount = (try? repository.fetchBodyCompositions(limit: 5000).count) ?? 0

        var list: [DataSourceInfo] = []
        for src in DataSourceID.activePrioritySources {
            let sampleCount = try repository.countSamples(bySourceId: src.rawValue)
            let count = (src == .appInternal) ? (sampleCount + workoutCount + mealCount + bodyCount) : sampleCount
            let saved = savedStates[src.rawValue]

            let defaultRead: PlatformPermissionState = (src == .appleHealth)
                ? (isHealthKitAvailable ? .notDetermined : .unavailable)
                : .localReady

            let defaultWrite: PlatformPermissionState = {
                switch src {
                case .appleHealth:
                    return isHealthKitAvailable ? .notDetermined : .unavailable
                case .manualEntry, .appInternal:
                    return .localReady
                default:
                    return .unavailable
                }
            }()

            let defaultConn: DataSourceConnectionState = {
                if src == .appleHealth {
                    return isHealthKitAvailable ? .awaitingAuthorization : .unconfigured
                }
                return count > 0 ? .syncSucceeded : .connected
            }()

            let defaultDevice: String = {
                switch src {
                case .appleHealth: return "唯一外部健康数据中心（含已同步至健康的 Watch/体脂秤等）"
                case .manualEntry: return "本地数据库直接保存"
                case .visionOCR: return "Apple Vision 识别体脂秤报告（确认后保存）"
                case .appInternal: return "训练记录、饮食记录、身体测量记录"
                default: return src.displayName
                }
            }()

            let defaultMessage: String? = {
                switch src {
                case .appleHealth:
                    return isHealthKitAvailable
                        ? "尚未请求 HealthKit 授权，点击「授权并同步」以读取健康数据。"
                        : "当前运行环境不支持 HealthKit（需在真实 iPhone 上运行）。"
                case .manualEntry:
                    return "本地手动录入始终可用，直接保存至 SQLite 数据库。"
                case .visionOCR:
                    return "通过 Apple Vision 识别小米体脂秤报告截图，用户确认后保存。"
                case .appInternal:
                    return "包含训练记录 \(workoutCount) 次、饮食记录 \(mealCount) 条、体成分记录 \(bodyCount) 条。"
                default:
                    return nil
                }
            }()

            let supported: [BodyMetricType] = {
                switch src {
                case .appleHealth:
                    return [.weight, .bodyFatPercent, .bmi, .leanBodyMass, .height, .steps, .walkingDistance, .activeEnergy, .basalEnergy, .exerciseMinutes, .heartRate, .restingHeartRate, .sleepDurationMinutes]
                case .visionOCR:
                    return BodyMetricType.xiaomi19Metrics
                case .manualEntry, .appInternal:
                    return BodyMetricType.allCases
                default:
                    return []
                }
            }()

            // 本地来源不显示连接失败；若未停用则反映真实可用状态
            let resolvedState: DataSourceConnectionState = {
                if src.isLocalSource {
                    if let s = saved?.0, s == .disabled { return .disabled }
                    return count > 0 ? .syncSucceeded : .connected
                }
                return saved?.0 ?? defaultConn
            }()

            list.append(DataSourceInfo(
                sourceId: src.rawValue,
                sourceName: src.displayName,
                deviceName: defaultDevice,
                iconName: src.systemIconName,
                connectionState: resolvedState,
                supportedMetrics: supported,
                lastSyncAt: saved?.1,
                readPermission: saved?.2 ?? defaultRead,
                writePermission: saved?.3 ?? defaultWrite,
                recordCount: count,
                lastSyncMessage: saved?.4 ?? defaultMessage
            ))
        }
        return list
    }
}
