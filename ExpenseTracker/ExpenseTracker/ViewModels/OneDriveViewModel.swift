import Foundation
import Combine

enum OneDriveSetupStep {
    case signIn
    case folderPicker
    case done
}

@MainActor
final class OneDriveViewModel: ObservableObject {
    @Published var step: OneDriveSetupStep = .signIn
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var folders: [DriveItem] = []
    @Published var newFolderName: String = "ExpenseTracker"

    private let graph = GraphAPIService.shared
    private let sync = SyncService.shared
    private var cachedToken: String = ""

    init() {
        if MSALService.shared.isSignedIn { step = .folderPicker }
    }

    // MARK: - Sign In

    func signIn() {
        isLoading = true
        errorMessage = nil
        MSALService.shared.signIn { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let token):
                    self?.cachedToken = token
                    self?.step = .folderPicker
                    Task { await self?.loadFolders() }
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }

    // MARK: - Folder listing

    func loadFolders() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            let token = try await validToken()
            let url = URL(string: "https://graph.microsoft.com/v1.0/me/drive/root/children")!
            let request = graph.authorizedRequest(url: url, token: token)
            let (data, _) = try await URLSession.shared.data(for: request)
            let list = try JSONDecoder().decode(DriveItemList.self, from: data)
            folders = list.value.filter { $0.folder != nil }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Folder selection / creation

    func selectFolder(_ folder: DriveItem) async {
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            let token = try await validToken()
            let file = try await graph.findOrCreateExcelFile(in: folder.id, token: token)
            KeychainService.shared.save(folder.id, for: KeychainService.Key.oneDriveFolderId)
            KeychainService.shared.save(folder.name, for: KeychainService.Key.oneDriveFolderPath)
            KeychainService.shared.save(file.id, for: KeychainService.Key.oneDriveFileId)

            let session = try await graph.createWorkbookSession(fileId: file.id, token: token)
            try await graph.ensureSheetStructure(fileId: file.id, sessionId: session, token: token)
            await graph.closeWorkbookSession(fileId: file.id, sessionId: session, token: token)

            step = .done
            await sync.syncAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createAndSelectFolder() async {
        guard !newFolderName.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        errorMessage = nil
        do {
            let token = try await validToken()
            let folder = try await graph.findOrCreateFolder(named: newFolderName, token: token)
            await selectFolder(folder)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Private

    private func validToken() async throws -> String {
        if !cachedToken.isEmpty { return cachedToken }
        return try await withCheckedThrowingContinuation { cont in
            MSALService.shared.acquireTokenSilent { result in
                switch result {
                case .success(let t): cont.resume(returning: t)
                case .failure(let e): cont.resume(throwing: e)
                }
            }
        }
    }

    var folderPath: String {
        KeychainService.shared.load(for: KeychainService.Key.oneDriveFolderPath) ?? ""
    }
}
