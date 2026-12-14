import SwiftUI

struct PrivateHealthEntryView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var vaultState: PrivateVaultState

    @State private var passcodeInput = ""
    @State private var confirmPasscodeInput = ""
    @State private var authError: String?

    init(db: SQLiteDatabase) {
        _vaultState = StateObject(wrappedValue: PrivateVaultState(db: db))
    }

    var body: some View {
        ZStack {
            if vaultState.isUnlocked {
                PrivateHealthHomeView()
                    .environmentObject(vaultState)
            } else {
                lockScreen
            }

            // 切后台或非活跃状态时自动遮挡私密页面
            if scenePhase != .active && vaultState.isUnlocked {
                ZStack {
                    Color(UIColor.systemBackground).ignoresSafeArea()
                    VStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(MimiTheme.accentCyan)
                        Text("私密档案已自动隐私遮挡")
                            .font(.headline)
                    }
                }
            }
        }
        .navigationTitle("男性私密健康档案")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            vaultState.lock()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .background {
                vaultState.lock()
            } else if newPhase == .active {
                vaultState.checkAutoLockOnForeground()
            }
        }
    }

    private var lockScreen: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(MimiTheme.accentCyan)
                    .padding(.top, 28)

                Text(vaultState.hasPasscode ? "独立私密保险库已锁定" : "首次使用 · 设置独立保险库密码")
                    .font(.title3.bold())

                Text("所有私密记录与照片均采用 CryptoKit AES-GCM 独立加密保存，默认不上传任何云端，普通 AI 与常规备份不可读取。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    SecureField(vaultState.hasPasscode ? "输入独立解锁密码" : "设置独立密码（至少4位）", text: $passcodeInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numberPad)

                    if !vaultState.hasPasscode {
                        SecureField("再次确认密码", text: $confirmPasscodeInput)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.numberPad)
                    }

                    if let authError {
                        Text(authError)
                            .font(.caption)
                            .foregroundStyle(MimiTheme.accentCoral)
                    }

                    if vaultState.hasPasscode {
                        Button("密码解锁") {
                            if !vaultState.unlockWithPasscode(passcodeInput) {
                                authError = "密码错误，请重试"
                            } else {
                                passcodeInput = ""
                                authError = nil
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)

                        if vaultState.profile.isFaceIDEnabled {
                            Button {
                                Task {
                                    authError = await vaultState.unlockWithBiometrics()
                                }
                            } label: {
                                Label("使用 Face ID / 生物识别解锁", systemImage: "faceid")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        Button("创建加密保险库并进入") {
                            let p1 = passcodeInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            let p2 = confirmPasscodeInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard p1.count >= 4 else {
                                authError = "密码至少需要 4 位"
                                return
                            }
                            guard p1 == p2 else {
                                authError = "两次输入的密码不一致"
                                return
                            }
                            do {
                                try vaultState.setupInitialPasscode(p1)
                                passcodeInput = ""
                                confirmPasscodeInput = ""
                                authError = nil
                            } catch {
                                authError = error.localizedDescription
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
                .background(MimiTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 16)
            }
        }
        .background(MimiTheme.pageBackground)
    }
}

struct PrivateHealthHomeView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var vaultState: PrivateVaultState

    var body: some View {
        let mastStats = PrivateStatsService.computeFrequencyStats(dates: vaultState.masturbationLogs.map(\.eventDate))
        let sexStats = PrivateStatsService.computeFrequencyStats(dates: vaultState.sexualActivityLogs.map(\.eventDate))

        ScrollView {
            VStack(spacing: 14) {
                // 1. 私密健康概览
                TechCard(title: "1. 私密健康概览", subtitle: "AES-GCM 本地加密") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        MetricTile(title: "尺寸记录", valueText: "\(vaultState.measurements.count) 次", accent: MimiTheme.accentCyan)
                        MetricTile(title: "私密照片", valueText: "\(vaultState.photos.count) 张", accent: MimiTheme.accentViolet)
                        MetricTile(title: "勃起健康记录", valueText: "\(vaultState.healthLogs.count) 条", accent: MimiTheme.accentEmerald)
                        MetricTile(title: "生殖观察记录", valueText: "\(vaultState.testicularObservations.count) 条", accent: MimiTheme.accentAmber)
                    }
                }

                // 2~5 核心健康档案入口
                navCard(
                    title: "2. 阴茎尺寸记录",
                    subtitle: vaultState.measurements.first.map { "最近：\($0.measuredAt.formatted(date: .abbreviated, time: .omitted)) (\($0.state.rawValue))" } ?? "记录疲软/勃起长度、周长与硬度",
                    icon: "ruler.fill",
                    color: MimiTheme.accentCyan
                ) {
                    PrivateMeasurementView()
                }

                navCard(
                    title: "3. 私密照片档案",
                    subtitle: "加密保险库（不入系统相册），支持同角度并排/滑动对比",
                    icon: "photo.fill.on.rectangle.fill",
                    color: MimiTheme.accentViolet
                ) {
                    PrivatePhotoVaultView()
                }

                navCard(
                    title: "4. 勃起与性健康记录",
                    subtitle: "晨勃、硬度自评、维持情况、性欲、药物与睡眠关联",
                    icon: "heart.text.square.fill",
                    color: MimiTheme.accentEmerald
                ) {
                    PrivateErectionHealthView()
                }

                navCard(
                    title: "5. 睾丸及生殖健康观察",
                    subtitle: "左右侧观察、疼痛/肿胀紧急就医提醒、就诊记录",
                    icon: "cross.case.fill",
                    color: MimiTheme.accentAmber
                ) {
                    PrivateTesticularView()
                }

                // 6. 手淫记录（独立卡片与独立页面）
                navCard(
                    title: "6. 手淫记录（独立统计）",
                    subtitle: "近7天 \(mastStats.last7DaysCount) 次 · 近30天 \(mastStats.last30DaysCount) 次 · 独立数据库表",
                    icon: "calendar.badge.clock",
                    color: MimiTheme.accentCyan
                ) {
                    PrivateMasturbationView()
                }

                // 7. 性生活记录（独立卡片与独立页面）
                navCard(
                    title: "7. 性生活记录（独立统计）",
                    subtitle: "近7天 \(sexStats.last7DaysCount) 次 · 近30天 \(sexStats.last30DaysCount) 次 · 独立数据库表",
                    icon: "heart.circle.fill",
                    color: MimiTheme.accentCoral
                ) {
                    PrivateSexualActivityView()
                }

                // 8. AI 私密健康分析
                navCard(
                    title: "8. AI 私密健康分析中心",
                    subtitle: "独立 DeepSeek 上下文，发送前人工确认，手淫/性生活严格分表",
                    icon: "brain.head.profile",
                    color: MimiTheme.accentViolet
                ) {
                    PrivateAIAnalysisView()
                }

                // 9. 私密健康趋势 & 10. 私密数据管理
                navCard(
                    title: "9. 私密健康趋势与体型围度",
                    subtitle: "多维趋势图与身体围度联动",
                    icon: "chart.xyaxis.line",
                    color: MimiTheme.accentEmerald
                ) {
                    PrivateTrendsAndBodyView()
                }

                navCard(
                    title: "10. 私密数据安全、提醒与加密备份",
                    subtitle: "独立密码/Face ID、中性提醒、独立加密备份与回收站",
                    icon: "lock.doc.fill",
                    color: MimiTheme.accentAmber
                ) {
                    PrivateDataManagementView()
                }
            }
            .padding(16)
        }
        .background(MimiTheme.pageBackground)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    vaultState.lock()
                } label: {
                    Label("立即锁定", systemImage: "lock.fill")
                }
            }
        }
    }

    private func navCard<Dest: View>(title: String, subtitle: String, icon: String, color: Color, @ViewBuilder destination: () -> Dest) -> some View {
        NavigationLink {
            destination()
                .environmentObject(vaultState)
                .environmentObject(appState)
        } label: {
            TechCard {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundStyle(color)
                        .frame(width: 36)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.headline).foregroundStyle(.primary)
                        Text(subtitle).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
