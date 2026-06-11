import SwiftUI

struct SettingsView: View {
    @ObservedObject private var msal = MSALService.shared
    @ObservedObject private var sync = SyncService.shared
    @ObservedObject private var network = NetworkMonitor.shared
    @State private var showOneDriveSetup = false
    @State private var showSignOutAlert = false

    var body: some View {
        List {
            Section("OneDrive") {
                if msal.isSignedIn {
                    LabeledContent("Conta") {
                        Text(msal.userDisplayName.isEmpty ? "Conectado" : msal.userDisplayName)
                            .foregroundStyle(.secondary)
                    }
                    if let path = KeychainService.shared.load(for: KeychainService.Key.oneDriveFolderPath) {
                        LabeledContent("Pasta") {
                            Text(path).foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("Status de Sincronização")
                        Spacer()
                        SyncStatusIndicator(status: sync.status)
                    }
                    if let date = sync.lastSyncDate {
                        LabeledContent("Última sincronização") {
                            Text(date, style: .relative).foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        Task { await sync.syncAll() }
                    } label: {
                        Label("Sincronizar Agora", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(!network.isConnected)

                    Button(role: .destructive) {
                        showSignOutAlert = true
                    } label: {
                        Label("Desconectar OneDrive", systemImage: "person.badge.minus")
                    }
                } else {
                    Button {
                        showOneDriveSetup = true
                    } label: {
                        Label("Conectar OneDrive", systemImage: "cloud.badge.plus")
                    }
                }
            }

            Section("Rede") {
                LabeledContent("Conexão") {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(network.isConnected ? .green : .red)
                            .frame(width: 8, height: 8)
                        Text(network.isConnected ? "Online" : "Offline")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Dados") {
                NavigationLink("Orçamentos") { BudgetView() }
                NavigationLink("Histórico completo") { HistoryView() }
            }

            Section("Sobre") {
                LabeledContent("Versão") {
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Dados locais") {
                    Text("Core Data (iOS Keychain)")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Configurações")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $showOneDriveSetup) {
            OneDriveSetupView()
        }
        .alert("Desconectar OneDrive?", isPresented: $showSignOutAlert) {
            Button("Desconectar", role: .destructive) {
                msal.signOut()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Os dados locais serão preservados. A sincronização será interrompida.")
        }
    }
}
