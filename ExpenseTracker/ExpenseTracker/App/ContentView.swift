import SwiftUI

struct ContentView: View {
    @ObservedObject private var msal = MSALService.shared
    @State private var showOneDriveSetup = false

    private static let onboardingKey = "onboarding_shown"

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Início", systemImage: "house.fill") }

            NavigationStack { HistoryView() }
                .tabItem { Label("Histórico", systemImage: "list.bullet.rectangle") }

            NavigationStack { BudgetView() }
                .tabItem { Label("Orçamento", systemImage: "chart.bar.fill") }

            NavigationStack { SettingsView() }
                .tabItem { Label("Configurações", systemImage: "gear") }
        }
        .sheet(isPresented: $showOneDriveSetup, onDismiss: {
            UserDefaults.standard.set(true, forKey: Self.onboardingKey)
        }) {
            OneDriveSetupView()
        }
        .task {
            let alreadyShown = UserDefaults.standard.bool(forKey: Self.onboardingKey)
            if !msal.isSignedIn && !alreadyShown {
                showOneDriveSetup = true
            }
            await SyncService.shared.syncAll()
        }
    }
}
