import SwiftUI

struct OneDriveSetupView: View {
    @StateObject private var vm = OneDriveViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch vm.step {
                case .signIn:
                    SignInStepView(vm: vm)
                case .folderPicker:
                    FolderPickerStepView(vm: vm)
                case .done:
                    SetupDoneView { dismiss() }
                }
            }
            .navigationTitle("OneDrive Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if vm.step != .done {
                        Button("Pular") { dismiss() }
                    }
                }
            }
        }
    }
}

struct SignInStepView: View {
    @ObservedObject var vm: OneDriveViewModel

    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            Image(systemName: "cloud.fill")
                .font(.system(size: 80))
                .foregroundStyle(.blue.gradient)
                .symbolEffect(.bounce, value: vm.isLoading)

            VStack(spacing: 8) {
                Text("Conectar OneDrive")
                    .font(.title2).fontWeight(.bold)
                Text("Sincronize suas despesas com um arquivo Excel no OneDrive para backup portátil.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            if let err = vm.errorMessage {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
                    .padding(.horizontal)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            Button {
                vm.signIn()
            } label: {
                HStack {
                    Image(systemName: "person.badge.key.fill")
                    Text("Entrar com Microsoft")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
            }
            .disabled(vm.isLoading)
            .overlay(alignment: .center) {
                if vm.isLoading { ProgressView() }
            }
            .padding(.bottom, 40)
        }
    }
}

struct FolderPickerStepView: View {
    @ObservedObject var vm: OneDriveViewModel

    var body: some View {
        List {
            Section("Criar nova pasta") {
                HStack {
                    TextField("Nome da pasta", text: $vm.newFolderName)
                    Button("Criar") {
                        Task { await vm.createAndSelectFolder() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.newFolderName.isEmpty || vm.isLoading)
                }
            }

            if !vm.folders.isEmpty {
                Section("Pastas existentes") {
                    ForEach(vm.folders) { folder in
                        Button {
                            Task { await vm.selectFolder(folder) }
                        } label: {
                            HStack {
                                Image(systemName: "folder.fill")
                                    .foregroundStyle(.blue)
                                Text(folder.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if vm.isLoading { ProgressView() }
                                else { Image(systemName: "chevron.right").foregroundStyle(.tertiary) }
                            }
                        }
                        .disabled(vm.isLoading)
                    }
                }
            }

            if let err = vm.errorMessage {
                Section {
                    Label(err, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
        }
        .listStyle(.insetGrouped)
        .task {
            if vm.folders.isEmpty {
                await vm.loadFolders()
            }
        }
        .overlay {
            if vm.isLoading && vm.folders.isEmpty {
                ProgressView("Carregando pastas...")
            }
        }
    }
}

struct SetupDoneView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("OneDrive Conectado!")
                .font(.title2).fontWeight(.bold)
            Text("Suas despesas serão sincronizadas automaticamente com o arquivo expenses.xlsx no OneDrive.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
            Button("Começar", action: onDone)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.bottom, 40)
        }
    }
}
