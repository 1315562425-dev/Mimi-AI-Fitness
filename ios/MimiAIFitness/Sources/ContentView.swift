import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            HomeDashboardView()
                .tag(AppTab.home)
                .toolbar(.hidden, for: .tabBar)

            TrainingTabView()
                .tag(AppTab.training)
                .toolbar(.hidden, for: .tabBar)

            DietTabView()
                .tag(AppTab.diet)
                .toolbar(.hidden, for: .tabBar)

            BodyCenterTabView()
                .tag(AppTab.body)
                .toolbar(.hidden, for: .tabBar)

            ProfileTabView()
                .tag(AppTab.profile)
                .toolbar(.hidden, for: .tabBar)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MimiGlassTabBar(selectedTab: $appState.selectedTab)
        }
        .tint(tabAccentColor(for: appState.selectedTab))
        .alert("系统提示", isPresented: Binding(
            get: { appState.statusBannerMessage != nil },
            set: { if !$0 { appState.statusBannerMessage = nil } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(appState.statusBannerMessage ?? "")
        }
        .task {
            await appState.refreshOnForegroundIfAuthorized()
        }
    }

    private func tabAccentColor(for tab: AppTab) -> Color {
        switch tab {
        case .home: return MimiTheme.heroStart
        case .training: return MimiTheme.trainingOrange
        case .diet: return MimiTheme.nutritionGreen
        case .body: return MimiTheme.bodyBlue
        case .profile: return MimiTheme.aiIndigo
        }
    }
}

private struct MimiGlassTabBar: View {
    @Binding var selectedTab: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                let accent = accentColor(for: tab)

                Button {
                    guard selectedTab != tab else { return }
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                            .scaleEffect(isSelected ? 1.14 : 1.0)
                            .animation(.spring(response: 0.32, dampingFraction: 0.65), value: isSelected)

                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? accent : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 2)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(MimiTheme.hairlineDivider)
                .frame(height: 0.5)
        }
    }

    private func accentColor(for tab: AppTab) -> Color {
        switch tab {
        case .home: return MimiTheme.heroStart
        case .training: return MimiTheme.trainingOrange
        case .diet: return MimiTheme.nutritionGreen
        case .body: return MimiTheme.bodyBlue
        case .profile: return MimiTheme.aiIndigo
        }
    }
}
