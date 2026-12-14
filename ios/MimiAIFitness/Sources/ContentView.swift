import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            HomeDashboardView()
                .tabItem {
                    Label(AppTab.home.title, systemImage: AppTab.home.icon)
                }
                .tag(AppTab.home)

            TrainingTabView()
                .tabItem {
                    Label(AppTab.training.title, systemImage: AppTab.training.icon)
                }
                .tag(AppTab.training)

            DietTabView()
                .tabItem {
                    Label(AppTab.diet.title, systemImage: AppTab.diet.icon)
                }
                .tag(AppTab.diet)

            BodyCenterTabView()
                .tabItem {
                    Label(AppTab.body.title, systemImage: AppTab.body.icon)
                }
                .tag(AppTab.body)

            ProfileTabView()
                .tabItem {
                    Label(AppTab.profile.title, systemImage: AppTab.profile.icon)
                }
                .tag(AppTab.profile)
        }
        .tint(MimiTheme.accentCyan)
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
}
