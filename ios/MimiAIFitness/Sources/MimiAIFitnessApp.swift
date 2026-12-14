import SwiftUI

@main
struct MimiAIFitnessApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .active {
                        Task { await appState.refreshOnForegroundIfAuthorized() }
                    }
                }
        }
    }
}
