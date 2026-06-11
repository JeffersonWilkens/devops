import Foundation
import Combine

enum SyncStatus {
    case idle
    case syncing
    case synced
    case error(String)
    case offline
}

@MainActor
final class SyncService: ObservableObject {
    static let shared = SyncService()

    @Published private(set) var status: SyncStatus = .idle
    @Published private(set) var lastSyncDate: Date?

    private let coreData = CoreDataManager.shared
    private let graph = GraphAPIService.shared
    private let msal = MSALService.shared
    private let network = NetworkMonitor.shared
    private var cancellables = Set<AnyCancellable>()
    private var currentSessionId: String = ""
    private var syncTask: Task<Void, Never>?

    private init() {
        network.$isConnected
            .dropFirst()
            .filter { $0 }
            .sink { [weak self] _ in
                Task { await self?.syncPendingItems() }
            }
            .store(in: &cancellables)
    }

    var fileId: String? { KeychainService.shared.load(for: KeychainService.Key.oneDriveFileId) }

    // MARK: - Public

    func syncAll() async {
        guard msal.isSignedIn else { return }
        guard network.isConnected else { status = .offline; return }
        await syncPendingItems()
        await performLaunchCheck()
    }

    func syncPendingItems() async {
        guard msal.isSignedIn, network.isConnected else {
            if !network.isConnected { status = .offline }
            return
        }
        let pending = coreData.pendingSyncItems()
        guard !pending.isEmpty else {
            status = .synced
            return
        }

        status = .syncing

        do {
            let token = try await acquireToken()
            guard let fileId else {
                status = .error("OneDrive file not configured.")
                return
            }
            let sessionId = try await graph.createWorkbookSession(fileId: fileId, token: token)
            defer { Task { await graph.closeWorkbookSession(fileId: fileId, sessionId: sessionId, token: token) } }

            for item in pending {
                let predicate = NSPredicate(format: "id == %@", item.wrappedExpenseId as CVarArg)
                guard let expense = coreData.fetchExpenses(predicate: predicate).first else {
                    coreData.deleteSyncItem(item)
                    continue
                }
                try await graph.appendExpenseRow(expense, fileId: fileId, sessionId: sessionId, token: token)
                coreData.markExpenseSynced(expense.wrappedId)
                coreData.deleteSyncItem(item)
            }
            status = .synced
            lastSyncDate = Date()
        } catch {
            status = .error(error.localizedDescription)
        }
    }

    func performLaunchCheck() async {
        guard msal.isSignedIn, network.isConnected, let fileId else { return }
        do {
            let token = try await acquireToken()
            let remoteCount = try await graph.getTransactionRowCount(fileId: fileId, sessionId: "", token: token)
            let localCount = coreData.fetchExpenses().count
            if remoteCount < localCount {
                status = .error("Out of sync: \(localCount - remoteCount) local records not on OneDrive.")
            }
        } catch {
            // Non-critical; don't surface network errors on launch
        }
    }

    // MARK: - Private

    private func acquireToken() async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            MSALService.shared.acquireTokenSilent { result in
                switch result {
                case .success(let token): cont.resume(returning: token)
                case .failure(let error): cont.resume(throwing: error)
                }
            }
        }
    }
}
